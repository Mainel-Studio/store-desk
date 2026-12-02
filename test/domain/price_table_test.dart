import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/countries.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/price_table.dart';
import '../support/rate_tables_support.dart';

const _app = LinkedApp(id: 'a1', name: 'Merge, "Tiles"');
const _product = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: 'buy',
    googleSource: 'onetime');

PriceRow _row(String iso2, String iso3,
        {LocalPrice? proposed, CurrentPrice? current, double? usd}) =>
    PriceRow(
        iso2: iso2,
        iso3: iso3,
        country: iso2 == 'US' ? 'Estados Unidos' : 'Jordania',
        region: '',
        plr: 0.65,
        factor: 0.75,
        current: current,
        proposed: proposed,
        proposedUsd: usd);

void main() {
  const data = ProductPricingData(
    current: {},
    currencies: {'US': 'USD', 'JO': 'JOD', 'BR': 'BRL', 'XX': 'ZZZ'},
    storeFx: {'US': 1},
  );

  group('fxSourceFor', () {
    test('sigue el orden de computeRows', () {
      final local = localWithRates(fx: {'JOD': 0.7});
      expect(fxSourceFor('US', data, local, rateTableId: null), FxSource.store);
      expect(
          fxSourceFor('JO', data, local, rateTableId: null), FxSource.settings);
      expect(
          fxSourceFor('BR', data, local, rateTableId: null), FxSource.fallback);
      expect(fxSourceFor('XX', data, local, rateTableId: null), FxSource.none);
      expect(fxSourceFor('ZZ', data, local, rateTableId: null),
          FxSource.none); // sin moneda
    });

    test('USD sin cambio de la tienda vale 1: no es respaldo', () {
      expect(
          fxSourceFor('US', data, const LocalData(useStoreFx: false),
              rateTableId: null),
          FxSource.usd);
      expect(kFallbackFx['USD'], 1); // mismo valor que usa computeRows
    });
  });

  group('rowsOnFallbackFx', () {
    final rows = [
      _row('US', 'USA', proposed: const LocalPrice(4.99, 'USD', 2)),
      _row('BR', 'BRA', proposed: const LocalPrice(24.90, 'BRL', 2)),
      _row('JO', 'JOR', proposed: const LocalPrice(2.39, 'JOD', 3)),
      _row('XX', 'XXX'), // sin propuesta: no cuenta
    ];

    test('lista los países sin tipo de la tienda que sí tienen propuesta', () {
      final local = localWithRates(fx: {'JOD': 0.7});
      expect(
          rowsOnFallbackFx(rows, data, local, rateTableId: null)
              .map((r) => r.iso2),
          ['BR', 'JO']);
    });

    test('si no se pide el de la tienda, no hay aviso', () {
      expect(
          rowsOnFallbackFx(rows, data, const LocalData(useStoreFx: false),
              rateTableId: null),
          isEmpty);
    });
  });

  group('pricesCsv', () {
    test('cabecera, columnas y escape RFC 4180', () {
      final csv = pricesCsv(
        rateTableId: null,
        app: _app,
        product: _product,
        data: data,
        local: const LocalData(),
        rows: [
          _row('US', 'USA',
              current: const CurrentPrice(4.99, 'USD'),
              proposed: const LocalPrice(5.49, 'USD', 2),
              usd: 5.49),
          _row('JO', 'JOR',
              current: const CurrentPrice(2.39, 'JOD'),
              proposed: const LocalPrice(2.0, 'JOD', 3),
              usd: 2.8209),
        ],
      );
      final lines = csv.split('\r\n');
      expect(lines.first, '\uFEFF${csvColumns.join(',')}');
      expect(lines, hasLength(4)); // cabecera, 2 filas y la línea vacía final
      expect(lines.last, isEmpty);
      expect(
          lines[1],
          'google,"Merge, ""Tiles""",100 monedas,coins_100,coins_100,buy,'
          'Estados Unidos,US,USA,USD,4.99,5.49,5.49,0.7500,0.65,yes,,store');
      expect(
          lines[2],
          'google,"Merge, ""Tiles""",100 monedas,coins_100,coins_100,buy,'
          'Jordania,JO,JOR,JOD,2.39,2.000,2.82,0.7500,0.65,yes,,fallback');
    });

    test('fila sin precios: celdas vacías, sin "null"', () {
      final csv = pricesCsv(
          rateTableId: null,
          app: _app,
          product: _product,
          data: data,
          local: const LocalData(),
          rows: [_row('XX', 'XXX')]);
      final row = csv.split('\r\n')[1];
      expect(row, isNot(contains('null')));
      expect(row.split(',').length, csvColumns.length + 1); // la app lleva coma
    });

    test('Apple: id del punto propuesto en su columna', () {
      const apple = StoreProduct(
          store: Store.apple,
          kind: ProductKind.iap,
          id: '9876543210',
          productId: 'supporter',
          name: 'Supporter',
          state: 'APPROVED');
      final csv = pricesCsv(
          rateTableId: null,
          app: const LinkedApp(id: 'a', name: 'Orbit Notes'),
          product: apple,
          data: data,
          local: const LocalData(),
          rows: [
            const PriceRow(
                iso2: 'US',
                iso3: 'USA',
                country: 'Estados Unidos',
                region: '',
                plr: 1,
                factor: 1,
                proposed: LocalPrice(4.99, 'USD', 2),
                proposedApplePointId: 'pt-1')
          ]);
      expect(
          csv.split('\r\n')[1],
          'apple,Orbit Notes,Supporter,supporter,9876543210,,'
          'Estados Unidos,US,USA,USD,,4.99,,1.0000,1,yes,pt-1,store');
    });
  });

  test('csvFileName limpia caracteres raros y nunca queda vacío', () {
    expect(
        csvFileName(_app, _product), 'Merge_Tiles_-google-coins_100-buy.csv');
    expect(csvFileName(const LinkedApp(id: 'j', name: '日本語'), _product),
        'store_desk-google-coins_100-buy.csv');
    expect(csvFileName(const LinkedApp(id: 'h', name: '.oculta'), _product),
        'oculta-google-coins_100-buy.csv');
  });
}
