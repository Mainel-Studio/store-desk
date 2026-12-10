import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Modelo común de versiones (spec gestion-de-versiones, fase 1).

AppleStoreVersion _apple(String v,
        {String platform = 'IOS',
        String? state = 'READY_FOR_DISTRIBUTION',
        ApplePhasedRelease? phased}) =>
    AppleStoreVersion(
        id: '$platform-$v',
        platform: platform,
        versionString: v,
        state: state,
        phasedRelease: phased);

GoogleTrackRelease _google(String? name,
        {String track = 'production',
        String status = 'completed',
        double? fraction}) =>
    GoogleTrackRelease(
        track: track, name: name, status: status, userFraction: fraction);

void main() {
  group('appleReleaseStatus', () {
    test('cada familia de estados de Apple va a su estado común', () {
      expect(appleReleaseStatus('PREPARE_FOR_SUBMISSION', null),
          ReleaseStatus.draft);
      expect(
          appleReleaseStatus('DEVELOPER_REJECTED', null), ReleaseStatus.draft);
      expect(appleReleaseStatus('WAITING_FOR_REVIEW', null),
          ReleaseStatus.inReview);
      expect(appleReleaseStatus('IN_REVIEW', null), ReleaseStatus.inReview);
      expect(appleReleaseStatus('REJECTED', null), ReleaseStatus.rejected);
      expect(appleReleaseStatus('METADATA_REJECTED', null),
          ReleaseStatus.rejected);
      expect(appleReleaseStatus('PENDING_DEVELOPER_RELEASE', null),
          ReleaseStatus.readyToRelease);
      expect(appleReleaseStatus('READY_FOR_DISTRIBUTION', null),
          ReleaseStatus.released);
      expect(appleReleaseStatus('READY_FOR_SALE', 'COMPLETE'),
          ReleaseStatus.released);
      expect(appleReleaseStatus('READY_FOR_DISTRIBUTION', 'ACTIVE'),
          ReleaseStatus.releasing);
      expect(appleReleaseStatus('READY_FOR_DISTRIBUTION', 'PAUSED'),
          ReleaseStatus.paused);
      expect(appleReleaseStatus('REPLACED_WITH_NEW_VERSION', null),
          ReleaseStatus.replaced);
    });

    test('un estado desconocido o ausente no se inventa', () {
      expect(appleReleaseStatus('ALGO_NUEVO', null), ReleaseStatus.other);
      expect(appleReleaseStatus(null, null), ReleaseStatus.other);
    });
  });

  group('porcentaje de despliegue', () {
    test('Apple: el día del despliegue da su porcentaje fijo', () {
      for (var day = 1; day <= 7; day++) {
        final v = _apple('1.0',
            phased: ApplePhasedRelease(
                id: 'p', state: 'ACTIVE', currentDayNumber: day));
        expect(v.rolloutPercent, kApplePhasedPercents[day - 1]);
      }
      expect(
          _apple('1.0',
                  phased: ApplePhasedRelease(
                      id: 'p', state: 'PAUSED', currentDayNumber: 3))
              .rolloutPercent,
          5);
    });

    test('Apple: publicada sin despliegue = 100; sin publicar = null', () {
      expect(_apple('1.0').rolloutPercent, 100);
      expect(_apple('1.0', state: 'IN_REVIEW').rolloutPercent, isNull);
      expect(_apple('1.0', state: 'PREPARE_FOR_SUBMISSION').rolloutPercent,
          isNull);
    });

    test('Google: userFraction, completed = 100, draft = null', () {
      expect(
          _google('a', status: 'inProgress', fraction: 0.1).rolloutPercent, 10);
      expect(_google('a', status: 'halted', fraction: 0.05).rolloutPercent, 5);
      expect(_google('a', status: 'completed').rolloutPercent, 100);
      expect(_google('a', status: 'draft').rolloutPercent, isNull);
      expect(_google('a', status: 'inProgress').rolloutPercent, 100,
          reason: 'inProgress sin fracción es para todos');
    });
  });

  test('googleVersionLabel saca el número del nombre', () {
    expect(googleVersionLabel('43 (2.3.0)'), '2.3.0');
    expect(googleVersionLabel('2.3.0'), '2.3.0');
    expect(googleVersionLabel('  Release de verano '), 'Release de verano');
    expect(googleVersionLabel(''), isNull);
    expect(googleVersionLabel(null), isNull);
    expect(googleVersionLabel('()'), '()');
  });

  group('buildVersionRows', () {
    test('junta por número, de la más nueva a la más antigua', () {
      final rows = buildVersionRows(apple: [
        _apple('2.9.0'),
        _apple('2.10.0', state: 'PREPARE_FOR_SUBMISSION'),
        _apple('2.9.0', platform: 'MAC_OS'),
      ], google: [
        _google('50 (2.10.0)', track: 'internal'),
        _google('49 (2.9.0)'),
        _google('48 (2.8.1)'),
        _google(null, status: 'draft'),
      ]);

      expect(rows.map((r) => r.version), ['2.10.0', '2.9.0', '2.8.1', null]);
      expect(rows[0].apple.single.versionString, '2.10.0');
      expect(rows[0].google.single.track, 'internal');
      expect(rows[1].apple.map((v) => v.platform), ['IOS', 'MAC_OS']);
      expect(rows[2].apple, isEmpty);
      expect(rows[3].google.single.status, 'draft');
    });

    test('con plataforma, solo las versiones de App Store de esa', () {
      final rows = buildVersionRows(
          apple: [_apple('1.0'), _apple('1.1', platform: 'MAC_OS')],
          applePlatform: 'MAC_OS');
      expect(rows.single.version, '1.1');
    });

    test('pistas en orden: producción, beta, alpha, interna, propias', () {
      final rows = buildVersionRows(google: [
        _google('1.0', track: 'mi-pista'),
        _google('1.0', track: 'internal'),
        _google('1.0', track: 'production'),
        _google('1.0', track: 'beta'),
      ]);
      expect(rows.single.google.map((r) => r.track),
          ['production', 'beta', 'internal', 'mi-pista']);
    });

    test('lo que no es número va detrás, por texto', () {
      expect(
          [
            'Verano',
            '1.0',
            '1.0.1',
            'Otoño',
          ]..sort(compareVersionsDesc),
          ['1.0.1', '1.0', 'Verano', 'Otoño']);
    });
  });

  test('la caché de Google sobrevive a guardarla y leerla', () {
    final cached = CachedGoogleTracks(
      snapshot: GoogleTracksSnapshot([
        GoogleTrackRelease(
          track: 'production',
          name: '41 (2.2.0)',
          versionCodes: ['41'],
          status: 'inProgress',
          userFraction: 0.2,
          releaseNotes: {'es-ES': 'Correcciones.'},
        ),
      ]),
      readAt: DateTime.utc(2026, 12, 10, 9),
    );
    final back = CachedGoogleTracks.fromJson(cached.toJson());
    expect(back.readAt, cached.readAt);
    expect(back.snapshot.toJson(), cached.snapshot.toJson());
  });

  test(
      'tabla de alcance: capturas de la versión en Apple y de la app en '
      'Google', () {
    expect(kVersionScope[VersionDatum.screenshots],
        (VersionScope.version, VersionScope.app));
    expect(kVersionScope.keys.toSet(), VersionDatum.values.toSet());
  });
}
