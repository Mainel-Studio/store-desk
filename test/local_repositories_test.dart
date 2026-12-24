import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/local_repositories.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Los repositorios por tema: cada uno lee y cambia solo lo suyo de los datos
// locales, y un guardado que falla deja todo como estaba.

class _Store extends LocalStore {
  _Store(this.data);
  LocalData data;
  bool fail = false;

  @override
  Future<LocalData> load() async => data;

  @override
  Future<void> save(LocalData d) async {
    if (fail) throw StateError('disco lleno');
    data = d;
  }
}

const _pending = PendingVersion(platform: 'IOS', versionString: '2.0');

void main() {
  late _Store store;
  late ProviderContainer c;

  setUp(() async {
    store = _Store(const LocalData(
        appleVendorNumber: '123', history: [], defaultRateTableId: 'x'));
    c = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    await c.read(localDataProvider.future);
  });

  test('textos: cambia solo el borrador de esa app', () async {
    final drafts = c.read(listingDraftsProvider);
    expect(drafts.of('a'), isNull);

    await drafts.change(
        'a', (d) => (d ?? ListingDraft()).withPendingVersion(_pending));

    expect(drafts.of('a')?.pendingVersion?.versionString, '2.0');
    expect(drafts.of('b'), isNull);
    expect(store.data.listingDrafts.keys, ['a']);
    // Lo demás no se toca.
    expect(store.data.appleVendorNumber, '123');
    expect(store.data.defaultRateTableId, 'x');
  });

  test('textos: un borrador vacío se quita', () async {
    final drafts = c.read(listingDraftsProvider);
    await drafts.change(
        'a', (d) => (d ?? ListingDraft()).withPendingVersion(_pending));
    await drafts.change('a', (_) => null);
    expect(drafts.of('a'), isNull);
    expect(store.data.listingDrafts, isEmpty);
  });

  test('si no se puede guardar, vuelve a lo de antes y lanza', () async {
    final drafts = c.read(listingDraftsProvider);
    store.fail = true;
    await expectLater(
        drafts.change(
            'a', (d) => (d ?? ListingDraft()).withPendingVersion(_pending)),
        throwsStateError);
    expect(drafts.of('a'), isNull);
    expect(store.data.listingDrafts, isEmpty);
  });

  test('versiones: null quita el borrador', () async {
    final releases = c.read(releaseDraftsProvider);
    await releases.change(
        'a', (_) => ReleaseDraft(versionString: '2.0', google: true));
    expect(releases.of('a')?.versionString, '2.0');
    await releases.change('a', (_) => null);
    expect(releases.of('a'), isNull);
  });

  test('capturas: lo vacío no se guarda', () async {
    final shots = c.read(screenshotRecordsProvider);
    await shots.change('a', (s) => s ?? AppScreenshots());
    expect(shots.of('a'), isNull);
    expect(store.data.screenshots, isEmpty);
  });

  test('historial: solo añade, lo último primero', () async {
    final log = c.read(historyLogProvider);
    HistoryEntry entry(String name) => HistoryEntry(
        date: DateTime.utc(2026, 12, 12),
        appId: 'a',
        productKey: 'k',
        productName: name,
        store: Store.apple,
        changed: 1,
        failed: 0,
        details: const []);
    await log.add(entry('uno'));
    await log.add(entry('dos'));
    expect([for (final h in store.data.history) h.productName], ['dos', 'uno']);
  });

  group('apps', () {
    const a = LinkedApp(id: 'a', name: 'A', appleAppId: '1');
    const b = LinkedApp(id: 'b', name: 'B', googlePackage: 'com.b');

    test('guarda, sustituye y quita por id', () async {
      final apps = c.read(appCatalogProvider);
      await apps.save(a);
      await apps.save(b);
      await apps.save(a.copyWith(name: 'A2'));
      expect([for (final x in store.data.apps) x.name], ['A2', 'B']);
      await apps.remove('a');
      expect([for (final x in store.data.apps) x.id], ['b']);
    });

    test('el icono se cambia solo en esa app', () async {
      final apps = c.read(appCatalogProvider);
      await apps.save(a);
      await apps.save(b);
      await apps.setIconStore('a', Store.google);
      expect(store.data.apps.first.iconStore, Store.google);
      expect(store.data.apps.last.iconStore, isNull);
    });

    test('separar una app que ya no está no cambia nada', () async {
      final apps = c.read(appCatalogProvider);
      await apps.save(a);
      await apps.split('zz', 'nuevo', Store.google);
      expect([for (final x in store.data.apps) x.id], ['a']);
    });

    test('unir dos apps deja una con las dos tiendas', () async {
      final apps = c.read(appCatalogProvider);
      await apps.save(a);
      await apps.save(b);
      await apps.merge(a, b);
      expect(store.data.apps, hasLength(1));
      expect(store.data.apps.single.appleAppId, '1');
      expect(store.data.apps.single.googlePackage, 'com.b');
    });
  });

  test('descuentos: se recuerda y se olvida el registro', () async {
    final records = c.read(discountRecordsProvider);
    final r = AppleDiscountRecord(
        iapId: 'iap',
        startDate: '2026-12-01',
        endDate: '2026-12-31',
        percent: 20,
        discountedPointByIso3: const {},
        normalPointByIso3: const {},
        createdAt: DateTime.utc(2026, 12, 12));
    await records.add(r);
    expect(store.data.appleDiscounts, hasLength(1));
    await records.forget(r);
    expect(store.data.appleDiscounts, isEmpty);
  });

  group('ajustes', () {
    test('cada ajuste cambia solo lo suyo', () async {
      final settings = c.read(settingsStoreProvider);
      await settings.setAppearance(Appearance.dark);
      await settings.setLanguage(AppLanguage.en);
      await settings.setUseStoreFx(true);
      await settings.setGoogleRegionsVersion('2025/01');
      expect(store.data.appearance, Appearance.dark);
      expect(store.data.language, AppLanguage.en);
      expect(store.data.useStoreFx, isTrue);
      expect(store.data.googleRegionsVersion, '2025/01');
      expect(store.data.appleVendorNumber, '123');
    });

    test('el modo consulta se guarda, y si no se puede vuelve a como estaba',
        () async {
      final settings = c.read(settingsStoreProvider);
      await settings.setViewOnly(true);
      expect(store.data.viewOnly, isTrue);
      expect(LocalData.fromJson(store.data.toJson()).viewOnly, isTrue);
      expect(LocalData.fromJson(const {}).viewOnly, isFalse);
      // Recordar la app abierta o un acceso a informes no lo desactiva.
      expect(store.data.withSelection('a', null).viewOnly, isTrue);
      expect(store.data.withReportAccess().viewOnly, isTrue);
      expect(c.read(viewOnlyProvider), isTrue);
      store.fail = true;
      await expectLater(settings.setViewOnly(false), throwsStateError);
      expect(c.read(viewOnlyProvider), isTrue);
    });

    test('si no se guarda, el servidor MCP vuelve a como estaba', () async {
      final settings = c.read(settingsStoreProvider);
      store.fail = true;
      await expectLater(settings.setMcpServerEnabled(true), throwsStateError);
      expect(c.read(localDataProvider).value?.mcpServerEnabled, isFalse);
    });
  });

  group('tablas', () {
    test('crear, guardar valores, poner por defecto y borrar', () async {
      final tables = c.read(rateTablesProvider);
      final now = DateTime.utc(2026, 12, 12);
      await tables.create(
          id: 't1',
          name: 'Mía',
          plr: const {'ES': 0.8},
          fx: const {},
          now: now);
      expect(store.data.rateTable('t1')?.name, 'Mía');

      final saved = await tables.saveDetails('t1',
          name: '',
          source: 'BM',
          plr: const {'ES': 0.7},
          fx: const {},
          now: now);
      // Un nombre vacío deja el que había.
      expect(saved?.name, 'Mía');
      expect(saved?.source, 'BM');
      expect(store.data.ratesFor('t1').plr['ES'], 0.7);

      await tables.setDefault('t1');
      expect(store.data.defaultRateTableId, 't1');
      // La de por defecto no se borra, y lo guardado sigue igual.
      await expectLater(tables.delete('t1'), throwsStateError);
      expect(store.data.rateTable('t1'), isNotNull);
    });

    test('si no se guarda, la tabla nueva no queda a la vista', () async {
      final tables = c.read(rateTablesProvider);
      store.fail = true;
      await expectLater(
          tables.create(
              id: 't1',
              name: 'Mía',
              plr: const {},
              fx: const {},
              now: DateTime.utc(2026)),
          throwsStateError);
      expect(c.read(localDataProvider).value?.rateTable('t1'), isNull);
    });
  });

  group('resumen', () {
    const a = LinkedApp(id: 'a', name: 'A', appleAppId: '1');
    final fresh = AppOverview(
        appId: 'a',
        apple: const StoreOverview.notLinked(Store.apple),
        google: const StoreOverview.notLinked(Store.google),
        refreshedAt: DateTime.utc(2026, 12, 12));

    test('guarda las cifras de la app', () async {
      await c.read(appCatalogProvider).save(a);
      await c.read(overviewSnapshotsProvider).keep(a, fresh);
      expect(store.data.overviews.keys, ['a']);
    });

    test('no las guarda si la app se enlazó a otra ficha mientras tanto',
        () async {
      await c.read(appCatalogProvider).save(a.copyWith(appleAppId: '2'));
      await c.read(overviewSnapshotsProvider).keep(a, fresh);
      expect(store.data.overviews, isEmpty);
    });
  });
}
