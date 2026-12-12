import '../core/models.dart';

// Puertos de la escritura de textos de la ficha. El dominio decide qué
// idiomas y campos cambian; cada tienda sabe cómo se pide eso en su API.
// Aquí solo se construyen peticiones: enviarlas es cosa de quien aplica.

/// Las peticiones de textos de App Store.
abstract interface class AppleListingRequests {
  WriteRequest createVersion(
      String appId, String platform, String versionString);
  WriteRequest createInfoLoc(
      String appInfoId, String locale, Map<String, String> attrs);
  WriteRequest patchInfoLoc(String id, Map<String, String> attrs);
  WriteRequest createVersionLoc(
      String versionId, String locale, Map<String, String> attrs);
  WriteRequest patchVersionLoc(String id, Map<String, String> attrs);
}

/// Las peticiones de textos de Google Play, dentro de una edición.
abstract interface class GoogleListingRequests {
  WriteRequest insertEdit(String pkg);

  /// Cambia solo los campos de [attrs] de un idioma que ya existe.
  WriteRequest patchListing(
      String pkg, String editId, String language, Map<String, String> attrs);

  /// Crea o sustituye la ficha entera de un idioma.
  WriteRequest putListing(String pkg, String editId, String language,
      Map<String, String> fullListing);
  WriteRequest validate(String pkg, String editId);
  WriteRequest commit(String pkg, String editId);
}

/// Las peticiones de textos de cada tienda.
class ListingRequests {
  const ListingRequests({required this.apple, required this.google});
  final AppleListingRequests apple;
  final GoogleListingRequests google;
}
