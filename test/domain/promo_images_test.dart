import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Imágenes promocionales (gestion-de-versiones, fase 5b): cabecera y
// búsqueda de App Store; gráfico destacado, icono y banner de Google.
// Nada llega a una tienda.

const _app =
    LinkedApp(id: 'a1', name: 'App', appleAppId: '111', googlePackage: 'com.x');
const _iphone = 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE';

LibraryImage _img(String id,
        {int w = 3840,
        int h = 1646,
        bool alpha = false,
        int size = 1000,
        String format = 'png'}) =>
    LibraryImage(
      id: id,
      fileName: '$id.png',
      format: format,
      width: w,
      height: h,
      fileSize: size,
      hasAlpha: alpha,
      addedAt: DateTime.utc(2026, 12, 10),
    );

const _shotGroup = AppleShotGroup(
  id: _iphone,
  platform: 'IPHONE_APP_STORE',
  maxCount: 10,
  specs: [
    AppleImageSpec(
        specId: 's',
        minWidth: 1290,
        maxWidth: 1290,
        minHeight: 2796,
        maxHeight: 2796),
  ],
);

const _header = AppleShotGroup(
  id: _iphone,
  placementType: kAppleHeader,
  platform: 'IPHONE_APP_STORE',
  maxCount: 1,
  specs: [
    AppleImageSpec(
        specId: 'h',
        minWidth: 3840,
        maxWidth: 3840,
        minHeight: 1646,
        maxHeight: 1646),
  ],
);

AppleShotsState _apple({List<AppleShotPlacement> placed = const []}) =>
    AppleShotsState(
      versionId: 'v230',
      versionString: '2.3.0',
      platform: 'IOS',
      editable: true,
      localeIds: const {'es-ES': 'vl-es'},
      groups: const [_shotGroup, _header],
      placements: {'vl-es': placed},
    );

const _hSlot = ShotSlot(Store.apple, 'es-ES', 'HEADER:$_iphone');
const _fSlot = ShotSlot(Store.google, 'es-ES', 'featureGraphic');

void main() {
  test('ranuras: prefijo por tipo de colocación', () {
    expect(_header.slotId, 'HEADER:$_iphone');
    expect(_shotGroup.slotId, _iphone);
    expect(applePlacementTypeOf('SEARCH:X'), kAppleSearch);
    expect(applePlacementTypeOf(_iphone), kAppleScreenshot);
    expect(appleAssetKey('a', creative: true), 'creative:a');
    const p = AppleShotPlacement(
        id: 'p', group: _iphone, placementType: kAppleHeader);
    expect(_apple(placed: const [p]).inSlot('es-ES', 'HEADER:$_iphone'), [p]);
    expect(_apple(placed: const [p]).inSlot('es-ES', _iphone), isEmpty);
  });

  test('Google: medidas exactas, icono PNG con alfa y 1 MB', () {
    LibraryImage g(int w, int h,
            {bool alpha = false, String f = 'png', int size = 1000}) =>
        _img('g', w: w, h: h, alpha: alpha, format: f, size: size);
    expect(googleImageIssues(g(1024, 500), 'featureGraphic'), isEmpty);
    expect(
        googleImageIssues(g(1024, 500, f: 'jpeg'), 'featureGraphic'), isEmpty);
    expect(googleImageIssues(g(1024, 512), 'featureGraphic'),
        ['exactSize: 1024×500']);
    expect(googleImageIssues(g(1024, 500, alpha: true), 'featureGraphic'),
        ['alpha']);
    expect(googleImageIssues(g(512, 512, alpha: true), 'icon'), isEmpty);
    expect(googleImageIssues(g(512, 512, f: 'jpeg'), 'icon'), ['pngOnly']);
    expect(googleImageIssues(g(512, 512, size: 1024 * 1024 + 1), 'icon'),
        ['tooBig']);
    expect(googleImageIssues(g(1280, 720), 'tvBanner'), isEmpty);
    expect(googleMaxImages('icon'), 1);
    expect(googleMaxImages('phoneScreenshots'), 8);
  });

  test('plan: una sola cabecera y un solo gráfico destacado', () {
    final shots = AppScreenshots(
      library: [_img('h1'), _img('h2'), _img('f', w: 1024, h: 500)],
      draft: {
        _hSlot: ['h1', 'h2'],
        _fSlot: ['f', 'f'],
      },
    );
    final plan = planScreenshots(_app, shots,
        apple: _apple(),
        google: GoogleShotsSnapshot({('es-ES', 'featureGraphic'): const []}));
    expect(
        plan.blocked.map((s) => s.issues.first), ['tooMany: 1', 'tooMany: 1']);
  });

  test(
      'aplicar la cabecera: se sube como creativa aunque ya sea captura, y '
      'se coloca como cabecera', () async {
    final sent = <WriteRequest>[];
    final shots = AppScreenshots(
      library: [_img('h1')],
      draft: {
        _hSlot: ['h1'],
      },
      // Ya subida como captura: no vale para la cabecera.
      appleAssets: const {'h1': 'as-shot'},
    );
    final plan = planScreenshots(_app, shots, apple: _apple());
    expect(plan.changes.single.toUpload, ['h1']);
    final r = await applyScreenshots(_app, shots, plan,
        requests: kShotRequests,
        apple: _apple(),
        bytesOf: (img) async => Uint8List(img.fileSize),
        appleOps: AppleShotOps(
          libraryId: () async => 'lib-1',
          send: (w) async {
            sent.add(w);
            if (w.url.endsWith('/v1/appAssetLibraryImages')) {
              return {
                'data': {
                  'id': 'as-creative',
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
                },
              };
            }
            if (w.url.endsWith('/v1/appAssetLibraryPlacements')) {
              return {
                'data': {'id': 'pl-h'}
              };
            }
            return {};
          },
          upload: (ops, bytes) async {},
          readAsset: (id) async =>
              AppleLibraryAsset(id: id, state: 'PREPARE_FOR_SUBMISSION'),
          readPlacements: (_) async => const [],
        ),
        wait: (_) async {});
    expect(r.slots.single.outcome, ShotOutcome.ok);
    final reserve = sent.first.body['data']['attributes'] as Map;
    expect(reserve['category'], 'CREATIVE_ASSETS');
    final place = sent
        .firstWhere((w) => w.url.endsWith('/v1/appAssetLibraryPlacements'))
        .body['data']['attributes'] as Map;
    expect(place, {'placementType': kAppleHeader, 'placementGroup': _iphone});
    expect(r.newAppleAssets, {'creative:h1': 'as-creative'});

    // Después, la cabecera colocada cuenta como «sin cambios».
    final after =
        screenshotsAfterApply(shots, plan, r).withSlot(_hSlot, const ['h1']);
    final again = planScreenshots(_app, after,
        apple: _apple(placed: const [
          AppleShotPlacement(
              id: 'pl-h',
              group: _iphone,
              imageId: 'as-creative',
              placementType: kAppleHeader),
        ]));
    expect(again.slots.single.status, ShotSlotStatus.unchanged);
  });
}
