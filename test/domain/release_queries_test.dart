import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Carga de versiones y caché de Google (gestion-de-versiones, fase 1).

class _Asc extends AscClient {
  _Asc({this.error}) : super(const AppleCredentials('i', 'k', 'pem'));
  final Object? error;
  String? lastId;
  @override
  Future<List<AppleStoreVersion>> listVersions(String appId) async {
    lastId = appId;
    if (error != null) throw error!;
    return const [
      AppleStoreVersion(id: 'v', platform: 'IOS', versionString: '1.0'),
      AppleStoreVersion(id: 'm', platform: 'MAC_OS', versionString: '1.0'),
      AppleStoreVersion(id: 'w', platform: 'IOS', versionString: '0.9'),
    ];
  }
}

class _Play extends PlayClient {
  _Play({this.error})
      : super(const GoogleCredentials('s', 'pem', 'https://o.test'));
  final Object? error;
  String? lastPkg;
  @override
  Future<GoogleTracksSnapshot> readTracks(String packageName) async {
    lastPkg = packageName;
    if (error != null) throw error!;
    return GoogleTracksSnapshot([
      GoogleTrackRelease(track: 'production', name: '1.0', status: 'completed'),
    ]);
  }
}

LinkedApp _app({String? apple = '111', String? pkg = 'com.x'}) =>
    LinkedApp(id: 'a1', name: 'X', appleAppId: apple, googlePackage: pkg);

CachedGoogleTracks _cache([int hour = 9]) => CachedGoogleTracks(
      snapshot: GoogleTracksSnapshot([
        GoogleTrackRelease(track: 'production', name: '1.0', status: 'draft'),
      ]),
      readAt: DateTime.utc(2026, 12, 10, hour),
    );

void main() {
  final at = DateTime.utc(2026, 12, 10, 9);

  test('lee las dos tiendas y la fecha de la lectura de Google', () async {
    final asc = _Asc();
    final play = _Play();
    final r =
        await loadReleaseSnapshots(_app(), asc: asc, play: play, now: () => at);
    expect(asc.lastId, '111');
    expect(play.lastPkg, 'com.x');
    expect(r.apple, hasLength(3));
    expect(r.applePlatforms, ['IOS', 'MAC_OS']);
    expect(r.google?.releases.single.name, '1.0');
    expect(r.googleReadAt, at);
  });

  test('un fallo de una tienda no tapa la otra y se guarda tal cual', () async {
    final boom = ApiException(403, 'sin permiso');
    final r = await loadReleaseSnapshots(_app(),
        asc: _Asc(error: boom), play: _Play(), now: () => at);
    expect(r.apple, isNull);
    expect(r.appleError, same(boom));
    expect(r.google, isNotNull);

    final g = await loadReleaseSnapshots(_app(),
        asc: _Asc(), play: _Play(error: boom), now: () => at);
    expect(g.apple, isNotNull);
    expect(g.googleError, same(boom));
    expect(g.googleReadAt, isNull, reason: 'sin lectura no hay fecha');
  });

  test('sin vincular o sin cliente: null y sin error, sin llamar', () async {
    final play = _Play();
    final r = await loadReleaseSnapshots(_app(apple: null, pkg: ''),
        asc: _Asc(), play: play);
    expect(r.apple, isNull);
    expect(r.google, isNull);
    expect(r.appleError, isNull);
    expect(r.googleError, isNull);
    expect(play.lastPkg, isNull);
    final none = await loadReleaseSnapshots(_app());
    expect(none.apple, isNull);
    expect(none.google, isNull);
  });

  group('caché de pistas en LocalData', () {
    test('se guarda, sobrevive al JSON y un archivo viejo carga sin ella', () {
      final d = withGoogleTracksCache(
          const LocalData(apps: [
            LinkedApp(id: 'a1', name: 'A'),
          ]),
          'a1',
          _cache().snapshot,
          _cache().readAt);
      final back = LocalData.fromJson(d.toJson());
      expect(back.googleTracksCache['a1']!.readAt, _cache().readAt);
      expect(back.googleTracksCache['a1']!.snapshot.toJson(),
          _cache().snapshot.toJson());
      final old = const LocalData().toJson();
      expect(old.containsKey('googleTracksCache'), isFalse);
      expect(LocalData.fromJson(old).googleTracksCache, isEmpty);
    });

    test('quitar la app quita su caché', () {
      final d = LocalData(
        apps: const [LinkedApp(id: 'a1', name: 'A')],
        googleTracksCache: {'a1': _cache()},
      ).deleteApp('a1');
      expect(d.googleTracksCache, isEmpty);
    });

    test('unir: la caché de la que queda gana; si no tiene, pasa la otra', () {
      final moved = LocalData(
        googleTracksCache: {'g1': _cache(8)},
      ).mergeListingData('a1', 'g1');
      expect(moved.googleTracksCache.keys, ['a1']);
      expect(moved.googleTracksCache['a1']!.readAt.hour, 8);

      final kept = LocalData(
        googleTracksCache: {'a1': _cache(7), 'g1': _cache(8)},
      ).mergeListingData('a1', 'g1');
      expect(kept.googleTracksCache.keys, ['a1']);
      expect(kept.googleTracksCache['a1']!.readAt.hour, 7);
    });

    test('separar: la caché de Google pasa a la app nueva', () {
      final d = LocalData(
        googleTracksCache: {'a1': _cache()},
      ).splitListingData('a1', 'n1');
      expect(d.googleTracksCache.keys, ['n1']);
    });

    test('cambiar la selección o los accesos conserva la caché', () {
      final d = LocalData(googleTracksCache: {'a1': _cache()});
      expect(d.withSelection('a1', null).googleTracksCache.keys, ['a1']);
      expect(d.withReportAccess(appleVendorNumber: '1').googleTracksCache.keys,
          ['a1']);
    });
  });
}
