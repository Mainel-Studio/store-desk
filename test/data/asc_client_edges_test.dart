import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/pricing_service.dart';
import 'package:store_desk/src/core/pricing_engine.dart';

import '../support/fake_store.dart';

// Bordes de currentPrices que la primera versión de la suite no fijaba.
const _iap = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'APPROVED');

const _manual = '/v1/inAppPurchasePriceSchedules/iap1/manualPrices';
const _automatic = '/v1/inAppPurchasePriceSchedules/iap1/automaticPrices';
const _currencies = {'USA': 'USD', 'FRA': 'EUR', 'ESP': 'EUR'};

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  AscClient client(FakeStore s) =>
      AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: s.client);

  test('sin calendario manual (404) sigue leyendo el automático', () async {
    final s = FakeStore([
      Route('GET', _manual, fixture('apple/not_found.json'), status: 404),
      Route('GET', _automatic, fixture('apple/automatic_prices.json')),
    ]);
    final cur = await client(s).currentPrices(_iap, _currencies);
    expect(cur.keys.toSet(), {'FRA', 'ESP'});
    expect(cur['FRA']!.amount, 1.19);
    expect(cur['ESP']!.amount, 1.09);
  });

  test('empate de fecha entre manual y automático: sigue siendo manual',
      () async {
    String prices(String id, String point) => jsonEncode({
          'data': [
            {
              'type': 'inAppPurchasePrices',
              'id': id,
              'attributes': {'startDate': '2024-01-01', 'endDate': null},
              'relationships': {
                'inAppPurchasePricePoint': {
                  'data': {'type': 'inAppPurchasePricePoints', 'id': point}
                },
                'territory': {
                  'data': {'type': 'territories', 'id': 'FRA'}
                }
              }
            }
          ],
          'included': [
            {
              'type': 'inAppPurchasePricePoints',
              'id': point,
              'attributes': {'customerPrice': '1.19'}
            }
          ]
        });
    final s = FakeStore([
      Route('GET', _manual, prices('m-fra', 'ip-fra-manual')),
      Route('GET', _automatic, prices('a-fra', 'ip-fra-auto')),
    ]);
    final cur = await client(s).currentPrices(_iap, _currencies);
    expect(cur['FRA']!.appleManual, isTrue);
  });

  test('manual antiguo y automático más nuevo: se reenvía el punto manual',
      () async {
    // FRA: manual 2020 (0,99) vigente y automático 2022 (1,19) que gana por
    // fecha. Al escribir se conserva el manual, no se congela el automático.
    final s = FakeStore([
      Route('GET', _manual, fixture('apple/manual_prices.json')),
      Route('GET', _automatic, fixture('apple/automatic_prices.json')),
    ]);
    final cur = await client(s).currentPrices(_iap, _currencies);
    expect(cur['FRA']!.applePointId, 'ip-fra-1.19');
    expect(cur['FRA']!.appleManualPointId, 'ip-fra-0.99');

    final plan = planChanges(
      product: _iap,
      data: ProductPricingData(
        current: {
          'US': cur['USA']!,
          'FR': cur['FRA']!,
          'ES': cur['ESP']!,
        },
        currencies: const {},
        storeFx: const {},
        appleBaseTerritory: 'USA',
      ),
      selected: const [
        PriceRow(
            iso2: 'JP',
            iso3: 'JPN',
            country: 'JP',
            region: '',
            plr: 1,
            factor: 1,
            proposed: LocalPrice(160, 'JPY', 0),
            proposedApplePointId: 'ip-jpn-160'),
      ],
      app: const LinkedApp(id: 'a1', name: 'Juego'),
      local: const LocalData(),
    );
    final points = {
      for (final i in plan.writes.single.request.body['included'] as List)
        i['relationships']['inAppPurchasePricePoint']['data']['id']
    };
    // USA y FRA manuales con su punto manual; ESP es automático: no va.
    expect(points, {'ip-usa-0.99', 'ip-fra-0.99', 'ip-jpn-160'});
  });

  test('las suscripciones nunca cuentan como precio manual', () async {
    const sub = StoreProduct(
        store: Store.apple,
        kind: ProductKind.subscription,
        id: 'sub1',
        productId: 'premium',
        name: 'Premium',
        state: 'APPROVED');
    final s = FakeStore([
      Route(
          'GET',
          '/v1/subscriptions/sub1/prices',
          jsonEncode({
            'data': [
              {
                'type': 'subscriptionPrices',
                'id': 'sp-usa',
                'attributes': {'startDate': '2024-01-01'},
                'relationships': {
                  'subscriptionPricePoint': {
                    'data': {
                      'type': 'subscriptionPricePoints',
                      'id': 'sp-usa-4.99'
                    }
                  },
                  'territory': {
                    'data': {'type': 'territories', 'id': 'USA'}
                  }
                }
              }
            ],
            'included': [
              {
                'type': 'subscriptionPricePoints',
                'id': 'sp-usa-4.99',
                'attributes': {'customerPrice': '4.99'}
              }
            ]
          })),
    ]);
    final cur = await client(s).currentPrices(sub, _currencies);
    expect(cur['USA']!.amount, 4.99);
    expect(cur['USA']!.appleManual, isFalse);
  });

  test('un precio sin fecha de inicio está vigente', () async {
    final manual = jsonEncode({
      'data': [
        {
          'type': 'inAppPurchasePrices',
          'id': 'm-usa-sin-fecha',
          'attributes': {'startDate': null, 'endDate': null},
          'relationships': {
            'inAppPurchasePricePoint': {
              'data': {'type': 'inAppPurchasePricePoints', 'id': 'ip-usa-2.99'}
            },
            'territory': {
              'data': {'type': 'territories', 'id': 'USA'}
            }
          }
        }
      ],
      'included': [
        {
          'type': 'inAppPurchasePricePoints',
          'id': 'ip-usa-2.99',
          'attributes': {'customerPrice': '2.99'}
        }
      ]
    });
    final s = FakeStore([
      Route('GET', _manual, manual),
      Route('GET', _automatic, fixture('apple/not_found.json'), status: 404),
    ]);
    final cur = await client(s).currentPrices(_iap, _currencies);
    expect(cur['USA']!.amount, 2.99);
    expect(cur['USA']!.applePointId, 'ip-usa-2.99');
  });
}
