import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Route;
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

import '../support/open_section.dart';

// Ajustes › Tablas, selector de Precios e historial (spec tablas-ppa-fx).

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _FailingStore extends _MemoryStore {
  _FailingStore(super.data);
  @override
  Future<void> save(LocalData d) async =>
      throw const FileSystemException('disco lleno');
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

final _day = DateTime(2026, 12, 1);

LocalData _withTable({String? defaultId, List<LinkedApp> apps = const []}) {
  var d = LocalData(apps: apps).createRateTable(
      id: 'wb',
      name: 'Banco Mundial',
      source: 'ICP',
      plr: const {'MX': 0.5},
      fx: const {},
      now: _day);
  if (defaultId != null) d = d.setDefaultRateTable(defaultId);
  return d;
}

Future<_MemoryStore> _openTables(WidgetTester tester, LocalData data,
    {bool failSaves = false, List<Override> extra = const []}) async {
  tester.view.physicalSize = const Size(1280, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = failSaves ? _FailingStore(data) : _MemoryStore(data);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(store),
      credentialsProvider.overrideWith(_NoCredentials.new),
      ...extra,
    ],
    child: const StoreDeskApp(),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ajustes').last);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('settings-section-tables')));
  await tester.pumpAndSettle();
  return store;
}

Finder _plrEditor() => find.byKey(const ValueKey('import-plr-editor'));

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

class _FakeFx implements ExchangeRateSource {
  _FakeFx({this.fail = false});
  final bool fail;
  @override
  String get name => 'fx';
  @override
  Future<FxDownload> latestPerUsd() async {
    if (fail) throw ApiException(429, 'ExchangeRate-API: rate limited');
    return (
      perUsd: const {'USD': 1.0, 'EUR': 0.91, 'XXX': 3.0},
      updated: DateTime.utc(2026, 12, 12),
    );
  }
}

class _FakePlr implements PriceLevelSource {
  @override
  String get name => 'plr';
  @override
  Future<PriceLevelDownload> latestPriceLevels() async =>
      (byIso3: const {'USA': 1.0, 'ESP': 0.645}, years: const {'ESP': 2025});
}

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  testWidgets('CA-3/CA-4: guardar crea la v2; guardar sin cambios, no',
      (tester) async {
    final store = await _openTables(tester, _withTable(defaultId: 'wb'));
    expect(find.text('Banco Mundial'), findsWidgets);
    expect(find.text('Predeterminada'), findsOneWidget);

    await tester.enterText(_plrEditor(), 'MX;0.66');
    await _tapKey(tester, 'save-rate-version');
    final t = store.data.rateTable('wb')!;
    expect(t.versions.map((v) => v.number), [1, 2]);
    expect(t.latest.plr, {'MX': 0.66});
    expect(t.versions.first.plr, {'MX': 0.5});
    expect(find.text('Guardada la versión 2.'), findsOneWidget);

    await _tapKey(tester, 'save-rate-version');
    expect(store.data.rateTable('wb')!.versions, hasLength(2));
    expect(find.text('Sin cambios: no se crea versión nueva.'), findsOneWidget);
  });

  testWidgets('descargar mezcla en los editores y no guarda hasta guardar',
      (tester) async {
    final store =
        await _openTables(tester, _withTable(defaultId: 'wb'), extra: [
      exchangeRateSourceProvider.overrideWithValue(_FakeFx()),
      priceLevelSourceProvider.overrideWithValue(_FakePlr()),
    ]);
    await _tapKey(tester, 'download-plr');
    final plr = tester.widget<TextField>(_plrEditor()).controller!.text;
    expect(plr, contains('ES;0.645'));
    expect(plr, contains('MX;0.5'), reason: 'lo que no llega se queda');
    expect(find.textContaining('2 índices descargados (datos de 2025)'),
        findsOneWidget);

    await _tapKey(tester, 'download-fx');
    final fx = tester
        .widget<TextField>(find.byKey(const ValueKey('import-fx-editor')))
        .controller!
        .text;
    expect(fx, contains('EUR;0.91'));
    expect(fx, isNot(contains('XXX')));
    expect(find.textContaining('1 tipo de cambio descargado'), findsOneWidget);
    expect(store.data.rateTable('wb')!.versions, hasLength(1),
        reason: 'descargar no guarda');

    await _tapKey(tester, 'save-rate-version');
    final latest = store.data.rateTable('wb')!.latest;
    expect(latest.plr['ES'], 0.645);
    expect(latest.fx['EUR'], 0.91);
  });

  testWidgets('si la descarga falla se ve el error de la fuente',
      (tester) async {
    await _openTables(tester, _withTable(defaultId: 'wb'), extra: [
      exchangeRateSourceProvider.overrideWithValue(_FakeFx(fail: true)),
    ]);
    await _tapKey(tester, 'download-fx');
    expect(find.textContaining('No se pudo descargar'), findsOneWidget);
    expect(find.textContaining('rate limited'), findsOneWidget);
  });

  testWidgets('la PPP de fábrica no ofrece descargar', (tester) async {
    await _openTables(tester, const LocalData());
    expect(find.byKey(const ValueKey('download-fx')), findsNothing);
    expect(find.textContaining('duplica esta PPP'), findsOneWidget);
  });

  testWidgets('si no se puede guardar, se ve el error y la tabla sigue igual',
      (tester) async {
    await _openTables(tester, _withTable(defaultId: 'wb'), failSaves: true);
    await tester.enterText(_plrEditor(), 'MX;0.66');
    await _tapKey(tester, 'save-rate-version');
    expect(find.text('No se pudo guardar la PPP.'), findsOneWidget);
    // Lo que se ve es lo de disco: sigue la v1.
    expect(find.textContaining('v1 ·'), findsWidgets);
    expect(find.textContaining('v2 ·'), findsNothing);
  });

  testWidgets('un valor muy lejano al de fábrica pide confirmación',
      (tester) async {
    final store = await _openTables(tester, _withTable(defaultId: 'wb'));
    // MX de fábrica es 0.6: 6 parece un error al teclear.
    await tester.enterText(_plrEditor(), 'MX;6');
    await _tapKey(tester, 'save-rate-version');
    expect(find.text('¿Guardar valores muy distintos de los de fábrica?'),
        findsOneWidget);
    expect(find.text('MX: 6.0 (fábrica 0.6)'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(store.data.rateTable('wb')!.versions, hasLength(1));

    await _tapKey(tester, 'save-rate-version');
    await tester.tap(find.byKey(const ValueKey('save-far-values')));
    await tester.pumpAndSettle();
    expect(store.data.rateTable('wb')!.latest.plr, {'MX': 6.0});

    // Ya guardado: el mismo valor no vuelve a avisar.
    await tester.enterText(_plrEditor(), 'MX;6\nBR;0.45');
    await _tapKey(tester, 'save-rate-version');
    expect(find.text('¿Guardar valores muy distintos de los de fábrica?'),
        findsNothing);
    expect(store.data.rateTable('wb')!.versions, hasLength(3));
  });

  testWidgets('cambiar solo el nombre se guarda y se dice así', (tester) async {
    final store = await _openTables(tester, _withTable(defaultId: 'wb'));
    await tester.enterText(
        find.byKey(const ValueKey('rate-table-name')), 'BM 2025');
    await _tapKey(tester, 'save-rate-version');
    expect(store.data.rateTable('wb')!.name, 'BM 2025');
    expect(store.data.rateTable('wb')!.versions, hasLength(1));
    expect(find.textContaining('Guardados el nombre'), findsOneWidget);
  });

  testWidgets('CA-8: la integrada no tiene acciones para editar ni borrar',
      (tester) async {
    await _openTables(tester, _withTable());
    await _tapKey(tester, 'rate-table-$kBuiltInRateTableId');
    expect(find.byKey(const ValueKey('save-rate-version')), findsNothing);
    expect(find.byKey(const ValueKey('delete-rate-table')), findsNothing);
    expect(find.byKey(const ValueKey('import-plr')), findsNothing);
    expect(tester.widget<TextField>(_plrEditor()).readOnly, isTrue);
    // Sí se puede duplicar para partir de ella.
    expect(find.byKey(const ValueKey('duplicate-rate-table')), findsOneWidget);
  });

  testWidgets('CA-7: borrar avisa de las apps que la usan y las devuelve',
      (tester) async {
    final store = await _openTables(
        tester,
        _withTable(apps: [
          const LinkedApp(
              id: 'x',
              name: 'Atlas',
              settings: PricingSettings(rateTableId: 'wb')),
        ]));
    await _tapKey(tester, 'rate-table-wb');
    await _tapKey(tester, 'delete-rate-table');
    expect(find.textContaining('Atlas'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-table')));
    await tester.pumpAndSettle();
    expect(store.data.rateTable('wb'), isNull);
    expect(store.data.apps.single.settings.rateTableId, isNull);
  });

  testWidgets('la tabla por defecto no se puede borrar; se cambia con un botón',
      (tester) async {
    final store = await _openTables(tester, _withTable(defaultId: 'wb'));
    final delete = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('delete-rate-table')));
    expect(delete.onPressed, isNull);
    await _tapKey(tester, 'rate-table-$kBuiltInRateTableId');
    await _tapKey(tester, 'default-rate-table');
    expect(store.data.defaultRateTableId, kBuiltInRateTableId);
  });

  testWidgets('nueva tabla y duplicar crean tablas del usuario',
      (tester) async {
    final store = await _openTables(tester, _withTable());
    await _tapKey(tester, 'new-rate-table');
    expect(store.data.rateTables.map((t) => t.name),
        ['Banco Mundial', 'PPP nueva']);
    await _tapKey(tester, 'rate-table-wb');
    await _tapKey(tester, 'duplicate-rate-table');
    final copy = store.data.rateTables.last;
    expect(copy.name, 'Banco Mundial (copia)');
    expect(copy.latest.plr, {'MX': 0.5});
  });

  testWidgets('la versión de regiones se guarda aunque se salga enseguida',
      (tester) async {
    final store = await _openTables(tester, const LocalData());
    await tester.tap(find.byKey(const ValueKey('settings-section-general')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, '2022/02').first, '2025/03');
    await tester.pump(const Duration(milliseconds: 100));
    // Salir de Ajustes antes de la pausa de guardado: Ajustes sigue montado
    // y el guardado llega igualmente.
    await tester.tap(find.text('Historial').last);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(store.data.googleRegionsVersion, '2025/03');
  });

  testWidgets('Tablas cabe en una ventana estrecha', (tester) async {
    await _openTables(tester, _withTable(defaultId: 'wb'));
    tester.view.physicalSize = const Size(720, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('CA-11: el historial muestra tabla y versión si las tiene',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    HistoryEntry entry({String? name, int? version}) => HistoryEntry(
          date: _day,
          appId: 'x',
          productKey: 'k',
          productName: name == null ? 'Antigua' : 'Nueva',
          store: Store.google,
          changed: 1,
          failed: 0,
          details: const [],
          rateTableName: name,
          rateTableVersion: version,
        );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(_MemoryStore(LocalData(history: [
          entry(),
          entry(name: 'Banco Mundial', version: 2),
        ]))),
        credentialsProvider.overrideWith(_NoCredentials.new),
      ],
      child: const StoreDeskApp(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Historial').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('PPP: Banco Mundial · v2'), findsOneWidget);
    expect(find.textContaining('PPP:'), findsOneWidget);
  });

  testWidgets(
      'CA-10: elegir tabla en Precios recalcula, se guarda en la app '
      'y no escribe en las tiendas', (tester) async {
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
    final fake = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('GET', '$base/oneTimeProducts/coins_100',
          fixture('google/onetime_raw.json')),
      Route('GET', '$base/oneTimeProducts/coins_100/purchaseOptions/buy/offers',
          '{"oneTimeProductOffers":[]}'),
      Route('POST', '$base/pricing:convertRegionPrices',
          '{"convertedRegionPrices":{},"regionVersion":{"version":"2025/03"}}'),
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
    // Una tabla que baja todos los índices al mínimo: cambia muchas filas.
    final store = _MemoryStore(LocalData(
      apps: [app],
      lastAppId: app.id,
      lastProductKey: product.key,
      useStoreFx: false,
    ).createRateTable(
        id: 'low',
        name: 'Baja',
        source: '',
        // JO está en el producto: su PPA pasa de 0.45 a 0.31.
        plr: const {'JO': 0.31},
        fx: const {},
        now: _day));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_NoCredentials.new),
        playClientProvider.overrideWithValue(play),
        productsProvider
            .overrideWith((ref) async => const ProductsResult([product])),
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
    String texts() => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .join('|');
    final before = texts();
    expect(before, contains('Ajustes (Por defecto)'));
    expect(find.text('0.31'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('pricing-rate-table')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baja').last);
    await tester.pumpAndSettle();
    expect(find.text('0.31'), findsOneWidget,
        reason: 'la columna PPA se recalcula con la tabla elegida');
    expect(texts(), isNot(before));

    // El ajuste se guarda en la app tras la pausa de guardado.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(store.data.apps.single.settings.rateTableId, 'low');
    expect(fake.requests.where((r) => r.method == 'PATCH'), isEmpty);
  });

  testWidgets(
      'CA-11: aplicar anota en el historial la tabla y la versión usadas '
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
    final fake = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('GET', '$base/oneTimeProducts/coins_100',
          fixture('google/onetime_raw.json')),
      Route('GET', '$base/oneTimeProducts/coins_100/purchaseOptions/buy/offers',
          '{"oneTimeProductOffers":[]}'),
      Route('POST', '$base/pricing:convertRegionPrices',
          '{"convertedRegionPrices":{},"regionVersion":{"version":"2025/03"}}'),
      Route('PATCH', '$base/onetimeproducts/coins_100', '{}'),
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
      settings: const PricingSettings().withRateTable('wb'),
    );
    final data = LocalData(
      apps: [app],
      lastAppId: app.id,
      lastProductKey: product.key,
      useStoreFx: false,
    )
        .createRateTable(
            id: 'wb',
            name: 'Banco Mundial',
            source: '',
            plr: const {'JO': 0.4},
            fx: const {},
            now: _day)
        .saveRateVersion('wb',
            plr: const {'JO': 0.42}, fx: const {}, now: _day);
    final store = _MemoryStore(data);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_NoCredentials.new),
        playClientProvider.overrideWithValue(play),
        productsProvider
            .overrideWith((ref) async => const ProductsResult([product])),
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
    await tester.tap(find.textContaining('Aplicar ').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(store.data.history, hasLength(1));
    expect(store.data.history.single.rateTableName, 'Banco Mundial');
    expect(store.data.history.single.rateTableVersion, 2);
  });
}
