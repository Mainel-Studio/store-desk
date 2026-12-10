// SPDX-License-Identifier: GPL-3.0-only
import 'package:store_desk_core/store_desk_core.dart';

// Datos de prueba de «Versiones» (gestion-de-versiones, CA-3): la app
// `versions` tiene App Store y una lectura guardada de Google; `versionsnocache`
// no tiene lectura de Google; `versionsfail` falla al leer App Store.

final versionsGoogleReadAt = DateTime.utc(2026, 12, 10, 9);

const versionsApps = [
  LinkedApp(
      id: 'versions',
      name: 'Versiones',
      appleAppId: 'versions',
      googlePackage: 'com.ejemplo.versiones'),
  LinkedApp(
      id: 'versionsnocache',
      name: 'Sin lectura',
      appleAppId: 'versionsnocache',
      googlePackage: 'com.ejemplo.sinlectura'),
  LinkedApp(
      id: 'versionsfail',
      name: 'Fallo versiones',
      appleAppId: 'versionsfail',
      googlePackage: 'com.ejemplo.fallo'),
];

final versionsTracksCache = {
  'versions': CachedGoogleTracks(
    snapshot: GoogleTracksSnapshot([
      GoogleTrackRelease(
        track: 'production',
        name: '41 (2.2.0)',
        versionCodes: ['41'],
        status: 'inProgress',
        userFraction: 0.2,
        releaseNotes: {'es-ES': 'Correcciones.'},
      ),
      GoogleTrackRelease(
        track: 'internal',
        name: '43 (2.3.0)',
        versionCodes: ['43'],
        status: 'completed',
      ),
    ]),
    readAt: versionsGoogleReadAt,
  ),
  'versionsfail': CachedGoogleTracks(
    snapshot: GoogleTracksSnapshot([
      GoogleTrackRelease(
          track: 'production', name: '9 (1.0)', status: 'completed'),
    ]),
    readAt: versionsGoogleReadAt,
  ),
};

List<AppleStoreVersion> versionsAppleFor(String appId) => [
      AppleStoreVersion(
        id: '$appId-230',
        platform: 'IOS',
        versionString: '2.3.0',
        state: 'PREPARE_FOR_SUBMISSION',
        releaseType: 'MANUAL',
      ),
      AppleStoreVersion(
        id: '$appId-220',
        platform: 'IOS',
        versionString: '2.2.0',
        state: 'READY_FOR_DISTRIBUTION',
        build: const AppleBuildRef(id: 'b41', version: '41'),
        phasedRelease: const ApplePhasedRelease(
            id: 'p1', state: 'ACTIVE', currentDayNumber: 4),
      ),
      AppleStoreVersion(
        id: '$appId-mac',
        platform: 'MAC_OS',
        versionString: '2.2.0',
        state: 'READY_FOR_DISTRIBUTION',
      ),
    ];
