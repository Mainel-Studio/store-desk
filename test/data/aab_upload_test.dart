import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Subir un Android App Bundle (.aab) a Google Play: leer su manifiesto en el
// Mac y subirlo por trozos (subida reanudable de Google).

// ------------------------------------------------------ protobuf y zip

List<int> _varint(int v) {
  final out = <int>[];
  while (v >= 0x80) {
    out.add((v & 0x7f) | 0x80);
    v >>= 7;
  }
  return out..add(v);
}

List<int> _bytesField(int field, List<int> b) =>
    [..._varint(field << 3 | 2), ..._varint(b.length), ...b];
List<int> _strField(int field, String s) => _bytesField(field, utf8.encode(s));
List<int> _intField(int field, int v) =>
    [..._varint(field << 3), ..._varint(v)];

/// Un atributo de aapt2: con el texto o solo con el valor compilado.
List<int> _attr(String name, {String? text, int? decimal}) => [
      if (name != 'package')
        ..._strField(1, 'http://schemas.android.com/apk/res/android'),
      ..._strField(2, name),
      if (text != null) ..._strField(3, text),
      if (decimal != null)
        ..._bytesField(6, _bytesField(7, _intField(6, decimal))),
    ];

/// Manifiesto `XmlNode` con la etiqueta `<manifest>` y un hijo.
List<int> _manifest(
        {String pkg = 'com.x', String? codeText, int? codeDecimal}) =>
    _bytesField(1, [
      ..._bytesField(
          1,
          _strField(
              2, 'http://schemas.android.com/apk/res/android')), // namespace
      ..._strField(3, 'manifest'),
      ..._bytesField(
          4, _attr('versionCode', text: codeText, decimal: codeDecimal)),
      ..._bytesField(4, _attr('versionName', text: '2.3.0')),
      ..._bytesField(4, _attr('package', text: pkg)),
      ..._bytesField(5, _bytesField(1, _strField(3, 'application'))),
    ]);

/// Un zip mínimo: cada entrada con deflate (o sin comprimir).
Uint8List _zip(Map<String, List<int>> entries, {bool deflate = true}) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  void u16(BytesBuilder b, int v) => b.add([v & 0xff, v >> 8 & 0xff]);
  void u32(BytesBuilder b, int v) =>
      b.add([v & 0xff, v >> 8 & 0xff, v >> 16 & 0xff, v >> 24 & 0xff]);
  for (final e in entries.entries) {
    final name = utf8.encode(e.key);
    final data = deflate ? ZLibEncoder(raw: true).convert(e.value) : e.value;
    final offset = out.length;
    u32(out, 0x04034b50);
    u16(out, 20);
    u16(out, 0);
    u16(out, deflate ? 8 : 0);
    u32(out, 0); // hora y fecha
    u32(out, 0); // crc (no se comprueba)
    u32(out, data.length);
    u32(out, e.value.length);
    u16(out, name.length);
    u16(out, 0);
    out
      ..add(name)
      ..add(data);
    u32(central, 0x02014b50);
    u16(central, 20);
    u16(central, 20);
    u16(central, 0);
    u16(central, deflate ? 8 : 0);
    u32(central, 0);
    u32(central, 0);
    u32(central, data.length);
    u32(central, e.value.length);
    u16(central, name.length);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u32(central, 0);
    u32(central, offset);
    central.add(name);
  }
  final cdOffset = out.length;
  final cd = central.takeBytes();
  out.add(cd);
  u32(out, 0x06054b50);
  u16(out, 0);
  u16(out, 0);
  u16(out, entries.length);
  u16(out, entries.length);
  u32(out, cd.length);
  u32(out, cdOffset);
  u16(out, 0);
  return out.takeBytes();
}

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('aab_test'));
  tearDown(() => dir.delete(recursive: true));

  Future<String> write(String name, List<int> bytes) async {
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(bytes);
    return f.path;
  }

  group('inspectAab', () {
    test('lee paquete, versionCode y versionName del módulo base', () async {
      final bytes = _zip({
        'BundleConfig.pb': [1, 2, 3],
        'base/dex/classes.dex': List.filled(500, 7),
        kAabManifestPath: _manifest(codeText: '44'),
      });
      final path = await write('app-release.aab', bytes);
      final f = await inspectAab(path);
      expect(f.packageName, 'com.x');
      expect(f.versionCode, '44');
      expect(f.versionName, '2.3.0');
      expect(f.size, bytes.length);
      expect(f.sha256, sha256.convert(bytes).toString());
      expect(f.fileName, 'app-release.aab');
    });

    test('sin texto, el versionCode sale del valor compilado', () async {
      final path = await write(
          'a.aab',
          _zip({kAabManifestPath: _manifest(codeDecimal: 1234567)},
              deflate: false));
      expect((await inspectAab(path)).versionCode, '1234567');
    });

    test('un archivo que no es .aab se dice con un mensaje propio', () async {
      Future<CoreCode?> code(String path) async {
        try {
          await inspectAab(path);
          return null;
        } on CoreFormatException catch (e) {
          return e.text.code;
        }
      }

      expect(await code(await write('x.aab', utf8.encode('hola'))),
          CoreCode.googleBundleUnreadable);
      expect(
          await code(await write(
              'y.aab',
              _zip({
                'base/other': [1]
              }))),
          CoreCode.googleBundleUnreadable,
          reason: 'zip sin manifiesto');
      expect(await code('${dir.path}/no-existe.aab'),
          CoreCode.googleBundleMissing);
    });
  });

  group('PlayClient.uploadBundle', () {
    late TestKeys keys;
    setUpAll(() async => keys = await TestKeys.generate());

    test('sube por trozos, sigue tras un 308 y devuelve el versionCode',
        () async {
      final size = PlayClient.kBundleChunk + 1000;
      final bytes = List<int>.generate(size, (i) => i % 251);
      final path = await write('app.aab', bytes);
      final file = GoogleBundleFile(
          path: path,
          packageName: 'com.x',
          versionCode: '44',
          size: size,
          sha256: sha256.convert(bytes).toString());
      final requests = <http.Request>[];
      final received = <int>[];
      var failedOnce = false;
      final client = MockClient((r) async {
        requests.add(r);
        if (r.url.host == 'oauth2.test') {
          return http.Response('{"access_token":"t","expires_in":3600}', 200);
        }
        if (r.method == 'POST') {
          return http.Response('', 200, headers: {
            'location':
                'https://androidpublisher.googleapis.com/upload/session-1?upload_id=u'
          });
        }
        final range = r.headers['Content-Range']!;
        if (range == 'bytes */$size') {
          return http.Response('', 308,
              headers: {'range': 'bytes=0-${received.length - 1}'});
        }
        if (!failedOnce && received.isNotEmpty) {
          // Un 503 a mitad: se pregunta cuánto llegó y se sigue.
          failedOnce = true;
          return http.Response('', 503);
        }
        received.addAll(r.bodyBytes);
        if (received.length < size) {
          return http.Response('', 308,
              headers: {'range': 'bytes=0-${received.length - 1}'});
        }
        return http.Response(
            '{"versionCode": 44, "sha256": "x", "sha1": "y"}', 200);
      });
      final play = PlayClient(
          GoogleCredentials('svc@x', keys.rsaPem, 'https://oauth2.test/token'),
          httpClient: client,
          retryDelay: (_) async {});
      final seen = <int>[];
      final code = await play.uploadBundle('com.x', 'e1', file,
          onBytes: (sent, total) => seen.add(sent));
      expect(code, '44');
      expect(received, bytes);
      final start = requests.firstWhere((r) =>
          r.method == 'POST' &&
          r.url.host == 'androidpublisher.googleapis.com');
      expect(start.url.toString(),
          'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/com.x/edits/e1/bundles?uploadType=resumable');
      expect(start.headers['X-Upload-Content-Length'], '$size');
      final puts = requests.where((r) => r.method == 'PUT').toList();
      expect(puts.map((r) => r.headers['Content-Range']), [
        'bytes 0-${PlayClient.kBundleChunk - 1}/$size',
        'bytes ${PlayClient.kBundleChunk}-${size - 1}/$size',
        'bytes */$size',
        'bytes ${PlayClient.kBundleChunk}-${size - 1}/$size',
      ]);
      expect(seen.first, 0);
      expect(seen.last, size);
    });

    test('si el archivo cambió desde que se eligió, no sube nada', () async {
      final path = await write('app.aab', [1, 2, 3]);
      final requests = <http.Request>[];
      final play = PlayClient(
          GoogleCredentials('svc@x', keys.rsaPem, 'https://oauth2.test/token'),
          httpClient: MockClient((r) async {
        requests.add(r);
        return http.Response('{}', 200);
      }));
      Future<CoreCode?> code(GoogleBundleFile f) async {
        try {
          await play.uploadBundle('com.x', 'e1', f);
          return null;
        } on ApiException catch (e) {
          return e.text?.code;
        }
      }

      final good = sha256.convert([1, 2, 3]).toString();
      GoogleBundleFile f({int size = 3, String? sha, String? p}) =>
          GoogleBundleFile(
              path: p ?? path,
              packageName: 'com.x',
              versionCode: '1',
              size: size,
              sha256: sha ?? good);
      expect(await code(f(sha: 'ab' * 32)), CoreCode.googleBundleChanged);
      expect(await code(f(size: 4)), CoreCode.googleBundleChanged);
      expect(await code(f(p: '${dir.path}/gone.aab')),
          CoreCode.googleBundleMissing);
      expect(requests, isEmpty);
    });
  });

  test('la subida en Simular describe el archivo, sin sus bytes', () {
    final r = PlayClient.uploadBundleRequest(
        'com.x',
        kGoogleEditId,
        const GoogleBundleFile(
            path: '/Users/m/app.aab',
            packageName: 'com.x',
            versionCode: '44',
            size: 10,
            sha256: 'ff'));
    expect(r.method, 'POST');
    expect(r.url,
        'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/com.x/edits/$kGoogleEditId/bundles?uploadType=resumable');
    expect(r.body,
        {'file': 'app.aab', 'bytes': 10, 'sha256': 'ff', 'versionCode': '44'});
  });

  test('el borrador guarda el .aab y el carril', () {
    final d = ReleaseDraft(
        versionString: '2.3.0',
        google: true,
        googleTrack: 'beta',
        googleBundle: const GoogleBundleFile(
            path: '/a.aab',
            packageName: 'com.x',
            versionCode: '44',
            versionName: '2.3.0',
            size: 10,
            sha256: 'ff'));
    final back = ReleaseDraft.fromJson(
        jsonDecode(jsonEncode(d.toJson())) as Map<String, Object?>);
    expect(back.googleTrack, 'beta');
    expect(back.googleBundle, d.googleBundle);
    expect(ReleaseDraft.fromJson({'versionString': '1'}).googleTrack,
        'production');
    expect(back.googleOnly?.googleBundle, d.googleBundle);
  });

  test('las pistas elegibles: las cuatro de siempre y las propias', () {
    final t = GoogleTracksSnapshot(const [], trackNames: const ['qa', 'beta']);
    expect(
        t.selectableTracks, ['internal', 'alpha', 'beta', 'production', 'qa']);
    final back = GoogleTracksSnapshot.fromJson(
        jsonDecode(jsonEncode(t.toJson())) as Map<String, Object?>);
    expect(back.trackNames, ['qa', 'beta']);
  });
}
