// SPDX-License-Identifier: GPL-3.0-only
import 'package:store_desk_core/store_desk_core.dart';

/// Lectura de App Store que sirve el entorno de prueba (nunca la red).
AppleListingSnapshot textsAppleSnapshot({
  String name = 'Demo',
  String platform = 'IOS',
  List<String> platforms = const ['IOS'],
}) =>
    AppleListingSnapshot(
      editableInfo:
          const AppleInfoRef(id: 'info1', state: 'PREPARE_FOR_SUBMISSION'),
      editableVersion: AppleVersionRef(
        id: 'ver1',
        platform: platform,
        versionString: '1.0',
        state: 'PREPARE_FOR_SUBMISSION',
      ),
      platforms: platforms,
      platform: platform,
      locales: {
        'en-US': AppleLocaleTexts(
          values: {
            ListingField.appleName: name,
            ListingField.appleSubtitle: 'Sub',
            ListingField.appleDescription: 'Descripción',
          },
          infoLocId: 'il1',
          versionLocId: 'vl1',
        ),
      },
    );

final textsApple = textsAppleSnapshot();

/// Lo que lee el entorno de prueba para cada app (y plataforma pedida).
/// Una plataforma que la app no tiene lanza [ArgumentError], como `AscClient`.
AppleListingSnapshot textsAppleFor(String appId, {String? platform}) {
  const platforms = ['IOS', 'MAC_OS'];
  // Como `AscClient`: un valor vacío no lo rechaza la lectura.
  if (platform != null &&
      platform.trim().isNotEmpty &&
      !platforms.contains(platform)) {
    throw ArgumentError.value(
        platform, 'platform', 'la app no tiene versiones de esa plataforma');
  }
  return switch (appId) {
    'conflict' => textsAppleSnapshot(name: 'Renombrada en consola'),
    'twoplat' =>
      textsAppleSnapshot(platform: platform ?? 'IOS', platforms: platforms),
    _ => textsAppleSnapshot(),
  };
}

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

/// Su lectura de App Store falla con un [ArgumentError] que no es la
/// plataforma pedida (sin `--platform`) o con un [RangeError] (con ella).
const textsArgErrorApp = LinkedApp(
  id: 'textsargerr',
  name: 'Fallo de argumento',
  appleAppId: 'textsargerr',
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

const textsConflictApp = LinkedApp(
  id: 'conflict',
  name: 'Conflicto',
  appleAppId: 'conflict',
);
const textsAlreadyApp = LinkedApp(
  id: 'already',
  name: 'Ya igual',
  googlePackage: 'com.ejemplo.already',
);
const textsMissingApp = LinkedApp(
  id: 'missing',
  name: 'Falta obligatorio',
  appleAppId: 'missing',
);
const textsTwoPlatformsApp = LinkedApp(
  id: 'twoplat',
  name: 'Dos plataformas',
  appleAppId: 'twoplat',
);

const textsPendingApp = LinkedApp(
  id: 'pending',
  name: 'Versión pendiente',
  appleAppId: 'pending',
);

DraftKey _appleName(String platform) => DraftKey(
      store: Store.apple,
      platform: platform,
      locale: 'en-US',
      field: ListingField.appleName,
    );

final textsLocal = LocalData(
  apps: const [
    textsConflictApp,
    textsAlreadyApp,
    textsMissingApp,
    textsTwoPlatformsApp,
    textsPendingApp,
    textsApp,
    textsNoCacheApp,
    textsFailApp,
    textsArgErrorApp,
    textsGoogleOnlyApp,
    textsCleanApp,
  ],
  listingDrafts: {
    // Apple cambió el nombre en la consola: conflicto, no paso.
    'conflict': ListingDraft(edits: {
      _appleName('IOS'): const DraftValue(base: 'Demo', value: 'Demo Pro'),
    }),
    // La caché de Google ya vale lo que el borrador: nada que enviar.
    'already': ListingDraft(edits: {
      const DraftKey(
        store: Store.google,
        locale: 'en-US',
        field: ListingField.googleTitle,
      ): const DraftValue(base: 'Viejo', value: 'Demo'),
    }),
    // Idioma nuevo sin tocar: faltan los obligatorios.
    'missing': ListingDraft().withNewLocale(Store.apple, 'fr-FR', null),
    // MAC_OS primero a propósito: el orden del mapa no decide nada.
    'twoplat': ListingDraft(edits: {
      _appleName('MAC_OS'): const DraftValue(base: 'Demo', value: 'Nombre Mac'),
      _appleName('IOS'): const DraftValue(base: 'Demo', value: 'Nombre iOS'),
    }),
    // Se lee IOS pero la versión pendiente es de MAC_OS: el plan actúa sobre
    // MAC_OS. Un borrador sin plataforma también cuenta.
    'pending': ListingDraft(
      edits: {
        // Sin plataforma y antes que la específica: esta última gana.
        const DraftKey(
          store: Store.apple,
          platform: null,
          locale: 'en-US',
          field: ListingField.appleName,
        ): const DraftValue(base: 'Demo', value: 'Nombre genérico'),
        _appleName('IOS'): const DraftValue(base: 'Demo', value: 'Nombre iOS'),
        _appleName('MAC_OS'):
            const DraftValue(base: 'Demo', value: 'Nombre Mac'),
        const DraftKey(
          store: Store.apple,
          platform: null,
          locale: 'en-US',
          field: ListingField.appleSubtitle,
        ): const DraftValue(base: 'Sub', value: 'Sub nuevo'),
      },
      pendingVersion:
          const PendingVersion(platform: 'MAC_OS', versionString: '2.0'),
    ),
    'texts': textsDraft,
    'nocache': textsDraft,
    'textsfail': textsDraft,
    'googleonly': ListingDraft(edits: {
      for (final e in textsDraft.edits.entries)
        if (e.key.store == Store.google) e.key: e.value,
    }),
  },
  googleListingCache: {
    'already': CachedGoogleListing(
      snapshot: textsGoogle,
      readAt: textsGoogleReadAt,
    ),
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
