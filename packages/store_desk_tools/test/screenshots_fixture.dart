// SPDX-License-Identifier: GPL-3.0-only
import 'package:store_desk_core/store_desk_core.dart';

// Datos de prueba de «Capturas» (gestion-de-versiones, fase 5): la app
// `shots` tiene una captura en App Store y un borrador para Google.

const shotsApp = LinkedApp(
    id: 'shots',
    name: 'Capturas',
    appleAppId: 'shots',
    googlePackage: 'com.ejemplo.capturas');

final _image = LibraryImage(
  id: 'f' * 64,
  fileName: 'nueva.png',
  format: 'png',
  width: 1080,
  height: 1920,
  fileSize: 1000,
  hasAlpha: false,
  addedAt: DateTime.utc(2026, 12, 10),
);

final shotsLocal = {
  'shots': AppScreenshots(library: [
    _image
  ], draft: {
    const ShotSlot(Store.google, 'es-ES', 'phoneScreenshots'): [_image.id],
  }),
};

final shotsAppleState = AppleShotsState(
  versionId: 'v230',
  versionString: '2.3.0',
  platform: 'IOS',
  editable: true,
  localeIds: const {'es-ES': 'vl-es', 'en-US': 'vl-en'},
  groups: const [
    AppleShotGroup(
        id: 'IPHONE_TEST',
        platform: 'IPHONE_APP_STORE',
        maxCount: 10,
        specs: []),
    AppleShotGroup(
        id: 'IPHONE_TEST',
        placementType: kAppleHeader,
        platform: 'IPHONE_APP_STORE',
        maxCount: 1,
        specs: []),
  ],
  placements: const {
    'vl-es': [
      AppleShotPlacement(id: 'p1', group: 'IPHONE_TEST', fileName: 'vieja.png'),
      AppleShotPlacement(
          id: 'p2',
          group: 'IPHONE_TEST',
          fileName: 'cabecera.png',
          placementType: kAppleHeader),
    ],
  },
);
