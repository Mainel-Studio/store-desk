import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/local_repositories.dart';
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

/// Llavero lento: las claves llegan cuando la prueba completa [gate].
class _SlowCredentials extends CredentialsNotifier {
  _SlowCredentials(this.gate);
  final Completer<void> gate;
  @override
  Future<Credentials> build() async {
    await gate.future;
    return const Credentials();
  }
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
  final previousSeen = <AppOverview?>[];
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
    previousSeen.add(previous);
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

  // Ronda 2 de T007: un refresco forzado durante otro no se pierde.
  test('forzar durante un refresco lo repite al acabar', () async {
    c = container(const LocalData(apps: apps));
    await c.read(overviewProvider('a').future);
    await settle();
    expect(refresher.calls, ['a']);
    await c.read(overviewProvider('a').notifier).refresh(force: true);
    expect(refresher.calls, ['a']);
    refresher.complete('a', 1);
    await settle();
    await settle();
    expect(refresher.calls, ['a', 'a']);
    refresher.complete('a', 2);
    await settle();
    await settle();
    expect(refresher.calls, ['a', 'a']);
    expect(_downloads(c.read(overviewProvider('a')).value), 2);
    expect(c.read(overviewRefreshingProvider('a')), isFalse);
  });

  test('sin forzar durante un refresco no se repite', () async {
    c = container(const LocalData(apps: apps));
    await c.read(overviewProvider('a').future);
    await settle();
    await c.read(overviewProvider('a').notifier).refresh();
    refresher.complete('a', 1);
    await settle();
    await settle();
    expect(refresher.calls, ['a']);
  });

  // Cierre F1: separar o unir apps reescribe la foto guardada; lo que se ve
  // la sigue sin esperar al siguiente refresco.
  test('si la foto guardada cambia (separar o unir), se ve la nueva', () async {
    c = container(LocalData(apps: apps, overviews: {'a': _shot('a', 5, _now)}));
    await c.read(overviewProvider('a').future);
    await settle();
    expect(refresher.calls, isEmpty);
    await c.read(localDataProvider.notifier).mutate((d) =>
        d.copyWith(overviews: {...d.overviews, 'a': _shot('a', 6, _now)}));
    await settle();
    expect(_downloads(c.read(overviewProvider('a')).value), 6);
    expect(refresher.calls, isEmpty);
  });

  // Cierre F-V3: el refresco recibe la foto guardada para marcar como
  // antiguo el último valor bueno (CA-10).
  test('el refresco recibe la foto guardada como anterior', () async {
    c = container(LocalData(apps: apps, overviews: {
      'a': _shot('a', 7, _now.subtract(const Duration(hours: 3)))
    }));
    await c.read(overviewProvider('a').future);
    await settle();
    expect(refresher.calls, ['a']);
    expect(_downloads(refresher.previousSeen.single), 7);
  });

  // Cierre F-V9: sin esperar al llavero, la tienda parecería no enlazada y
  // esa foto pisaría la buena.
  test('el refresco espera a las claves del llavero', () async {
    final store = _MemoryStore(LocalData(apps: apps, overviews: {
      'a': _shot('a', 7, _now.subtract(const Duration(hours: 3)))
    }));
    refresher = _Refresher();
    final keychain = Completer<void>();
    final slow = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      credentialsProvider.overrideWith(() => _SlowCredentials(keychain)),
      overviewRefresherProvider.overrideWithValue(refresher.call),
      overviewClockProvider.overrideWithValue(() => _now),
    ]);
    addTearDown(slow.dispose);
    await slow.read(overviewProvider('a').future);
    await settle();
    await settle();
    expect(refresher.calls, isEmpty);
    keychain.complete();
    await settle();
    await settle();
    expect(refresher.calls, ['a']);
  });

  // Cierre r2 C1: un refresco que empezó antes de separar la app no pisa
  // la foto separada con la forma antigua.
  test('un refresco empezado antes de cambiar las tiendas de la app se tira',
      () async {
    c = container(const LocalData(apps: apps));
    await c.read(overviewProvider('a').future);
    await settle();
    expect(refresher.calls, ['a']);
    await c.read(localDataProvider.notifier).mutate((d) => d.copyWith(apps: [
          const LinkedApp(id: 'a', name: 'A', appleAppId: '9'),
          apps[1],
        ]));
    refresher.complete('a', 5);
    await settle();
    await settle();
    expect(c.read(overviewProvider('a')).value, isNull);
    expect(store.data.overviews['a'], isNull);
  });

  group('unir con otra tienda', () {
    const google = LinkedApp(id: 'g', name: 'G', googlePackage: 'com.g');
    final appleOnly = AppOverview(
        appId: 'a',
        apple: _store(Store.apple, 5),
        google: const StoreOverview.notLinked(Store.google),
        refreshedAt: _now);

    test('refresca solo, aunque la foto sea reciente', () async {
      c = container(
          LocalData(apps: [apps[0], google], overviews: {'a': appleOnly}));
      await c.read(overviewProvider('a').future);
      await settle();
      expect(refresher.calls, isEmpty);
      await c.read(appCatalogProvider).merge(apps[0], google);
      await settle();
      await settle();
      expect(refresher.calls, ['a']);
      refresher.complete('a', 9);
      await settle();
      await settle();
      expect(c.read(overviewProvider('a')).value!.google.linked, isTrue);
      expect(refresher.calls, ['a']);
    });

    test('durante un refresco: se tira y se pide otro', () async {
      c = container(LocalData(apps: [apps[0], google]));
      await c.read(overviewProvider('a').future);
      await settle();
      expect(refresher.calls, ['a']);
      await c.read(appCatalogProvider).merge(apps[0], google);
      await settle();
      refresher.complete('a', 1);
      await settle();
      await settle();
      expect(refresher.calls, ['a', 'a']);
      refresher.complete('a', 2);
      await settle();
      await settle();
      expect(_downloads(c.read(overviewProvider('a')).value), 2);
      expect(refresher.calls, ['a', 'a']);
      expect(c.read(overviewRefreshingProvider('a')), isFalse);
    });

    test('separar no pide nada', () async {
      final both = apps[0].copyWith(googlePackage: 'com.g');
      c = container(
          LocalData(apps: [both], overviews: {'a': _shot('a', 5, _now)}));
      await c.read(overviewProvider('a').future);
      await settle();
      await c.read(appCatalogProvider).split('a', 'n', Store.google);
      await settle();
      await settle();
      expect(refresher.calls, isEmpty);
    });
  });

  test('si la foto guardada desaparece, se sigue viendo la última', () async {
    c = container(LocalData(apps: apps, overviews: {'a': _shot('a', 5, _now)}));
    await c.read(overviewProvider('a').future);
    await settle();
    await c
        .read(localDataProvider.notifier)
        .mutate((d) => d.copyWith(overviews: const {}));
    await settle();
    expect(_downloads(c.read(overviewProvider('a')).value), 5);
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

  // Ronda 2 de T006.
  test('F2 si el refresco falla: foto previa, sin progreso y con el fallo',
      () async {
    c = container(LocalData(apps: apps, overviews: {
      'a': _shot('a', 7, _now.subtract(const Duration(hours: 2)))
    }));
    await c.read(overviewProvider('a').future);
    await settle();
    refresher.pending.remove('a')!.completeError(StateError('keychain'));
    await settle();
    await settle();
    expect(c.read(overviewRefreshingProvider('a')), isFalse);
    expect(c.read(overviewRefreshErrorProvider('a')), isA<StateError>());
    expect(_downloads(c.read(overviewProvider('a')).value), 7);
    // Un refresco bueno borra el fallo.
    final again = c.read(overviewProvider('a').notifier).refresh(force: true);
    await settle();
    refresher.complete('a', 8);
    await again;
    expect(c.read(overviewRefreshErrorProvider('a')), isNull);
  });

  test('F3 cerrar antes del refresco no deja temporizadores ni errores',
      () async {
    final local = container(const LocalData(apps: apps));
    await local.read(overviewProvider('a').future);
    local.dispose();
    await settle();
    expect(refresher.calls, isEmpty);
  });

  test('F3 cerrar a mitad de refresco no rompe nada', () async {
    final local = container(const LocalData(apps: apps));
    await local.read(overviewProvider('a').future);
    await settle();
    expect(refresher.calls, ['a']);
    local.dispose();
    refresher.complete('a', 3);
    await settle();
    await settle();
    expect(store.data.overviews, isEmpty);
  });

  test('F4 app borrada a mitad de refresco: no se enseña', () async {
    c = container(const LocalData(apps: apps));
    await c.read(overviewProvider('a').future);
    await settle();
    await c.read(localDataProvider.notifier).deleteApp('a');
    refresher.complete('a', 5);
    await settle();
    await settle();
    expect(c.read(overviewProvider('a')).value, isNull);
  });

  test('F5 dos refrescos a la vez, acabados en orden cruzado', () async {
    c = container(const LocalData(apps: apps));
    await c.read(overviewProvider('a').future);
    await c.read(overviewProvider('b').future);
    await settle();
    expect(refresher.calls, ['a', 'b']);
    expect(c.read(overviewRefreshingProvider('a')), isTrue);
    expect(c.read(overviewRefreshingProvider('b')), isTrue);
    refresher.complete('b', 22);
    await settle();
    await settle();
    expect(c.read(overviewRefreshingProvider('a')), isTrue);
    expect(c.read(overviewRefreshingProvider('b')), isFalse);
    refresher.complete('a', 11);
    await settle();
    await settle();
    expect(_downloads(c.read(overviewProvider('a')).value), 11);
    expect(_downloads(c.read(overviewProvider('b')).value), 22);
    expect(_downloads(store.data.overviews['a']), 11);
    expect(_downloads(store.data.overviews['b']), 22);
  });

  test('F1 abrir de nuevo con la foto ya antigua refresca', () async {
    var clock = _now;
    store = _MemoryStore(
        LocalData(apps: apps, overviews: {'a': _shot('a', 1, _now)}));
    refresher = _Refresher();
    c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      credentialsProvider.overrideWith(_NoCredentials.new),
      overviewRefresherProvider.overrideWithValue(refresher.call),
      overviewClockProvider.overrideWithValue(() => clock),
    ]);
    addTearDown(c.dispose);
    await c.read(overviewProvider('a').future);
    await settle();
    expect(refresher.calls, isEmpty);
    clock = _now.add(const Duration(minutes: 61));
    // Lo que hace la página al abrirse.
    await Future.wait([
      c.read(overviewProvider('a').notifier).refresh(),
      Future(() => refresher.complete('a', 2)),
    ]);
    expect(refresher.calls, ['a']);
  });
}
