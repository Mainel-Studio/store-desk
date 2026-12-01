import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/discount_service.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/pricing_service.dart';

import '../support/fake_store.dart';

// Spec precio-app-y-tipos: CA-6, CA-7, CA-8 y CA-9.

const _linked = LinkedApp(id: 'a1', name: 'Demo App', appleAppId: '111');
const _app = StoreProduct(
    store: Store.apple,
    kind: ProductKind.app,
    id: '111',
    productId: 'com.example.demo',
    name: 'Demo App',
    state: StoreProduct.appPaid,
    appleScheduleId: '111');

PriceRow _row(String iso2, String iso3, double to, String cur,
        {String? point}) =>
    PriceRow(
        iso2: iso2,
        iso3: iso3,
        country: iso2,
        region: '',
        plr: 1,
        factor: 1,
        proposed: LocalPrice(to, cur, 2),
        proposedApplePointId: point);

const _data = ProductPricingData(
  current: {
    'US': CurrentPrice(2.99, 'USD',
        applePointId: 'ap-usa-2.99', appleManualPointId: 'ap-usa-2.99'),
    'IT': CurrentPrice(2.99, 'EUR',
        applePointId: 'ap-ita-2.99', appleManualPointId: 'ap-ita-2.99'),
    // Automático: Apple lo calcula desde USA; no se envía.
    'FR': CurrentPrice(2.99, 'EUR', applePointId: 'ap-fra-2.99'),
  },
  currencies: {},
  storeFx: {},
  appleBaseTerritory: 'USA',
);

List<Route> _reads({String manual = '{"data":[]}'}) => [
      Route('GET', '/v1/appPriceSchedules/111/manualPrices', manual),
      Route('GET', '/v1/appPriceSchedules/111/automaticPrices', '{"data":[]}'),
      Route('GET', '/v1/appPriceSchedules/111/baseTerritory',
          '{"data":{"id":"USA"}}'),
    ];

Set<String> _points(WriteRequest w) => {
      for (final i in (w.body['included'] as List).cast<Map>())
        i['relationships']['appPricePoint']['data']['id'] as String
    };

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  AscClient asc(FakeStore s) =>
      AscClient(AppleCredentials('i', 'k', keys.ecPem), httpClient: s.client);

  test('CA-6: Simular y Aplicar envían el mismo calendario de la app',
      () async {
    final selected = [
      _row('ES', 'ESP', 1.99, 'EUR', point: 'ap-esp-1.99'),
      _row('DE', 'DEU', 1.99, 'EUR'), // sin punto: no se envía
    ];
    final plan = planChanges(
        product: _app,
        data: _data,
        selected: selected,
        app: _linked,
        local: const LocalData());
    final w = plan.writes.single.request;
    expect(w.url, endsWith('/v1/appPriceSchedules'));
    expect(w.body['data']['relationships']['app']['data']['id'], '111');
    // Los manuales no seleccionados se conservan; FRA es automático.
    expect(_points(w), {'ap-usa-2.99', 'ap-ita-2.99', 'ap-esp-1.99'});
    expect(plan.skipped.map((s) => s.$1.iso2), ['DE']);

    final store = FakeStore([
      ..._reads(),
      Route('POST', '/v1/appPriceSchedules', '{}', status: 201),
    ]);
    final result = await applyChanges(
        product: _app,
        data: _data,
        selected: selected,
        app: _linked,
        local: const LocalData(),
        asc: asc(store),
        progress: (_) {});
    final sent = store.requests.where((r) => r.method == 'POST').toList();
    expect(sent, hasLength(1));
    expect(sent.single.url.toString(), w.url);
    expect(jsonDecode(sent.single.body), w.body);
    expect(result.ok, 1);
    expect(result.failed, 1);
  });

  test('CA-7: un territorio con precio con fecha se reenvía y se omite', () {
    const dated = AppleScheduleEntry(
        iso3: 'ESP',
        pointId: 'ap-esp-0.99',
        startDate: '2999-01-01',
        endDate: '2999-02-01',
        manual: true,
        price: 0.99);
    const data = ProductPricingData(
      current: {
        'US': CurrentPrice(2.99, 'USD',
            applePointId: 'ap-usa-2.99', appleManualPointId: 'ap-usa-2.99'),
      },
      currencies: {},
      storeFx: {},
      appleBaseTerritory: 'USA',
      appleSchedule: [dated],
    );
    final plan = planChanges(
        product: _app,
        data: data,
        selected: [
          _row('ES', 'ESP', 1.99, 'EUR', point: 'ap-esp-1.99'),
          _row('US', 'USA', 3.99, 'USD', point: 'ap-usa-3.99'),
        ],
        app: _linked,
        local: const LocalData());
    final w = plan.writes.single.request;
    expect(w.url, endsWith('/v1/appPriceSchedules'),
        reason: 'la app usa siempre su propio calendario');
    expect(_points(w), {'ap-esp-0.99', 'ap-usa-3.99'});
    final esp = (w.body['included'] as List).cast<Map>().firstWhere((i) =>
        i['relationships']['appPricePoint']['data']['id'] == 'ap-esp-0.99');
    expect(esp['attributes'],
        {'startDate': '2999-01-01', 'endDate': '2999-02-01'});
    expect(plan.skipped.map((s) => s.$1.iso2), ['ES']);
    expect(plan.keptDated, ['ESP']);
  });

  test('CA-8: si el calendario cambió desde la lectura, no se envía nada',
      () async {
    final store = FakeStore(_reads(
        manual: jsonEncode({
      'data': [
        {
          'type': 'appPrices',
          'id': 'm1',
          'attributes': {'startDate': '2999-01-01', 'endDate': null},
          'relationships': {
            'appPricePoint': {
              'data': {'id': 'ap-usa-4.99'}
            },
            'territory': {
              'data': {'id': 'USA'}
            },
          },
        }
      ]
    })));
    final result = await applyChanges(
        product: _app,
        data: _data,
        selected: [_row('ES', 'ESP', 1.99, 'EUR', point: 'ap-esp-1.99')],
        app: _linked,
        local: const LocalData(),
        asc: asc(store),
        progress: (_) {});
    expect(result.fatal, contains('El calendario de Apple cambió'));
    expect(store.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  test('una app gratuita o sin precio nunca llega a una petición', () {
    for (final state in [StoreProduct.appFree, StoreProduct.appNoPrice]) {
      final p = StoreProduct(
          store: Store.apple,
          kind: ProductKind.app,
          id: '111',
          productId: 'com.example.demo',
          name: 'Demo App',
          state: state,
          appleScheduleId: '111');
      expect(
          () => planChanges(
              product: p,
              data: _data,
              selected: [_row('ES', 'ESP', 1.99, 'EUR', point: 'ap-esp-1.99')],
              app: _linked,
              local: const LocalData()),
          throwsA(isA<StateError>().having(
              (e) => e.message,
              'message',
              state == StoreProduct.appFree
                  ? contains('gratuita')
                  : contains('no tiene precio'))));
    }
  });

  test('CA-9: el precio de la app no admite descuentos', () {
    expect(unsupportedReason(_app),
        'El precio de la app no admite descuentos en esta versión.');
  });
}
