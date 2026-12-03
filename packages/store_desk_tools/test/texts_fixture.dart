// SPDX-License-Identifier: GPL-3.0-only
import 'package:store_desk_core/store_desk_core.dart';

/// Lectura de App Store que sirve el entorno de prueba (nunca la red).
final textsApple = AppleListingSnapshot(
  editableInfo:
      const AppleInfoRef(id: 'info1', state: 'PREPARE_FOR_SUBMISSION'),
  editableVersion: const AppleVersionRef(
    id: 'ver1',
    platform: 'IOS',
    versionString: '1.0',
    state: 'PREPARE_FOR_SUBMISSION',
  ),
  platforms: const ['IOS'],
  platform: 'IOS',
  locales: {
    'en-US': AppleLocaleTexts(
      values: {
        ListingField.appleName: 'Demo',
        ListingField.appleSubtitle: 'Sub',
        ListingField.appleDescription: 'Descripción',
      },
      infoLocId: 'il1',
      versionLocId: 'vl1',
    ),
  },
);

final textsGoogleReadAt = DateTime.utc(2026, 11, 30, 9, 15);

final textsGoogle = GoogleListingSnapshot(
  defaultLanguage: 'en-US',
  locales: {
    'en-US': {
      ListingField.googleTitle: 'Demo',
      ListingField.googleShortDescription: 'Corta',
      ListingField.googleFullDescription: 'Larga',
    },
  },
);

final textsDraft = ListingDraft(edits: {
  const DraftKey(
    store: Store.apple,
    platform: 'IOS',
    locale: 'en-US',
    field: ListingField.appleName,
  ): const DraftValue(base: 'Demo', value: 'Demo Pro'),
  const DraftKey(
    store: Store.google,
    locale: 'en-US',
    field: ListingField.googleTitle,
  ): const DraftValue(base: 'Demo', value: 'Demo Play'),
  // Pasa de 80 caracteres: el plan lo omite con su motivo.
  const DraftKey(
    store: Store.google,
    locale: 'en-US',
    field: ListingField.googleShortDescription,
  ): DraftValue(base: 'Corta', value: 'x' * 81),
});

const textsApp = LinkedApp(
  id: 'texts',
  name: 'Textos',
  appleAppId: 'texts',
  googlePackage: 'com.ejemplo.texts',
);
const textsNoCacheApp = LinkedApp(
  id: 'nocache',
  name: 'Sin lectura',
  appleAppId: 'nocache',
  googlePackage: 'com.ejemplo.nocache',
);
const textsFailApp = LinkedApp(
  id: 'textsfail',
  name: 'Fallo textos',
  appleAppId: 'textsfail',
  googlePackage: 'com.ejemplo.fail',
);
const textsGoogleOnlyApp = LinkedApp(
  id: 'googleonly',
  name: 'Solo Google',
  googlePackage: 'com.ejemplo.googleonly',
);
const textsCleanApp = LinkedApp(
  id: 'textsclean',
  name: 'Sin borrador',
  appleAppId: 'textsclean',
);

final textsLocal = LocalData(
  apps: const [
    textsApp,
    textsNoCacheApp,
    textsFailApp,
    textsGoogleOnlyApp,
    textsCleanApp,
  ],
  listingDrafts: {
    'texts': textsDraft,
    'nocache': textsDraft,
    'textsfail': textsDraft,
    'googleonly': ListingDraft(edits: {
      for (final e in textsDraft.edits.entries)
        if (e.key.store == Store.google) e.key: e.value,
    }),
  },
  googleListingCache: {
    'texts': CachedGoogleListing(
      snapshot: textsGoogle,
      readAt: textsGoogleReadAt,
    ),
    'textsfail': CachedGoogleListing(
      snapshot: textsGoogle,
      readAt: textsGoogleReadAt,
    ),
    'googleonly': CachedGoogleListing(
      snapshot: textsGoogle,
      readAt: textsGoogleReadAt,
    ),
  },
);
