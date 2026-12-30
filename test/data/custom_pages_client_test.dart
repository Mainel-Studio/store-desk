import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';
import '../support/pages_support.dart';

// Páginas personalizadas en App Store Connect (spec paginas-personalizadas).
// Rutas y cuerpos verificados el 2026-12-30 en el OpenAPI 4.6.1 de Apple.

String _list(List<Object?> data, [List<Object?> included = const []]) =>
    jsonEncode({'data': data, 'included': included});

Map<String, Object?> _version(String id, String n, String state) => {
      'type': 'appCustomProductPageVersions',
      'id': id,
      'attributes': {'version': n, 'state': state, 'deepLink': 'app://$n'},
    };

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  CustomPagesClient client(FakeStore s) => CustomPagesClient(AscClient(
      AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
      httpClient: s.client));

  test('páginas con sus versiones, la más nueva primero', () async {
    final pages = await client(FakeStore([
      Route(
          'GET',
          '/v1/apps/111/appCustomProductPages',
          _list([
            {
              'type': 'appCustomProductPages',
              'id': 'p1',
              'attributes': {
                'name': 'Verano',
                'url': 'https://apps.apple.com/x',
                'visible': true
              },
              'relationships': {
                'appCustomProductPageVersions': {
                  'data': [
                    {'type': 'appCustomProductPageVersions', 'id': 'v9'},
                    {'type': 'appCustomProductPageVersions', 'id': 'v10'},
                  ]
                }
              },
            }
          ], [
            _version('v9', '9', 'APPROVED'),
            _version('v10', '10', 'PREPARE_FOR_SUBMISSION'),
          ]),
          query: const {'include': 'appCustomProductPageVersions'})
    ])).readPages('111');
    final p = pages.single;
    expect((p.name, p.url, p.visible),
        ('Verano', 'https://apps.apple.com/x', true));
    expect(p.latest!.id, 'v10');
    expect(p.latest!.editable, isTrue);
    expect(p.live!.id, 'v9');
    expect((p.published, p.canStartVersion), (true, false));
    expect(p.latest!.deepLink, 'app://10');
  });

  test('idiomas con capturas y palabras clave', () async {
    final s = FakeStore([
      Route(
          'GET',
          '/v1/appCustomProductPageVersions/v1'
              '/appCustomProductPageLocalizations',
          _list([
            {
              'type': 'appCustomProductPageLocalizations',
              'id': 'l1',
              'attributes': {'locale': 'es-ES', 'promotionalText': 'Hola'},
            },
            {
              'type': 'appCustomProductPageLocalizations',
              'id': 'l2',
              'attributes': {'locale': 'en-US', 'promotionalText': null},
            },
          ])),
      for (final l in ['l1', 'l2']) ...[
        Route('GET', '/v1/appCustomProductPageLocalizations/$l/placements',
            fixture('screenshots/apple_placements.json')),
        Route(
            'GET',
            '/v1/appCustomProductPageLocalizations/$l/searchKeywords',
            _list([
              if (l == 'l1') {'type': 'appKeywords', 'id': 'notas'}
            ])),
      ],
    ]);
    final c = await client(s).readContent('v1');
    expect(c.keys, ['es-ES', 'en-US']);
    expect((c['es-ES']!.id, c['es-ES']!.promo), ('l1', 'Hola'));
    expect(c['es-ES']!.keywords, ['notas']);
    expect(c['en-US']!.promo, '');
    expect(c['es-ES']!.shots, isNotEmpty);
    expect(c['es-ES']!.shots.every((p) => p.placementType == kAppleScreenshot),
        isTrue);
  });

  test('un fallo de la tienda se ve', () async {
    await expectLater(
        client(FakeStore([
          Route('GET', '/v1/apps/111/appCustomProductPages',
              '{"errors":[{"detail":"FORBIDDEN"}]}',
              status: 403)
        ])).readPages('111'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)));
  });

  test('tamaños: sin iPhone ni iPad propios, los de las versiones', () async {
    final groups = await client(FakeStore([
      Route('GET', '/v1/appAssetLibraryRefData',
          fixture('screenshots/apple_refdata.json'))
    ])).readPageShotGroups();
    expect(groups.map((g) => g.id), contains(kIphone));
    expect(groups.any((g) => g.creative || g.id == 'WATCH_PROFILE'), isFalse);
  });

  group('peticiones', () {
    const r = kPageRequests;
    Map<String, dynamic> body(WriteRequest w) =>
        jsonDecode(jsonEncode(w.body)) as Map<String, dynamic>;

    test('página vacía: versión e idioma van incluidos', () {
      final b = body(r.createPage('111', 'N', const BlankPageSource('es-ES')));
      final version =
          b['data']['relationships']['appCustomProductPageVersions']['data'][0];
      final included = b['included'] as List;
      expect(included[0]['id'], version['id']);
      expect(
          included[1]['id'],
          included[0]['relationships']['appCustomProductPageLocalizations']
              ['data'][0]['id']);
      expect(included[1]['attributes'], {'locale': 'es-ES'});
    });

    test('desde la app o desde otra página, con su plantilla', () {
      Map<String, dynamic> rel(PageSource s) =>
          body(r.createPage('111', 'N', s))['data']['relationships']
              as Map<String, dynamic>;
      expect(
          rel(const AppVersionPageSource('av1', '2'))['appStoreVersionTemplate']
              ['data'],
          {'type': 'appStoreVersions', 'id': 'av1'});
      expect(
          rel(CopyPageSource(customPage('p1')))['customProductPageTemplate']
              ['data'],
          {'type': 'appCustomProductPages', 'id': 'p1'});
    });

    test('vaciar un texto o el enlace manda null', () {
      expect(body(r.patchLocale('l1', ''))['data']['attributes'],
          {'promotionalText': null});
      expect(body(r.patchVersion('v1', deepLink: ''))['data']['attributes'],
          {'deepLink': null});
    });

    test('palabras clave y revisión', () {
      expect(body(r.removeKeywords('l1', ['a']))['data'], [
        {'type': 'appKeywords', 'id': 'a'}
      ]);
      expect(body(r.addToReviewDraft('r1', 'v1'))['data']['relationships'], {
        'reviewSubmission': {
          'data': {'type': 'reviewSubmissions', 'id': 'r1'}
        },
        'appCustomProductPageVersion': {
          'data': {'type': 'appCustomProductPageVersions', 'id': 'v1'}
        },
      });
    });
  });
}
