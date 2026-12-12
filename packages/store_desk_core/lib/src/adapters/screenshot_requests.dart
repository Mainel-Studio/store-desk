import '../core/models.dart';
import '../core/screenshots.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';
import '../ports/screenshot_writing.dart';

/// Las peticiones de capturas de App Store Connect.
class AscShotRequests implements AppleShotRequests {
  const AscShotRequests();

  @override
  WriteRequest reserveImage(String libraryId, String fileName, int fileSize,
          {required String category}) =>
      AscClient.reserveImageRequest(libraryId, fileName, fileSize,
          category: category);

  @override
  List<UploadOperation> uploadOperationsOf(Map<String, dynamic> response) =>
      AscClient.uploadOperationsOf(response);

  @override
  WriteRequest commitImage(String assetId) =>
      AscClient.commitImageRequest(assetId);

  @override
  WriteRequest createPlacement(
          String versionLocId, String group, String assetId,
          {required String placementType}) =>
      AscClient.createPlacementRequest(versionLocId, group, assetId,
          placementType: placementType);

  @override
  WriteRequest deletePlacement(String placementId) =>
      AscClient.deletePlacementRequest(placementId);

  @override
  WriteRequest orderPlacements(
          String versionLocId, String group, List<String> placementIds) =>
      AscClient.orderPlacementsRequest(versionLocId, group, placementIds);
}

/// Las peticiones de capturas de la API de Google Play.
class PlayShotRequests implements GoogleShotRequests {
  const PlayShotRequests();

  @override
  WriteRequest insertEdit(String pkg) => PlayClient.insertEditRequest(pkg);

  @override
  WriteRequest deleteAllShots(
          String pkg, String editId, String locale, String type) =>
      PlayClient.deleteAllShotsRequest(pkg, editId, locale, type);

  @override
  WriteRequest validate(String pkg, String editId) =>
      PlayClient.validateRequest(pkg, editId);

  @override
  WriteRequest commit(String pkg, String editId) =>
      PlayClient.commitRequest(pkg, editId);
}

/// Las peticiones de capturas de las tiendas que hay.
const kShotRequests = ShotRequests(
  apple: AscShotRequests(),
  google: PlayShotRequests(),
);
