import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Lectura de la ficha de App Store (spec textos-de-ficha, CA-1, CA-6, CA-18).
// Rutas verificadas en la documentación de App Store Connect el 2026-12-02.

String _f(String name) => fixture('listing/$name');

Route _infos([String file = 'apple_app_infos.json']) =>
    Route('GET', '/v1/apps/111/appInfos', _f(file),
        query: const {'limit': '200'});

Route _versions([String file = 'apple_versions.json']) =>
    Route('GET', '/v1/apps/111/appStoreVersions', _f(file),
        query: const {'limit': '200'});

Route _infoLocs(String id, String file) =>
    Route('GET', '/v1/appInfos/$id/appInfoLocalizations', _f(file),
        query: const {'limit': '200'});

Route _versionLocs(String id, String file) => Route(
    'GET', '/v1/appStoreVersions/$id/appStoreVersionLocalizations', _f(file),
    query: const {'limit': '200'});

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  AscClient client(FakeStore s) =>
      AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: s.client);

  group('readListing', () {
    test('info y versión publicadas y editables: valores de las editables',
        () async {
      final s = FakeStore([
        _infos(),
        _versions(),
        // Solo las editables: pedir las localizaciones de la publicada
        // sería una petición inesperada y rompería el test.
        _infoLocs('info-edit', 'apple_info_locs_edit.json'),
        _versionLocs('ver-edit', 'apple_version_locs_edit.json'),
      ]);
      final snap = await client(s).readListing('111');

      expect(snap.editableInfo?.id, 'info-edit');
      expect(snap.editableInfo?.state, 'PREPARE_FOR_SUBMISSION');
      expect(snap.liveInfo?.id, 'info-live');
      // El estado cae a appStoreState cuando no hay state.
      expect(snap.liveInfo?.state, 'READY_FOR_DISTRIBUTION');
      expect(snap.editableVersion?.id, 'ver-edit');
      expect(snap.editableVersion?.versionString, '1.1');
      expect(snap.editableVersion?.platform, 'IOS');
      expect(snap.liveVersion?.id, 'ver-live');
      expect(snap.platforms, ['IOS', 'MAC_OS']);
      expect(snap.platform, 'IOS');
      expect(snap.infoEditable, isTrue);
      expect(snap.versionEditable, isTrue);

      final en = snap.locales['en-US']!;
      expect(en.infoLocId, 'il-en');
      expect(en.versionLocId, 'vl-en');
      expect(en.values, {
        ListingField.appleName: 'Demo App',
        ListingField.appleSubtitle: 'Draft subtitle',
        ListingField.appleDescription: 'Edit description',
        ListingField.appleKeywords: 'demo,app',
        ListingField.applePromotionalText: 'Edit promo',
        ListingField.appleWhatsNew: 'Edit news',
      });
    });

    test('atributos nulos se omiten de values', () async {
      final s = FakeStore([
        _infos(),
        _versions(),
        _infoLocs('info-edit', 'apple_info_locs_edit.json'),
        _versionLocs('ver-edit', 'apple_version_locs_edit.json'),
      ]);
      final es = (await client(s).readListing('111')).locales['es-ES']!;
      expect(es.values, {
        ListingField.appleName: 'Demo App ES',
        ListingField.appleDescription: 'Descripción',
      });
    });

    test('un idioma que solo está en una de las listas también aparece',
        () async {
      final s = FakeStore([
        _infos(),
        _versions(),
        _infoLocs('info-edit', 'apple_info_locs_edit.json'),
        _versionLocs('ver-edit', 'apple_version_locs_edit.json'),
      ]);
      final snap = await client(s).readListing('111');
      final de = snap.locales['de-DE']!;
      expect(de.infoLocId, 'il-de');
      expect(de.versionLocId, isNull);
      expect(
          de.values.keys, {ListingField.appleName, ListingField.appleSubtitle});
      final fr = snap.locales['fr-FR']!;
      expect(fr.infoLocId, isNull);
      expect(fr.versionLocId, 'vl-fr');
      expect(fr.values, {
        ListingField.appleDescription: 'Description FR',
        ListingField.appleKeywords: 'demo',
      });
    });

    test('sin versión editable (CA-6): valores de la publicada', () async {
      final s = FakeStore([
        _infos('apple_app_infos_live_only.json'),
        _versions('apple_versions_live_only.json'),
        _infoLocs('info-live', 'apple_info_locs_live.json'),
        _versionLocs('ver-live', 'apple_version_locs_live.json'),
      ]);
      final snap = await client(s).readListing('111');
      expect(snap.editableVersion, isNull);
      expect(snap.liveVersion?.id, 'ver-live');
      expect(snap.versionEditable, isFalse);
      final en = snap.locales['en-US']!;
      expect(en.versionLocId, 'vl-live-en');
      expect(en.values[ListingField.appleDescription], 'Live description');
      expect(en.values[ListingField.appleWhatsNew], 'Live news');
    });

    test('sin info editable (CA-18): el nombre sale de la publicada', () async {
      final s = FakeStore([
        _infos('apple_app_infos_live_only.json'),
        _versions(),
        _infoLocs('info-live', 'apple_info_locs_live.json'),
        _versionLocs('ver-edit', 'apple_version_locs_edit.json'),
      ]);
      final snap = await client(s).readListing('111');
      expect(snap.editableInfo, isNull);
      expect(snap.liveInfo?.id, 'info-live');
      expect(snap.infoEditable, isFalse);
      expect(snap.versionEditable, isTrue);
      final en = snap.locales['en-US']!;
      expect(en.infoLocId, 'il-live-en');
      expect(en.values[ListingField.appleName], 'Demo App Live');
    });

    test('varias plataformas sin argumento: IOS', () async {
      final s = FakeStore([
        _infos(),
        _versions(),
        _infoLocs('info-edit', 'apple_info_locs_edit.json'),
        _versionLocs('ver-edit', 'apple_version_locs_edit.json'),
      ]);
      final snap = await client(s).readListing('111');
      expect(snap.platform, 'IOS');
      expect(snap.platforms, ['IOS', 'MAC_OS']);
    });

    test('con el argumento platform se usan las versiones de esa plataforma',
        () async {
      final s = FakeStore([
        _infos(),
        _versions(),
        _infoLocs('info-edit', 'apple_info_locs_edit.json'),
        _versionLocs('ver-mac', 'apple_version_locs_live.json'),
      ]);
      final snap = await client(s).readListing('111', platform: 'MAC_OS');
      expect(snap.platform, 'MAC_OS');
      expect(snap.editableVersion?.id, 'ver-mac');
      expect(snap.liveVersion, isNull);
      expect(snap.locales['en-US']!.versionLocId, 'vl-live-en');
    });

    test('sin IOS y sin argumento: la primera plataforma', () async {
      final s = FakeStore([
        _infos('apple_app_infos_live_only.json'),
        _versions('apple_versions_no_ios.json'),
        _infoLocs('info-live', 'apple_info_locs_live.json'),
        _versionLocs('ver-tv', 'apple_version_locs_live.json'),
      ]);
      final snap = await client(s).readListing('111');
      expect(snap.platform, 'TV_OS');
      expect(snap.liveVersion?.id, 'ver-tv');
    });

    test('una sola plataforma sin IOS es la elegida', () async {
      final s = FakeStore([
        _infos('apple_app_infos_live_only.json'),
        Route('GET', '/v1/apps/111/appStoreVersions', '''
{"data":[{"type":"appStoreVersions","id":"ver-mac","attributes":{"platform":"MAC_OS","versionString":"2.0","appVersionState":"READY_FOR_SALE"}}]}'''),
        _infoLocs('info-live', 'apple_info_locs_live.json'),
        _versionLocs('ver-mac', 'apple_version_locs_live.json'),
      ]);
      final snap = await client(s).readListing('111');
      expect(snap.platform, 'MAC_OS');
      expect(snap.liveVersion?.id, 'ver-mac');
    });

    test('app sin versiones: platform null y sin textos de versión', () async {
      final s = FakeStore([
        _infos('apple_app_infos_live_only.json'),
        Route('GET', '/v1/apps/111/appStoreVersions', '{"data":[]}'),
        _infoLocs('info-live', 'apple_info_locs_live.json'),
      ]);
      final snap = await client(s).readListing('111');
      expect(snap.platform, isNull);
      expect(snap.platforms, isEmpty);
      expect(snap.editableVersion, isNull);
      expect(snap.liveVersion, isNull);
      expect(snap.locales['en-US']!.versionLocId, isNull);
    });

    test('403 en appInfos: ApiException, no un snapshot parcial', () async {
      final s = FakeStore([
        Route('GET', '/v1/apps/111/appInfos', _f('apple_forbidden.json'),
            status: 403),
      ]);
      await expectLater(
        client(s).readListing('111'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)),
      );
    });

    test('403 en las localizaciones también propaga el error', () async {
      final s = FakeStore([
        _infos(),
        _versions(),
        _infoLocs('info-edit', 'apple_info_locs_edit.json'),
        Route(
            'GET',
            '/v1/appStoreVersions/ver-edit/appStoreVersionLocalizations',
            _f('apple_forbidden.json'),
            status: 403),
      ]);
      await expectLater(
        client(s).readListing('111'),
        throwsA(isA<ApiException>()),
      );
    });

    test('todas las peticiones van al host de App Store Connect', () async {
      final s = FakeStore([
        _infos(),
        _versions(),
        _infoLocs('info-edit', 'apple_info_locs_edit.json'),
        _versionLocs('ver-edit', 'apple_version_locs_edit.json'),
      ]);
      await client(s).readListing('111');
      expect(s.requests, hasLength(4));
      for (final r in s.requests) {
        expect(r.method, 'GET');
        expect(r.url.origin, 'https://api.appstoreconnect.apple.com');
      }
    });

    group('fix ronda 1', () {
      String ver(String id, String plat, String v, String attrs) =>
          '{"type":"appStoreVersions","id":"$id","attributes":{"platform":"$plat","versionString":"$v",$attrs}}';
      Route verRoute(List<String> items) => Route('GET',
          '/v1/apps/111/appStoreVersions', '{"data":[${items.join(',')}]}');
      const locsEmpty = '{"data":[]}';

      test('A1: la info publicada gana a una en revisión listada antes',
          () async {
        final s = FakeStore([
          Route('GET', '/v1/apps/111/appInfos', """
{"data":[
 {"type":"appInfos","id":"info-rev","attributes":{"state":"WAITING_FOR_REVIEW"}},
 {"type":"appInfos","id":"info-live","attributes":{"state":"READY_FOR_DISTRIBUTION"}}
]}"""),
          verRoute([]),
          _infoLocs('info-live', 'apple_info_locs_live.json'),
        ]);
        final snap = await client(s).readListing('111');
        expect(snap.liveInfo?.id, 'info-live');
        expect(snap.locales['en-US']!.values[ListingField.appleName],
            'Demo App Live');
        expect(s.to('/v1/appInfos/info-rev/appInfoLocalizations'), isEmpty);
      });

      test('A2a: la versión publicada gana a una en revisión listada antes',
          () async {
        final s = FakeStore([
          _infos('apple_app_infos_live_only.json'),
          verRoute([
            ver('ver-rev', 'IOS', '1.2',
                '"appVersionState":"WAITING_FOR_REVIEW"'),
            ver('ver-live', 'IOS', '1.1',
                '"appVersionState":"READY_FOR_DISTRIBUTION"'),
          ]),
          _infoLocs('info-live', 'apple_info_locs_live.json'),
          _versionLocs('ver-live', 'apple_version_locs_live.json'),
        ]);
        final snap = await client(s).readListing('111');
        expect(snap.liveVersion?.id, 'ver-live');
        expect(snap.liveVersion?.versionString, '1.1');
        expect(snap.locales['en-US']!.values[ListingField.appleDescription],
            'Live description');
      });

      test('A2b: solo una versión en revisión se muestra de solo lectura',
          () async {
        final s = FakeStore([
          _infos('apple_app_infos_live_only.json'),
          verRoute([
            ver('ver-rev', 'IOS', '1.0',
                '"appVersionState":"WAITING_FOR_REVIEW"'),
          ]),
          _infoLocs('info-live', 'apple_info_locs_live.json'),
          _versionLocs('ver-rev', 'apple_version_locs_live.json'),
        ]);
        final snap = await client(s).readListing('111');
        expect(snap.liveVersion?.id, 'ver-rev');
        expect(snap.liveVersion?.versionString, '1.0');
        expect(snap.versionEditable, isFalse);
        expect(snap.locales['en-US']!.values[ListingField.appleDescription],
            isNotNull);
      });

      test('A3: platform fuera de la lista lanza ArgumentError', () async {
        final s = FakeStore([
          _infos(),
          _versions(),
          _infoLocs('info-edit', 'apple_info_locs_edit.json'),
          _versionLocs('ver-edit', 'apple_version_locs_edit.json'),
        ]);
        await expectLater(client(s).readListing('111', platform: 'TV_OS'),
            throwsArgumentError);
      });

      test('A4: con MAC_OS primero y sin argumento, IOS', () async {
        final s = FakeStore([
          _infos('apple_app_infos_live_only.json'),
          verRoute([
            ver('ver-mac', 'MAC_OS', '2.0',
                '"appVersionState":"READY_FOR_SALE"'),
            ver('ver-ios', 'IOS', '1.0', '"appVersionState":"READY_FOR_SALE"'),
          ]),
          _infoLocs('info-live', 'apple_info_locs_live.json'),
          _versionLocs('ver-ios', 'apple_version_locs_live.json'),
        ]);
        final snap = await client(s).readListing('111');
        expect(snap.platform, 'IOS');
        expect(snap.liveVersion?.id, 'ver-ios');
      });

      test('A5: la versión usa appStoreState si no hay appVersionState',
          () async {
        final s = FakeStore([
          _infos('apple_app_infos_live_only.json'),
          verRoute([
            ver('ver-old', 'IOS', '1.0',
                '"appStoreState":"PREPARE_FOR_SUBMISSION"'),
          ]),
          _infoLocs('info-live', 'apple_info_locs_live.json'),
          _versionLocs('ver-old', 'apple_version_locs_live.json'),
        ]);
        final snap = await client(s).readListing('111');
        expect(snap.editableVersion?.id, 'ver-old');
        expect(snap.versionEditable, isTrue);
      });

      test('A6: un next que no es de App Store Connect no se sigue', () async {
        final s = FakeStore([
          Route('GET', '/v1/apps/111/appInfos', """
{"data":[{"type":"appInfos","id":"info-live","attributes":{"state":"READY_FOR_SALE"}}],
 "links":{"next":"https://attacker.example/v1/x"}}"""),
        ]);
        await expectLater(client(s).readListing('111'), throwsArgumentError);
        expect(
            s.requests.where((r) => r.url.host == 'attacker.example'), isEmpty);
        expect(s.requests, hasLength(1));
      });

      test('A6b: un next legítimo del host de App Store Connect se sigue',
          () async {
        final s = FakeStore([
          Route('GET', '/v1/apps/111/appInfos', """
{"data":[{"type":"appInfos","id":"info-edit","attributes":{"state":"PREPARE_FOR_SUBMISSION"}}],
 "links":{"next":"https://api.appstoreconnect.apple.com/v1/apps/111/appInfos?cursor=2"}}""",
              query: const {'limit': '200'}),
          Route('GET', '/v1/apps/111/appInfos', """
{"data":[{"type":"appInfos","id":"info-live","attributes":{"state":"READY_FOR_SALE"}}]}""",
              query: const {'cursor': '2'}),
          verRoute([]),
          _infoLocs('info-edit', 'apple_info_locs_edit.json'),
        ]);
        final snap = await client(s).readListing('111');
        expect(snap.editableInfo?.id, 'info-edit');
        expect(snap.liveInfo?.id, 'info-live');
        expect(s.to('/v1/apps/111/appInfos'), hasLength(2));
      });

      for (final next in [
        '@evil.example/v1/x',
        ':443@evil.example/v1/x',
        '.evil.example/v1/x',
        'https://api.appstoreconnect.apple.com.evil.example/v1/x',
        'https://api.appstoreconnect.apple.com@evil.example/v1/x',
        'HTTPS://evil.example/v1/x',
        'http://api.appstoreconnect.apple.com/v1/x',
        'http://api.appstoreconnect.apple.com:443/v1/x',
        'https://api.appstoreconnect.apple.com:8443/v1/x',
      ]) {
        test('R2-H1: next «$next» no se sigue', () async {
          final s = FakeStore([
            Route('GET', '/v1/apps/111/appInfos', """
{"data":[{"type":"appInfos","id":"info-live","attributes":{"state":"READY_FOR_SALE"}}],
 "links":{"next":"$next"}}"""),
          ]);
          await expectLater(client(s).readListing('111'), throwsArgumentError);
          expect(s.requests, hasLength(1));
        });
      }

      test('R2-H2: solo una info en revisión se muestra de solo lectura',
          () async {
        final s = FakeStore([
          Route('GET', '/v1/apps/111/appInfos', """
{"data":[{"type":"appInfos","id":"info-rev","attributes":{"state":"WAITING_FOR_REVIEW"}}]}"""),
          verRoute([]),
          _infoLocs('info-rev', 'apple_info_locs_live.json'),
        ]);
        final snap = await client(s).readListing('111');
        expect(snap.liveInfo?.id, 'info-rev');
        expect(snap.infoEditable, isFalse);
        expect(snap.locales['en-US']!.values[ListingField.appleName],
            'Demo App Live');
      });

      test('R2-H3: una sola plataforma y otra pedida lanza ArgumentError',
          () async {
        final s = FakeStore([
          _infos('apple_app_infos_live_only.json'),
          verRoute([
            ver('ver-ios', 'IOS', '1.0', '"appVersionState":"READY_FOR_SALE"'),
          ]),
        ]);
        await expectLater(client(s).readListing('111', platform: 'MAC_OS'),
            throwsArgumentError);
      });

      test('A7: el appId se codifica en la ruta', () async {
        final s = FakeStore([
          Route('GET', '/v1/apps/a%2Fb/appInfos', '{"data":[]}'),
          Route('GET', '/v1/apps/a%2Fb/appStoreVersions', locsEmpty),
        ]);
        final snap = await client(s).readListing('a/b');
        expect(snap.platform, isNull);
        expect(s.requests, hasLength(2));
      });
    });
  });
}
