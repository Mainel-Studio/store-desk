import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

/// Guardado lento que cuenta cuántos van a la vez.
class _SlowStore extends _MemoryStore {
  _SlowStore(super.data);
  int _running = 0;
  int maxConcurrent = 0;
  @override
  Future<void> save(LocalData d) async {
    _running++;
    if (_running > maxConcurrent) maxConcurrent = _running;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    data = d;
    _running--;
  }
}

const _a = LinkedApp(id: 'a', name: 'Orbit Notes');
const _b = LinkedApp(id: 'b', name: 'Pixel Garden');

void main() {
  group('LocalData · selección recordada', () {
    test('ida y vuelta por JSON', () {
      const d = LocalData(
          apps: [_a, _b], lastAppId: 'b', lastProductKey: 'google:iap:x:buy');
      final back = LocalData.fromJson(
          jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);
      expect(back.lastAppId, 'b');
      expect(back.lastProductKey, 'google:iap:x:buy');
    });

    test('un JSON antiguo sin los campos carga sin selección', () {
      final back = LocalData.fromJson({'version': 1});
      expect(back.lastAppId, isNull);
      expect(back.lastProductKey, isNull);
    });

    test('copyWith la conserva y withSelection la cambia u olvida', () {
      const d = LocalData(lastAppId: 'b', lastProductKey: 'k');
      final c = d.copyWith(useStoreFx: false);
      expect((c.lastAppId, c.lastProductKey), ('b', 'k'));
      final cleared = c.withSelection(null, null);
      expect((cleared.lastAppId, cleared.lastProductKey), (null, null));
      expect(cleared.useStoreFx, isFalse);
    });
  });

  group('providers · restaurar al abrir', () {
    Future<ProviderContainer> open(LocalData d) async {
      final c = ProviderContainer(overrides: [
        localStoreProvider.overrideWithValue(_MemoryStore(d)),
      ]);
      addTearDown(c.dispose);
      await c.read(localDataProvider.future);
      return c;
    }

    test('al abrir vuelven la última app y el último producto', () async {
      final c = await open(const LocalData(
          apps: [_a, _b], lastAppId: 'b', lastProductKey: 'apple:iap:1'));
      expect(c.read(selectedAppProvider)?.id, 'b');
      expect(c.read(currentProductKeyProvider), 'apple:iap:1');
    });

    test('CA-15: la app recordada ya no existe → lista de apps', () async {
      final c = await open(const LocalData(apps: [_a, _b], lastAppId: 'zz'));
      expect(c.read(selectedAppProvider), isNull);
    });

    test('sin app recordada → lista de apps', () async {
      final c = await open(const LocalData(apps: [_a, _b]));
      expect(c.read(selectedAppProvider), isNull);
    });

    test('volver a la lista olvida la app y no reabre la recordada', () async {
      final c = await open(const LocalData(
          apps: [_a, _b], lastAppId: 'b', lastProductKey: 'apple:iap:1'));
      c.read(selectedAppIdProvider.notifier).state = null;
      await c.read(localDataProvider.notifier).rememberSelection(null, null);
      expect(c.read(selectedAppProvider), isNull);
      expect(c.read(currentProductKeyProvider), isNull);
    });

    test('al cambiar de app en la sesión no se arrastra el producto viejo',
        () async {
      final c = await open(const LocalData(
          apps: [_a, _b], lastAppId: 'b', lastProductKey: 'apple:iap:1'));
      c.read(selectedAppIdProvider.notifier).state = 'a';
      expect(c.read(selectedAppProvider)?.id, 'a');
      expect(c.read(currentProductKeyProvider), isNull);
    });

    test('guardados seguidos no se pisan: queda el último', () async {
      final store = _SlowStore(const LocalData(apps: [_a, _b]));
      final c = ProviderContainer(
          overrides: [localStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      await c.read(localDataProvider.future);
      final n = c.read(localDataProvider.notifier);
      await Future.wait([
        n.rememberSelection('a', 'k1'),
        n.rememberSelection('b', 'k2'),
      ]);
      expect(store.maxConcurrent, 1);
      expect((store.data.lastAppId, store.data.lastProductKey), ('b', 'k2'));
    });

    test('rememberSelection guarda en el registro local', () async {
      final store = _MemoryStore(const LocalData(apps: [_a, _b]));
      final c = ProviderContainer(
          overrides: [localStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      await c.read(localDataProvider.future);
      await c.read(localDataProvider.notifier).rememberSelection('a', 'k');
      expect((store.data.lastAppId, store.data.lastProductKey), ('a', 'k'));
    });
  });
}
