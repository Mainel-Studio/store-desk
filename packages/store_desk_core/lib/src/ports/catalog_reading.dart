import '../core/google_offers.dart';
import '../core/models.dart';
import '../core/screenshots.dart';
import 'store_readers.dart';

// Puertos de lectura del catálogo: lo que las consultas (app, CLI y MCP)
// piden a cada tienda sobre productos, precios, ficha, capturas y versiones.
// Solo lectura. Los clientes de `data/` los cumplen.

/// El catálogo de una cuenta de App Store.
abstract interface class AppleCatalogSource
    implements AppleListingReader, AppleReleaseReader {
  Future<StoreProduct> listAppPrice(AppleApp app, {DateTime? nowUtc});
  Future<List<StoreProduct>> listIaps(String appId);
  Future<List<StoreProduct>> listSubscriptions(String appId);
  Future<ProductPricingData> loadPricing(StoreProduct product,
      {ProgressCallback? onProgress});
  Future<List<AppleShotGroup>> readShotGroups();
  Future<List<AppleShotPlacement>> readPlacements(String versionLocId);
  void close();
}

/// El catálogo de una cuenta de Google Play.
abstract interface class GoogleCatalogSource {
  Future<List<StoreProduct>> listOneTime(String pkg);
  Future<List<StoreProduct>> listSubscriptions(String pkg);
  Future<ProductPricingData> loadPricing(String pkg, StoreProduct product);
  Future<List<GoogleOffer>> listOffers(String pkg, StoreProduct product);
  void close();
}
