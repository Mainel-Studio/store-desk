import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/countries.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/pricing_service.dart';
import '../support/rate_tables_support.dart';

// Conexiones de computeRows que la primera versión de la suite no fijaba.
const _google = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: 'buy',
    googleSource: 'onetime');

PriceRow _row(List<PriceRow> rows, String iso2) =>
    rows.singleWhere((r) => r.iso2 == iso2);

List<PriceRow> _rows({
  required Map<String, String> currencies,
  Map<String, double> storeFx = const {},
  LocalData local = const LocalData(),
  int intensity = 100,
  double baseUsd = 4.99,
}) =>
    computeRows(
      product: _google,
      data: ProductPricingData(
          current: const {}, currencies: currencies, storeFx: storeFx),
      settings: PricingSettings(intensity: intensity),
      local: local,
      baseUsd: baseUsd,
    );

void main() {
  test('EE. UU. es la base: factor 1 aunque se edite su índice', () {
    final us = _row(
        _rows(
            currencies: const {'US': 'USD'},
            storeFx: const {'US': 1},
            local: localWithRates(plr: {'US': 0.5})),
        'US');
    expect(us.factor, 1);
    expect(us.proposed!.amount, closeTo(4.99, 1e-9));
  });

  test('Corea lleva el tope de 422 US\$', () {
    // fx 1400 → tope 590,8 × 1000 → 590.000 (sin tope: 1.400.000).
    final kr = _row(
        _rows(
            currencies: const {'KR': 'KRW'},
            storeFx: const {'KR': 1400},
            intensity: 0,
            baseUsd: 1e9),
        'KR');
    expect(kr.proposed!.amount, 590000);
  });

  test('sin cambio de la tienda ni ajuste, usa el de respaldo de la tabla', () {
    final br = _row(_rows(currencies: const {'BR': 'BRL'}), 'BR');
    expect(br.proposed, isNotNull);
    expect(br.proposedUsd,
        closeTo(br.proposed!.amount / kFallbackFx['BRL']!, 1e-9));
  });

  test('un tipo de cambio 0 no produce propuesta', () {
    final kr = _row(
        _rows(
            currencies: const {'KR': 'KRW'},
            local: localWithRates(useStoreFx: false, fx: {'KRW': 0})),
        'KR');
    expect(kr.proposed, isNull);
    expect(kr.proposedUsd, isNull);
  });
}
