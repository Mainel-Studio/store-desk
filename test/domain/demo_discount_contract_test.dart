import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/discount_engine.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/domain/discount_apply.dart';
import 'package:store_desk/src/domain/discount_service.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

const _pkg = 'com.example.demogame';
const _sku = 'edition.demo';
const _apple = StoreProduct(
  store: Store.apple,
  kind: ProductKind.iap,
  id: '9000012345',
  productId: _sku,
  name: 'Demo Edition',
  state: '',
);
const _google = StoreProduct(
  store: Store.google,
  kind: ProductKind.iap,
  id: _sku,
  productId: _sku,
  name: 'Demo Edition',
  state: 'ACTIVE',
  googleSource: 'onetime',
  googleSubId: 'buy',
);

Map<String, dynamic> _json(String name) =>
    jsonDecode(fixture(name)) as Map<String, dynamic>;

ProductPricingData _pricing(Map<String, dynamic> input) => ProductPricingData(
      current: (input['current'] as Map<String, dynamic>).map((region, value) {
        final row = value as List;
        return MapEntry(
          region,
          CurrentPrice(
            (row[0] as num).toDouble(),
            row[1] as String,
            applePointId: row[2] as String?,
            appleManualPointId: row[3] as String?,
          ),
        );
      }),
      currencies: const {},
      storeFx: const {},
      appleBaseTerritory: input['base'] as String?,
      applePoints: {
        for (final e
            in ((input['points'] as Map<String, dynamic>?) ?? {}).entries)
          e.key: [
            for (final row in (e.value as List).cast<List>())
              ApplePricePoint(row[0] as String, (row[1] as num).toDouble()),
          ],
      },
      appleSchedule: [
        for (final row in ((input['schedule'] as List?) ?? []).cast<List>())
          AppleScheduleEntry(
            iso3: row[0] as String,
            pointId: row[1] as String,
            startDate: row[2] as String?,
            endDate: row[3] as String?,
            price: (row[4] as num).toDouble(),
            manual: true,
          ),
      ],
      googleRegionsVersion: input['regionsVersion'] as String?,
    );

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  for (final product in [_apple, _google]) {
    test('${product.store.label}: contrato sintético de peticiones', () async {
      // Los precios y las expectativas son datos sintéticos independientes.
      final input = _json('discounts/demo_edition_pricing.json');
      final data = _pricing(input[product.store.name] as Map<String, dynamic>);
      final now = DateTime.utc(2026, 11, 30, 10);
      final offers = [
        if (product.store == Store.google)
          for (final row in (input['googleOffers'] as List).cast<List>())
            GoogleOffer(
              productId: _sku,
              purchaseOptionId: 'buy',
              offerId: row[0] as String,
              state: row[1] as String,
              startTime: row[2] as String?,
              endTime: row[3] as String?,
            ),
      ];
      final plan = buildCreate(
        product: product,
        data: data,
        draft: DiscountDraft(
          percent: 30,
          startDay: DateTime.utc(2026, 12, 2),
          endDay: DateTime.utc(2026, 12, 8),
        ),
        existing: readDiscounts(
          product: product,
          data: data,
          records: const [],
          offers: offers,
          nowUtc: now,
        ),
        offers: offers,
        regionsVersion: data.googleRegionsVersion ?? '',
        nowUtc: now,
        googlePackage: _pkg,
      ).plans[product.store]!;
      final expected = [
        _json('${product.store.name}/discount_create_demo_expected.json'),
        if (product.store == Store.google)
          _json('google/discount_activate_demo_expected.json'),
      ];
      final fake = FakeStore([
        if (product.store == Store.google)
          Route('POST', '/token', googleToken()),
        for (final r in expected)
          Route(
              r['method'] as String, Uri.parse(r['url'] as String).path, '{}'),
      ]);
      final sender = product.store == Store.apple
          ? AscClient(AppleCredentials('issuer', 'key', keys.ecPem),
                  httpClient: fake.client)
              .send
          : PlayClient(
              GoogleCredentials(
                'tests@example.invalid',
                keys.rsaPem,
                'https://oauth2.test/token',
              ),
              httpClient: fake.client,
            ).send;
      final result = await sendDiscountPlan(plan, sender, action: 'create');
      expect(result.ok, isTrue, reason: result.error);
      final requests = fake.requests.where((r) => r.url.path != '/token');
      expect(
        [
          for (final r in requests)
            {
              'method': r.method,
              'url': r.url.toString(),
              'body': jsonDecode(r.body),
            },
        ],
        expected,
      );
    });
  }
}
