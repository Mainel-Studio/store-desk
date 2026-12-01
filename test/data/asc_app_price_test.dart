import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

// Precio de la app en App Store (spec precio-app-y-tipos). Rutas y formas
// verificadas en la documentación de App Store Connect el 2026-12-01.

const _app = AppleApp('111', 'Demo App', 'com.example.demo');
const _paid = StoreProduct(
    store: Store.apple,
    kind: ProductKind.app,
    id: '111',
    productId: 'com.example.demo',
    name: 'Demo App',
    state: StoreProduct.appPaid,
    appleScheduleId: 's111');

String _price(String id, String terr, String point, double customer,
        {String? start, String? end, bool manual = true}) =>
    jsonEncode({
      'type': 'appPrices',
      'id': id,
      'attributes': {'manual': manual, 'startDate': start, 'endDate': end},
      'relationships': {
        'appPricePoint': {
          'data': {'type': 'appPricePoints', 'id': point}
        },
        'territory': {
          'data': {'type': 'territories', 'id': terr}
        },
      },
    });

String _point(String id, double customer) => jsonEncode({
      'type': 'appPricePoints',
      'id': id,
      'attributes': {'customerPrice': '$customer', 'proceeds': '0'},
    });

String _prices(List<String> data, List<String> included) =>
    '{"data":[${data.join(',')}],"included":[${included.join(',')}]}';

List<Route> _schedule(
        {required String manual, String automatic = '{"data":[]}'}) =>
    [
      Route('GET', '/v1/apps/111/appPriceSchedule',
          '{"data":{"type":"appPriceSchedules","id":"s111"}}'),
      Route('GET', '/v1/appPriceSchedules/s111/baseTerritory',
          '{"data":{"type":"territories","id":"USA"}}'),
      Route('GET', '/v1/appPriceSchedules/s111/manualPrices', manual),
      Route('GET', '/v1/appPriceSchedules/s111/automaticPrices', automatic),
    ];

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  AscClient client(FakeStore s) =>
      AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: s.client);

  group('listAppPrice', () {
    test('precio vigente mayor que 0 en el territorio base: PAID', () async {
      final s = FakeStore(_schedule(
          manual: _prices([
        _price('m1', 'USA', 'ap-usa-2.99', 2.99, start: '2020-01-01'),
      ], [
        _point('ap-usa-2.99', 2.99)
      ])));
      final p = await client(s).listAppPrice(_app);
      expect(p.kind, ProductKind.app);
      expect(p.state, StoreProduct.appPaid);
      expect(p.appleScheduleId, 's111');
      expect(p.key, 'apple:app:111');
      expect(p.editable, isTrue);
      expect(
          s.requests
              .firstWhere((r) => r.url.path.endsWith('/manualPrices'))
              .url
              .queryParameters['include'],
          'appPricePoint,territory');
    });

    test('precio 0 en el territorio base: FREE y no editable', () async {
      final s = FakeStore(_schedule(
          manual: _prices([
        _price('m1', 'USA', 'ap-usa-0', 0),
      ], [
        _point('ap-usa-0', 0)
      ])));
      final p = await client(s).listAppPrice(_app);
      expect(p.state, StoreProduct.appFree);
      expect(p.editable, isFalse);
    });

    test('sin calendario (404): NO_PRICE y no editable', () async {
      final s = FakeStore([
        Route('GET', '/v1/apps/111/appPriceSchedule',
            fixture('apple/not_found.json'),
            status: 404),
      ]);
      final p = await client(s).listAppPrice(_app);
      expect(p.state, StoreProduct.appNoPrice);
      expect(p.editable, isFalse);
    });

    test('un precio futuro no cuenta como vigente', () async {
      final s = FakeStore(_schedule(
          manual: _prices([
        _price('m1', 'USA', 'ap-usa-0', 0, start: '2020-01-01'),
        _price('m2', 'USA', 'ap-usa-4.99', 4.99, start: '2999-01-01'),
      ], [
        _point('ap-usa-0', 0),
        _point('ap-usa-4.99', 4.99)
      ])));
      final p = await client(s).listAppPrice(_app);
      expect(p.state, StoreProduct.appFree);
    });
  });

  test('pricePoints: una lectura filtrada por territorio y agrupada', () async {
    final s = FakeStore([
      Route('GET', '/v1/territories',
          '{"data":[{"id":"USA","attributes":{"currency":"USD"}},{"id":"ESP","attributes":{"currency":"EUR"}}]}'),
      Route(
          'GET',
          '/v1/apps/111/appPricePoints',
          jsonEncode({
            'data': [
              {
                'id': 'ap-esp-2',
                'attributes': {'customerPrice': '2.99'},
                'relationships': {
                  'territory': {
                    'data': {'id': 'ESP'}
                  }
                }
              },
              {
                'id': 'ap-esp-1',
                'attributes': {'customerPrice': '0.99'},
                'relationships': {
                  'territory': {
                    'data': {'id': 'ESP'}
                  }
                }
              },
            ]
          }),
          query: {'filter[territory]': 'ESP'}),
      Route(
          'GET',
          '/v1/apps/111/appPricePoints',
          jsonEncode({
            'data': [
              {
                'id': 'ap-usa-1',
                'attributes': {'customerPrice': '0.99'},
                'relationships': {
                  'territory': {
                    'data': {'id': 'USA'}
                  }
                }
              },
            ]
          }),
          query: {'filter[territory]': 'USA'}),
    ]);
    final points = await client(s).pricePoints(_paid);
    expect(points['ESP']!.map((p) => p.id), ['ap-esp-1', 'ap-esp-2']);
    expect(points['USA']!.single.id, 'ap-usa-1');
    final reads =
        s.requests.where((r) => r.url.path.endsWith('/appPricePoints'));
    expect(reads, hasLength(2));
    for (final r in reads) {
      expect(r.url.queryParameters['limit'], '200');
      expect(r.url.queryParameters['include'], 'territory');
    }
  });

  test('equalizations usa la ruta v3 de los puntos de la app', () async {
    final s = FakeStore([
      Route(
          'GET',
          '/v3/appPricePoints/ap-usa-1/equalizations',
          jsonEncode({
            'data': [
              {
                'id': 'ap-esp-1',
                'attributes': {'customerPrice': '0.99'},
                'relationships': {
                  'territory': {
                    'data': {'id': 'ESP'}
                  }
                }
              }
            ]
          })),
    ]);
    final eq = await client(s).equalizations(_paid, 'ap-usa-1');
    expect(eq, {'ESP': 0.99});
  });

  test('baseTerritory de la app se lee de su calendario (no USA fijo)',
      () async {
    final s = FakeStore([
      Route('GET', '/v1/appPriceSchedules/s111/baseTerritory',
          '{"data":{"type":"territories","id":"GBR"}}'),
    ]);
    expect(await client(s).baseTerritory(_paid), 'GBR');
  });

  test('readPrices: manual vigente, automático y calendario de la app',
      () async {
    final s = FakeStore(_schedule(
      manual: _prices([
        _price('m1', 'USA', 'ap-usa-2.99', 2.99, start: '2020-01-01'),
        _price('m2', 'ESP', 'ap-esp-1.99', 1.99,
            start: '2999-01-01', end: '2999-02-01'),
      ], [
        _point('ap-usa-2.99', 2.99),
        _point('ap-esp-1.99', 1.99)
      ]),
      automatic: _prices([
        _price('a1', 'ESP', 'ap-esp-2.99', 2.99, manual: false),
      ], [
        _point('ap-esp-2.99', 2.99)
      ]),
    ));
    final read =
        await client(s).readPrices(_paid, const {'USA': 'USD', 'ESP': 'EUR'});
    expect(read.current['USA']!.appleManualPointId, 'ap-usa-2.99');
    expect(read.current['ESP']!.applePointId, 'ap-esp-2.99');
    expect(read.current['ESP']!.appleManual, isFalse);
    final dated = read.schedule.where((e) => e.dated).single;
    expect((dated.iso3, dated.manual, dated.startDate, dated.endDate),
        ('ESP', true, '2999-01-01', '2999-02-01'));
    expect(await client(s).baseTerritory(_paid), 'USA');
  });

  group('appScheduleRequest', () {
    test('sustituye el calendario de la app con la forma documentada', () {
      final w = AscClient.appScheduleRequest('111', 'USA', const [
        AppleScheduleEntry(
            iso3: 'USA', pointId: 'ap-usa-2.99', manual: true, price: 0),
        AppleScheduleEntry(
            iso3: 'ESP',
            pointId: 'ap-esp-1.99',
            startDate: '2999-01-01',
            endDate: '2999-02-01',
            manual: true,
            price: 0),
      ]);
      expect(w.method, 'POST');
      expect(
          w.url, 'https://api.appstoreconnect.apple.com/v1/appPriceSchedules');
      final data = w.body['data'] as Map;
      expect(data['type'], 'appPriceSchedules');
      final rel = data['relationships'] as Map;
      expect(rel['app'], {
        'data': {'type': 'apps', 'id': '111'}
      });
      expect(rel['baseTerritory'], {
        'data': {'type': 'territories', 'id': 'USA'}
      });
      final included = (w.body['included'] as List).cast<Map>();
      expect((rel['manualPrices']['data'] as List).map((r) => r['id']),
          included.map((i) => i['id']));
      expect(included.map((i) => i['type']).toSet(), {'appPrices'});
      expect(included.last['attributes'],
          {'startDate': '2999-01-01', 'endDate': '2999-02-01'});
      expect(included.first['relationships'], {
        'appPricePoint': {
          'data': {'type': 'appPricePoints', 'id': 'ap-usa-2.99'}
        }
      });
    });

    test('sin precio del territorio base no construye nada', () {
      expect(
          () => AscClient.appScheduleRequest('111', 'USA', const [
                AppleScheduleEntry(
                    iso3: 'ESP', pointId: 'p', manual: true, price: 0)
              ]),
          throwsA(predicate((e) => '$e'.contains('territorio base'))));
    });
  });

  group('carga de puntos de la app (lenta en la tienda real)', () {
    // 30 territorios; cada lectura tarda 20 ms. Mide cuántas van a la vez.
    final terr = [
      for (var i = 0; i < 30; i++) 'T${i.toString().padLeft(2, '0')}'
    ];
    ({http.Client client, int Function() maxInFlight}) slowStore() {
      var inFlight = 0, maxInFlight = 0;
      final client = MockClient((req) async {
        if (req.url.path == '/v1/territories') {
          return http.Response(
              jsonEncode({
                'data': [
                  for (final t in terr)
                    {
                      'id': t,
                      'attributes': {'currency': 'USD'}
                    }
                ]
              }),
              200);
        }
        inFlight++;
        if (inFlight > maxInFlight) maxInFlight = inFlight;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        inFlight--;
        final t = req.url.queryParameters['filter[territory]']!;
        return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': 'ap-$t',
                  'attributes': {'customerPrice': '0.99'},
                  'relationships': {
                    'territory': {
                      'data': {'id': t}
                    }
                  }
                }
              ]
            }),
            200);
      });
      return (client: client, maxInFlight: () => maxInFlight);
    }

    test('lee muchos territorios a la vez, con un tope', () async {
      final s = slowStore();
      final points = await AscClient(
              AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
              httpClient: s.client)
          .pricePoints(_paid);
      expect(points.keys, unorderedEquals(terr));
      expect(s.maxInFlight(), greaterThan(8));
      expect(s.maxInFlight(), lessThanOrEqualTo(AscClient.appPointsParallel));
    });

    test('informa del avance por territorio hasta el total', () async {
      final s = slowStore();
      final seen = <(int, int)>[];
      await AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
              httpClient: s.client)
          .pricePoints(_paid,
              onProgress: (done, total) => seen.add((done, total)));
      expect(seen.first, (0, 30));
      expect(seen.last, (30, 30));
      expect(seen.map((e) => e.$1), orderedEquals(List.generate(31, (i) => i)));
    });

    test('si falla un territorio, se propaga y los demás dejan de leer',
        () async {
      var reads = 0;
      final client = MockClient((req) async {
        if (req.url.path == '/v1/territories') {
          return http.Response(
              jsonEncode({
                'data': [
                  for (final t in terr)
                    {
                      'id': t,
                      'attributes': {'currency': 'USD'}
                    }
                ]
              }),
              200);
        }
        reads++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (req.url.queryParameters['filter[territory]'] == 'T00') {
          return http.Response('{"errors":[{"detail":"no"}]}', 403);
        }
        return http.Response('{"data":[]}', 200);
      });
      await expectLater(
          AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
                  httpClient: client)
              .pricePoints(_paid),
          throwsA(isA<ApiException>()));
      // Solo la primera ronda (24) llega a salir; las 6 restantes no.
      expect(reads, lessThanOrEqualTo(AscClient.appPointsParallel));
    });
  });
}
