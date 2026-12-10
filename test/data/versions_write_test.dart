import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Peticiones para preparar una versión (spec gestion-de-versiones, fase 2,
// CA-4). Formas verificadas en la documentación oficial el 2026-12-10 (ver
// el plan, §4). Ninguna envía a revisión ni publica.

const _ascHost = 'https://api.appstoreconnect.apple.com';
const _play =
    'https://androidpublisher.googleapis.com/androidpublisher/v3/applications';

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  group('App Store', () {
    test('tipo de publicación: manual, tras aprobación y programada', () {
      final manual = AscClient.releaseTypeRequest('ver-1', 'MANUAL');
      expect(manual.method, 'PATCH');
      expect(manual.url, '$_ascHost/v1/appStoreVersions/ver-1');
      expect(manual.body, {
        'data': {
          'type': 'appStoreVersions',
          'id': 'ver-1',
          'attributes': {'releaseType': 'MANUAL'},
        },
      });

      final scheduled = AscClient.releaseTypeRequest('ver-1', 'SCHEDULED',
          earliestReleaseDate: DateTime.utc(2026, 12, 20, 8, 0, 0, 123));
      expect(scheduled.body['data']['attributes'], {
        'releaseType': 'SCHEDULED',
        'earliestReleaseDate': '2026-12-20T08:00:00Z',
      });

      expect(() => AscClient.releaseTypeRequest('ver-1', 'SCHEDULED'),
          throwsArgumentError,
          reason: 'programada sin fecha no se puede enviar');
      expect(() => AscClient.releaseTypeRequest('ver-1', 'NOW'),
          throwsArgumentError);
    });

    test('la versión nueva va como marcador en la URL y el cuerpo', () {
      final r = AscClient.releaseTypeRequest(kNewVersionId, 'AFTER_APPROVAL');
      expect(r.url, '$_ascHost/v1/appStoreVersions/$kNewVersionId');
      expect(r.body['data']['id'], kNewVersionId);
      expect(writeRequestHasPlaceholder(r), isTrue);
    });

    test('enlazar build', () {
      final r = AscClient.attachBuildRequest('ver-1', 'build-77');
      expect(r.method, 'PATCH');
      expect(r.url, '$_ascHost/v1/appStoreVersions/ver-1/relationships/build');
      expect(r.body, {
        'data': {'type': 'builds', 'id': 'build-77'},
      });
      expect(() => AscClient.attachBuildRequest('ver-1', kNewVersionId),
          throwsArgumentError);
    });

    test('despliegue en 7 días: activar queda inactivo, quitar es DELETE', () {
      final on = AscClient.enablePhasedReleaseRequest('ver-1');
      expect(on.method, 'POST');
      expect(on.url, '$_ascHost/v1/appStoreVersionPhasedReleases');
      expect(on.body['data']['attributes'], {'phasedReleaseState': 'INACTIVE'});
      expect(on.body['data']['relationships']['appStoreVersion']['data'],
          {'type': 'appStoreVersions', 'id': 'ver-1'});

      final off = AscClient.disablePhasedReleaseRequest('phased-1');
      expect(off.method, 'DELETE');
      expect(off.url, '$_ascHost/v1/appStoreVersionPhasedReleases/phased-1');
    });

    test('listBuilds pide solo builds válidas de ese número y plataforma',
        () async {
      final s = FakeStore([
        Route('GET', '/v1/builds', fixture('versions/apple_builds.json'),
            query: const {
              'filter[app]': '111',
              'filter[preReleaseVersion.version]': '2.3.0',
              'filter[preReleaseVersion.platform]': 'IOS',
              'filter[processingState]': 'VALID',
              'filter[expired]': 'false',
              'sort': '-uploadedDate',
            }),
      ]);
      final client = AscClient(
          AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: s.client);
      final builds = await client.listBuilds('111', '2.3.0', 'IOS');

      expect(builds.map((b) => '${b.id}:${b.version}'),
          ['build-77:77', 'build-76:76']);
      expect(builds.first.uploadedDate, DateTime.utc(2026, 12, 9, 18));
      expect(s.requests.every((r) => r.method == 'GET'), isTrue);
    });
  });

  group('Google Play', () {
    test('PUT de la pista con los lanzamientos tal cual y el borrador', () {
      final keep = PlayClient.trackReleasesFromJson('production',
          jsonDecode(fixture('versions/google_production.json')) as Map);
      final r = PlayClient.updateTrackRequest('com.x', 'edit-9', 'production', [
        for (final k in keep) k.raw!,
        {
          'name': '43 (2.3.0)',
          'versionCodes': ['43'],
          'status': 'draft',
        },
      ]);
      expect(r.method, 'PUT');
      expect(r.url, '$_play/com.x/edits/edit-9/tracks/production');
      final releases = r.body['releases'] as List;
      expect(releases, hasLength(3));
      expect(
          releases.first['countryTargeting'],
          {
            'countries': ['ES'],
            'includeRestOfWorld': true
          },
          reason: 'lo que Store Desk no entiende también se conserva');
      expect(r.body['track'], 'production');
    });

    test('con la edición por crear, la URL lleva el marcador', () {
      final r = PlayClient.updateTrackRequest(
          'com.x', kGoogleEditId, 'production', const []);
      expect(r.url, '$_play/com.x/edits/$kGoogleEditId/tracks/production');
      expect(writeRequestHasPlaceholder(r), isTrue);
    });

    test('readTrackInEdit y deleteEdit usan la edición abierta', () async {
      const edit = '/androidpublisher/v3/applications/com.x/edits/edit-9';
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', '$edit/tracks/production',
            fixture('versions/google_production.json')),
        Route('DELETE', edit, ''),
      ]);
      final client = PlayClient(
          GoogleCredentials(
              'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
          httpClient: s.client);
      final releases =
          await client.readTrackInEdit('com.x', 'edit-9', 'production');
      expect(releases.map((r) => r.status), ['inProgress', 'completed']);
      await client.deleteEdit('com.x', 'edit-9');
      expect(s.to(edit).single.method, 'DELETE');
      expect(s.requests.where((r) => r.url.path.endsWith(':commit')), isEmpty);
    });
  });
}
