import '../core/local_data.dart';
import '../core/models.dart';
import '../core/releases.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';

/// Lectura de las versiones de una app (gestion-de-versiones, fase 1). Un
/// fallo de una tienda se guarda en su campo `*Error` y no tapa la otra.
class ReleaseSnapshots {
  const ReleaseSnapshots({
    this.apple,
    this.appleError,
    this.google,
    this.googleError,
    this.googleReadAt,
    this.cacheError,
  });

  final List<AppleStoreVersion>? apple;
  final Object? appleError;
  final GoogleTracksSnapshot? google;
  final Object? googleError;
  final DateTime? googleReadAt;

  /// No se pudo guardar la lectura de Google en la caché. Las lecturas siguen
  /// siendo válidas; la pantalla avisa.
  final Object? cacheError;

  /// Plataformas de App Store con alguna versión, en orden de aparición.
  List<String> get applePlatforms => [
        for (final p in {for (final v in apple ?? const []) v.platform}) p,
      ];
}

/// Lee las dos tiendas a la vez. Una tienda sin vincular o sin cliente da
/// null sin error; un fallo se guarda tal cual, sin sustituirlo.
Future<ReleaseSnapshots> loadReleaseSnapshots(
  LinkedApp app, {
  AscClient? asc,
  PlayClient? play,
  DateTime Function()? now,
}) async {
  final appleId = app.appleAppId;
  final pkg = app.googlePackage;
  final appleRead = (asc == null || appleId == null)
      ? Future<List<AppleStoreVersion>?>.value(null)
      : asc.listVersions(appleId);
  final googleRead = (play == null || pkg == null || pkg.isEmpty)
      ? Future<GoogleTracksSnapshot?>.value(null)
      : play.readTracks(pkg);

  List<AppleStoreVersion>? apple;
  Object? appleError;
  GoogleTracksSnapshot? google;
  Object? googleError;
  DateTime? googleReadAt;
  await Future.wait([
    appleRead.then<void>((v) => apple = v,
        onError: (Object e) => appleError = e),
    googleRead.then<void>((v) {
      google = v;
      if (v != null) googleReadAt = (now ?? DateTime.now)().toUtc();
    }, onError: (Object e) => googleError = e),
  ]);
  return ReleaseSnapshots(
    apple: apple,
    appleError: appleError,
    google: google,
    googleError: googleError,
    googleReadAt: googleReadAt,
  );
}

/// Guarda la lectura de pistas de Google de [appId]; las demás apps no
/// cambian.
LocalData withGoogleTracksCache(
  LocalData d,
  String appId,
  GoogleTracksSnapshot s,
  DateTime readAt,
) =>
    d.copyWith(googleTracksCache: {
      ...d.googleTracksCache,
      appId: CachedGoogleTracks(snapshot: s, readAt: readAt),
    });
