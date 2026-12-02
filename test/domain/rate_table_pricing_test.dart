import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/price_table.dart';
import 'package:store_desk/src/domain/pricing_service.dart';
import 'package:store_desk_core/store_desk_core.dart' show preparePricePreview;

// T2: el cálculo usa la tabla de la app (spec tablas-ppa-fx).
const _google = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: 'buy',
    googleSource: 'onetime');

const _data = ProductPricingData(
  current: {},
  currencies: {'US': 'USD', 'MX': 'MXN', 'BR': 'BRL'},
  storeFx: {'US': 1},
);

final _day = DateTime(2026, 12, 1);

LocalData _twoTables() => const LocalData(apps: [
      LinkedApp(id: 'x', name: 'X', googlePackage: 'com.x'),
    ])
        .createRateTable(
            id: 'a',
            name: 'A',
            source: '',
            plr: {'MX': 0.5},
            fx: {'MXN': 20},
            now: _day)
        .createRateTable(
            id: 'b',
            name: 'B',
            source: '',
            plr: {'MX': 0.8},
            fx: {'MXN': 10},
            now: _day)
        .setDefaultRateTable('a');

List<PriceRow> _rows(LocalData local, PricingSettings settings) => computeRows(
    product: _google,
    data: _data,
    settings: settings,
    local: local,
    baseUsd: 10);

PriceRow _mx(List<PriceRow> rows) => rows.singleWhere((r) => r.iso2 == 'MX');

void main() {
  test('CA-5: sin tabla elegida calcula con la por defecto', () {
    final mx = _mx(_rows(_twoTables(), const PricingSettings(intensity: 100)));
    expect(mx.plr, 0.5);
  });

  test('CA-6: con tabla elegida calcula con ella', () {
    final settings = const PricingSettings(intensity: 100).withRateTable('b');
    expect(_mx(_rows(_twoTables(), settings)).plr, 0.8);
  });

  test('CA-9: una tabla con los valores de fábrica da las mismas filas', () {
    const factory = LocalData();
    final same = const LocalData()
        .createRateTable(
            id: 'f', name: 'F', source: '', plr: {}, fx: {}, now: _day)
        .setDefaultRateTable('f');
    String key(List<PriceRow> rows) => rows
        .map((r) => '${r.iso2} ${r.plr} ${r.factor} '
            '${r.proposed?.amount} ${r.proposed?.currency} ${r.proposedUsd}')
        .join('\n');
    const settings = PricingSettings(intensity: 70);
    expect(key(_rows(same, settings)), key(_rows(factory, settings)));
  });

  test('el tipo de cambio de la tabla cuenta y su fuente es «settings»', () {
    final local = _twoTables().copyWith(useStoreFx: false);
    final viaA = _mx(_rows(local, const PricingSettings(intensity: 100)));
    final viaB = _mx(
        _rows(local, const PricingSettings(intensity: 100).withRateTable('b')));
    // Mismo objetivo en US$, otra moneda local: el tipo de B es la mitad.
    expect(viaA.proposed!.amount, greaterThan(viaB.proposed!.amount));
    expect(
        fxSourceFor('MX', _data, local, rateTableId: 'b'), FxSource.settings);
    expect(
        fxSourceFor('BR', _data, local, rateTableId: 'b'), FxSource.fallback);
  });

  test('la fuente del tipo de cambio sigue la tabla de la app', () {
    // La por defecto da MXN; la de la app, no.
    final local = const LocalData()
        .createRateTable(
            id: 'con',
            name: 'Con',
            source: '',
            plr: {},
            fx: {'MXN': 20},
            now: _day)
        .createRateTable(
            id: 'sin', name: 'Sin', source: '', plr: {}, fx: {}, now: _day)
        .setDefaultRateTable('con')
        .copyWith(useStoreFx: false);
    expect(
        fxSourceFor('MX', _data, local, rateTableId: 'sin'), FxSource.fallback);
    expect(
        fxSourceFor('MX', _data, local, rateTableId: null), FxSource.settings);
  });

  test('CA-13: la vista previa de CLI y MCP usa la tabla de la app', () {
    final local = _twoTables();
    final app = local.apps.single.copyWith(
        settings: const PricingSettings(intensity: 100).withRateTable('b'));
    const data = ProductPricingData(
      current: {},
      currencies: {'US': 'USD', 'MX': 'MXN', 'BR': 'BRL'},
      storeFx: {'US': 1},
      googleRaw: {},
    );
    final preview = preparePricePreview(
      app: app,
      product: _google,
      data: data,
      local: local,
      settings: app.settings,
      baseUsd: 10,
      territories: const ['MX'],
    );
    expect(preview.rows.single.plr, 0.8);
  });
}
