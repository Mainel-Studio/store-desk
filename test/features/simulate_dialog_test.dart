import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Route;
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/features/pricing/pricing_page.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show DeskQueries, PreviewInput, PricingReader;

import '../support/fake_store.dart';

class _MemoryStore extends LocalStore {
  @override
  Future<LocalData> load() async => const LocalData();
  @override
  Future<void> save(LocalData d) async {}
}

const _pkg = 'com.ejemplo.juego';
const _base = '/androidpublisher/v3/applications/$_pkg';
const _product = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: 'buy',
    googleSource: 'onetime');

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  testWidgets('Simular muestra la petición, permite copiarla y no envía nada',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });

    final store = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('GET', '$_base/oneTimeProducts', '{"oneTimeProducts":[]}',
          query: {'pageToken': 'p2'}),
      Route('GET', '$_base/oneTimeProducts',
          fixture('google/onetime_page1.json')),
      Route('GET', '$_base/subscriptions', '{"subscriptions":[]}'),
      Route('GET', '$_base/oneTimeProducts/coins_100',
          fixture('google/onetime_raw.json')),
      Route(
          'POST',
          '$_base/pricing:convertRegionPrices',
          jsonEncode({
            'convertedRegionPrices': {
              'US': {
                'regionCode': 'US',
                'price': {'currencyCode': 'USD', 'units': '100'}
              },
            },
            'regionVersion': {'version': '2025/03'}
          })),
    ]);
    final play = PlayClient(
        GoogleCredentials(
            'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
        httpClient: store.client);
    final app = LinkedApp(
        id: 'a1',
        name: 'Juego',
        googlePackage: _pkg,
        basePrices: {_product.key: 4.991});

    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(_MemoryStore()),
        playClientProvider.overrideWithValue(play),
      ],
      child: MaterialApp(
          home: Scaffold(body: ProductPricing(app: app, product: _product))),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    // Google solo dio el cambio de US; JO usa el de respaldo y se avisa.
    expect(find.textContaining('Tipo de cambio de respaldo en 1 país (JO)'),
        findsOneWidget);
    expect(find.byTooltip('Exportar CSV'), findsOneWidget);

    await tester.tap(find.textContaining('Simular'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Simulación: 1 petición a Google Play'),
        findsOneWidget);
    expect(
        find.textContaining(
            'PATCH https://androidpublisher.googleapis.com/androidpublisher/v3/applications/$_pkg/onetimeproducts/coins_100?updateMask=purchaseOptions&regionsVersion.version=2025%2F03'),
        findsOneWidget);

    expect(find.text('Tipo de cambio de respaldo: JO.'), findsOneWidget);

    await tester.tap(find.text('Copiar'));
    await tester.pumpAndSettle();
    expect(copied, startsWith('PATCH https://'));
    expect(copied, contains('"units": "4"'));
    expect(copied, isNot(contains('Bearer')));
    expect(find.text('4.991'), findsOneWidget);

    final queries = DeskQueries(
      () async => LocalData(apps: [app]),
      (_) async => PricingReader(play: play),
    );
    final result = await tester.runAsync(() => queries.preview(
          PreviewInput(appId: app.id, productKey: _product.key),
        ));
    expect(result?.status, 'ok');
    final data = result!.data as Map<String, Object?>;
    expect(data['baseUsd'], 4.991);
    final writes = data['writes'] as List<Map<String, Object?>>;
    final write = writes.single;
    expect(
      copied,
      contains('${write['method']} ${write['url']}\n'
          '${const JsonEncoder.withIndent('  ').convert(write['body'])}'),
    );

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(store.requests.where((r) => r.method == 'PATCH'), isEmpty);
  });

  testWidgets('el error de lectura no expone la respuesta de la tienda',
      (tester) async {
    final store = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('GET', '$_base/oneTimeProducts/coins_100',
          '{"error":{"message":"secret-sentinel"}}',
          status: 403),
    ]);
    final play = PlayClient(
      GoogleCredentials(
          'account@example.test', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: store.client,
    );
    const app = LinkedApp(id: 'a1', name: 'Juego', googlePackage: _pkg);
    await tester.pumpWidget(ProviderScope(
      overrides: [playClientProvider.overrideWithValue(play)],
      child: const MaterialApp(
        home: Scaffold(body: ProductPricing(app: app, product: _product)),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }

    expect(find.textContaining('Google Play (HTTP 403)'), findsOneWidget);
    expect(find.textContaining('secret-sentinel'), findsNothing);
  });
}
