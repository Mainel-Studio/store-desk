import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Puertos de la escritura de precios: el dominio pide el plan al
// [PricePlanner] de la tienda del producto y envía con el [PriceSender] que
// le dan. No conoce a los clientes de App Store Connect ni de Google Play.

const _app = LinkedApp(id: 'a1', name: 'Juego');
const _data = ProductPricingData(current: {}, currencies: {}, storeFx: {});

StoreProduct _product(Store store) => StoreProduct(
    store: store,
    kind: ProductKind.iap,
    id: 'p1',
    productId: 'coins',
    name: 'Monedas',
    state: 'APPROVED');

PriceRow _row(String iso2) => PriceRow(
    iso2: iso2,
    iso3: iso2,
    country: iso2,
    region: '',
    plr: 1,
    factor: 1,
    current: null,
    proposed: const LocalPrice(1, 'EUR', 2));

class _Planner implements PricePlanner {
  _Planner(this.store);
  @override
  final Store store;
  var calls = 0;

  @override
  WritePlan plan({
    required StoreProduct product,
    required ProductPricingData data,
    required List<PriceRow> selected,
    required LinkedApp app,
    required LocalData local,
  }) {
    calls++;
    return WritePlan(store, [
      for (final r in selected)
        PlannedWrite(
            WriteRequest('POST', 'https://tienda.test/${r.iso2}', const {}),
            [r])
    ], const []);
  }
}

class _Sender implements PriceSender {
  final sent = <String>[];
  ProductPricingData? reviewed;

  @override
  Future<void> sendPrice(WriteRequest request,
      {required StoreProduct product,
      required ProductPricingData reviewed}) async {
    this.reviewed = reviewed;
    sent.add(request.url);
  }
}

void main() {
  test('cada tienda de precios tiene su plan en kPricePlanners', () {
    for (final c in kConnections.having(ConnectionCapability.pricing)) {
      expect(kPricePlanners.of(c.store!).store, c.store);
    }
    expect({for (final p in kPricePlanners.all) p.store},
        hasLength(kPricePlanners.all.length),
        reason: 'un plan por tienda, sin repetir');
  });

  test('sin plan para la tienda es un fallo de montaje', () {
    final only = PricePlanners([_Planner(Store.apple)]);
    expect(() => only.of(Store.google), throwsStateError);
  });

  test('planChanges usa el plan de la tienda del producto', () {
    final apple = _Planner(Store.apple), google = _Planner(Store.google);
    final plan = planChanges(
        planners: PricePlanners([apple, google]),
        product: _product(Store.google),
        data: _data,
        selected: [_row('ES')],
        app: _app,
        local: const LocalData());
    expect(plan.store, Store.google);
    expect((apple.calls, google.calls), (0, 1));
  });

  test('un producto no editable no llega al plan de la tienda', () {
    final apple = _Planner(Store.apple);
    const free = StoreProduct(
        store: Store.apple,
        kind: ProductKind.app,
        id: 'app1',
        productId: 'app',
        name: 'App',
        state: StoreProduct.appFree);
    expect(
        () => planChanges(
            planners: PricePlanners([apple]),
            product: free,
            data: _data,
            selected: [_row('ES')],
            app: _app,
            local: const LocalData()),
        throwsA(isA<CoreStateError>()));
    expect(apple.calls, 0);
  });

  test('applyChanges envía, en orden, lo que dice el plan y solo eso',
      () async {
    final sender = _Sender();
    final result = await applyChanges(
        planners: PricePlanners([_Planner(Store.google)]),
        product: _product(Store.google),
        data: _data,
        selected: [_row('ES'), _row('FR')],
        app: _app,
        local: const LocalData(),
        play: sender,
        progress: (_) {});
    expect(sender.sent, ['https://tienda.test/ES', 'https://tienda.test/FR']);
    expect(sender.reviewed, same(_data));
    expect((result.ok, result.failed), (2, 0));
  });

  test('sin quien envíe en la tienda del producto no se envía nada', () async {
    final other = _Sender();
    final result = await applyChanges(
        planners: PricePlanners([_Planner(Store.google)]),
        product: _product(Store.google),
        data: _data,
        selected: [_row('ES')],
        app: _app,
        local: const LocalData(),
        asc: other,
        progress: (_) {});
    expect(other.sent, isEmpty);
    expect(result.ok, 0);
    expect(result.fatalError, isA<CoreStateError>());
  });
}
