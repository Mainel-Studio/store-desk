import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/providers.dart';

// Provider del Resumen: foto al instante, refresco por antigüedad o a mano,
// guardado y aislamiento por app (CA-2, CA-3, CA-13, CA-14, CA-15).

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  int saves = 0;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {
    data = d;
    saves++;
  }
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

final _now = DateTime.utc(2026, 12, 3, 10);

StoreOverview _store(Store s, int downloads) => StoreOverview(
      store: s,
      linked: true,
      published: const Value(true),
      downloads: Value(downloads),
      revenue: const Value(Revenue(usd: 1, unconverted: {})),
      rating: const Value(Rating(average: 4, count: 3)),
      dataUntil: DateTime.utc(2026, 12, 2),
    );

AppOverview _shot(String id, int downloads, DateTime at) => AppOverview(
      appId: id,
      apple: _store(Store.apple, downloads),
      google: _store(Store.google, downloads),
      refreshedAt: at,
    );

int _downloads(AppOverview? o) => (o!.apple.downloads as Value<int>).value;

/// Refresco falso: cada llamada espera a su Completer.
class _Refresher {
  final calls = <String>[];
  final pending = <String, Completer<AppOverview>>{};

  Future<AppOverview> call({
    required LinkedApp app,
    required LocalData data,
    required AscClient? asc,
    required PlayClient? play,
    required DateTime now,
    AppOverview? previous,
  }) {
    calls.add(app.id);
    return (pending[app.id] = Completer<AppOverview>()).future;
  }

  void complete(String id, int downloads) =>
      pending.remove(id)!.complete(_shot(id, downloads, _now));
}

void main() {
  const apps = [
    LinkedApp(id: 'a', name: 'A', appleAppId: '1'),
    LinkedApp(id: 'b', name: 'B', appleAppId: '2'),
  ];

  late _MemoryStore store;
  late _Refresher refresher;
  late ProviderContainer c;

  ProviderContainer container(LocalData data) {
    store = _MemoryStore(data);
    refresher = _Refresher();
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      credentialsProvider.overrideWith(_NoCredentials.new),
      overviewRefresherProvider.overrideWithValue(refresher.call),
      overviewClockProvider.overrideWithValue(() => _now),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('emite la foto guardada sin esperar a la red', () async {
    c = container(LocalData(apps: apps, overviews: {
      'a': _shot('a', 7, _now.subtract(const Duration(hours: 3)))
    }));
    final shot = await c.read(overviewProvider('a').future);
    expect(_downloads(shot), 7);
    // El refresco sigue pendiente y la foto ya está.
    await settle();
    expect(refresher.calls, ['a']);
    expect(c.read(overviewRefreshingProvider('a')), isTrue);
  });

  test('sin foto: null (cargando) y refresca', () async {
    c = container(const LocalData(apps: apps));
    expect(await c.read(overviewProvider('a').future), isNull);
    await settle();
    expect(refresher.calls, ['a']);
  });

  test('foto de 59 min: no refresca; de 61 min: sí', () async {
    c = container(LocalData(apps: apps, overviews: {
      'a': _shot('a', 1, _now.subtract(const Duration(minutes: 59))),
      'b': _shot('b', 1, _now.subtract(const Duration(minutes: 61))),
    }));
    await c.read(overviewProvider('a').future);
    await c.read(overviewProvider('b').future);
    await settle();
    expect(refresher.calls, ['b']);
  });

  test('manual refresca siempre, también con foto reciente', () async {
    c = container(LocalData(apps: apps, overviews: {'a': _shot('a', 1, _now)}));
    await c.read(overviewProvider('a').future);
    await settle();
    expect(refresher.calls, isEmpty);
    final done = c.read(overviewProvider('a').notifier).refresh(force: true);
    await settle();
    expect(refresher.calls, ['a']);
    expect(c.read(overviewRefreshingProvider('a')), isTrue);
    refresher.complete('a', 9);
    await done;
    expect(c.read(overviewRefreshingProvider('a')), isFalse);
    expect(_downloads(c.read(overviewProvider('a')).value), 9);
  });

  test('un refresco a la vez por app', () async {
    c = container(const LocalData(apps: apps));
    await c.read(overviewProvider('a').future);
    await settle();
    await c.read(overviewProvider('a').notifier).refresh(force: true);
    expect(refresher.calls, ['a']);
  });

  test('la foto nueva se guarda en los datos locales', () async {
    c = container(const LocalData(apps: apps));
    await c.read(overviewProvider('a').future);
    await settle();
    refresher.complete('a', 12);
    await settle();
    await settle();
    expect(_downloads(store.data.overviews['a']), 12);
    expect(_downloads(c.read(localDataProvider).value!.overviews['a']), 12);
  });

  test('la respuesta de la app A no llega a B', () async {
    c = container(LocalData(apps: apps, overviews: {
      'b': _shot('b', 2, _now),
    }));
    await c.read(overviewProvider('a').future);
    await c.read(overviewProvider('b').future);
    await settle();
    refresher.complete('a', 40);
    await settle();
    await settle();
    expect(_downloads(c.read(overviewProvider('b')).value), 2);
    expect(_downloads(store.data.overviews['b']), 2);
    expect(_downloads(store.data.overviews['a']), 40);
  });

  test('si la app se borró mientras se refrescaba, no se guarda', () async {
    c = container(const LocalData(apps: apps));
    await c.read(overviewProvider('a').future);
    await settle();
    await c.read(localDataProvider.notifier).deleteApp('a');
    refresher.complete('a', 5);
    await settle();
    await settle();
    expect(store.data.overviews.containsKey('a'), isFalse);
  });
}
