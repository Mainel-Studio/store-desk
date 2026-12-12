import '../core/keychain.dart';
import '../core/local_data.dart';
import '../core/models.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';
import '../data/local/ad_history_file.dart';
import '../data/local/catalog_reader.dart';
import '../domain/desk_queries.dart';
import '../ports/ad_revenue_source.dart';
import 'admob/admob_client.dart';
import 'listing_requests.dart';
import 'price_planners.dart';

// El montaje de las consultas con las tiendas reales: aquí, y solo aquí, se
// leen las credenciales y se crean los clientes. `DeskQueries` no los conoce.

/// Lo que usan la CLI y el MCP aparte en macOS: el catálogo y el histórico
/// de la app, y las credenciales del llavero.
DeskQueries localDeskQueries() => deskQueriesWithSecrets(
      readCatalog: () => CatalogReader.macOS().read(),
      readSecret: Keychain.read,
      ads: LocalAdHistory.macOS(),
    );

/// Consultas sobre un catálogo y unas credenciales dadas: [readSecret] lee
/// una cuenta (`apple.p8`, `admob.credentials`…) del almacén de la
/// plataforma. La app las usa para servir el MCP en macOS y en Windows
/// (spec mcp-en-ajustes).
DeskQueries deskQueriesWithSecrets({
  required Future<LocalData> Function() readCatalog,
  required Future<String?> Function(String account) readSecret,
  LocalAdHistory? ads,
}) =>
    DeskQueries(readCatalog, (stores) => openPricingWith(readSecret, stores),
        planners: kPricePlanners,
        listing: kListingRequests,
        readAds: ads?.read,
        writeAds: ads?.write, openAds: () async {
      final raw = await readSecret(kAdMobKeychainAccount);
      if (raw == null) return null;
      final creds = AdMobCredentials.parse(raw);
      return (AdMobClient(creds) as AdRevenueSource, creds.publisherId);
    });

/// Abre las tiendas con las credenciales que lee [readSecret].
Future<PricingReader> openPricingWith(
    Future<String?> Function(String account) readSecret,
    Set<Store> stores) async {
  AscClient? asc;
  PlayClient? play;
  if (stores.contains(Store.apple)) {
    final issuer = await readSecret('apple.issuer');
    final keyId = await readSecret('apple.keyId');
    final pem = await readSecret('apple.p8');
    if (issuer != null && keyId != null && pem != null) {
      asc = AscClient(AppleCredentials(issuer, keyId, pem));
    }
  }
  if (stores.contains(Store.google)) {
    final json = await readSecret('google.serviceAccount');
    if (json != null) {
      try {
        play = PlayClient(PlayClient.parseServiceAccount(json));
      } catch (_) {
        // El catálogo puede seguir disponible para Apple.
      }
    }
  }
  return PricingReader(asc: asc, play: play);
}
