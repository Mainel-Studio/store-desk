import '../core/models.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';
import '../data/microsoft/ms_client.dart';
import '../ports/listing_writing.dart';

/// Las peticiones de textos de App Store Connect.
class AscListingRequests implements AppleListingRequests {
  const AscListingRequests();

  @override
  WriteRequest createVersion(
          String appId, String platform, String versionString) =>
      AscClient.createVersionRequest(appId, platform, versionString);

  @override
  WriteRequest createInfoLoc(
          String appInfoId, String locale, Map<String, String> attrs) =>
      AscClient.createInfoLocRequest(appInfoId, locale, attrs);

  @override
  WriteRequest patchInfoLoc(String id, Map<String, String> attrs) =>
      AscClient.patchInfoLocRequest(id, attrs);

  @override
  WriteRequest createVersionLoc(
          String versionId, String locale, Map<String, String> attrs) =>
      AscClient.createVersionLocRequest(versionId, locale, attrs);

  @override
  WriteRequest patchVersionLoc(String id, Map<String, String> attrs) =>
      AscClient.patchVersionLocRequest(id, attrs);
}

/// Las peticiones de textos de la API de Google Play.
class PlayListingRequests implements GoogleListingRequests {
  const PlayListingRequests();

  @override
  WriteRequest insertEdit(String pkg) => PlayClient.insertEditRequest(pkg);

  @override
  WriteRequest patchListing(String pkg, String editId, String language,
          Map<String, String> attrs) =>
      PlayClient.patchListingRequest(pkg, editId, language, attrs);

  @override
  WriteRequest putListing(String pkg, String editId, String language,
          Map<String, String> fullListing) =>
      PlayClient.putListingRequest(pkg, editId, language, fullListing);

  @override
  WriteRequest validate(String pkg, String editId) =>
      PlayClient.validateRequest(pkg, editId);

  @override
  WriteRequest commit(String pkg, String editId) =>
      PlayClient.commitRequest(pkg, editId);
}

/// Las peticiones de textos de Microsoft Store (envíos de Partner Center).
class MsListingRequests implements MicrosoftListingRequests {
  const MsListingRequests();

  @override
  WriteRequest createSubmission(String storeId) =>
      MsClient.createSubmissionRequest(storeId);

  @override
  WriteRequest getSubmission(String storeId, String submissionId) =>
      MsClient.getSubmissionRequest(storeId, submissionId);

  @override
  WriteRequest updateSubmission(String storeId, String submissionId,
          Map<String, dynamic> submission) =>
      MsClient.updateSubmissionRequest(storeId, submissionId, submission);
}

/// Las peticiones de textos de las tiendas que hay.
const kListingRequests = ListingRequests(
  apple: AscListingRequests(),
  google: PlayListingRequests(),
  microsoft: MsListingRequests(),
);
