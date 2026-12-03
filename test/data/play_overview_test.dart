import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

const _app = '/androidpublisher/v3/applications/com.x';
const _edits = '$_app/edits';
const _edit = '$_edits/edit-123';
const _bucket = 'pubsite_prod_1234567890';
const _storageScope = 'https://www.googleapis.com/auth/devstorage.read_only';
const _publisherScope = 'https://www.googleapis.com/auth/androidpublisher';

/// Servidor falso con cuerpos binarios y un token distinto por permiso.
class _Fake {
  _Fake(this.handler);
  final http.Response Function(http.Request r) handler;
  final List<http.Request> requests = [];
  final List<String> tokenScopes = [];

  late final http.Client client = MockClient((req) async {
    requests.add(req);
    if (req.url.host == 'oauth2.test') {
      final payload = req.bodyFields['assertion']!.split('.')[1];
      final claims = jsonDecode(
              utf8.decode(base64Url.decode(base64Url.normalize(payload))))
          as Map<String, dynamic>;
      final scope = claims['scope'] as String;
      tokenScopes.add(scope);
      return http.Response(
          jsonEncode({'access_token': 'tok-for-$scope', 'expires_in': 3600}),
          200);
    }
    return handler(req);
  });

  List<http.Request> get api =>
      requests.where((r) => r.url.host != 'oauth2.test').toList();
  List<String> get sequence =>
      api.map((r) => '${r.method} ${r.url.path}').toList();
}

http.Response _json(Object o, [int status = 200]) =>
    http.Response(jsonEncode(o), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

http.Response _err(int status, String message) => _json({
      'error': {'code': status, 'message': message}
    }, status);

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  PlayClient client(_Fake f) => PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: f.client);

  group('productionReleaseStatuses', () {
    http.Response Function(http.Request) happy(
            http.Response Function(http.Request) tracks) =>
        (r) {
          if (r.method == 'POST' && r.url.path == _edits) {
            return _json({'id': 'edit-123'});
          }
          if (r.method == 'DELETE' && r.url.path == _edit) {
            return http.Response('', 200);
          }
          if (r.method == 'GET' && r.url.path == '$_edit/tracks/production') {
            return tracks(r);
          }
          throw StateError('Petición inesperada: ${r.method} ${r.url}');
        };

    test('abre, lee la pista production y borra la edición; sin commit',
        () async {
      final f = _Fake(happy((_) => _json({
            'track': 'production',
            'releases': [
              {
                'status': 'completed',
                'versionCodes': ['1']
              },
              {'status': 'inProgress'},
              {'name': 'sin estado'},
            ]
          })));

      final out = await client(f).productionReleaseStatuses('com.x');

      expect(out, ['completed', 'inProgress']);
      expect(f.sequence, [
        'POST $_edits',
        'GET $_edit/tracks/production',
        'DELETE $_edit',
      ]);
      expect(f.requests.any((r) => r.url.path.contains(':commit')), isFalse);
      expect(f.tokenScopes, [_publisherScope]);
    });

    test('pista sin releases o 404 en la pista: lista vacía, y borra',
        () async {
      final none = _Fake(happy((_) => _json({'track': 'production'})));
      expect(await client(none).productionReleaseStatuses('com.x'), isEmpty);

      final missing = _Fake(happy((_) => _err(404, 'Track not found.')));
      expect(await client(missing).productionReleaseStatuses('com.x'), isEmpty);
      expect(missing.sequence.last, 'DELETE $_edit');
    });

    test('si la pista falla (403) lanza ese error y aun así borra', () async {
      final f = _Fake(happy((_) => _err(403, 'sin permiso')));

      await expectLater(
          client(f).productionReleaseStatuses('com.x'),
          throwsA(isA<ApiException>()
              .having((e) => e.status, 'status', 403)
              .having((e) => e.message, 'message', 'sin permiso')));
      expect(f.sequence, [
        'POST $_edits',
        'GET $_edit/tracks/production',
        'DELETE $_edit',
      ]);
    });

    test('si la lectura y el borrado fallan, gana el error de la lectura',
        () async {
      final f = _Fake((r) {
        if (r.method == 'POST') return _json({'id': 'edit-123'});
        if (r.method == 'DELETE') return _err(500, 'delete roto');
        return _err(403, 'lectura rota');
      });

      await expectLater(
          client(f).productionReleaseStatuses('com.x'),
          throwsA(isA<ApiException>()
              .having((e) => e.status, 'status', 403)
              .having((e) => e.message, 'message', 'lectura rota')));
    });

    test('si solo falla el borrado, ese error se propaga', () async {
      final f = _Fake((r) {
        if (r.method == 'POST') return _json({'id': 'edit-123'});
        if (r.method == 'DELETE') return _err(500, 'delete roto');
        return _json({'releases': []});
      });

      await expectLater(client(f).productionReleaseStatuses('com.x'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 500)));
    });
  });

  group('listReports', () {
    test('GET a storage con el permiso de solo lectura', () async {
      final f = _Fake((r) => _json({
            'items': [
              {'name': 'stats/installs/a.csv'},
              {'name': 'stats/ratings/b.csv'},
            ]
          }));

      final out = await client(f).listReports(_bucket, 'stats/');

      expect(out, ['stats/installs/a.csv', 'stats/ratings/b.csv']);
      expect(f.api, hasLength(1));
      final r = f.api.single;
      expect(r.method, 'GET');
      expect(r.url.origin, 'https://storage.googleapis.com');
      expect(r.url.path, '/storage/v1/b/$_bucket/o');
      expect(r.url.queryParameters, {'prefix': 'stats/'});
      expect(r.headers['Authorization'], 'Bearer tok-for-$_storageScope');
      expect(f.tokenScopes, [_storageScope]);
    });

    test('sigue nextPageToken hasta el final', () async {
      final f = _Fake((r) {
        final t = r.url.queryParameters['pageToken'];
        if (t == null) {
          return _json({
            'items': [
              {'name': 'p1'}
            ],
            'nextPageToken': 'tok 2/&'
          });
        }
        expect(t, 'tok 2/&');
        expect(r.url.queryParameters['prefix'], 'stats/');
        return _json({
          'items': [
            {'name': 'p2'}
          ]
        });
      });

      expect(await client(f).listReports(_bucket, 'stats/'), ['p1', 'p2']);
      expect(f.api, hasLength(2));
    });

    test('un nextPageToken repetido corta el bucle con un error', () async {
      final f = _Fake((r) => _json({
            'items': [
              {'name': 'x'}
            ],
            'nextPageToken': 'same'
          }));

      await expectLater(client(f).listReports(_bucket, 'stats/'),
          throwsA(isA<ApiException>()));
      expect(f.api.length, lessThanOrEqualTo(3));
    });

    test('sin items devuelve lista vacía', () async {
      final f = _Fake((r) => _json({}));
      expect(await client(f).listReports(_bucket, 'stats/'), isEmpty);
    });

    test('403 conserva el estado y el mensaje de Google', () async {
      final f = _Fake((r) => _err(403, 'no storage.objects.list'));

      await expectLater(
          client(f).listReports(_bucket, 'stats/'),
          throwsA(isA<ApiException>()
              .having((e) => e.status, 'status', 403)
              .having((e) => e.message, 'message', 'no storage.objects.list')));
    });
  });

  group('downloadReport', () {
    test('codifica el objeto como un solo segmento y devuelve bytes intactos',
        () async {
      final bytes = [...List<int>.generate(256, (i) => i), 0xff, 0xfe, 0x00];
      final f = _Fake((r) => http.Response.bytes(bytes, 200));

      final out = await client(f)
          .downloadReport(_bucket, 'stats/installs/app é+ 1.csv');

      expect(out, bytes);
      final r = f.api.single;
      expect(r.method, 'GET');
      expect(r.url.origin, 'https://storage.googleapis.com');
      expect(
          r.url.toString(),
          'https://storage.googleapis.com/storage/v1/b/$_bucket/o/'
          'stats%2Finstalls%2Fapp%20%C3%A9%2B%201.csv?alt=media');
      expect(r.headers['Authorization'], 'Bearer tok-for-$_storageScope');
      expect(f.tokenScopes, [_storageScope]);
    });

    test('403 mantiene el estado', () async {
      final f = _Fake((r) => _err(403, 'prohibido'));

      await expectLater(client(f).downloadReport(_bucket, 'a/b.csv'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)));
    });

    test('404 mantiene el estado', () async {
      final f = _Fake((r) => _err(404, 'No such object'));

      await expectLater(client(f).downloadReport(_bucket, 'a/b.csv'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)));
    });
  });

  group('permisos separados', () {
    test('dos tokens con permisos distintos; cada uno solo a su host',
        () async {
      final f = _Fake((r) {
        if (r.url.host == 'storage.googleapis.com') {
          return _json({'items': []});
        }
        if (r.method == 'POST') return _json({'id': 'edit-123'});
        if (r.method == 'DELETE') return http.Response('', 200);
        return _json({'releases': []});
      });
      final c = client(f);

      await c.productionReleaseStatuses('com.x');
      await c.listReports(_bucket, 'stats/');

      expect(f.tokenScopes, [_publisherScope, _storageScope]);
      for (final r in f.api) {
        final auth = r.headers['Authorization'];
        if (r.url.host == 'storage.googleapis.com') {
          expect(auth, 'Bearer tok-for-$_storageScope');
        } else {
          expect(r.url.host, 'androidpublisher.googleapis.com');
          expect(auth, 'Bearer tok-for-$_publisherScope');
        }
      }
    });

    test('el token de storage se reutiliza entre llamadas', () async {
      final f = _Fake((r) => _json({'items': []}));
      final c = client(f);
      await c.listReports(_bucket, 'a/');
      await c.listReports(_bucket, 'b/');
      expect(f.tokenScopes, [_storageScope]);
    });
  });

  group('bucket inválido', () {
    const bad = [
      '',
      'pubsite_prod_',
      'mi-bucket',
      'pubsite_prod_123/../x',
      'pubsite_prod_12 3',
      'pubsite_prod_123\n',
      'xpubsite_prod_123',
      'pubsite_prod_1.evil.com',
      'pubsite_prod_1?x=1',
    ];

    for (final b in bad) {
      test('"${b.replaceAll('\n', r'\n')}" no envía nada y lanza status 0',
          () async {
        final f = _Fake((r) => _json({}));
        final c = client(f);

        for (final call in [
          () => c.listReports(b, 'stats/'),
          () => c.downloadReport(b, 'a.csv'),
        ]) {
          await expectLater(
              call(),
              throwsA(isA<ApiException>()
                  .having((e) => e.status, 'status', 0)
                  .having((e) => e.message, 'message', contains('bucket'))));
        }
        expect(f.requests, isEmpty, reason: 'ni siquiera pide token');
      });
    }
  });

  // Ronda 2 de T004: hallazgos F1, F2, F3, C2 y S1 del panel.
  group('bordes de ronda 2', () {
    for (final body in <Object>[
      {},
      {'id': ''},
      {'id': 7}
    ]) {
      test('edición sin id válido ($body): error y ninguna petición más',
          () async {
        final f = _Fake((r) => _json(body));
        await expectLater(client(f).productionReleaseStatuses('com.x'),
            throwsA(isA<ApiException>().having((e) => e.status, 'status', 0)));
        expect(f.sequence, ['POST $_edits']);
      });
    }

    test('nextPageToken vacío termina el listado sin error', () async {
      final f = _Fake((r) => _json({
            'items': [
              {'name': 'stats/a.csv'}
            ],
            'nextPageToken': ''
          }));
      expect(await client(f).listReports(_bucket, 'stats/'), ['stats/a.csv']);
      expect(f.api, hasLength(1));
    });

    test('listado 200 con cuerpo vacío es una lista vacía', () async {
      final f = _Fake((r) => http.Response('', 200));
      expect(await client(f).listReports(_bucket, 'stats/'), isEmpty);
    });

    for (final name in ['', '.', '..']) {
      test('nombre de objeto "$name" se rechaza sin enviar nada', () async {
        final f = _Fake((r) => http.Response.bytes(const [1], 200));
        await expectLater(client(f).downloadReport(_bucket, name),
            throwsA(isA<ApiException>().having((e) => e.status, 'status', 0)));
        expect(f.requests, isEmpty);
      });
    }
  });
}
