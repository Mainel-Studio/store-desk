import '../core/listing_text.dart';
import '../core/local_data.dart';
import '../core/models.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';

/// Lectura de las fichas de una app. Un fallo de una tienda se guarda en su
/// campo `*Error` y no tapa la otra (CA-1).
class ListingSnapshots {
  const ListingSnapshots({
    this.apple,
    this.appleError,
    this.google,
    this.googleError,
    this.googleReadAt,
    this.cacheError,
  });

  final AppleListingSnapshot? apple;
  final Object? appleError;
  final GoogleListingSnapshot? google;
  final Object? googleError;
  final DateTime? googleReadAt;

  /// No se pudo guardar la lectura de Google en la caché. Las lecturas siguen
  /// siendo válidas; la pantalla puede avisar.
  final Object? cacheError;
}

/// Lee las tiendas vinculadas a la vez. Una tienda sin vincular o sin cliente
/// da null sin error; un fallo se guarda tal cual, sin sustituirlo.
Future<ListingSnapshots> loadListingSnapshots(
  LinkedApp app, {
  AscClient? asc,
  PlayClient? play,
  String? applePlatform,
  DateTime Function()? now,
}) async {
  final appleId = app.appleAppId;
  final pkg = app.googlePackage;
  final appleRead = (asc == null || appleId == null)
      ? Future<AppleListingSnapshot?>.value(null)
      : asc.readListing(appleId, platform: applePlatform);
  final googleRead = (play == null || pkg == null)
      ? Future<GoogleListingSnapshot?>.value(null)
      : play.readListings(pkg);

  AppleListingSnapshot? apple;
  Object? appleError;
  GoogleListingSnapshot? google;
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
  return ListingSnapshots(
    apple: apple,
    appleError: appleError,
    google: google,
    googleError: googleError,
    googleReadAt: googleReadAt,
  );
}

/// Guarda la lectura de Google de [appId]; las demás apps no cambian.
LocalData withGoogleListingCache(
  LocalData d,
  String appId,
  GoogleListingSnapshot s,
  DateTime readAt,
) =>
    d.copyWith(googleListingCache: {
      ...d.googleListingCache,
      appId: CachedGoogleListing(snapshot: s, readAt: readAt),
    });
