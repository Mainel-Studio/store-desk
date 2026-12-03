import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

// Lecturas de Apple para el Resumen: sku, estados de versión, ventas diarias
// y valoración pública.
void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  AscClient client(Future<http.Response> Function(http.Request) h,
          {List<http.Request>? log}) =>
      AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: MockClient((r) async {
        log?.add(r);
        return h(r);
      }));

  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status,
          headers: {'content-type': 'application/json'});

  test('appSku lee el atributo sku con token', () async {
    final log = <http.Request>[];
    final c = client(
        (r) async => json({
              'data': {
                'id': '42',
                'attributes': {'sku': 'MY-SKU'}
              }
            }),
        log: log);
    expect(await c.appSku('42'), 'MY-SKU');
    expect(log.single.url.toString(),
        'https://api.appstoreconnect.apple.com/v1/apps/42');
    expect(log.single.headers['Authorization'], startsWith('Bearer '));
  });

  test('appSku sin atributo devuelve null', () async {
    final c = client((r) async => json({
          'data': {'id': '42', 'attributes': {}}
        }));
    expect(await c.appSku('42'), isNull);
  });

  test('appVersionStates pagina y usa appVersionState ?? appStoreState',
      () async {
    final log = <http.Request>[];
    const next =
        'https://api.appstoreconnect.apple.com/v1/apps/42/appStoreVersions?cursor=2';
    final c = client((r) async {
      if (r.url.queryParameters.containsKey('cursor')) {
        return json({
          'data': [
            {
              'attributes': {'appStoreState': 'READY_FOR_SALE'}
            },
            {'attributes': {}}
          ]
        });
      }
      return json({
        'data': [
          {
            'attributes': {
              'appVersionState': 'READY_FOR_DISTRIBUTION',
              'appStoreState': 'OLD'
            }
          }
        ],
        'links': {'next': next}
      });
    }, log: log);
    expect(await c.appVersionStates('42'),
        ['READY_FOR_DISTRIBUTION', 'READY_FOR_SALE', null]);
    expect(log, hasLength(2));
    expect(log.first.url.path, '/v1/apps/42/appStoreVersions');
    expect(log.first.url.queryParameters['limit'], '200');
    expect(log.every((r) => r.headers['Authorization'] != null), isTrue);
  });

  group('salesSummary', () {
    test('pide con los filtros, token y descomprime el gzip', () async {
      final log = <http.Request>[];
      const tsv = 'Provider\tUnits\nAPPLE\t3\n';
      final c = client(
          (r) async => http.Response.bytes(
              GZipCodec().encode(utf8.encode(tsv)), 200,
              headers: {'content-type': 'application/a-gzip'}),
          log: log);
      final out = await c.salesSummary('85 123&x', DateTime(2026, 3, 5, 14));
      expect(out, tsv);
      final u = log.single.url;
      expect(u.host, 'api.appstoreconnect.apple.com');
      expect(u.path, '/v1/salesReports');
      expect(u.queryParameters, {
        'filter[frequency]': 'DAILY',
        'filter[reportType]': 'SALES',
        'filter[reportSubType]': 'SUMMARY',
        'filter[version]': '1_0',
        'filter[vendorNumber]': '85 123&x',
        'filter[reportDate]': '2026-03-05',
      });
      expect(log.single.headers['Authorization'], startsWith('Bearer '));
    });

    test('404 devuelve null', () async {
      final c = client((r) async => json({
            'errors': [
              {'detail': 'no report'}
            ]
          }, 404));
      expect(await c.salesSummary('1', DateTime(2026, 3, 5)), isNull);
    });

    test('403 es ApiException con estado y mensaje de Apple', () async {
      final c = client((r) async => json({
            'errors': [
              {'detail': 'Sin permiso para informes'}
            ]
          }, 403));
      expect(
          () => c.salesSummary('1', DateTime(2026, 3, 5)),
          throwsA(isA<ApiException>()
              .having((e) => e.status, 'status', 403)
              .having(
                  (e) => e.message, 'message', 'Sin permiso para informes')));
    });

    test('401 y 500 son ApiException, no null', () async {
      for (final s in [401, 500]) {
        final c = client((r) async => json({
              'errors': [
                {'detail': 'fallo $s'}
              ]
            }, s));
        await expectLater(c.salesSummary('1', DateTime(2026, 3, 5)),
            throwsA(isA<ApiException>().having((e) => e.status, 's', s)));
      }
    });
  });

  group('lookupRating', () {
    test('lee media y recuento sin Authorization', () async {
      final log = <http.Request>[];
      final c = client(
          (r) async => json({
                'resultCount': 1,
                'results': [
                  {'averageUserRating': 4.5, 'userRatingCount': 120}
                ]
              }),
          log: log);
      final r = await c.lookupRating('42');
      expect(r, (average: 4.5, count: 120));
      expect(log.single.url.toString(),
          'https://itunes.apple.com/lookup?id=42&country=us');
      expect(log.single.headers.keys.map((k) => k.toLowerCase()),
          isNot(contains('authorization')));
    });

    test('country se respeta', () async {
      final log = <http.Request>[];
      final c = client((r) async => json({'results': []}), log: log);
      await c.lookupRating('42', country: 'es');
      expect(log.single.url.queryParameters['country'], 'es');
    });

    test('resultados vacíos o sin media devuelven null', () async {
      expect(await client((r) async => json({'results': []})).lookupRating('1'),
          isNull);
      expect(
          await client((r) async => json({
                'results': [
                  {'userRatingCount': 3}
                ]
              })).lookupRating('1'),
          isNull);
    });

    test('sin userRatingCount cuenta 0', () async {
      final c = client((r) async => json({
            'results': [
              {'averageUserRating': 3}
            ]
          }));
      expect(await c.lookupRating('1'), (average: 3.0, count: 0));
    });

    test('no 200 es ApiException con estado', () async {
      final c = client((r) async => http.Response('boom', 503));
      await expectLater(c.lookupRating('1'),
          throwsA(isA<ApiException>().having((e) => e.status, 's', 503)));
    });
  });

  // Ronda 2 de T003: hallazgos F1, F2 y F7 del panel.
  group('salesSummary, bordes', () {
    test('429 reintenta con la espera inyectada y luego lee', () async {
      final waits = <Duration>[];
      var calls = 0;
      final c = AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          retryDelay: (d) async => waits.add(d),
          httpClient: MockClient((r) async {
            calls++;
            if (calls < 3) return http.Response('', 429);
            return http.Response.bytes(
                GZipCodec().encode(utf8.encode('Provider\tUnits\n')), 200);
          }));
      expect(await c.salesSummary('85', DateTime(2026, 3, 5)),
          'Provider\tUnits\n');
      expect(calls, 3);
      expect(waits, [const Duration(seconds: 5), const Duration(seconds: 10)]);
    });

    test('429 persistente: 3 reintentos (5, 10, 15 s) y ApiException 429',
        () async {
      final waits = <Duration>[];
      var calls = 0;
      final c = AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          retryDelay: (d) async => waits.add(d),
          httpClient: MockClient((r) async {
            calls++;
            return http.Response('', 429);
          }));
      await expectLater(c.salesSummary('85', DateTime(2026, 3, 5)),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 429)));
      expect(calls, 4);
      expect(waits, [
        const Duration(seconds: 5),
        const Duration(seconds: 10),
        const Duration(seconds: 15),
      ]);
    });

    test('tres 429 y luego 200 devuelve el informe', () async {
      var calls = 0;
      final c = AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          retryDelay: (_) async {}, httpClient: MockClient((r) async {
        calls++;
        if (calls <= 3) return http.Response('', 429);
        return http.Response.bytes(utf8.encode('a\tb\n'), 200);
      }));
      expect(await c.salesSummary('85', DateTime(2026, 3, 5)), 'a\tb\n');
    });

    test('200 con gzip roto es ApiException, no FormatException', () async {
      // Cabecera gzip válida seguida de un bloque deflate imposible.
      final c = client((r) async => http.Response.bytes(
          [0x1f, 0x8b, 0x08, 0, 0, 0, 0, 0, 0, 0x03, 0xff, 0xff, 0xff, 0xff],
          200));
      await expectLater(c.salesSummary('85', DateTime(2026, 3, 5)),
          throwsA(isA<ApiException>()));
    });

    test('200 con gzip sin datos cuenta como sin informe', () async {
      final c = client(
          (r) async => http.Response.bytes(GZipCodec().encode(const []), 200));
      expect(await c.salesSummary('85', DateTime(2026, 3, 5)), isNull);
    });

    test('200 vacío cuenta como sin informe', () async {
      final c = client((r) async => http.Response.bytes(const [], 200));
      expect(await c.salesSummary('85', DateTime(2026, 3, 5)), isNull);
    });

    test('200 sin gzip se lee como texto', () async {
      final c =
          client((r) async => http.Response.bytes(utf8.encode('a\tb\n'), 200));
      expect(await c.salesSummary('85', DateTime(2026, 3, 5)), 'a\tb\n');
    });
  });

  group('lookupRating, cuerpos rotos', () {
    test('200 con HTML es ApiException', () async {
      final c = client((r) async => http.Response('<html></html>', 200));
      await expectLater(c.lookupRating('42'), throwsA(isA<ApiException>()));
    });

    test('200 con JSON que no es un objeto es ApiException', () async {
      final c = client((r) async => http.Response('[1,2]', 200));
      await expectLater(c.lookupRating('42'), throwsA(isA<ApiException>()));
    });

    test('200 con un resultado que no es un objeto es ApiException', () async {
      final c = client((r) async => http.Response('{"results":[1]}', 200));
      await expectLater(c.lookupRating('42'), throwsA(isA<ApiException>()));
    });
  });
}
