import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Route;
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/providers.dart';

import '../support/fake_store.dart';

import '../support/open_section.dart';

// Q8: si Precios se cierra mientras se aplica, el historial se guarda igual.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  testWidgets(
      'cerrar Precios mientras la tienda responde no pierde el historial '
      '(tienda falsa)', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const pkg = 'com.ejemplo.juego';
    const base = '/androidpublisher/v3/applications/$pkg';
    const product = StoreProduct(
        store: Store.google,
        kind: ProductKind.iap,
        id: 'coins_100',
        productId: 'coins_100',
        name: '100 monedas',
        state: 'ACTIVE',
        googleSubId: 'buy',
        googleSource: 'onetime');
    final slowStore = Completer<void>();
    final fake = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('GET', '$base/oneTimeProducts/coins_100',
          fixture('google/onetime_raw.json')),
      Route('GET', '$base/oneTimeProducts/coins_100/purchaseOptions/buy/offers',
          '{"oneTimeProductOffers":[]}'),
      Route('POST', '$base/pricing:convertRegionPrices',
          '{"convertedRegionPrices":{},"regionVersion":{"version":"2025/03"}}'),
      Route('PATCH', '$base/onetimeproducts/coins_100', '{}',
          hold: slowStore.future),
    ]);
    final play = PlayClient(
      GoogleCredentials(
          'example@example.test', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: fake.client,
    );
    final app = LinkedApp(
      id: 'demo',
      name: 'Atlas de bolsillo',
      googlePackage: pkg,
      basePrices: {product.key: 4.99},
    );
    final store = _MemoryStore(LocalData(
      apps: [app],
      lastAppId: app.id,
      lastProductKey: product.key,
      useStoreFx: false,
    ));
    // El contenedor vive fuera de la interfaz: sobrevive a cerrarla.
    final container = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      credentialsProvider.overrideWith(_NoCredentials.new),
      playClientProvider.overrideWithValue(play),
      productsProvider
          .overrideWith((ref) async => const ProductsResult([product])),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const StoreDeskApp()));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await openSection(tester, 'Precios');
    await tester.tap(find.textContaining('Aplicar ').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
    // Hasta que la escritura llega a la tienda, que la retiene.
    for (var i = 0;
        i < 20 && fake.to('$base/onetimeproducts/coins_100').isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(fake.to('$base/onetimeproducts/coins_100'), hasLength(1));
    expect(store.data.history, isEmpty);

    // Se cierra la interfaz entera (Precios incluido) a mitad de aplicar.
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const SizedBox()));
    slowStore.complete();
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(store.data.history, hasLength(1));
    expect(store.data.history.single.productKey, product.key);
    expect(store.data.history.single.changed, greaterThan(0));
  });
}
