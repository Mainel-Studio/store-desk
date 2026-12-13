import '../core/models.dart';
import '../core/releases.dart';
import 'listing_writing.dart';

// Puertos de la escritura de versiones. El dominio decide qué se prepara
// (build, tipo de publicación, despliegue, borrador de producción); cada
// tienda sabe cómo se pide eso en su API. Aquí solo se construyen
// peticiones: enviarlas es cosa de quien aplica. Nunca se envía a revisión
// ni se publica.

/// Las peticiones de versión de App Store.
abstract interface class AppleReleaseRequests {
  WriteRequest releaseType(String versionId, String releaseType,
      {DateTime? earliestReleaseDate});
  WriteRequest attachBuild(String versionId, String buildId);
  WriteRequest enablePhasedRelease(String versionId);
  WriteRequest disablePhasedRelease(String phasedReleaseId);
}

/// Las peticiones de versión de Google Play, dentro de una edición.
abstract interface class GoogleReleaseRequests {
  WriteRequest insertEdit(String pkg);

  /// Subida de un .aab a la edición. La petición describe el archivo (no
  /// lleva los bytes): quien aplica lo sube con el cliente de la tienda.
  WriteRequest uploadBundle(String pkg, String editId, GoogleBundleFile file);
  WriteRequest updateTrack(String pkg, String editId, String track,
      List<Map<String, Object?>> releases);
  WriteRequest commit(String pkg, String editId);
}

/// Las peticiones de versión de cada tienda, y las de textos para el alta de
/// la versión y las novedades de App Store.
class ReleaseRequests {
  const ReleaseRequests(
      {required this.apple, required this.google, required this.listing});
  final AppleReleaseRequests apple;
  final GoogleReleaseRequests google;
  final ListingRequests listing;
}
