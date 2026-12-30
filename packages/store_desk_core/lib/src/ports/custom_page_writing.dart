import 'dart:typed_data';

import '../core/custom_pages.dart';
import '../core/game_services.dart' show GameReviewTargets;
import '../core/models.dart';
import '../core/screenshots.dart';
import 'screenshot_writing.dart';

// Puertos de las páginas personalizadas. Se puede añadir una versión a un
// borrador de envío, pero no hay ninguna petición para enviarlo a revisión ni
// para borrar una página.

/// De dónde se parte al crear una página.
sealed class PageSource {
  const PageSource();
}

/// Vacía, con un solo idioma.
class BlankPageSource extends PageSource {
  const BlankPageSource(this.locale);
  final String locale;
}

/// Con lo de la versión publicada de la app.
class AppVersionPageSource extends PageSource {
  const AppVersionPageSource(this.versionId, this.version);
  final String versionId;
  final String version;
}

/// Con lo de otra página.
class CopyPageSource extends PageSource {
  const CopyPageSource(this.page);
  final CustomPage page;
}

/// Las peticiones de páginas personalizadas.
abstract interface class ApplePageRequests {
  WriteRequest createPage(String appId, String name, PageSource source);
  WriteRequest patchPage(String pageId, {String? name, bool? visible});
  WriteRequest createVersion(String pageId, {String? deepLink});

  /// Vacío borra el enlace.
  WriteRequest patchVersion(String versionId, {required String deepLink});
  WriteRequest createLocale(String versionId, String locale, String promo);
  WriteRequest patchLocale(String localeId, String promo);
  WriteRequest addKeywords(String localeId, List<String> words);
  WriteRequest removeKeywords(String localeId, List<String> words);
  WriteRequest createReviewDraft(String appId, String platform);
  WriteRequest addToReviewDraft(String draftId, String versionId);

  /// Las capturas de un idioma de página.
  AppleShotRequests get shots;
}

/// Lo que Store Desk lee y envía de las páginas personalizadas.
abstract interface class ApplePagesStore {
  Future<List<CustomPage>> readPages(String appId);

  /// Las versiones de una página, de la más nueva a la más antigua.
  Future<List<CustomPageVersion>> readVersions(String pageId);

  /// Los idiomas de una versión de página, con capturas y palabras clave.
  Future<PageContent> readContent(String versionId);

  /// La versión de iOS publicada: id y número. Null: no hay.
  Future<({String id, String version})?> readPublishedVersion(String appId);

  /// El texto promocional y las capturas de una versión de la app.
  Future<PageContent> readAppVersionContent(String versionId);

  Future<String?> readPrimaryLocale(String appId);

  /// Las palabras clave de la app en un idioma.
  Future<List<String>> readAppKeywords(String appId, String locale);

  /// Los tamaños de captura que admite una página.
  Future<List<AppleShotGroup>> readPageShotGroups();
  Future<List<AppleShotPlacement>> readPagePlacements(String localeId);
  Future<GameReviewTargets> readReviewTargets(String appId);

  Future<String> assetLibraryId(String appId);
  Future<AppleLibraryAsset> readLibraryImage(String assetId);
  Future<Map<String, dynamic>> send(WriteRequest w);
  Future<void> upload(List<UploadOperation> ops, Uint8List bytes);
}
