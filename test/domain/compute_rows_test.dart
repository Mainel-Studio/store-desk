import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/pricing_service.dart';
import '../support/rate_tables_support.dart';

const _appleIap = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'APPROVED');

const _googleIap = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: 'buy',
    googleSource: 'onetime');

List<ApplePricePoint> _pts(String iso3, List<double> prices) =>
    [for (final p in prices) ApplePricePoint('$iso3-$p', p)];

PriceRow _row(List<PriceRow> rows, String iso2) =>
    rows.singleWhere((r) => r.iso2 == iso2);

void main() {
  group('computeRows · Apple', () {
    final data = ProductPricingData(
      current: const {
        'US': CurrentPrice(0.99, 'USD', applePointId: 'USA-0.99')
      },
      currencies: const {
        'US': 'USD',
        'ES': 'EUR',
        'JP': 'JPY',
        'FR': 'EUR', // con moneda pero sin puntos de Apple: fuera
      },
      storeFx: const {'US': 1, 'ES': 0.9, 'JP': 150},
      applePoints: {
        'USA': _pts('USA', [0.99, 1.99, 4.99, 9.99]),
        'ESP': _pts('ESP', [0.99, 2.99, 4.99]),
        'JPN': _pts('JPN', [300, 400, 500]),
      },
    );
    final rows = computeRows(
      product: _appleIap,
      data: data,
      settings: const PricingSettings(intensity: 100),
      local: const LocalData(),
      baseUsd: 4.99,
    );

    test('solo territorios con moneda y con puntos de Apple', () {
      expect(rows.map((r) => r.iso2).toSet(), {'US', 'ES', 'JP'});
    });

    test('EE. UU.: factor 1 y punto exacto', () {
      final us = _row(rows, 'US');
      expect(us.factor, 1);
      expect(us.proposed!.amount, 4.99);
      expect(us.proposedApplePointId, 'USA-4.99');
      expect(us.current!.amount, 0.99);
      expect(us.proposedUsd, closeTo(4.99, 1e-9));
    });

    test('España: 4,99 × 0,65 × 0,9 = 2,92 → punto 2,99', () {
      final es = _row(rows, 'ES');
      expect(es.factor, closeTo(0.65, 1e-12));
      expect(es.proposed!.amount, 2.99);
      expect(es.proposed!.currency, 'EUR');
      expect(es.proposed!.decimals, 2);
      expect(es.proposedApplePointId, 'ESP-2.99');
      expect(es.proposedUsd, closeTo(2.99 / 0.9, 1e-9));
      expect(es.current, isNull);
    });

    test('Japón: 4,99 × 0,58 × 150 = 434 → punto 400, sin decimales', () {
      final jp = _row(rows, 'JP');
      expect(jp.proposed!.amount, 400);
      expect(jp.proposed!.decimals, 0);
      expect(jp.proposedApplePointId, 'JPN-400.0');
    });
  });

  group('computeRows · Google', () {
    final data = ProductPricingData(
      current: const {'KR': CurrentPrice(5500, 'KRW')},
      currencies: const {
        'US': 'USD',
        'BR': 'BRL',
        'KR': 'KRW',
        'JO': 'ZZZ', // moneda sin tipo de cambio: fila sin propuesta
      },
      storeFx: const {'US': 1, 'BR': 5, 'KR': 1400},
      googleRaw: const {},
    );

    List<PriceRow> rows({LocalData local = const LocalData()}) => computeRows(
          product: _googleIap,
          data: data,
          settings: const PricingSettings(intensity: 0),
          local: local,
          baseUsd: 4.99,
        );

    test('una fila por territorio con moneda', () {
      expect(rows().map((r) => r.iso2).toSet(), {'US', 'BR', 'KR', 'JO'});
    });

    test('redondeo por moneda con el tipo de cambio de la tienda', () {
      final r = rows();
      expect(_row(r, 'US').proposed!.amount, closeTo(4.99, 1e-9));
      // 24,95 BRL → d90 → 24,90
      expect(_row(r, 'BR').proposed!.amount, closeTo(24.90, 1e-9));
      // 6986 KRW → r → 7000; 7000 / 1400 = 5 US$
      final kr = _row(r, 'KR');
      expect(kr.proposed!.amount, 7000);
      expect(kr.proposedUsd, closeTo(5.0, 1e-9));
      expect(kr.current!.amount, 5500);
      expect(kr.proposedApplePointId, isNull);
    });

    test('sin tipo de cambio: fila sin propuesta', () {
      final jo = _row(rows(), 'JO');
      expect(jo.proposed, isNull);
      expect(jo.proposedUsd, isNull);
    });

    test('con el cambio de la tienda desactivado usa el de respaldo', () {
      final r =
          rows(local: localWithRates(useStoreFx: false, fx: {'KRW': 1000}));
      // 4,99 × 1000 = 4990 → 5000 (no 7000)
      expect(_row(r, 'KR').proposed!.amount, 5000);
    });

    test('el índice editado en Ajustes sustituye al de la tabla', () {
      final r = computeRows(
        product: _googleIap,
        data: data,
        settings: const PricingSettings(intensity: 100),
        local: localWithRates(plr: {'BR': 0.4}),
        baseUsd: 4.99,
      );
      final br = _row(r, 'BR');
      expect(br.plr, 0.4);
      expect(br.factor, closeTo(0.4, 1e-12));
    });
  });
}
