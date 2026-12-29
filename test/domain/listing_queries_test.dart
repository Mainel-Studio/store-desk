import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/local_repositories.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

class _Asc extends AscClient {
  _Asc({this.error, this.gate})
      : super(const AppleCredentials('i', 'k', 'pem'));
  final Object? error;

  /// Si hay, la lectura no termina hasta que se complete.
  final Completer<void>? gate;
  String? lastId;
  String? lastPlatform;
  bool started = false;
  @override
  Future<AppleListingSnapshot> readListing(String appId,
      {String? platform}) async {
    started = true;
    lastId = appId;
    lastPlatform = platform;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await gate?.future;
    if (error != null) throw error!;
    return AppleListingSnapshot(platform: platform ?? 'IOS');
  }
}

class _Play extends PlayClient {
  _Play({this.error, this.gate})
      : super(const GoogleCredentials('s', 'pem', 'https://o.test'));
  final Object? error;

  /// Si hay, la lectura no termina hasta que se complete.
  final Completer<void>? gate;
  String? lastPkg;
  @override
  Future<GoogleListingSnapshot> readListings(String packageName) async {
    lastPkg = packageName;
    await gate?.future;
    if (error != null) throw error!;
    return GoogleListingSnapshot(defaultLanguage: 'es-ES');
  }
}

class _Store extends LocalStore {
  _Store(this.data, {this.saveError});
  LocalData data;
  final Object? saveError;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {
    if (saveError != null) throw saveError!;
    data = d;
  }
}

LinkedApp _app(
        {String id = 'a1', String? apple = '111', String? pkg = 'com.x'}) =>
    LinkedApp(id: id, name: 'X', appleAppId: apple, googlePackage: pkg);

void main() {
  final at = DateTime.utc(2026, 1, 2, 3);

  test('reads both linked stores', () async {
    final asc = _Asc();
    final play = _Play();
    final r = await loadListingSnapshots(_app(),
        asc: asc, play: play, applePlatform: 'MAC_OS', now: () => at);
    expect(r.apple?.platform, 'MAC_OS');
    expect(r.google?.defaultLanguage, 'es-ES');
    expect(r.appleError, isNull);
    expect(r.googleError, isNull);
    expect(r.googleReadAt, at);
    expect(asc.lastId, '111');
    expect(asc.lastPlatform, 'MAC_OS');
    expect(play.lastPkg, 'com.x');
  });

  test('Apple failure keeps the Google result', () async {
    final err = ApiException(500, 'boom');
    final r = await loadListingSnapshots(_app(),
        asc: _Asc(error: err), play: _Play(), now: () => at);
    expect(r.apple, isNull);
    expect(identical(r.appleError, err), isTrue);
    expect(r.google, isNotNull);
    expect(r.googleError, isNull);
  });

  test('Google failure keeps the Apple result', () async {
    final err = ApiException(403, 'no');
    final r = await loadListingSnapshots(_app(),
        asc: _Asc(), play: _Play(error: err), now: () => at);
    expect(r.apple, isNotNull);
    expect(r.appleError, isNull);
    expect(r.google, isNull);
    expect(identical(r.googleError, err), isTrue);
    expect(r.googleReadAt, isNull);
  });

  test('unlinked store or missing client gives null without error', () async {
    final r1 = await loadListingSnapshots(_app(apple: null),
        asc: _Asc(), play: _Play());
    expect(r1.apple, isNull);
    expect(r1.appleError, isNull);
    expect(r1.google, isNotNull);
    final r2 = await loadListingSnapshots(_app(), asc: _Asc(), play: null);
    expect(r2.apple, isNotNull);
    expect(r2.google, isNull);
    expect(r2.googleError, isNull);
    final r3 = await loadListingSnapshots(_app(pkg: null), asc: null);
    expect(r3.apple, isNull);
    expect(r3.appleError, isNull);
    expect(r3.google, isNull);
  });

  test('stores are read in parallel', () async {
    final appleGate = Completer<void>();
    final googleGate = Completer<void>();
    final asc = _Asc(gate: appleGate);
    final play = _Play(gate: googleGate);
    final done = loadListingSnapshots(_app(), asc: asc, play: play);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      // Cada lectura ha empezado mientras la otra sigue pendiente.
      expect(appleGate.isCompleted, isFalse);
      expect(googleGate.isCompleted, isFalse);
      expect(asc.started, isTrue);
      expect(play.lastPkg, 'com.x');
    } finally {
      appleGate.complete();
      googleGate.complete();
    }
    final r = await done;
    expect(r.apple, isNotNull);
    expect(r.google, isNotNull);
  });

  test('successful Google read produces the cache entry', () {
    final s = GoogleListingSnapshot(defaultLanguage: 'es-ES');
    final d = withGoogleListingCache(
        const LocalData(), 'a1', s, DateTime.utc(2026, 5, 6));
    expect(d.googleListingCache['a1']?.snapshot, same(s));
    expect(d.googleListingCache['a1']?.readAt, DateTime.utc(2026, 5, 6));
  });

  test('cache keeps other apps and replaces the same app', () {
    final old = CachedGoogleListing(
        snapshot: GoogleListingSnapshot(defaultLanguage: 'en-US'),
        readAt: DateTime.utc(2020));
    final other = CachedGoogleListing(
        snapshot: GoogleListingSnapshot(), readAt: DateTime.utc(2021));
    final base = LocalData(googleListingCache: {'a1': old, 'b': other});
    final s = GoogleListingSnapshot(defaultLanguage: 'es-ES');
    final d = withGoogleListingCache(base, 'a1', s, DateTime.utc(2026));
    expect(d.googleListingCache['a1']?.snapshot, same(s));
    expect(d.googleListingCache['b'], same(other));
    expect(base.googleListingCache['a1'], same(old));
  });

  group('listing providers', () {
    ProviderContainer container(_Store store, {_Play? play, _Asc? asc}) {
      final c = ProviderContainer(overrides: [
        localStoreProvider.overrideWithValue(store),
        ascClientProvider.overrideWithValue(asc ?? _Asc()),
        playClientProvider.overrideWithValue(play ?? _Play()),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('successful Google read writes the cache', () async {
      final store = _Store(LocalData(apps: [_app()]));
      final c = container(store);
      c.listen(googleListingProvider('a1'), (_, __) {});
      final r = await c.read(googleListingProvider('a1').future);
      expect(r.google, isNotNull);
      expect(store.data.googleListingCache['a1']?.readAt, r.googleReadAt);
    });

    test('merging with another store reads only the store that was gained',
        () async {
      const apple = LinkedApp(id: 'a', name: 'A', appleAppId: '1');
      const google = LinkedApp(id: 'b', name: 'B', googlePackage: 'com.b');
      final store = _Store(LocalData(apps: const [apple, google]));
      final asc = _Asc();
      final play = _Play();
      final c = container(store, play: play, asc: asc);
      c.listen(googleListingProvider('a'), (_, __) {});
      c.listen(appleListingProvider(('a', null)), (_, __) {});
      expect((await c.read(googleListingProvider('a').future)).google, isNull);
      await c.read(appleListingProvider(('a', null)).future);
      expect(play.lastPkg, isNull);
      asc.started = false;

      await c.read(appCatalogProvider).merge(apple, google);
      final r = await c.read(googleListingProvider('a').future);
      expect(r.google, isNotNull);
      expect(play.lastPkg, 'com.b');
      await c.read(appleListingProvider(('a', null)).future);
      expect(asc.started, isFalse);
    });

    test('failed Google read leaves the cache untouched', () async {
      final cached = CachedGoogleListing(
          snapshot: GoogleListingSnapshot(defaultLanguage: 'en-US'),
          readAt: DateTime.utc(2020));
      final store =
          _Store(LocalData(apps: [_app()], googleListingCache: {'a1': cached}));
      final c = container(store, play: _Play(error: ApiException(500, 'x')));
      c.listen(googleListingProvider('a1'), (_, __) {});
      final r = await c.read(googleListingProvider('a1').future);
      expect(r.googleError, isA<ApiException>());
      expect(store.data.googleListingCache['a1'], same(cached));
    });

    test('cache save failure keeps both reads and reports the error', () async {
      final boom = FileSystemException('disk full');
      final store = _Store(LocalData(apps: [_app()]), saveError: boom);
      final c = container(store);
      c.listen(googleListingProvider('a1'), (_, __) {});
      final r = await c.read(googleListingProvider('a1').future);
      // Lo que antes se afirmaba sobre `apple` aquí lo cubre su propio
      // proveedor (abajo): Apple ya no pasa por la caché de Google.
      expect(r.google, isNotNull);
      expect(r.googleReadAt, isNotNull);
      expect(identical(r.cacheError, boom), isTrue);
    });

    test('cache save failure leaves no cache entry in memory', () async {
      final store = _Store(LocalData(apps: [_app()]),
          saveError: FileSystemException('disk full'));
      final c = container(store);
      c.listen(googleListingProvider('a1'), (_, __) {});
      final r = await c.read(googleListingProvider('a1').future);
      expect(r.cacheError, isA<FileSystemException>());
      final mem = c.read(localDataProvider).value;
      expect(mem, isNotNull);
      expect(mem!.googleListingCache.containsKey('a1'), isFalse);
    });

    test('an Error thrown while saving the cache propagates', () async {
      final store =
          _Store(LocalData(apps: [_app()]), saveError: StateError('bug'));
      final c = container(store);
      c.listen(googleListingProvider('a1'), (_, __) {});
      await expectLater(
          c.read(googleListingProvider('a1').future), throwsStateError);
    });

    test('successful save leaves cacheError empty', () async {
      final store = _Store(LocalData(apps: [_app()]));
      final c = container(store);
      c.listen(googleListingProvider('a1'), (_, __) {});
      final r = await c.read(googleListingProvider('a1').future);
      expect(r.cacheError, isNull);
    });

    test('reads and caches the app that matches appId', () async {
      final store = _Store(LocalData(apps: [
        _app(id: 'a0', apple: '000', pkg: 'com.first'),
        _app(id: 'a1', apple: '111', pkg: 'com.second'),
      ]));
      final asc = _Asc();
      final play = _Play();
      final c = container(store, play: play, asc: asc);
      c.listen(googleListingProvider('a1'), (_, __) {});
      c.listen(appleListingProvider(('a1', null)), (_, __) {});
      await c.read(googleListingProvider('a1').future);
      await c.read(appleListingProvider(('a1', null)).future);
      expect(asc.lastId, '111');
      expect(play.lastPkg, 'com.second');
      expect(store.data.googleListingCache.keys, ['a1']);
    });

    test('the key platform reaches the Apple read', () async {
      final store = _Store(LocalData(apps: [_app()]));
      final asc = _Asc();
      final c = container(store, asc: asc);
      c.listen(appleListingProvider(('a1', 'MAC_OS')), (_, __) {});
      final r = await c.read(appleListingProvider(('a1', 'MAC_OS')).future);
      expect(asc.lastPlatform, 'MAC_OS');
      expect(r.apple?.platform, 'MAC_OS');
    });

    test('unknown appId gives empty snapshots and no store call', () async {
      final store = _Store(LocalData(apps: [_app()]));
      final asc = _Asc();
      final play = _Play();
      final c = container(store, play: play, asc: asc);
      c.listen(googleListingProvider('nope'), (_, __) {});
      c.listen(appleListingProvider(('nope', null)), (_, __) {});
      final r = await c.read(googleListingProvider('nope').future);
      final ra = await c.read(appleListingProvider(('nope', null)).future);
      expect(ra.apple, isNull);
      expect(ra.appleError, isNull);
      expect(r.apple, isNull);
      expect(r.google, isNull);
      expect(r.appleError, isNull);
      expect(r.googleError, isNull);
      expect(r.cacheError, isNull);
      expect(asc.started, isFalse);
      expect(play.lastPkg, isNull);
      expect(store.data.googleListingCache, isEmpty);
    });

    test('Google read does not touch Apple and vice versa', () async {
      final store = _Store(LocalData(apps: [_app()]));
      final asc = _Asc();
      final play = _Play();
      final c = container(store, play: play, asc: asc);
      c.listen(appleListingProvider(('a1', 'MAC_OS')), (_, __) {});
      final r = await c.read(appleListingProvider(('a1', 'MAC_OS')).future);
      expect(r.apple?.platform, 'MAC_OS');
      expect(r.google, isNull);
      expect(play.lastPkg, isNull);
      expect(store.data.googleListingCache, isEmpty);
    });

    test('Apple read failure is reported on the Apple provider', () async {
      final store = _Store(LocalData(apps: [_app()]));
      final c = container(store, asc: _Asc(error: ApiException(403, 'no')));
      c.listen(appleListingProvider(('a1', null)), (_, __) {});
      final r = await c.read(appleListingProvider(('a1', null)).future);
      expect(r.apple, isNull);
      expect(r.appleError, isA<ApiException>());
    });

    test('Google is keyed by appId alone: no re-read per Apple platform',
        () async {
      final store = _Store(LocalData(apps: [_app()]));
      final play = _CountingPlay();
      final c = container(store, play: play);
      c.listen(googleListingProvider('a1'), (_, __) {});
      c.listen(appleListingProvider(('a1', null)), (_, __) {});
      await c.read(googleListingProvider('a1').future);
      c.listen(appleListingProvider(('a1', 'MAC_OS')), (_, __) {});
      await c.read(appleListingProvider(('a1', 'MAC_OS')).future);
      expect(play.reads, 1);
    });
  });
}

class _CountingPlay extends _Play {
  int reads = 0;
  @override
  Future<GoogleListingSnapshot> readListings(String packageName) {
    reads++;
    return super.readListings(packageName);
  }
}
