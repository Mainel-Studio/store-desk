import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Lectura y peticiones de capturas (spec gestion-de-versiones, fase 5,
// T13 y T15). Formas según la documentación y la especificación OpenAPI
// 4.6.1 de App Store Connect y el documento de descubrimiento de Google
// (2026-12-10).

const _asc = 'https://api.appstoreconnect.apple.com';
const _app = '/androidpublisher/v3/applications/com.x';
const _edit = '$_app/edits/edit-123';

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  AscClient asc(FakeStore s) =>
      AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: s.client);
  PlayClient play(FakeStore s) => PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: s.client);

  group('App Store: lectura', () {
    test('ref data: solo capturas de versión, con límite y medidas', () async {
      final s = FakeStore([
        Route('GET', '/v1/appAssetLibraryRefData',
            fixture('screenshots/apple_refdata.json')),
      ]);
      final all = await asc(s).readShotGroups();
      final groups = [
        for (final g in all)
          if (!g.creative) g
      ];
      expect(
          groups.map((g) => g.id),
          [
            'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE',
            'IPAD_13_PROFILE',
            'MAC_PROFILE'
          ],
          reason: 'el reloj solo está en páginas de producto, no en versiones');
      final iphone = groups.first;
      expect(iphone.maxCount, 10);
      expect(iphone.platform, 'IPHONE_APP_STORE');
      expect(iphone.specs.map((x) => x.sizeLabel), ['1290×2796', '2796×1290']);
      expect(iphone.specs.first.fits(1290, 2796), isTrue);
      expect(iphone.specs.first.fits(1284, 2778), isFalse);
      expect(appleShotGroupsFor(groups, 'IOS').map((g) => g.id),
          ['IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE', 'IPAD_13_PROFILE']);
      expect(appleShotGroupsFor(groups, 'MAC_OS').single.id, 'MAC_PROFILE');

      // Cabecera y búsqueda: creativas, una por grupo, con sus medidas.
      final creative = [
        for (final g in all)
          if (g.creative) g
      ];
      expect(creative.map((g) => (g.slotId, g.maxCount, g.category)), [
        ('HEADER:IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE', 1, 'CREATIVE_ASSETS'),
        ('SEARCH:IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE', 1, 'CREATIVE_ASSETS'),
      ]);
      expect(creative.first.specs.single.sizeLabel, '3840×1646');
      expect(creative.last.specs.single.fits(2400, 1600), isTrue);
      expect(creative.any((g) => g.required), isFalse);
    });

    test('biblioteca y colocaciones en su orden, con miniatura', () async {
      final s = FakeStore([
        Route('GET', '/v1/apps/111/assetLibrary',
            '{"data":{"type":"appAssetLibraries","id":"lib-1"}}'),
        Route('GET', '/v1/appStoreVersionLocalizations/vl-1/placements',
            fixture('screenshots/apple_placements.json'),
            query: const {
              'filter[placementType]':
                  'APP_SCREENSHOT,PRODUCT_PAGE_HEADER_ASSET,APP_STORE_SEARCH_RESULTS_ASSET',
              'sort': 'placementGroupPosition',
              'include': 'image',
            }),
      ]);
      expect(await asc(s).assetLibraryId('111'), 'lib-1');
      final p = await asc(s).readPlacements('vl-1');
      expect(
          p.map((x) => '${x.id}:${x.imageId}:${x.slotId}'),
          [
            'pl-1:img-1:IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE',
            'pl-2:img-2:IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE',
            'pl-3:img-1:HEADER:IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE',
          ],
          reason: 'los vídeos (APP_PREVIEW) no se cuentan');
      expect(p.first.thumbUrl(200, 400),
          'https://is1.mzstatic.com/image/thumb/abc/200x400bb.png');
      expect(p.first.fileName, 'menu.png');
      expect(p[1].thumbUrl(1, 1), isNull);
      expect(s.requests.every((r) => r.method == 'GET'), isTrue);
    });

    test('estado de un asset: listo, procesando o fallido con motivo',
        () async {
      final ready = FakeStore([
        Route('GET', '/v1/appAssetLibraryImages/img-9',
            fixture('screenshots/apple_image_ready.json')),
      ]);
      final a = await asc(ready).readLibraryImage('img-9');
      expect([a.state, a.specId, a.ready],
          ['PREPARE_FOR_SUBMISSION', 's-1290', true]);
      final failed = FakeStore([
        Route('GET', '/v1/appAssetLibraryImages/img-9',
            fixture('screenshots/apple_image_failed.json')),
      ]);
      final f = await asc(failed).readLibraryImage('img-9');
      expect([f.ready, f.stateDetail], [false, 'IMAGE_INCORRECT_DIMENSIONS']);
    });
  });

  group('App Store: peticiones', () {
    test('reservar, confirmar, colocar, quitar y ordenar', () {
      final r = AscClient.reserveImageRequest('lib-1', 'shot.png', 120,
          referenceName: 'Menú');
      expect(r.url, '$_asc/v1/appAssetLibraryImages');
      expect(r.body['data']['attributes'], {
        'fileName': 'shot.png',
        'fileSize': 120,
        'category': 'APP_SCREENSHOTS_AND_PREVIEWS',
        'referenceName': 'Menú',
      });
      expect(r.body['data']['relationships']['assetLibrary']['data'],
          {'type': 'appAssetLibraries', 'id': 'lib-1'});

      final c = AscClient.commitImageRequest('img-9');
      expect(
          [c.method, c.url], ['PATCH', '$_asc/v1/appAssetLibraryImages/img-9']);
      expect(c.body['data']['attributes'], {'uploaded': true},
          reason: 'sin checksum: la biblioteca no lo usa');

      final p = AscClient.createPlacementRequest(
          'vl-1', 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE', 'img-9');
      expect(p.url, '$_asc/v1/appAssetLibraryPlacements');
      expect(p.body['data']['attributes'], {
        'placementType': 'APP_SCREENSHOT',
        'placementGroup': 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE',
      });
      expect(
          p.body['data']['relationships']['appStoreVersionLocalization']['data']
              ['id'],
          'vl-1');

      final d = AscClient.deletePlacementRequest('pl-1');
      expect([d.method, d.url],
          ['DELETE', '$_asc/v1/appAssetLibraryPlacements/pl-1']);

      final o = AscClient.orderPlacementsRequest(
          'vl-1', 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE', ['pl-2', 'pl-1']);
      expect(o.url, '$_asc/v1/appAssetLibraryPlacementOrderingRequests');
      expect(
          (o.body['data']['relationships']['orderedPlacements']['data'] as List)
              .map((x) => x['id']),
          ['pl-2', 'pl-1']);
    });

    test('subir las partes: sin token, con sus cabeceras y sus bytes',
        () async {
      final s = FakeStore([
        Route('PUT', '/up/1', ''),
        Route('PUT', '/up/2', ''),
      ]);
      final ops = AscClient.uploadOperationsOf(
          jsonDecode(fixture('screenshots/apple_image_reserved.json'))
              as Map<String, dynamic>);
      expect(ops.map((o) => '${o.offset}+${o.length}'), ['0+70', '70+50']);
      final bytes = List.generate(120, (i) => i);
      await asc(s).uploadParts(ops, bytes);
      expect(s.requests.map((r) => r.bodyBytes.length), [70, 50]);
      expect(s.requests.last.bodyBytes.first, 70);
      expect(s.requests.every((r) => !r.headers.containsKey('Authorization')),
          isTrue);
      expect(s.requests.first.headers['Content-Type'], startsWith('image/png'));
    });

    test('una URL de subida que no es de Apple no se usa', () async {
      final s = FakeStore([]);
      await expectLater(
          asc(s).uploadParts(const [
            UploadOperation(
                method: 'PUT',
                url: 'https://evil.example/apple.com',
                offset: 0,
                length: 1),
          ], [
            1
          ]),
          throwsArgumentError);
      await expectLater(
          asc(s).uploadParts(const [
            UploadOperation(
                method: 'PUT',
                url: 'https://store.blobstore.apple.com/x',
                offset: 0,
                length: 5),
          ], [
            1
          ]),
          throwsArgumentError,
          reason: 'más bytes de los que tiene el fichero');
      expect(s.requests, isEmpty);
    });
  });

  group('Google Play', () {
    test('readShots lee cada idioma y tipo y borra la edición', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', '$_app/edits', fixture('listing/google_edit.json')),
        Route('GET', '$_edit/listings/es-ES/phoneScreenshots',
            fixture('screenshots/google_images.json')),
        for (final t in kGoogleImageTypes.skip(1))
          Route('GET', '$_edit/listings/es-ES/$t', '{}'),
        Route('DELETE', _edit, ''),
      ]);
      final snap = await play(s).readShots('com.x', ['es-ES']);
      expect(snap.of('es-ES', 'phoneScreenshots').map((x) => x.sha256),
          ['aaa', 'bbb']);
      expect(snap.of('es-ES', 'tvScreenshots'), isEmpty);
      final google = s.requests
          .where((r) => r.url.host == 'androidpublisher.googleapis.com');
      expect(google.last.method, 'DELETE');
      expect(google.where((r) => r.url.path.contains(':commit')), isEmpty);
    });

    test('readShotSlots sin ranuras no abre ninguna edición', () async {
      final s = FakeStore([Route('POST', '/token', googleToken())]);
      final snap = await play(s).readShotSlots('com.x', const []);
      expect(snap.shots, isEmpty);
      expect(
          s.requests
              .where((r) => r.url.host == 'androidpublisher.googleapis.com'),
          isEmpty);
    });

    test('readShotSlots lee solo las ranuras pedidas', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', '$_app/edits', fixture('listing/google_edit.json')),
        Route('GET', '$_edit/listings/es-ES/phoneScreenshots',
            fixture('screenshots/google_images.json')),
        Route('DELETE', _edit, ''),
      ]);
      final snap = await play(s)
          .readShotSlots('com.x', const [('es-ES', 'phoneScreenshots')]);
      expect(snap.shots.keys, [('es-ES', 'phoneScreenshots')]);
      final gets = s.requests.where((r) => r.method == 'GET');
      expect(gets, hasLength(1));
    });

    test('si una lectura falla, la edición se borra igual', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', '$_app/edits', fixture('listing/google_edit.json')),
        Route('GET', '$_edit/listings/es-ES/phoneScreenshots',
            fixture('google/unauthorized.json'),
            status: 403),
        Route('DELETE', _edit, ''),
      ]);
      await expectLater(
          play(s).readShots('com.x', ['es-ES']), throwsA(isA<ApiException>()));
      expect(s.requests.last.method, 'DELETE');
    });

    test('subir una captura va a la URL de subida con el tipo MIME', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route(
            'POST',
            '/upload/androidpublisher/v3/applications/com.x/edits/e1/listings/es-ES/phoneScreenshots',
            fixture('screenshots/google_image_uploaded.json'),
            query: const {'uploadType': 'media'}),
      ]);
      final shot = await play(s).uploadShot(
          'com.x', 'e1', 'es-ES', 'phoneScreenshots', [1, 2, 3], 'image/png');
      expect(shot.id, 'g-9');
      final up = s.requests.last;
      expect(up.headers['Content-Type'], startsWith('image/png'));
      expect(up.bodyBytes, [1, 2, 3]);
      expect(up.headers['Authorization'], 'Bearer test-token');
      expect(
          () => play(s).uploadShot(
              'com.x', 'e1', 'es-ES', 'promoGraphic', [1], 'image/png'),
          throwsArgumentError,
          reason: 'solo los tipos que gestiona Store Desk');
    });

    test('borrar todas las de un tipo', () {
      final r = PlayClient.deleteAllShotsRequest(
          'com.x', kGoogleEditId, 'es-ES', 'phoneScreenshots');
      expect(r.method, 'DELETE');
      expect(r.url,
          'https://androidpublisher.googleapis.com$_app/edits/$kGoogleEditId/listings/es-ES/phoneScreenshots');
    });
  });

  test('ref data real: cabecera y búsqueda en DEFAULT_PROFILE (plataforma ANY)',
      () {
    // Forma de la ref data de App Store leída el 2026-12-10.
    final groups = AscClient.parseShotGroups({
      'features': [
        {
          'featureId': 'APP_STORE_VERSIONS',
          'placementPolicies': [
            {
              'placementType': 'APP_SCREENSHOT',
              'groupLimits': [
                {
                  'groupIds': ['IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE'],
                  'maxCount': 10
                }
              ]
            },
            for (final t in [
              'PRODUCT_PAGE_HEADER_ASSET',
              'APP_STORE_SEARCH_RESULTS_ASSET'
            ])
              {
                'placementType': t,
                'groupLimits': [
                  {
                    'groupIds': ['DEFAULT_PROFILE'],
                    'maxCount': 1
                  }
                ]
              },
          ],
        },
      ],
      'placementProfileGroups': [
        {
          'placementProfileGroupId': 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE',
          'platform': 'IPHONE_APP_STORE',
        },
        {
          'placementProfileGroupId': 'DEFAULT_PROFILE',
          'platform': 'ANY',
          'displayClassId': 'DEFAULT',
        },
      ],
      'imageSpecs': [
        {
          'specId': 'h',
          'dimensions': {
            'minWidth': 3840,
            'maxWidth': 3840,
            'minHeight': 1646,
            'maxHeight': 1646
          },
          'alphaAllowed': false,
          'maxFileSize': 524288000,
        },
        {
          'specId': 's',
          'dimensions': {
            'minWidth': 1920,
            'maxWidth': 3840,
            'minHeight': 1280,
            'maxHeight': 2560
          },
        },
      ],
      'placementTypes': [
        {
          'placementTypeId': 'PRODUCT_PAGE_HEADER_ASSET',
          'specMappings': [
            {
              'placementGroupId': 'DEFAULT_PROFILE',
              'specs': ['h']
            }
          ],
        },
        {
          'placementTypeId': 'APP_STORE_SEARCH_RESULTS_ASSET',
          'specMappings': [
            {
              'placementGroupId': 'DEFAULT_PROFILE',
              'specs': ['s']
            }
          ],
        },
      ],
    });
    final ios = appleShotGroupsFor(groups, 'IOS');
    expect(ios.map((g) => g.slotId), [
      'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE',
      'HEADER:DEFAULT_PROFILE',
      'SEARCH:DEFAULT_PROFILE',
    ]);
    final header = ios[1];
    expect(header.platform, kAppleAnyPlatform);
    expect(header.specs.single.fits(3840, 1646), isTrue);
    expect(appleShotGroupsFor(groups, 'MAC_OS').map((g) => g.slotId),
        ['HEADER:DEFAULT_PROFILE', 'SEARCH:DEFAULT_PROFILE']);
  });
}
