import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Lectura de versiones y lanzamientos (spec gestion-de-versiones, fase 1,
// CA-1 y CA-2). Rutas verificadas en la documentación oficial el 2026-12-10.

const _app = '/androidpublisher/v3/applications/com.x';
const _edits = '$_app/edits';
const _edit = '$_edits/edit-123';

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  group('AscClient.listVersions', () {
    AscClient client(FakeStore s) =>
        AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
            httpClient: s.client);

    List<Route> routes() => [
          Route('GET', '/v1/apps/111/appStoreVersions',
              fixture('versions/apple_versions_page2.json'),
              query: const {'cursor': 'Mg'}),
          Route('GET', '/v1/apps/111/appStoreVersions',
              fixture('versions/apple_versions.json'),
              query: const {
                'include': 'build,appStoreVersionPhasedRelease',
                'limit': '200',
              }),
        ];

    test('lee todas las páginas con build y despliegue', () async {
      final s = FakeStore(routes());
      final versions = await client(s).listVersions('111');

      expect(versions.map((v) => v.id), ['ver-230', 'ver-220', 'mac-220']);
      final draft = versions[0];
      expect(draft.platform, 'IOS');
      expect(draft.versionString, '2.3.0');
      expect(draft.state, 'PREPARE_FOR_SUBMISSION');
      expect(draft.status, ReleaseStatus.draft);
      expect(draft.build, isNull);
      expect(draft.phasedRelease, isNull);
      expect(draft.rolloutPercent, isNull);
      expect(draft.createdDate, DateTime.utc(2026, 12, 9, 18));

      final live = versions[1];
      expect(live.state, 'READY_FOR_DISTRIBUTION',
          reason: 'appVersionState manda sobre el obsoleto appStoreState');
      expect(live.releaseType, 'AFTER_APPROVAL');
      expect(live.build?.version, '41');
      expect(live.build?.processingState, 'VALID');
      expect(live.phasedRelease?.state, 'ACTIVE');
      expect(live.phasedRelease?.currentDayNumber, 4);
      expect(live.status, ReleaseStatus.releasing);
      expect(live.rolloutPercent, 10);

      final mac = versions[2];
      expect(mac.platform, 'MAC_OS');
      expect(mac.state, 'REPLACED_WITH_NEW_VERSION',
          reason: 'sin appVersionState se usa appStoreState');
      expect(mac.build, isNull,
          reason: 'una build que no viene en included no se inventa');
      expect(mac.status, ReleaseStatus.replaced);
    });

    test('solo lee: ninguna petición que no sea GET', () async {
      final s = FakeStore(routes());
      await client(s).listVersions('111');
      expect(s.requests.every((r) => r.method == 'GET'), isTrue);
      expect(s.requests.map((r) => r.url.host).toSet(),
          {'api.appstoreconnect.apple.com'});
    });

    test('un error de la tienda llega como ApiException', () async {
      final s = FakeStore([
        Route('GET', '/v1/apps/111/appStoreVersions',
            '{"errors":[{"status":"403","detail":"Sin permiso"}]}',
            status: 403),
      ]);
      await expectLater(client(s).listVersions('111'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)));
    });
  });

  group('PlayClient.readTracks', () {
    PlayClient client(FakeStore s) => PlayClient(
        GoogleCredentials(
            'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
        httpClient: s.client);

    List<String> sequence(FakeStore s) => s.requests
        .where((r) => r.url.host == 'androidpublisher.googleapis.com')
        .map((r) => '${r.method} ${r.url.path}')
        .toList();

    test('lee los lanzamientos de todas las pistas y borra la edición',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', _edits, fixture('listing/google_edit.json')),
        Route('GET', '$_edit/tracks', fixture('versions/google_tracks.json')),
        Route('GET', '$_edit/bundles', fixture('versions/google_bundles.json')),
        Route('DELETE', _edit, ''),
      ]);
      final snap = await client(s).readTracks('com.x');

      expect(sequence(s), [
        'POST $_edits',
        'GET $_edit/tracks',
        'GET $_edit/bundles',
        'DELETE $_edit',
      ]);
      expect(snap.bundleVersionCodes, ['41', '43']);
      expect(snap.releases.first.raw?['userFraction'], 0.2,
          reason: 'el JSON original se guarda para no tocarlo al preparar');
      expect(s.to('$_edit:commit'), isEmpty);
      expect(
          snap.releases.map((r) => '${r.track}:${r.name}:${r.status}'),
          [
            'production:41 (2.2.0):inProgress',
            'production:40 (2.1.0):completed',
            'internal:43 (2.3.0):completed',
            'internal:null:draft',
          ],
          reason: 'sin estado o sin pista no hay lanzamiento que mostrar');
      final rolling = snap.releases.first;
      expect(rolling.versionCodes, ['41']);
      expect(rolling.userFraction, 0.2);
      expect(rolling.rolloutPercent, 20);
      expect(rolling.statusKind, ReleaseStatus.releasing);
      expect(rolling.versionLabel, '2.2.0');
      expect(rolling.releaseNotes,
          {'en-US': 'Bug fixes.', 'es-ES': 'Correcciones.'});
      expect(snap.releases[3].versionCodes, ['42'],
          reason: 'un versionCode numérico se guarda como texto');
    });

    test('si tracks falla, lanza ese error y aun así borra la edición',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', _edits, fixture('listing/google_edit.json')),
        Route('GET', '$_edit/tracks', fixture('google/unauthorized.json'),
            status: 403),
        Route('DELETE', _edit, ''),
      ]);
      await expectLater(client(s).readTracks('com.x'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)));
      expect(sequence(s).last, 'DELETE $_edit');
    });

    test('si bundles falla, las pistas siguen valiendo y la edición se borra',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', _edits, fixture('listing/google_edit.json')),
        Route('GET', '$_edit/tracks', fixture('versions/google_tracks.json')),
        Route('GET', '$_edit/bundles', fixture('google/unauthorized.json'),
            status: 403),
        Route('DELETE', _edit, ''),
      ]);
      final snap = await client(s).readTracks('com.x');
      expect(snap.releases, hasLength(4));
      expect(snap.bundleVersionCodes, isEmpty);
      expect(sequence(s).last, 'DELETE $_edit');
    });
  });
}
