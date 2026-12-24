import '../core/game_services.dart';
import '../core/listing_text.dart';
import '../core/microsoft_reports.dart';
import '../core/releases.dart';

// Puertos de lectura de las tiendas, uno por capacidad. El dominio pide lo
// que necesita con estos contratos; los clientes de `data/` los cumplen y
// son solo transporte. Cada contrato es estrecho a propósito: quien lee
// versiones no recibe también cómo se escriben precios.

/// Lee las versiones de una app de App Store.
abstract interface class AppleReleaseReader {
  Future<List<AppleStoreVersion>> listVersions(String appId);
}

/// Lee las pistas y lanzamientos de una app de Google Play.
abstract interface class GoogleReleaseReader {
  Future<GoogleTracksSnapshot> readTracks(String packageName);
}

/// Lee los textos de la ficha de una app de App Store.
abstract interface class AppleListingReader {
  Future<AppleListingSnapshot> readListing(String appId, {String? platform});
}

/// Lee los textos de la ficha de una app de Google Play.
abstract interface class GoogleListingReader {
  Future<GoogleListingSnapshot> readListings(String packageName);
}

/// Lo que el Resumen y el histórico de cifras leen de App Store: estado de
/// las versiones, valoración e informes de ventas.
abstract interface class AppleReportsSource {
  Future<String?> appSku(String appId);
  Future<List<String?>> appVersionStates(String appId);
  Future<({double average, int count})?> lookupRating(String appId,
      {String country});
  Future<String?> salesSummary(String vendorNumber, DateTime day);
  Future<String?> portfolioSalesSummary(
      String vendorNumber, DateTime day, String frequency);
}

/// Lo que el Resumen y el histórico de cifras leen de Google Play: estado
/// de producción y los informes del bucket de la cuenta.
abstract interface class GoogleReportsSource {
  Future<List<String>> productionReleaseStatuses(String packageName);
  Future<List<String>> listReports(String bucket, String prefix);
  Future<List<int>> downloadReport(String bucket, String object);
}

/// Lo que el Resumen y el histórico de cifras leen de Microsoft Store: el
/// estado de la app y la API de análisis.
abstract interface class MicrosoftReportsSource {
  Future<MicrosoftApp> app(String storeId);

  /// Adquisiciones de la app y de sus complementos, por día, entre [from] y
  /// [through] (incluidos).
  Future<MicrosoftFigures> acquisitions(
      String storeId, DateTime from, DateTime through);

  /// Valoraciones por día entre [from] y [through] (incluidos).
  Future<List<MicrosoftRatingDay>> ratings(
      String storeId, DateTime from, DateTime through);
}

/// Lectura de la ficha de Microsoft Store (del envío en curso o del último
/// publicado).
abstract interface class MicrosoftListingReader {
  Future<MicrosoftListingSnapshot> listing(String storeId);
}

/// Lee los logros y leaderboards de una app de App Store.
abstract interface class AppleGamesReader {
  Future<GameSnapshot> readGames(String appId);

  /// Los idiomas de una versión, con su icono.
  Future<Map<String, GameLocale>> readGameLocales(
      GameItemKind kind, String versionId);

  /// La última versión de un elemento. Null: no tiene ninguna.
  Future<String?> readGameVersion(GameItemKind kind, String itemId);

  /// Los borradores de envío sin enviar y las plataformas de la app.
  Future<GameReviewTargets> readReviewTargets(String appId);
}

/// Lee los logros y leaderboards de un proyecto de Play Games.
abstract interface class GoogleGamesReader {
  Future<GameSnapshot> readGames(String projectId);
}
