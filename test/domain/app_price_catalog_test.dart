import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Spec precio-app-y-tipos: error de lectura del precio de la app aislado, y la
// vista previa de CLI/MCP no prepara planes para una app gratuita.

const _app = LinkedApp(
    id: 'a1',
    name: 'Demo App',
    appleAppId: '111',
    bundleId: 'com.example.demo');

const _iaps = '{"data":[{"id":"iap1","attributes":'
    '{"productId":"coins_100","name":"100 monedas","state":"APPROVED"}}]}';
const _subs = '{"data":[],"included":[{"type":"subscriptions","id":"sub1",'
    '"attributes":{"productId":"premium","name":"Premium","state":"APPROVED",'
    '"subscriptionPeriod":"ONE_MONTH"}}]}';

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  DeskQueries queries(FakeStore apple) => DeskQueries(
        planners: kPricePlanners,
        listing: kListingRequests,
        () async => const LocalData(apps: [_app]),
        (stores) async => PricingReader(
            asc: AscClient(AppleCredentials('i', 'k', keys.ecPem),
                httpClient: apple.client, retryDelay: (_) async {})),
      );

  test('si falla el precio de la app, compras y suscripciones siguen',
      () async {
    final apple = FakeStore([
      Route('GET', '/v1/apps/111/appPriceSchedule',
          '{"errors":[{"status":"500","detail":"caído"}]}',
          status: 500),
      Route('GET', '/v1/apps/111/inAppPurchasesV2', _iaps),
      Route('GET', '/v1/apps/111/subscriptionGroups', _subs),
    ]);
    final result = await queries(apple).listProducts('a1');
    expect(result.status, 'partial');
    expect(result.issues.single.store, 'apple');
    final keys = [
      for (final p in result.data as List) (p as Map)['productKey']
    ];
    expect(keys, containsAll(['apple:iap:iap1', 'apple:subscription:sub1']));
    expect(keys.where((k) => '$k'.startsWith('apple:app:')), isEmpty);
  });

  test('una app gratuita se lista con su estado y no se previsualiza',
      () async {
    final apple = FakeStore([
      Route('GET', '/v1/apps/111/appPriceSchedule',
          '{"data":{"type":"appPriceSchedules","id":"111"}}'),
      Route('GET', '/v1/appPriceSchedules/111/baseTerritory',
          '{"data":{"type":"territories","id":"USA"}}'),
      Route(
          'GET',
          '/v1/appPriceSchedules/111/manualPrices',
          jsonEncode({
            'data': [
              {
                'type': 'appPrices',
                'id': 'm1',
                'attributes': {'startDate': null, 'endDate': null},
                'relationships': {
                  'appPricePoint': {
                    'data': {'type': 'appPricePoints', 'id': 'ap-usa-0'}
                  },
                  'territory': {
                    'data': {'type': 'territories', 'id': 'USA'}
                  },
                },
              }
            ],
            'included': [
              {
                'type': 'appPricePoints',
                'id': 'ap-usa-0',
                'attributes': {'customerPrice': '0.0'}
              }
            ],
          })),
      Route('GET', '/v1/appPriceSchedules/111/automaticPrices', '{"data":[]}'),
      Route('GET', '/v1/apps/111/inAppPurchasesV2', '{"data":[]}'),
      Route('GET', '/v1/apps/111/subscriptionGroups', '{"data":[]}'),
    ]);
    final q = queries(apple);
    final list = await q.listProducts('a1');
    expect(list.status, 'ok');
    final app = (list.data as List).cast<Map>().single;
    expect(app['kind'], 'app');
    expect(app['state'], StoreProduct.appFree);
    expect(app['editable'], isFalse);
    expect(app['productId'], 'com.example.demo');

    final preview = await q.preview(const PreviewInput(
        appId: 'a1', productKey: 'apple:app:111', baseUsd: 4.99));
    expect(preview.status, 'error');
    expect(preview.issues.single.code, 'invalid_input');
    expect(preview.issues.single.message, contains('gratuita'));
    expect(apple.requests.where((r) => r.url.path.contains('appPricePoints')),
        isEmpty,
        reason: 'no se cargan precios de una app que no se edita');
  });
}
