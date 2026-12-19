import 'dart:typed_data';

import 'models.dart';

// Capturas (spec gestion-de-versiones, fase 5). Solo imágenes: vídeos,
// icono y gráfico destacado quedan fuera de esta fase.

/// Formato, medidas y alfa de una imagen, leídos de su cabecera.
class ImageHeader {
  const ImageHeader({
    required this.format,
    required this.width,
    required this.height,
    required this.hasAlpha,
  });

  /// `png` o `jpeg`.
  final String format;
  final int width;
  final int height;

  /// PNG con canal alfa (tipo de color 4 o 6) o con transparencia (`tRNS`).
  final bool hasAlpha;
}

/// Lee la cabecera de un PNG o un JPEG. Null si no es ninguno de los dos o
/// está cortado.
ImageHeader? readImageHeader(Uint8List b) {
  int be16(int i) => (b[i] << 8) | b[i + 1];
  int be32(int i) =>
      (b[i] << 24) | (b[i + 1] << 16) | (b[i + 2] << 8) | b[i + 3];

  const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (b.length >= 33 && List.generate(8, (i) => b[i]).join() == png.join()) {
    // IHDR: siempre el primer bloque.
    if (String.fromCharCodes(b.sublist(12, 16)) != 'IHDR') return null;
    final w = be32(16);
    final h = be32(20);
    final colorType = b[25];
    var alpha = colorType == 4 || colorType == 6;
    // tRNS va antes de IDAT.
    var i = 8;
    while (!alpha && i + 8 <= b.length) {
      final len = be32(i);
      final type = String.fromCharCodes(b.sublist(i + 4, i + 8));
      if (type == 'tRNS') alpha = true;
      if (type == 'IDAT' || type == 'IEND') break;
      i += 12 + len;
    }
    return ImageHeader(format: 'png', width: w, height: h, hasAlpha: alpha);
  }

  if (b.length >= 4 && b[0] == 0xFF && b[1] == 0xD8) {
    var i = 2;
    while (i + 4 <= b.length) {
      if (b[i] != 0xFF) return null;
      final marker = b[i + 1];
      if (marker == 0xFF) {
        i++;
        continue;
      }
      if (marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD7)) {
        i += 2;
        continue;
      }
      final len = be16(i + 2);
      // SOF0..SOF15 salvo DHT (C4), JPG (C8) y DAC (CC).
      final sof = marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;
      if (sof) {
        if (i + 9 > b.length) return null;
        return ImageHeader(
            format: 'jpeg',
            width: be16(i + 7),
            height: be16(i + 5),
            hasAlpha: false);
      }
      i += 2 + len;
    }
  }
  return null;
}

/// Una imagen de la biblioteca local de una app. Su id es el sha256 del
/// fichero, así la misma imagen no se guarda dos veces.
class LibraryImage {
  const LibraryImage({
    required this.id,
    required this.fileName,
    required this.format,
    required this.width,
    required this.height,
    required this.fileSize,
    required this.hasAlpha,
    required this.addedAt,
  });

  /// sha256 en hexadecimal.
  final String id;
  final String fileName;
  final String format;
  final int width;
  final int height;
  final int fileSize;
  final bool hasAlpha;
  final DateTime addedAt;

  String get extension => format == 'jpeg' ? 'jpg' : 'png';
  String get mimeType => format == 'jpeg' ? 'image/jpeg' : 'image/png';

  Map<String, Object?> toJson() => {
        'id': id,
        'fileName': fileName,
        'format': format,
        'width': width,
        'height': height,
        'fileSize': fileSize,
        'hasAlpha': hasAlpha,
        'addedAt': addedAt.toUtc().toIso8601String(),
      };

  factory LibraryImage.fromJson(Map<String, Object?> j) => LibraryImage(
        id: j['id'] as String,
        fileName: j['fileName'] as String,
        format: j['format'] as String,
        width: (j['width'] as num).toInt(),
        height: (j['height'] as num).toInt(),
        fileSize: (j['fileSize'] as num).toInt(),
        hasAlpha: j['hasAlpha'] == true,
        addedAt: DateTime.parse(j['addedAt'] as String).toUtc(),
      );
}

/// Dónde va una lista de capturas: tienda, idioma y ranura. La ranura es un
/// grupo de App Store (`IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE`…, leído de la
/// ref data) o un `imageType` de Google (`phoneScreenshots`…).
class ShotSlot {
  const ShotSlot(this.store, this.locale, this.slot);
  final Store store;
  final String locale;
  final String slot;

  String toKeyString() => '${store.name}|$locale|$slot';

  factory ShotSlot.parse(String s) {
    final p = s.split('|');
    if (p.length != 3) throw FormatException('ShotSlot inválida: $s');
    return ShotSlot(Store.values.byName(p[0]), p[1], p[2]);
  }

  @override
  bool operator ==(Object other) =>
      other is ShotSlot &&
      other.store == store &&
      other.locale == locale &&
      other.slot == slot;

  @override
  int get hashCode => Object.hash(store, locale, slot);

  @override
  String toString() => toKeyString();
}

/// Tipos de captura de Google Play en esta fase.
const kGoogleShotTypes = [
  'phoneScreenshots',
  'sevenInchScreenshots',
  'tenInchScreenshots',
  'tvScreenshots',
  'wearScreenshots',
];

/// Imágenes promocionales de Google Play (fase 5b): una por idioma.
/// https://developers.google.com/android-publisher/api-ref/rest/v3/AppImageType
const kGooglePromoTypes = ['featureGraphic', 'icon', 'tvBanner'];

/// Todos los tipos de imagen de Google que gestiona Store Desk.
const kGoogleImageTypes = [...kGoogleShotTypes, ...kGooglePromoTypes];

/// Tipos de colocación de App Store que gestiona Store Desk y el prefijo de
/// su ranura en el borrador (las capturas no llevan prefijo).
const kAppleScreenshot = 'APP_SCREENSHOT';
const kAppleHeader = 'PRODUCT_PAGE_HEADER_ASSET';
const kAppleSearch = 'APP_STORE_SEARCH_RESULTS_ASSET';
const kApplePlacementPrefixes = {
  kAppleHeader: 'HEADER',
  kAppleSearch: 'SEARCH'
};
const kApplePlacementTypes = [kAppleScreenshot, kAppleHeader, kAppleSearch];

/// Ranura del borrador para un tipo de colocación y grupo de App Store.
String appleSlotId(String placementType, String group) {
  final p = kApplePlacementPrefixes[placementType];
  return p == null ? group : '$p:$group';
}

/// Tipo de colocación de una ranura de App Store.
String applePlacementTypeOf(String slotId) {
  for (final e in kApplePlacementPrefixes.entries) {
    if (slotId.startsWith('${e.value}:')) return e.key;
  }
  return kAppleScreenshot;
}

/// Clave en `appleAssets`: una imagen tiene un asset de capturas y otro
/// creativo (la categoría se fija al subirla y no cambia).
String appleAssetKey(String imageId, {required bool creative}) =>
    creative ? 'creative:$imageId' : imageId;

/// Capturas de una app en Store Desk: la biblioteca de imágenes, el
/// borrador (qué imágenes van en cada ranura, en orden) y qué asset de la
/// biblioteca de App Store corresponde a cada imagen ya subida.
class AppScreenshots {
  AppScreenshots({
    List<LibraryImage> library = const [],
    Map<ShotSlot, List<String>> draft = const {},
    Map<String, String> appleAssets = const {},
  })  : library = List.unmodifiable(library),
        draft = Map.unmodifiable({
          for (final e in draft.entries)
            e.key: List<String>.unmodifiable(e.value)
        }),
        appleAssets = Map.unmodifiable(appleAssets);

  final List<LibraryImage> library;
  final Map<ShotSlot, List<String>> draft;

  /// id de imagen local (sha256) → id de `appAssetLibraryImages`.
  final Map<String, String> appleAssets;

  bool get isEmpty => library.isEmpty && draft.isEmpty && appleAssets.isEmpty;

  LibraryImage? image(String id) =>
      library.where((i) => i.id == id).firstOrNull;

  AppScreenshots copyWith({
    List<LibraryImage>? library,
    Map<ShotSlot, List<String>>? draft,
    Map<String, String>? appleAssets,
  }) =>
      AppScreenshots(
        library: library ?? this.library,
        draft: draft ?? this.draft,
        appleAssets: appleAssets ?? this.appleAssets,
      );

  /// Añade [img] si no estaba (mismo sha256, misma imagen).
  AppScreenshots withImage(LibraryImage img) =>
      image(img.id) != null ? this : copyWith(library: [...library, img]);

  /// Quita una imagen de la biblioteca y de todas las ranuras.
  AppScreenshots withoutImage(String id) => copyWith(
        library: [
          for (final i in library)
            if (i.id != id) i
        ],
        draft: {
          for (final e in draft.entries)
            e.key: [
              for (final x in e.value)
                if (x != id) x
            ],
        },
      );

  /// Pone la lista de [slot]. Una lista vacía también es un cambio (quitar
  /// todas); para dejar la ranura sin tocar se usa [withoutSlot].
  AppScreenshots withSlot(ShotSlot slot, List<String> ids) =>
      copyWith(draft: {...draft, slot: ids});

  AppScreenshots withoutSlot(ShotSlot slot) =>
      copyWith(draft: Map.of(draft)..remove(slot));

  /// Solo lo de [store] en el borrador (la biblioteca va entera).
  AppScreenshots onlyStore(Store store) => copyWith(
        draft: {
          for (final e in draft.entries)
            if (e.key.store == store) e.key: e.value
        },
        appleAssets: store == Store.apple ? appleAssets : const {},
      );

  /// Todo menos lo de [store] en el borrador (la biblioteca va entera).
  AppScreenshots withoutStore(Store store) => copyWith(
        draft: {
          for (final e in draft.entries)
            if (e.key.store != store) e.key: e.value
        },
        appleAssets: store == Store.apple ? const {} : appleAssets,
      );

  /// Al unir dos apps: lo de esta gana; se suman las imágenes, las ranuras
  /// que esta no tiene y los assets de App Store.
  AppScreenshots fillFrom(AppScreenshots other) => AppScreenshots(
        library: [
          ...library,
          for (final i in other.library)
            if (image(i.id) == null) i
        ],
        draft: {...other.draft, ...draft},
        appleAssets: {...other.appleAssets, ...appleAssets},
      );

  Map<String, Object?> toJson() => {
        if (library.isNotEmpty)
          'library': [for (final i in library) i.toJson()],
        if (draft.isNotEmpty)
          'draft': {
            for (final e in draft.entries) e.key.toKeyString(): e.value,
          },
        if (appleAssets.isNotEmpty) 'appleAssets': appleAssets,
      };

  factory AppScreenshots.fromJson(Map<String, Object?> j) => AppScreenshots(
        library: [
          for (final i
              in ((j['library'] as List?) ?? const []).whereType<Map>())
            LibraryImage.fromJson(i.cast<String, Object?>()),
        ],
        draft: {
          for (final e in ((j['draft'] as Map?) ?? const {}).entries)
            ShotSlot.parse('${e.key}'): [
              for (final x in (e.value as List?) ?? const []) '$x'
            ],
        },
        appleAssets: {
          for (final e in ((j['appleAssets'] as Map?) ?? const {}).entries)
            '${e.key}': '${e.value}',
        },
      );
}

// ------------------------------------------------------- App Store (lectura)

/// Una especificación de imagen de la ref data de App Store.
class AppleImageSpec {
  const AppleImageSpec({
    required this.specId,
    required this.minWidth,
    required this.maxWidth,
    required this.minHeight,
    required this.maxHeight,
    this.alphaAllowed = false,
    this.maxFileSize,
    this.mimeTypes = const [],
  });
  final String specId;
  final int minWidth;
  final int maxWidth;
  final int minHeight;
  final int maxHeight;
  final bool alphaAllowed;
  final int? maxFileSize;
  final List<String> mimeTypes;

  bool fits(int w, int h) =>
      w >= minWidth && w <= maxWidth && h >= minHeight && h <= maxHeight;

  String get sizeLabel => minWidth == maxWidth && minHeight == maxHeight
      ? '$minWidth×$minHeight'
      : '$minWidth–$maxWidth×$minHeight–$maxHeight';
}

/// Un grupo de capturas de App Store (`placementGroup`) para las versiones.
class AppleShotGroup {
  const AppleShotGroup({
    required this.id,
    required this.platform,
    this.displayClass,
    required this.maxCount,
    required this.specs,
    this.placementType = kAppleScreenshot,
  });

  /// `APP_SCREENSHOT`, `PRODUCT_PAGE_HEADER_ASSET` o
  /// `APP_STORE_SEARCH_RESULTS_ASSET`.
  final String placementType;

  /// Ranura en el borrador (`HEADER:IPHONE_…` para la cabecera).
  String get slotId => appleSlotId(placementType, id);

  /// Cabecera o búsqueda: assets de categoría `CREATIVE_ASSETS`.
  bool get creative => placementType != kAppleScreenshot;

  String get category =>
      creative ? 'CREATIVE_ASSETS' : 'APP_SCREENSHOTS_AND_PREVIEWS';

  /// `IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE`, `MAC_PROFILE`…
  final String id;

  /// `IPHONE_APP_STORE`, `IPAD_APP_STORE`, `MAC_APP_STORE`…
  final String platform;
  final String? displayClass;
  final int maxCount;
  final List<AppleImageSpec> specs;

  /// Obligatoria según «Screenshot specifications» de Apple (2026-12):
  /// iPhone con Dynamic Island mediano, iPad de 13" (si la app va en iPad)
  /// y Mac. Las demás son opcionales: App Store escala las de otro tamaño.
  /// https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications
  bool get required =>
      !creative &&
      (displayClass == 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY' ||
          displayClass == 'IPAD_13_DISPLAY' ||
          platform == 'MAC_APP_STORE');

  /// Las que se enseñan sin pedir «todos los dispositivos»: las
  /// obligatorias, las de los iPhone actuales y las de plataformas con un
  /// solo tamaño (Mac, TV, Vision Pro).
  bool get main =>
      required ||
      kAppleMainDisplayClasses.contains(displayClass) ||
      displayClass == null ||
      displayClass == 'DEFAULT';
}

/// Orden de los dispositivos en la pantalla: primero los habituales.
const kAppleMainDisplayClasses = [
  'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY',
  'IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY',
  'IPHONE_DUO',
  'IPAD_13_DISPLAY',
];

/// Grupos ordenados: obligatorios, habituales, y luego el resto como vienen.
List<AppleShotGroup> sortAppleShotGroups(List<AppleShotGroup> groups) {
  int rank(AppleShotGroup g) {
    final i = kAppleMainDisplayClasses.indexOf(g.displayClass ?? '');
    if (g.required) return i < 0 ? 0 : i;
    return i < 0 ? (g.main ? 50 : 100) : 10 + i;
  }

  final indexed = groups.indexed.toList()
    ..sort((a, b) {
      final r = rank(a.$2).compareTo(rank(b.$2));
      return r != 0 ? r : a.$1.compareTo(b.$1);
    });
  return [for (final (_, g) in indexed) g];
}

/// Plataformas de colocación que corresponden a una plataforma de versión.
const kAppleShotPlatforms = {
  'IOS': ['IPHONE_APP_STORE', 'IPAD_APP_STORE'],
  'MAC_OS': ['MAC_APP_STORE'],
  'TV_OS': ['TV_APP_STORE'],
  'VISION_OS': ['VISION_PRO_APP_STORE'],
};

/// Plataforma de los grupos que valen para cualquier dispositivo. En la ref
/// data real (2026-12-10) la cabecera y la búsqueda solo tienen
/// `DEFAULT_PROFILE`, con esta plataforma.
const kAppleAnyPlatform = 'ANY';

/// Grupos de capturas de versión que admite [versionPlatform], más los que
/// valen para cualquier dispositivo.
List<AppleShotGroup> appleShotGroupsFor(
        List<AppleShotGroup> all, String versionPlatform) =>
    [
      for (final g in all)
        if (g.platform == kAppleAnyPlatform ||
            (kAppleShotPlatforms[versionPlatform] ?? const [])
                .contains(g.platform))
          g
    ];

/// Una captura colocada en una localización de versión.
class AppleShotPlacement {
  const AppleShotPlacement({
    required this.id,
    required this.group,
    this.imageId,
    this.state,
    this.thumbTemplate,
    this.fileName,
    this.placementType = kAppleScreenshot,
  });
  final String id;
  final String group;
  final String placementType;

  /// Ranura en el borrador, como [AppleShotGroup.slotId].
  String get slotId => appleSlotId(placementType, group);

  /// id de `appAssetLibraryImages`.
  final String? imageId;
  final String? state;

  /// `imageAsset.templateUrl` ({w}x{h}bb.{f}).
  final String? thumbTemplate;
  final String? fileName;

  String? thumbUrl(int w, int h) => thumbTemplate
      ?.replaceAll('{w}', '$w')
      .replaceAll('{h}', '$h')
      .replaceAll('{f}', 'png');
}

/// Un asset de la biblioteca de App Store, para seguir su proceso.
class AppleLibraryAsset {
  const AppleLibraryAsset({
    required this.id,
    required this.state,
    this.specId,
    this.stateDetail,
  });
  final String id;
  final String state;
  final String? specId;
  final String? stateDetail;

  bool get ready =>
      state != 'AWAITING_UPLOAD' &&
      state != 'UPLOAD_COMPLETE' &&
      state != 'FAILED';
}

/// Una parte de la subida de un asset (de `uploadOperations`).
class UploadOperation {
  const UploadOperation({
    required this.method,
    required this.url,
    required this.offset,
    required this.length,
    this.headers = const {},
  });
  final String method;
  final String url;
  final int offset;
  final int length;
  final Map<String, String> headers;
}

// ---------------------------------------------------------- Google (lectura)

/// Una captura de la ficha de Google Play.
class GoogleShot {
  const GoogleShot({required this.id, this.url, this.sha256});
  final String id;
  final String? url;
  final String? sha256;
}

/// Capturas de la ficha de Google: (idioma, tipo) → lista en orden.
class GoogleShotsSnapshot {
  GoogleShotsSnapshot(Map<(String, String), List<GoogleShot>> shots,
      {Set<String>? locales})
      : shots = Map.unmodifiable(shots),
        locales =
            Set.unmodifiable(locales ?? {for (final k in shots.keys) k.$1});
  final Map<(String, String), List<GoogleShot>> shots;

  /// Idiomas de la ficha. Una ranura de uno de ellos que no está en [shots]
  /// no se ha leído (para ahorrar cuota), no es que falte el idioma.
  final Set<String> locales;

  /// True si [locale] + [type] es de la ficha pero no se ha leído.
  bool unread(String locale, String type) =>
      locales.contains(locale) && !shots.containsKey((locale, type));

  List<GoogleShot> of(String locale, String type) =>
      shots[(locale, type)] ?? const [];
}
