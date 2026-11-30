import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/domain/discount_service.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

const _iap = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'APPROVED');

const _currencies = {'USA': 'USD', 'FRA': 'EUR', 'ESP': 'EUR'};

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  AscClient client(FakeStore s) =>
      AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: s.client);

  group('AscClient.listApps', () {
    test('recorre todas las páginas y ordena por nombre', () async {
      final s = FakeStore([
        Route('GET', '/v1/apps', fixture('apple/apps_page2.json'),
            query: {'cursor': 'Mg'}),
        Route('GET', '/v1/apps', fixture('apple/apps_page1.json')),
      ]);
      final apps = await client(s).listApps();
      expect(s.requests, hasLength(2));
      expect(apps.map((a) => (a.id, a.bundleId)),
          [('111', 'com.example.orbit'), ('222', 'com.example.pixel')]);
    });
  });

  test('listIaps conserva el estado de aprobación de Apple', () async {
    final s = FakeStore([
      Route(
          'GET',
          '/v1/apps/111/inAppPurchasesV2',
          jsonEncode({
            'data': [
              {
                'id': 'iap1',
                'attributes': {
                  'productId': 'coins_100',
                  'inAppPurchaseType': 'CONSUMABLE',
                  'state': 'APPROVED',
                },
              },
            ],
          })),
    ]);
    final products = await client(s).listIaps('111');
    expect(products.single.state, 'APPROVED');
  });

  group('AscClient.pricePoints', () {
    test('recorre todas las páginas, agrupa por territorio y ordena', () async {
      final s = FakeStore([
        Route('GET', '/v2/inAppPurchases/iap1/pricePoints',
            fixture('apple/price_points_page2.json'),
            query: {'cursor': 'Mg'}),
        Route('GET', '/v2/inAppPurchases/iap1/pricePoints',
            fixture('apple/price_points_page1.json')),
      ]);
      final points = await client(s).pricePoints(_iap);

      expect(s.requests, hasLength(2), reason: 'dos páginas');
      expect(s.requests.first.url.queryParameters,
          containsPair('include', 'territory'));
      expect(s.requests.last.url.queryParameters['cursor'], 'Mg');

      expect(points.keys.toSet(), {'USA', 'ESP'},
          reason: 'el punto sin territorio se descarta');
      expect(points['USA']!.map((p) => p.customerPrice), [0.99, 1.99, 4.99]);
      expect(points['USA']!.map((p) => p.id),
          ['pp-usa-0.99', 'pp-usa-1.99', 'pp-usa-4.99']);
      expect(points['ESP']!.single.id, 'pp-esp-0.99');
    });

    test('firma con ES256 y el kid de la clave', () async {
      final s = FakeStore([
        Route('GET', '/v2/inAppPurchases/iap1/pricePoints',
            fixture('apple/price_points_page2.json')),
      ]);
      await client(s).pricePoints(_iap);
      final auth = s.requests.single.headers['Authorization']!;
      expect(auth, startsWith('Bearer '));
      final parts = auth.substring(7).split('.');
      expect(parts, hasLength(3));
      final header = jsonDecode(
              utf8.decode(base64Url.decode(base64Url.normalize(parts[0]))))
          as Map<String, dynamic>;
      final payload = jsonDecode(
              utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))))
          as Map<String, dynamic>;
      expect(header['alg'], 'ES256');
      expect(header['kid'], 'KEY123');
      expect(payload['iss'], 'issuer-1');
      expect(payload['aud'], 'appstoreconnect-v1');
    });
  });

  group('AscClient.currentPrices', () {
    const manual = '/v1/inAppPurchasePriceSchedules/iap1/manualPrices';
    const automatic = '/v1/inAppPurchasePriceSchedules/iap1/automaticPrices';

    test('une manualPrices y automaticPrices; gana el más reciente vigente',
        () async {
      final s = FakeStore([
        Route('GET', manual, fixture('apple/manual_prices.json')),
        Route('GET', automatic, fixture('apple/automatic_prices.json')),
      ]);
      final cur = await client(s).currentPrices(_iap, _currencies);

      expect(cur.keys.toSet(), {'USA', 'FRA', 'ESP'});
      // USA: el vigente (2020) y no el futuro (2999).
      expect(cur['USA']!.amount, 0.99);
      expect(cur['USA']!.applePointId, 'ip-usa-0.99');
      expect(cur['USA']!.currency, 'USD');
      // FRA: el automático de 2022 sustituye al manual de 2020.
      expect(cur['FRA']!.amount, 1.19);
      expect(cur['FRA']!.applePointId, 'ip-fra-1.19');
      expect(cur['FRA']!.currency, 'EUR');
      // ESP: el manual terminó en 2021; queda el automático.
      expect(cur['ESP']!.amount, 1.09);
      expect(cur['ESP']!.applePointId, 'ip-esp-1.09');
      // Manual = tiene un precio manual vigente. FRA lo tiene (2020, sin
      // fin) aunque el automático de 2022 gane por fecha: sigue manual, para
      // no perderlo al escribir. ESP: el manual terminó; es automático.
      expect(cur['USA']!.appleManual, isTrue);
      expect(cur['FRA']!.appleManual, isTrue);
      expect(cur['ESP']!.appleManual, isFalse);
    });

    test('los temporales vencidos de consola se leen solo para el historial',
        () async {
      final regular = jsonDecode(fixture('apple/manual_prices.json'))
          as Map<String, dynamic>;
      final original = (regular['data'] as List).first as Map<String, dynamic>;
      final expired = {
        ...original,
        'id': 'expired',
        'attributes': {'startDate': '2026-11-01', 'endDate': '2026-11-08'},
      };
      final now = DateTime.utc(2026, 11, 30, 10);
      final s = FakeStore([
        Route(
            'GET',
            manual,
            jsonEncode({
              ...regular,
              'data': [original, expired],
            })),
        Route('GET', automatic, '{"data":[]}'),
      ]);
      final read = await client(s).readPrices(_iap, _currencies, nowUtc: now);
      expect(read.schedule.every((e) => e.endDate == null), isTrue);
      expect(read.expired.single.startDate, '2026-11-01');
      final discounts = readDiscounts(
        product: _iap,
        data: ProductPricingData(
          current: const {},
          currencies: const {},
          storeFx: const {},
          appleSchedule: read.schedule,
          appleExpiredSchedule: read.expired,
        ),
        records: const [],
        offers: const [],
        nowUtc: now,
      );
      expect(discounts.single.status, DiscountStatus.ended);
      expect(discounts.single.source, DiscountSource.console);
      expect(discounts.single.endLabel, '2026-11-07');
      expect(discounts.single.removable, isFalse);
      expect(hasBlockingDiscount(discounts), isFalse);
    });

    test('un calendario que no existe (404) no es un error', () async {
      final s = FakeStore([
        Route('GET', manual, fixture('apple/manual_prices.json')),
        Route('GET', automatic, fixture('apple/not_found.json'), status: 404),
      ]);
      final cur = await client(s).currentPrices(_iap, _currencies);
      expect(cur.keys.toSet(), {'USA', 'FRA'});
      expect(cur['FRA']!.amount, 0.99);
    });

    test('otros errores llegan como ApiException con el detalle de Apple',
        () async {
      final s = FakeStore([
        Route('GET', manual, fixture('apple/not_found.json'), status: 403),
      ]);
      await expectLater(
        client(s).currentPrices(_iap, _currencies),
        throwsA(isA<ApiException>()
            .having((e) => e.status, 'status', 403)
            .having((e) => e.message, 'message', contains('no resource'))),
      );
    });
  });
}
