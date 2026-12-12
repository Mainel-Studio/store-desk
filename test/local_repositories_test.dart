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
}
