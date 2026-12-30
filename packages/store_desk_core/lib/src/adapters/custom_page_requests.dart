import '../core/models.dart';
import '../data/apple/asc_client.dart';
import '../data/apple/custom_pages_client.dart';
import '../data/apple/game_center_client.dart';
import '../ports/custom_page_writing.dart';
import '../ports/screenshot_writing.dart';
import 'screenshot_requests.dart';

/// Las peticiones de páginas personalizadas de App Store Connect.
class AscPageRequests implements ApplePageRequests {
  const AscPageRequests();

  @override
  WriteRequest createPage(String appId, String name, PageSource source) =>
      CustomPagesClient.createPageRequest(appId, name, source);

  @override
  WriteRequest patchPage(String pageId, {String? name, bool? visible}) =>
      CustomPagesClient.patchPageRequest(pageId, name: name, visible: visible);

  @override
  WriteRequest createVersion(String pageId, {String? deepLink}) =>
      CustomPagesClient.createVersionRequest(pageId, deepLink: deepLink);

  @override
  WriteRequest patchVersion(String versionId, {required String deepLink}) =>
      CustomPagesClient.patchVersionRequest(versionId, deepLink);

  @override
  WriteRequest createLocale(String versionId, String locale, String promo) =>
      CustomPagesClient.createLocaleRequest(versionId, locale, promo);

  @override
  WriteRequest patchLocale(String localeId, String promo) =>
      CustomPagesClient.patchLocaleRequest(localeId, promo);

  @override
  WriteRequest addKeywords(String localeId, List<String> words) =>
      CustomPagesClient.keywordsRequest('POST', localeId, words);

  @override
  WriteRequest removeKeywords(String localeId, List<String> words) =>
      CustomPagesClient.keywordsRequest('DELETE', localeId, words);

  @override
  WriteRequest createReviewDraft(String appId, String platform) =>
      GameCenterClient.createReviewDraftRequest(appId, platform);

  @override
  WriteRequest addToReviewDraft(String draftId, String versionId) =>
      CustomPagesClient.addToReviewDraftRequest(draftId, versionId);

  @override
  AppleShotRequests get shots => const AscPageShotRequests();
}

/// Como las capturas de una versión, colgadas de un idioma de página.
class AscPageShotRequests extends AscShotRequests {
  const AscPageShotRequests();

  @override
  WriteRequest createPlacement(
          String versionLocId, String group, String assetId,
          {required String placementType}) =>
      AscClient.createPlacementRequest(versionLocId, group, assetId,
          placementType: placementType, owner: kPageLocalization);

  @override
  WriteRequest orderPlacements(
          String versionLocId, String group, List<String> placementIds) =>
      AscClient.orderPlacementsRequest(versionLocId, group, placementIds,
          owner: kPageLocalization);
}

const kPageRequests = AscPageRequests();
