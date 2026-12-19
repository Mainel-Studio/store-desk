import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Envíos de Microsoft Store desde Versiones: ZIP, subida del MSIX al envío
// editable y envío a certificación con publicación manual.

class _FakeMs implements MicrosoftSubmissions {
  _FakeMs({this.pending});
  Map<String, dynamic>? pending;
  final calls = <String>[];
  List<int>? zip;
  String? zipUrl;
  Map<String, dynamic>? saved;

  Map<String, dynamic> _sub(String id, String status) => {
        'id': id,
        'status': status,
        'targetPublishMode': 'Immediate',
        'fileUploadUrl': 'https://x.blob.core.windows.net/ingestion/$id?sig=1',
        'applicationPackages': [
          {
            'fileName': 'old.msix',
            'fileStatus': 'Uploaded',
            'version': '1.0.0.0'
          }
        ],
      };

  @override
  Future<Map<String, dynamic>> readApp(String storeId) async {
    calls.add('app');
    return {
      'id': storeId,
      'lastPublishedApplicationSubmission': {'id': '100'},
      if (pending != null)
        'pendingApplicationSubmission': {'id': pending!['id']},
    };
  }

  @override
  Future<Map<String, dynamic>> readSubmission(String storeId, String id) async {
    calls.add('get $id');
    return id == '100' ? _sub('100', 'Published') : pending!;
  }

  @override
  Future<Map<String, dynamic>> createSubmission(String storeId) async {
    calls.add('create');
    return pending = _sub('200', 'PendingCommit');
  }

  @override
  Future<Map<String, dynamic>> updateSubmission(
      String storeId, String id, Map<String, dynamic> submission) async {
    calls.add('put $id');
    return saved = submission;
  }

  @override
  Future<Map<String, dynamic>> commitSubmission(
      String storeId, String id) async {
    calls.add('commit $id');
    return {'status': 'CommitStarted'};
  }

  @override
  Future<void> uploadZip(String url, List<int> zip,
      {void Function(int, int)? onProgress}) async {
    calls.add('upload');
    zipUrl = url;
    this.zip = zip;
    onProgress?.call(zip.length, zip.length);
  }
}

void main() {
  group('ZIP', () {
    test('CRC-32 estándar', () {
      expect(crc32(utf8.encode('123456789')), 0xcbf43926);
    });

    test('un ZIP sin comprimir que unzip sabe leer', () async {
      final zip = storedZip({
        'Store Desk.msix': List.generate(5000, (i) => i % 251),
        'img/a.png': [1, 2, 3],
      });
      final dir = await Directory.systemTemp.createTemp('zip');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/t.zip')..writeAsBytesSync(zip);
      final r = await Process.run('unzip', ['-t', f.path]);
      if (r.exitCode == 127) return; // sin unzip en esta máquina
      expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
      expect('${r.stdout}', contains('No errors detected'));
    });
  });

  group('subir MSIX', () {
    test('sin envío en curso: lo crea, sube el ZIP y lo guarda en manual',
        () async {
      final ms = _FakeMs();
      final steps = <MicrosoftUploadStep>[];
      await uploadMicrosoftPackage(ms,
          storeId: '9N1',
          fileName: 'Store Desk_1.0.3.0_x64.msix',
          bytes: [1, 2, 3],
          onProgress: (s, _) => steps.add(s));
      expect(ms.calls, ['app', 'create', 'upload', 'put 200']);
      expect(ms.zipUrl, startsWith('https://x.blob.core.windows.net/'));
      expect(ms.saved!['targetPublishMode'], 'Manual');
      final packages = ms.saved!['applicationPackages'] as List;
      expect(packages.map((p) => p['fileName']),
          ['old.msix', 'Store Desk_1.0.3.0_x64.msix']);
      expect(packages.last['fileStatus'], 'PendingUpload');
      expect(ms.calls, isNot(contains(startsWith('commit'))));
      expect(steps.toSet(), MicrosoftUploadStep.values.toSet());
    });

    test('con un envío en certificación no toca nada', () async {
      final ms = _FakeMs(pending: {'id': '300', 'status': 'Certification'});
      await expectLater(
          uploadMicrosoftPackage(ms,
              storeId: '9N1', fileName: 'a.msix', bytes: [1]),
          throwsA(isA<ApiException>()));
      expect(ms.calls, ['app', 'get 300']);
    });

    test('solo acepta paquetes de Windows', () async {
      await expectLater(
          uploadMicrosoftPackage(_FakeMs(),
              storeId: '9N1', fileName: 'a.zip', bytes: [1]),
          throwsArgumentError);
    });
  });

  group('enviar a certificación', () {
    test('pone publicación manual y confirma el envío pendiente', () async {
      final ms = _FakeMs(pending: {
        'id': '200',
        'status': 'PendingCommit',
        'targetPublishMode': 'Immediate',
      });
      final s = await commitMicrosoftSubmission(ms, '9N1');
      expect(ms.calls, ['app', 'get 200', 'put 200', 'commit 200']);
      expect(ms.saved!['targetPublishMode'], 'Manual');
      expect(s.status, 'CommitStarted');
    });

    test('sin envío pendiente, o ya confirmado, no confirma nada', () async {
      await expectLater(commitMicrosoftSubmission(_FakeMs(), '9N1'),
          throwsA(isA<ApiException>()));
      final busy = _FakeMs(pending: {'id': '200', 'status': 'PreProcessing'});
      await expectLater(
          commitMicrosoftSubmission(busy, '9N1'), throwsA(isA<ApiException>()));
      expect(busy.calls, isNot(contains(startsWith('commit'))));
    });
  });

  group('MsClient', () {
    test('sube el ZIP con Put Blob y solo a Azure Blob Storage', () async {
      http.BaseRequest? seen;
      final ms = MsClient(const MicrosoftCredentials('t', 'c', 's'),
          httpClient: MockClient.streaming((r, body) async {
        seen = r;
        await body.drain<void>();
        return http.StreamedResponse(const Stream.empty(), 201);
      }));
      await ms.uploadZip(
          'https://x.blob.core.windows.net/ingestion/1?sig=a', [1, 2, 3]);
      expect(seen!.method, 'PUT');
      expect(seen!.headers['x-ms-blob-type'], 'BlockBlob');
      expect(seen!.contentLength, 3);
      await expectLater(
          ms.uploadZip('https://evil.example.com/x', [1]), throwsArgumentError);
    });

    test('estado del envío con sus errores', () {
      final s = MicrosoftSubmission.fromJson({
        'id': '1',
        'status': 'CommitFailed',
        'statusDetails': {
          'errors': [
            {'code': 'InvalidParameterValue', 'details': 'bad package'}
          ],
          'warnings': [],
        },
      });
      expect(s.editable, isFalse);
      expect(s.errors, ['InvalidParameterValue: bad package']);
    });
  });
}
