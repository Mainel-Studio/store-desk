import 'dart:math' show min;
import 'dart:typed_data';

import '../../core/custom_pages.dart';
import '../../core/game_services.dart' show GameReviewTargets;
import '../../core/listing_text.dart';
import '../../core/models.dart';
import '../../core/screenshots.dart';
import '../../ports/custom_page_writing.dart';
import 'asc_client.dart';
import 'game_center_client.dart';

/// Páginas de producto personalizadas en la App Store Connect API (OpenAPI
/// 4.6.1). Solo transporte: las reglas viven en el dominio.
/// https://developer.apple.com/documentation/appstoreconnectapi/custom-product-pages-and-localizations
class CustomPagesClient implements ApplePagesStore {
  CustomPagesClient(this._asc);
  final AscClient _asc;
  static const _host = 'https://api.appstoreconnect.apple.com';

  /// Lecturas a la vez: dos por idioma.
  static const _parallel = 4;

  static String _seg(String s) => encodeListingSegment(s);

  static Map<String, dynamic> _attrs(Map<String, dynamic> i) =>
      (i['attributes'] as Map?)?.cast<String, dynamic>() ?? const {};

  static CustomPageVersion _version(Map<String, dynamic> v) {
    final at = _attrs(v);
    return CustomPageVersion(
      id: v['id'] as String,
      number: '${at['version'] ?? ''}',
      state: '${at['state'] ?? ''}',
      deepLink: at['deepLink'] as String?,
    );
  }

  static List<CustomPageVersion> _newestFirst(List<CustomPageVersion> all) {
    num n(CustomPageVersion v) => num.tryParse(v.number) ?? 0;
    return [...all]..sort((a, b) => n(b).compareTo(n(a)));
  }

  // -------------------------------------------------------------- Lectura

  @override
  Future<List<CustomPage>> readPages(String appId) async {
    final r = await _asc.readAll('/v1/apps/${_seg(appId)}/appCustomProductPages'
        '?include=appCustomProductPageVersions&limit=200'
        '&limit%5BappCustomProductPageVersions%5D=50');
    final versions = {
      for (final v in r.included)
        if (v['type'] == 'appCustomProductPageVersions')
          v['id'] as String: _version(v)
    };
    return [
      for (final p in r.data)
        CustomPage(
          id: p['id'] as String,
          name: '${_attrs(p)['name'] ?? ''}',
          url: _attrs(p)['url'] as String?,
          visible: _attrs(p)['visible'] == true,
          versions: _newestFirst([
            for (final v in (((p['relationships']
                        as Map?)?['appCustomProductPageVersions']
                    as Map?)?['data'] as List?) ??
                const [])
              if (versions[(v as Map)['id']] case final x?) x
          ]),
        ),
    ];
  }

  @override
  Future<List<CustomPageVersion>> readVersions(String pageId) async {
    final r = await _asc.readAll('/v1/appCustomProductPages/${_seg(pageId)}'
        '/appCustomProductPageVersions?limit=200');
    return _newestFirst([for (final v in r.data) _version(v)]);
  }

  @override
  Future<PageContent> readContent(String versionId) => _content(
      '/v1/appCustomProductPageVersions/${_seg(versionId)}'
      '/appCustomProductPageLocalizations?limit=200',
      shots: readPagePlacements,
      keywords: (id) async => [
            for (final k in (await _asc
                    .readAll('/v1/appCustomProductPageLocalizations/${_seg(id)}'
                        '/searchKeywords?limit=200'))
                .data)
              k['id'] as String
          ]);

  @override
  Future<PageContent> readAppVersionContent(String versionId) => _content(
      '/v1/appStoreVersions/${_seg(versionId)}'
      '/appStoreVersionLocalizations?limit=200',
      shots: _asc.readPlacements,
      keywords: (_) async => const []);

  Future<PageContent> _content(
    String path, {
    required Future<List<AppleShotPlacement>> Function(String) shots,
    required Future<List<String>> Function(String) keywords,
  }) async {
    final r = await _asc.readAll(path);
    final out = List<(String, PageLocale)?>.filled(r.data.length, null);
    for (var i = 0; i < out.length; i += _parallel) {
      await Future.wait([
        for (var k = i; k < min(i + _parallel, out.length); k++)
          () async {
            final id = r.data[k]['id'] as String;
            final at = _attrs(r.data[k]);
            final (placed, words) = await (shots(id), keywords(id)).wait;
            out[k] = (
              '${at['locale']}',
              PageLocale(
                id: id,
                promo: '${at['promotionalText'] ?? ''}',
                shots: [
                  for (final p in placed)
                    if (p.placementType == kAppleScreenshot) p
                ],
                keywords: words,
              )
            );
          }(),
      ]);
    }
    return {for (final x in out) x!.$1: x.$2};
  }

  @override
  Future<({String id, String version})?> readPublishedVersion(
      String appId) async {
    for (final v in await _asc.listVersions(appId)) {
      if (v.platform == 'IOS' &&
          (v.state == 'READY_FOR_DISTRIBUTION' ||
              v.state == 'READY_FOR_SALE')) {
        return (id: v.id, version: v.versionString);
      }
    }
    return null;
  }

  @override
  Future<String?> readPrimaryLocale(String appId) async {
    final j = await _asc
        .readOne('/v1/apps/${_seg(appId)}?fields%5Bapps%5D=primaryLocale');
    final data = (j['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return _attrs(data)['primaryLocale'] as String?;
  }

  @override
  Future<List<String>> readAppKeywords(String appId, String locale) async => [
        for (final k in (await _asc.readAll('/v1/apps/${_seg(appId)}'
                '/searchKeywords?filter%5Bplatform%5D=IOS'
                '&filter%5Blocale%5D=${_seg(locale)}&limit=200'))
            .data)
          k['id'] as String
      ];

  @override
  Future<List<AppleShotGroup>> readPageShotGroups() async {
    final j = await _asc.readOne('/v1/appAssetLibraryRefData');
    final list = (j['data'] as List?) ?? const [];
    if (list.isEmpty) return const [];
    return pageShotGroups(_attrs((list.first as Map).cast<String, dynamic>()));
  }

  /// Los tamaños de iPhone y iPad de las páginas. Si Apple no los da aparte,
  /// los de las versiones de la app, que son los mismos dispositivos.
  static List<AppleShotGroup> pageShotGroups(Map<String, dynamic> attributes) {
    List<AppleShotGroup> of(String feature) => [
          for (final g in appleShotGroupsFor(
              AscClient.parseShotGroups(attributes, feature: feature), 'IOS'))
            if (!g.creative) g
        ];
    final own = of('CUSTOM_PRODUCT_PAGES');
    return sortAppleShotGroups(own.isEmpty ? of('APP_STORE_VERSIONS') : own);
  }

  @override
  Future<List<AppleShotPlacement>> readPagePlacements(String localeId) =>
      _asc.readPlacements(localeId, owner: kPageLocalization);

  @override
  Future<GameReviewTargets> readReviewTargets(String appId) async {
    final t = await GameCenterClient(_asc).readReviewTargets(appId);
    // Las páginas personalizadas solo existen en iPhone y iPad.
    return (
      drafts: [
        for (final d in t.drafts)
          if (d.platform == 'IOS' || d.platform.isEmpty) d
      ],
      platforms: const ['IOS'],
    );
  }

  // --------------------------------------------------------------- Envío

  @override
  Future<String> assetLibraryId(String appId) => _asc.assetLibraryId(appId);
  @override
  Future<AppleLibraryAsset> readLibraryImage(String assetId) =>
      _asc.readLibraryImage(assetId);
  @override
  Future<Map<String, dynamic>> send(WriteRequest w) => _asc.send(w);
  @override
  Future<void> upload(List<UploadOperation> ops, Uint8List bytes) =>
      _asc.uploadParts(ops, bytes);

  // ---------------------------------------------------------- Peticiones

  static Map<String, Object?> _ref(String type, String id) => {
        'data': {'type': type, 'id': id}
      };

  static WriteRequest createPageRequest(
      String appId, String name, PageSource source) {
    const version = r'${new-appCustomProductPageVersion-id}';
    const locale = r'${new-appCustomProductPageLocalization-id}';
    return WriteRequest('POST', '$_host/v1/appCustomProductPages', {
      'data': {
        'type': 'appCustomProductPages',
        'attributes': {'name': name},
        'relationships': {
          'app': _ref('apps', appId),
          ...switch (source) {
            BlankPageSource() => {
                'appCustomProductPageVersions': {
                  'data': [
                    {'type': 'appCustomProductPageVersions', 'id': version}
                  ]
                }
              },
            AppVersionPageSource(:final versionId) => {
                'appStoreVersionTemplate': _ref('appStoreVersions', versionId)
              },
            CopyPageSource(:final page) => {
                'customProductPageTemplate':
                    _ref('appCustomProductPages', page.id)
              },
          },
        },
      },
      if (source is BlankPageSource)
        'included': [
          {
            'type': 'appCustomProductPageVersions',
            'id': version,
            'relationships': {
              'appCustomProductPageLocalizations': {
                'data': [
                  {'type': 'appCustomProductPageLocalizations', 'id': locale}
                ]
              }
            },
          },
          {
            'type': 'appCustomProductPageLocalizations',
            'id': locale,
            'attributes': {'locale': source.locale},
          },
        ],
    });
  }

  static WriteRequest patchPageRequest(String id,
          {String? name, bool? visible}) =>
      _patch('appCustomProductPages', id, {
        if (name != null) 'name': name,
        if (visible != null) 'visible': visible,
      });

  static WriteRequest _patch(
          String type, String id, Map<String, Object?> attributes) =>
      WriteRequest('PATCH', '$_host/v1/$type/${_seg(id)}', {
        'data': {'type': type, 'id': id, 'attributes': attributes}
      });

  static WriteRequest createVersionRequest(String pageId, {String? deepLink}) =>
      WriteRequest('POST', '$_host/v1/appCustomProductPageVersions', {
        'data': {
          'type': 'appCustomProductPageVersions',
          if (deepLink != null && deepLink.isNotEmpty)
            'attributes': {'deepLink': deepLink},
          'relationships': {
            'appCustomProductPage': _ref('appCustomProductPages', pageId)
          },
        }
      });

  static WriteRequest patchVersionRequest(String id, String deepLink) => _patch(
      'appCustomProductPageVersions',
      id,
      {'deepLink': deepLink.isEmpty ? null : deepLink});

  static WriteRequest createLocaleRequest(
          String versionId, String locale, String promo) =>
      WriteRequest('POST', '$_host/v1/appCustomProductPageLocalizations', {
        'data': {
          'type': 'appCustomProductPageLocalizations',
          'attributes': {
            'locale': locale,
            if (promo.isNotEmpty) 'promotionalText': promo,
          },
          'relationships': {
            'appCustomProductPageVersion':
                _ref('appCustomProductPageVersions', versionId)
          },
        }
      });

  static WriteRequest patchLocaleRequest(String id, String promo) => _patch(
      'appCustomProductPageLocalizations',
      id,
      {'promotionalText': promo.isEmpty ? null : promo});

  static WriteRequest keywordsRequest(
          String method, String localeId, List<String> words) =>
      WriteRequest(
          method,
          '$_host/v1/appCustomProductPageLocalizations/${_seg(localeId)}'
          '/relationships/searchKeywords',
          {
            'data': [
              for (final w in words) {'type': 'appKeywords', 'id': w}
            ]
          });

  static WriteRequest addToReviewDraftRequest(
          String draftId, String versionId) =>
      WriteRequest('POST', '$_host/v1/reviewSubmissionItems', {
        'data': {
          'type': 'reviewSubmissionItems',
          'relationships': {
            'reviewSubmission': _ref('reviewSubmissions', draftId),
            'appCustomProductPageVersion':
                _ref('appCustomProductPageVersions', versionId),
          },
        }
      });
}
