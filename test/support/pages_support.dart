import 'dart:typed_data';

import 'package:store_desk_core/store_desk_core.dart';

// Páginas personalizadas de prueba (spec paginas-personalizadas).

const pagesApp = LinkedApp(id: 'p1', name: 'Mi app', appleAppId: '111');

const kIphone = 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE';

const iphoneGroup = AppleShotGroup(
  id: kIphone,
  platform: 'IPHONE_APP_STORE',
  displayClass: 'IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY',
  maxCount: 10,
  specs: [
    AppleImageSpec(
        specId: 's1',
        minWidth: 1206,
        maxWidth: 1206,
        minHeight: 2622,
        maxHeight: 2622),
  ],
);

AppleShotPlacement placement(String id, {String? image, String? group}) =>
    AppleShotPlacement(
        id: id,
        group: group ?? kIphone,
        placementType: kAppleScreenshot,
        imageId: image);

CustomPage customPage(String id,
        {String? name,
        String state = 'PREPARE_FOR_SUBMISSION',
        bool visible = true,
        String? deepLink,
        List<CustomPageVersion>? versions}) =>
    CustomPage(
      id: id,
      name: name ?? 'Página $id',
      url: 'https://apps.apple.com/app/id111?ppid=$id',
      visible: visible,
      versions: versions ??
          [
            CustomPageVersion(
                id: '$id-v1', number: '1', state: state, deepLink: deepLink)
          ],
    );

/// App Store Connect en memoria: apunta lo que se envía y no llega a nada.
class FakePagesStore implements ApplePagesStore {
  List<CustomPage> pages = [];
  final content = <String, PageContent>{};

  /// Lo que devuelve cada lectura de versiones; por defecto, las de [pages].
  final versions = <String, List<CustomPageVersion>>{};
  ({String id, String version})? published = (id: 'av1', version: '2.0');
  PageContent appContent = {};
  List<String> appKeywords = [];
  GameReviewTargets targets =
      (drafts: const <GameReviewDraft>[], platforms: const ['IOS']);
  Object? readError;

  final sent = <WriteRequest>[];

  /// Error para la primera petición que lo dé.
  Object? Function(WriteRequest)? fail;

  /// Lo que cambia en la tienda al recibir una petición.
  void Function(WriteRequest)? onSend;
  int uploads = 0;
  int pageReads = 0;
  int _next = 0;

  /// «POST appCustomProductPages», sin el host.
  List<String> get log => [
        for (final w in sent)
          '${w.method} ${w.url.split('/v1/').last.split('/v2/').last}'
      ];

  @override
  Future<List<CustomPage>> readPages(String appId) async {
    pageReads++;
    if (readError != null) throw readError!;
    return pages;
  }

  @override
  Future<List<CustomPageVersion>> readVersions(String pageId) async =>
      versions[pageId] ??
      pages.where((p) => p.id == pageId).firstOrNull?.versions ??
      const [];

  @override
  Future<PageContent> readContent(String versionId) async =>
      content[versionId] ?? const {};

  @override
  Future<({String id, String version})?> readPublishedVersion(
          String appId) async =>
      published;

  @override
  Future<PageContent> readAppVersionContent(String versionId) async =>
      appContent;

  @override
  Future<String?> readPrimaryLocale(String appId) async => 'es-ES';

  @override
  Future<List<String>> readAppKeywords(String appId, String locale) async =>
      appKeywords;

  @override
  Future<List<AppleShotGroup>> readPageShotGroups() async => [iphoneGroup];

  @override
  Future<List<AppleShotPlacement>> readPagePlacements(String localeId) async =>
      [
        for (final c in content.values)
          for (final l in c.values)
            if (l.id == localeId) ...l.shots
      ];

  @override
  Future<GameReviewTargets> readReviewTargets(String appId) async => targets;

  @override
  Future<String> assetLibraryId(String appId) async => 'lib1';

  @override
  Future<AppleLibraryAsset> readLibraryImage(String assetId) async =>
      AppleLibraryAsset(id: assetId, state: 'PREPARE_FOR_SUBMISSION');

  @override
  Future<Map<String, dynamic>> send(WriteRequest w) async {
    sent.add(w);
    final e = fail?.call(w);
    if (e != null) throw e;
    onSend?.call(w);
    return {
      'data': {
        'id': 'new${++_next}',
        // Al reservar una imagen, dónde se sube.
        if (w.url.endsWith('/appAssetLibraryImages'))
          'attributes': {
            'uploadOperations': [
              {
                'method': 'PUT',
                'url': 'https://x.apple.com/u',
                'offset': 0,
                'length': 1000
              }
            ],
          },
      }
    };
  }

  @override
  Future<void> upload(List<UploadOperation> ops, Uint8List bytes) async =>
      uploads++;
}
