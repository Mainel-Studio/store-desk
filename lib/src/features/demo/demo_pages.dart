// Páginas personalizadas en el modo demo: Demo Notes enseña una publicada, una
// en preparación y una en revisión. Datos inventados y fijos; no escribe.

import 'dart:typed_data';

import 'package:store_desk_core/store_desk_core.dart';

import 'demo_catalog.dart';

const demoPagesAppId = 'demo-notes';

const _locales = ['en-US', 'es-ES', 'de-DE'];

const _promo = {
  'demo-page-students': {
    'en-US': 'Lecture notes, flashcards and deadlines in one place.',
    'es-ES': 'Apuntes, tarjetas y entregas en un solo sitio.',
    'de-DE': 'Mitschriften, Karteikarten und Fristen an einem Ort.',
  },
  'demo-page-meetings': {
    'en-US': 'Write the minutes while you talk.',
    'es-ES': 'Escribe el acta mientras habláis.',
    'de-DE': 'Schreibe das Protokoll, während ihr sprecht.',
  },
  'demo-page-recipes': {
    'en-US': 'Keep every recipe where you can find it.',
    'es-ES': 'Guarda cada receta donde la encuentres.',
    'de-DE': 'Bewahre jedes Rezept griffbereit auf.',
  },
};

const _words = {
  'en-US': ['notes', 'study planner', 'flashcards', 'meeting notes'],
  'es-ES': ['apuntes', 'agenda escolar', 'notas'],
  'de-DE': ['notizen', 'lernplaner'],
};

List<CustomPage> demoPages() => [
      CustomPage(
        id: 'demo-page-students',
        name: 'Students',
        url: 'https://apps.apple.com/app/id0000000001?ppid=demo-students',
        visible: true,
        versions: const [
          CustomPageVersion(
              id: 'demo-page-students',
              number: '1',
              state: 'APPROVED',
              deepLink: 'demonotes://templates/study'),
        ],
      ),
      CustomPage(
        id: 'demo-page-meetings',
        name: 'Meetings',
        url: 'https://apps.apple.com/app/id0000000001?ppid=demo-meetings',
        visible: true,
        versions: const [
          CustomPageVersion(
              id: 'demo-page-meetings',
              number: '1',
              state: 'PREPARE_FOR_SUBMISSION'),
        ],
      ),
      CustomPage(
        id: 'demo-page-recipes',
        name: 'Recipes',
        url: 'https://apps.apple.com/app/id0000000001?ppid=demo-recipes',
        visible: true,
        versions: const [
          CustomPageVersion(
              id: 'demo-page-recipes', number: '1', state: 'IN_REVIEW'),
        ],
      ),
    ];

/// Lee de la demo; lo que escribiría falla.
class DemoPagesStore implements ApplePagesStore {
  DemoPagesStore(this._now);
  final DateTime _now;

  Never _readOnly() => throw UnsupportedError('Demo stores are read-only.');

  DemoApp get _app => demoApps.firstWhere((d) => d.id == demoPagesAppId);

  @override
  Future<List<CustomPage>> readPages(String appId) async =>
      _app.app.appleAppId == appId ? demoPages() : const [];

  @override
  Future<List<CustomPageVersion>> readVersions(String pageId) async =>
      demoPages().firstWhere((p) => p.id == pageId).versions;

  @override
  Future<PageContent> readContent(String versionId) async {
    final shots = demoAppleShots(_app, 'IOS', _now);
    return {
      for (final l in _locales)
        l: PageLocale(
          id: '$versionId-$l',
          promo: _promo[versionId]?[l] ?? '',
          shots: [
            for (final p in shots.placements[shots.localeIds[l]] ??
                const <AppleShotPlacement>[])
              if (p.placementType == kAppleScreenshot) p
          ],
          keywords: versionId == 'demo-page-students'
              ? _words[l]!.skip(1).take(2).toList()
              : const [],
        ),
    };
  }

  @override
  Future<({String id, String version})?> readPublishedVersion(
          String appId) async =>
      (id: 'demo-version', version: demoAppleVersions(_app.app).live);

  @override
  Future<PageContent> readAppVersionContent(String versionId) =>
      readContent(versionId);

  @override
  Future<String?> readPrimaryLocale(String appId) async => 'en-US';

  @override
  Future<List<String>> readAppKeywords(String appId, String locale) async =>
      _words[locale] ?? const [];

  @override
  Future<List<AppleShotGroup>> readPageShotGroups() async =>
      demoAppleShotGroups;

  @override
  Future<List<AppleShotPlacement>> readPagePlacements(String localeId) async =>
      const [];

  @override
  Future<GameReviewTargets> readReviewTargets(String appId) async =>
      (drafts: const <GameReviewDraft>[], platforms: const ['IOS']);

  @override
  Future<String> assetLibraryId(String appId) async => _readOnly();
  @override
  Future<AppleLibraryAsset> readLibraryImage(String assetId) async =>
      _readOnly();
  @override
  Future<Map<String, dynamic>> send(WriteRequest w) async => _readOnly();
  @override
  Future<void> upload(List<UploadOperation> ops, Uint8List bytes) async =>
      _readOnly();
}
