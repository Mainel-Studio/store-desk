import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/listing_queries.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/src/core/listing_text.dart';
import 'package:store_desk_core/src/core/models.dart';

class _Asc extends AscClient {
  _Asc({this.error}) : super(const AppleCredentials('i', 'k', 'pem'));
  final Object? error;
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
    if (error != null) throw error!;
    return AppleListingSnapshot(platform: platform ?? 'IOS');
  }
}

class _Play extends PlayClient {
  _Play({this.error, this.asc})
      : super(const GoogleCredentials('s', 'pem', 'https://o.test'));
  final Object? error;
  final _Asc? asc;
  String? lastPkg;
  bool? appleStartedBefore;
  @override
  Future<GoogleListingSnapshot> readListings(String packageName) async {
    lastPkg = packageName;
    appleStartedBefore = asc?.started;
    if (error != null) throw error!;
    return GoogleListingSnapshot(defaultLanguage: 'es-ES');
  }
}

class _Store extends LocalStore {
  _Store(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

LinkedApp _app({String? apple = '111', String? pkg = 'com.x'}) =>
    LinkedApp(id: 'a1', name: 'X', appleAppId: apple, googlePackage: pkg);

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
    final asc = _Asc();
    final play = _Play(asc: asc);
    await loadListingSnapshots(_app(), asc: asc, play: play);
    expect(play.appleStartedBefore, isTrue);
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

  group('listingSnapshotsProvider', () {
    ProviderContainer container(_Store store, {_Play? play}) {
      final c = ProviderContainer(overrides: [
        localStoreProvider.overrideWithValue(store),
        ascClientProvider.overrideWithValue(_Asc()),
        playClientProvider.overrideWithValue(play ?? _Play()),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('successful Google read writes the cache', () async {
      final store = _Store(LocalData(apps: [_app()]));
      final c = container(store);
      c.listen(listingSnapshotsProvider('a1'), (_, __) {});
      final r = await c.read(listingSnapshotsProvider('a1').future);
      expect(r.google, isNotNull);
      expect(store.data.googleListingCache['a1']?.readAt, r.googleReadAt);
    });

    test('failed Google read leaves the cache untouched', () async {
      final cached = CachedGoogleListing(
          snapshot: GoogleListingSnapshot(defaultLanguage: 'en-US'),
          readAt: DateTime.utc(2020));
      final store =
          _Store(LocalData(apps: [_app()], googleListingCache: {'a1': cached}));
      final c = container(store, play: _Play(error: ApiException(500, 'x')));
      c.listen(listingSnapshotsProvider('a1'), (_, __) {});
      final r = await c.read(listingSnapshotsProvider('a1').future);
      expect(r.googleError, isA<ApiException>());
      expect(store.data.googleListingCache['a1'], same(cached));
    });
  });
}
