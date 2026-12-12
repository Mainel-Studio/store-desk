import '../core/models.dart';
import '../core/screenshots.dart';

// Puertos de la escritura de capturas e imágenes. El dominio decide qué
// ranura cambia y en qué orden se hace; cada tienda sabe cómo se pide eso en
// su API. Aquí solo se construyen peticiones (y se lee la respuesta de una
// reserva): enviarlas es cosa de quien aplica.

/// Las peticiones de capturas de App Store: imágenes de la biblioteca de la
/// app y su colocación en una localización de la versión.
abstract interface class AppleShotRequests {
  WriteRequest reserveImage(String libraryId, String fileName, int fileSize,
      {required String category});
  List<UploadOperation> uploadOperationsOf(Map<String, dynamic> response);
  WriteRequest commitImage(String assetId);
  WriteRequest createPlacement(
      String versionLocId, String group, String assetId,
      {required String placementType});
  WriteRequest deletePlacement(String placementId);
  WriteRequest orderPlacements(
      String versionLocId, String group, List<String> placementIds);
}

/// Las peticiones de capturas de Google Play, dentro de una edición.
abstract interface class GoogleShotRequests {
  WriteRequest insertEdit(String pkg);
  WriteRequest deleteAllShots(
      String pkg, String editId, String locale, String type);
  WriteRequest validate(String pkg, String editId);
  WriteRequest commit(String pkg, String editId);
}

/// Las peticiones de capturas de cada tienda.
class ShotRequests {
  const ShotRequests({required this.apple, required this.google});
  final AppleShotRequests apple;
  final GoogleShotRequests google;
}
