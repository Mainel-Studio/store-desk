import '../core/listing_text.dart';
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
