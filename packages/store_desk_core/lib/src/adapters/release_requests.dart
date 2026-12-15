import '../core/models.dart';
import '../core/releases.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';
import '../ports/release_writing.dart';
import 'listing_requests.dart';

/// Las peticiones de versión de App Store Connect.
class AscReleaseRequests implements AppleReleaseRequests {
  const AscReleaseRequests();

  @override
  WriteRequest releaseType(String versionId, String releaseType,
          {DateTime? earliestReleaseDate}) =>
      AscClient.releaseTypeRequest(versionId, releaseType,
          earliestReleaseDate: earliestReleaseDate);

  @override
  WriteRequest attachBuild(String versionId, String buildId) =>
      AscClient.attachBuildRequest(versionId, buildId);

  @override
  WriteRequest enablePhasedRelease(String versionId) =>
      AscClient.enablePhasedReleaseRequest(versionId);

  @override
  WriteRequest disablePhasedRelease(String phasedReleaseId) =>
      AscClient.disablePhasedReleaseRequest(phasedReleaseId);
}

/// Las peticiones de versión de la API de Google Play.
class PlayReleaseRequests implements GoogleReleaseRequests {
  const PlayReleaseRequests();

  @override
  WriteRequest insertEdit(String pkg) => PlayClient.insertEditRequest(pkg);

  @override
  WriteRequest uploadBundle(String pkg, String editId, GoogleBundleFile file) =>
      PlayClient.uploadBundleRequest(pkg, editId, file);

  @override
  WriteRequest updateTrack(String pkg, String editId, String track,
          List<Map<String, Object?>> releases) =>
      PlayClient.updateTrackRequest(pkg, editId, track, releases);

  @override
  WriteRequest commit(String pkg, String editId) =>
      PlayClient.commitRequest(pkg, editId);
}

/// Las peticiones de versión de las tiendas que hay.
const kReleaseRequests = ReleaseRequests(
  apple: AscReleaseRequests(),
  google: PlayReleaseRequests(),
  listing: kListingRequests,
);
