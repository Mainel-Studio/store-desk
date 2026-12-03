import 'dart:convert';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Route;
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/features/pricing/pricing_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show DeskQueries, PreviewInput, PricingReader;

import '../support/fake_store.dart';

import '../support/open_section.dart';

class _MemoryStore extends LocalStore {
  _MemoryStore([this.data = const LocalData()]);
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

  for (final appearance in [Appearance.light, Appearance.dark]) {
    testWidgets('pricing workspace in ${appearance.name}', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        for (final entry in {
          'Inter': 'assets/fonts/Inter.ttf',
          'JetBrains Mono': 'assets/fonts/JetBrainsMono.ttf',
          'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
        }.entries) {
          final loader = FontLoader(entry.key)
            ..addFont(rootBundle.load(entry.value));
          await loader.load();
        }
      });

      final store = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', '$_base/oneTimeProducts/coins_100',
            fixture('google/onetime_raw.json')),
        Route(
            'GET',
            '$_base/oneTimeProducts/coins_100/purchaseOptions/buy/offers',
            '{"oneTimeProductOffers":[]}'),
        Route('POST', '$_base/pricing:convertRegionPrices',
            '{"convertedRegionPrices":{},"regionVersion":{"version":"2025/03"}}'),
      ]);
      final play = PlayClient(
        GoogleCredentials(
            'example@example.test', keys.rsaPem, 'https://oauth2.test/token'),
        httpClient: store.client,
      );
      final app = LinkedApp(
        id: 'demo',
        name: 'Atlas de bolsillo',
        googlePackage: _pkg,
        basePrices: {_product.key: 4.99},
      );
      final local = _MemoryStore(LocalData(
        apps: [app],
        lastAppId: app.id,
        lastProductKey: _product.key,
        appearance: appearance,
        useStoreFx: false,
      ));

      await tester.pumpWidget(ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(local),
          credentialsProvider.overrideWith(_NoCredentials.new),
          playClientProvider.overrideWithValue(play),
          productsProvider
              .overrideWith((ref) async => const ProductsResult([_product])),
        ],
        child: const StoreDeskApp(),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await openSection(tester, 'Precios');
      expect(find.text('Propuesto'), findsOneWidget,
          reason: tester
              .widgetList<Text>(find.byType(Text))
              .map((text) => text.data)
              .join(' | '));
      expect(tester.takeException(), isNull);
      await expectLater(find.byType(StoreDeskApp),
          matchesGoldenFile('goldens/pricing-${appearance.name}.png'));

      final vertical = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final size in [
        const Size(1024, 700),
        const Size(1280, 800),
        const Size(1920, 1080),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Propuesto'), 180,
            scrollable: vertical);
        expect(find.text('Propuesto'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$size');
      }
      tester.view.physicalSize = const Size(800, 632);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      final table = find.byWidgetPredicate((widget) =>
          widget is SingleChildScrollView &&
          widget.scrollDirection == Axis.horizontal);
      await tester.scrollUntilVisible(table, 180, scrollable: vertical);
      final horizontal =
          tester.widget<SingleChildScrollView>(table).controller!;
      expect(horizontal.position.maxScrollExtent, greaterThan(0));
      final amount = find.text('2,39 JOD');
      final percentage = find.text('-32 %');
      for (final cell in [amount, percentage]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: cell, matching: find.byType(RichText)),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(
            paragraph.size.width + .01,
            greaterThanOrEqualTo(
                paragraph.getMaxIntrinsicWidth(double.infinity)));
      }
      final viewport = tester.getRect(table);
      expect(tester.getRect(percentage).right, greaterThan(viewport.right));
      horizontal.jumpTo(horizontal.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.getRect(percentage).right,
          lessThanOrEqualTo(viewport.right + .01));
      expect(tester.takeException(), isNull,
          reason: 'narrow window with larger text');
      expect(tester.getRect(amount).left, greaterThanOrEqualTo(viewport.left));
      await expectLater(find.byType(StoreDeskApp),
          matchesGoldenFile('goldens/pricing-narrow-${appearance.name}.png'));
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.physicalSize = const Size(1440, 900);
      tester.state<ScrollableState>(vertical).position.jumpTo(0);
      await tester.pumpAndSettle();
      if (appearance == Appearance.light) {
        await tester.tap(find.text('Aplicar 2 cambios'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await expectLater(find.byType(StoreDeskApp),
            matchesGoldenFile('goldens/pricing-confirmation.png'));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);

        await tester.tap(find.text('Ajustes').last);
        await tester.pumpAndSettle();
        await tester
            .tap(find.byKey(const ValueKey('settings-section-general')));
        await tester.pumpAndSettle();
        expect(find.text('Apariencia'), findsOneWidget);
        await expectLater(find.byType(StoreDeskApp),
            matchesGoldenFile('goldens/settings-light.png'));
        await tester.tap(find.byKey(const ValueKey('settings-section-tables')));
        await tester.pumpAndSettle();
        expect(find.text('Por defecto'), findsWidgets);
        expect(tester.takeException(), isNull);
        await expectLater(find.byType(StoreDeskApp),
            matchesGoldenFile('goldens/settings-tables-light.png'));
      }
      expect(store.requests.where((r) => r.method == 'PATCH'), isEmpty);
    });
  }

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
        GoogleCredentials('svc@proyecto.iam.gserviceaccount.com', keys.rsaPem,
            'https://oauth2.test/token'),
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
          locale: const Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: deskLocalizationsDelegates,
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
        locale: Locale('es'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: deskLocalizationsDelegates,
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
