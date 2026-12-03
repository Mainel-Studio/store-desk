import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Route;
import 'dart:convert';

import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/providers.dart';

import '../support/open_section.dart';
import '../support/fake_store.dart';

// Spec precio-app-y-tipos: CA-1, CA-2, CA-4 y CA-5.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  final LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {}
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

StoreProduct _p(Store store, ProductKind kind, String id,
        {String state = 'ACTIVE'}) =>
    StoreProduct(
        store: store,
        kind: kind,
        id: id,
        productId: id,
        name: id,
        state: state,
        appleScheduleId: kind == ProductKind.app ? id : null);

Future<void> _pump(
    WidgetTester tester, LinkedApp app, List<StoreProduct> products,
    {String? lastProductKey, AscClient? asc}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_MemoryStore(LocalData(
          apps: [app], lastAppId: app.id, lastProductKey: lastProductKey))),
      if (asc != null) ascClientProvider.overrideWithValue(asc),
      credentialsProvider.overrideWith(_NoCredentials.new),
      productsProvider.overrideWith((ref) async => ProductsResult(products)),
    ],
    child: const StoreDeskApp(),
  ));
  for (var i = 0; i < 5; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
  await openSection(tester, 'Precios');
}

double _y(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

Future<void> _openGroup(WidgetTester tester, ProductKind kind) async {
  await tester.tap(find.byKey(ValueKey('group-${kind.name}')));
  await tester.pumpAndSettle();
}

void main() {
  const both = LinkedApp(
      id: 'a1',
      name: 'Demo App',
      appleAppId: '111',
      bundleId: 'com.example.demo',
      googlePackage: 'com.example.demo');

  testWidgets('CA-1 y CA-5: App, Productos y Suscripciones con su tienda',
      (tester) async {
    await _pump(tester, both, [
      _p(Store.google, ProductKind.subscription, 'g_sub'),
      _p(Store.apple, ProductKind.iap, 'a_iap'),
      _p(Store.google, ProductKind.iap, 'g_iap'),
      _p(Store.apple, ProductKind.subscription, 'a_sub'),
      _p(Store.apple, ProductKind.app, 'app_paid', state: StoreProduct.appPaid),
    ]);
    // La columna se titula «Precios»: el bloque App no queda bajo «Productos».
    expect(find.text('Precios'), findsWidgets);
    expect(_y(tester, 'App'), lessThan(_y(tester, 'Productos')));
    expect(_y(tester, 'Productos'), lessThan(_y(tester, 'Suscripciones')));
    // Títulos antiguos que mezclaban tienda y tipo: ya no existen.
    expect(find.text('Google Play · Productos'), findsNothing);
    expect(find.text('App Store · Compras'), findsNothing);

    await _openGroup(tester, ProductKind.iap);
    // Dentro de un bloque, primero App Store y luego Google Play.
    expect(_y(tester, 'Productos'), lessThan(_y(tester, 'a_iap')));
    expect(_y(tester, 'a_iap'), lessThan(_y(tester, 'g_iap')));
    expect(_y(tester, 'g_iap'), lessThan(_y(tester, 'Suscripciones')));
    expect(find.text('App Store · a_iap'), findsOneWidget);
    expect(find.text('Google Play · g_iap'), findsOneWidget);

    await _openGroup(tester, ProductKind.subscription);
    expect(find.text('Google Play · g_sub'), findsOneWidget);

    // CA-5: aviso de Google Play en el bloque App, no editable.
    await _openGroup(tester, ProductKind.app);
    final note = find.byKey(const ValueKey('google-app-price-note'));
    expect(note, findsOneWidget);
    expect(tester.widget<ListTile>(note).enabled, isFalse);
    expect(find.text('El precio de la app se gestiona en Play Console.'),
        findsOneWidget);
    final paid = tester.widget<ListTile>(
        find.byKey(const ValueKey('product-apple:app:app_paid')));
    expect(paid.enabled, isTrue);
  });

  testWidgets('CA-11: grupos colapsados hasta elegir uno, solo uno abierto',
      (tester) async {
    await _pump(tester, both, [
      _p(Store.apple, ProductKind.iap, 'a_iap'),
      _p(Store.apple, ProductKind.subscription, 'a_sub'),
      _p(Store.apple, ProductKind.app, 'app_paid', state: StoreProduct.appPaid),
    ]);
    // Sin producto elegido, todo colapsado: solo cabeceras con su número.
    expect(find.text('a_iap'), findsNothing);
    expect(find.text('a_sub'), findsNothing);
    expect(find.text('app_paid'), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('group-app')),
            matching: find.text('2')),
        findsOneWidget,
        reason: 'la app de App Store y el aviso de Google Play');

    await _openGroup(tester, ProductKind.iap);
    expect(find.text('a_iap'), findsOneWidget);
    // Abrir otro cierra el anterior.
    await _openGroup(tester, ProductKind.subscription);
    expect(find.text('a_sub'), findsOneWidget);
    expect(find.text('a_iap'), findsNothing);
    // Pulsar el abierto lo cierra.
    await _openGroup(tester, ProductKind.subscription);
    expect(find.text('a_sub'), findsNothing);
  });

  testWidgets('CA-11: el grupo del producto elegido empieza abierto',
      (tester) async {
    final keys = await tester.runAsync(TestKeys.generate);
    final sub = _p(Store.apple, ProductKind.subscription, 'a_sub');
    await _pump(
        tester,
        both,
        [
          _p(Store.apple, ProductKind.iap, 'a_iap'),
          sub,
        ],
        lastProductKey: sub.key,
        asc: AscClient(AppleCredentials('i', 'k', keys!.ecPem),
            httpClient: FakeStore([]).client));
    expect(find.text('a_iap'), findsNothing);
    expect(
        find.descendant(
            of: find.byType(ListView).first, matching: find.text('a_sub')),
        findsOneWidget);
  });

  testWidgets('CA-2: un tipo sin entradas no muestra su título',
      (tester) async {
    const appleOnly = LinkedApp(
        id: 'a1',
        name: 'Demo App',
        appleAppId: '111',
        bundleId: 'com.example.demo');
    await _pump(tester, appleOnly, [
      _p(Store.apple, ProductKind.iap, 'a_iap'),
    ]);
    expect(find.text('Productos'), findsOneWidget);
    expect(find.text('App'), findsNothing);
    expect(find.text('Suscripciones'), findsNothing);
  });

  testWidgets('CA-4: una app gratuita se ve como «Gratis» y no se elige',
      (tester) async {
    await _pump(tester, both, [
      _p(Store.apple, ProductKind.app, 'app_free', state: StoreProduct.appFree),
    ]);
    await _openGroup(tester, ProductKind.app);
    final tile = find.byKey(const ValueKey('product-apple:app:app_free'));
    expect(tester.widget<ListTile>(tile).enabled, isFalse);
    expect(find.text('App Store · Gratis · app_free'), findsOneWidget);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Precio base'), findsNothing);
    expect(find.textContaining('Elige un producto'), findsOneWidget);
  });

  testWidgets('una app gratuita recordada como selección no abre el editor',
      (tester) async {
    await _pump(
        tester,
        both,
        [
          _p(Store.apple, ProductKind.app, 'app_free',
              state: StoreProduct.appFree),
        ],
        lastProductKey: 'apple:app:app_free');
    expect(find.text('Precio base'), findsNothing);
    expect(find.textContaining('Elige un producto'), findsOneWidget);
  });

  testWidgets('una app sin calendario se ve como «Sin precio»', (tester) async {
    await _pump(tester, both, [
      _p(Store.apple, ProductKind.app, 'app_none',
          state: StoreProduct.appNoPrice),
    ]);
    await _openGroup(tester, ProductKind.app);
    expect(find.text('App Store · Sin precio · app_none'), findsOneWidget);
    expect(
        tester
            .widget<ListTile>(
                find.byKey(const ValueKey('product-apple:app:app_none')))
            .enabled,
        isFalse);
  });

  testWidgets('CA-3: la app de pago abre su tabla con Simular y Aplicar',
      (tester) async {
    final keys = await tester.runAsync(TestKeys.generate);
    String point(String id, String price) => jsonEncode({
          'id': id,
          'type': 'appPricePoints',
          'attributes': {'customerPrice': price},
          'relationships': {
            'territory': {
              'data': {'type': 'territories', 'id': 'USA'}
            }
          },
        });
    final store = FakeStore([
      Route('GET', '/v1/territories',
          '{"data":[{"id":"USA","attributes":{"currency":"USD"}}]}'),
      Route('GET', '/v1/apps/111/appPricePoints',
          '{"data":[${point('ap-1', '2.99')},${point('ap-2', '4.99')}]}'),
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
                    'data': {'id': 'ap-1'}
                  },
                  'territory': {
                    'data': {'id': 'USA'}
                  },
                },
              }
            ],
            'included': [
              {
                'type': 'appPricePoints',
                'id': 'ap-1',
                'attributes': {'customerPrice': '2.99'}
              }
            ],
          })),
      Route('GET', '/v1/appPriceSchedules/111/automaticPrices', '{"data":[]}'),
      Route('GET', '/v1/appPriceSchedules/111/baseTerritory',
          '{"data":{"id":"USA"}}'),
      Route('GET', '/v3/appPricePoints/ap-2/equalizations', '{"data":[]}'),
    ]);
    final asc = AscClient(AppleCredentials('i', 'k', keys!.ecPem),
        httpClient: store.client);
    const paid = StoreProduct(
        store: Store.apple,
        kind: ProductKind.app,
        id: '111',
        productId: 'com.example.demo',
        name: 'Demo App',
        state: StoreProduct.appPaid,
        appleScheduleId: '111');
    await _pump(tester, both.copyWith(basePrices: {paid.key: 4.99}), [paid],
        lastProductKey: paid.key, asc: asc);
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('App Store · App · com.example.demo'), findsOneWidget);
    expect(find.text('Precio base'), findsOneWidget);
    expect(find.text('Propuesto'), findsOneWidget);
    expect(find.textContaining('Simular'), findsWidgets);
    expect(find.textContaining('Aplicar'), findsWidgets);
    expect(find.textContaining('Apple: se envía el calendario completo'),
        findsOneWidget);
    expect(store.requests.where((r) => r.method != 'GET'), isEmpty);
  });
}
