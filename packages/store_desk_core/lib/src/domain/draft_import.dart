// «Importar borrador» (02-DOCS/wiki/ftd/importar-borrador.md): textos de un
// JSON de fichas y capturas de una carpeta pasan al borrador local de una
// app. No lee ni escribe en las tiendas; solo prepara lo que luego se simula
// y se aplica con los botones de siempre.

import '../core/listing_text.dart';
import '../core/models.dart';
import '../core/screenshots.dart';
import 'screenshot_service.dart'
    show
        appleImageIssues,
        googleImageIssues,
        googleMaxImages,
        kGoogleMinPhoneShots;

/// Textos de un idioma del JSON de fichas.
class ImportedLocale {
  const ImportedLocale({
    required this.lang,
    this.appleLocale,
    this.googleLocale,
    this.apple = const {},
    this.google = const {},
  });

  /// Clave del idioma en el JSON y nombre de su carpeta de capturas.
  final String lang;
  final String? appleLocale;
  final String? googleLocale;
  final Map<ListingField, String> apple;
  final Map<ListingField, String> google;
}

const _appleKeys = {
  'name': ListingField.appleName,
  'subtitle': ListingField.appleSubtitle,
  'keywords': ListingField.appleKeywords,
  'promo': ListingField.applePromotionalText,
  'description': ListingField.appleDescription,
  'whats_new': ListingField.appleWhatsNew,
  'privacy_url': ListingField.applePrivacyPolicyUrl,
  'support_url': ListingField.appleSupportUrl,
};

const _googleKeys = {
  'title': ListingField.googleTitle,
  'short': ListingField.googleShortDescription,
  'full': ListingField.googleFullDescription,
};

/// Lee el JSON de fichas. Lanza [FormatException] si no tiene esa forma.
/// Los campos que no son texto o están vacíos no se importan.
List<ImportedLocale> parseListingImport(Object? json) {
  if (json is! Map || json.isEmpty) {
    throw const FormatException('El JSON no es un mapa de idiomas.');
  }
  final out = <ImportedLocale>[];
  for (final e in json.entries) {
    final v = e.value;
    if (e.key is! String || v is! Map) {
      throw FormatException('El idioma ${e.key} no tiene la forma esperada.');
    }
    final ios = v['ios_locale'];
    final play = v['play_locale'];
    if (ios is! String? || play is! String? || (ios == null && play == null)) {
      throw FormatException('El idioma ${e.key} no dice ios_locale ni '
          'play_locale.');
    }
    Map<ListingField, String> fields(Object? m, Map<String, ListingField> k) =>
        {
          if (m is Map)
            for (final f in k.entries)
              if (m[f.key] is String && (m[f.key] as String).trim().isNotEmpty)
                f.value: m[f.key] as String,
        };
    out.add(ImportedLocale(
      lang: e.key as String,
      appleLocale: ios,
      googleLocale: play,
      apple: fields(v['ios'], _appleKeys),
      google: fields(v['play'], _googleKeys),
    ));
  }
  return out;
}

/// Tipo de imagen según su carpeta y nombre.
enum ImportShotKind {
  iphone,
  ipad,
  google,

  /// `<idioma>/app-store/header.*`: cabecera de la página del producto.
  appleHeader,

  /// `<idioma>/app-store/search-results.*`: resultado de búsqueda.
  appleSearch,

  /// `<idioma>/google-play/feature-graphic.*`: gráfico destacado.
  googleFeature,

  /// `<idioma>/google-play/tablet-7/*`: capturas de tablet de 7".
  googleTablet7,

  /// `<idioma>/google-play/tablet-10/*`: capturas de tablet de 10".
  googleTablet10,
}

extension ImportShotKindStore on ImportShotKind {
  /// Va a Google Play (si no, a App Store).
  bool get isGoogle => const {
        ImportShotKind.google,
        ImportShotKind.googleFeature,
        ImportShotKind.googleTablet7,
        ImportShotKind.googleTablet10,
      }.contains(this);
}

/// Una imagen ya descrita, con su idioma y tipo.
class ImportedShot {
  const ImportedShot(this.lang, this.kind, this.image);
  final String lang;
  final ImportShotKind kind;
  final LibraryImage image;
}

/// Tipo de imagen de una ruta relativa a la carpeta elegida. Capturas en
/// `<idioma>/app-store/iphone/`, `<idioma>/app-store/ipad-13/` y
/// `<idioma>/google-play/`; imágenes promocionales en
/// `<idioma>/app-store/header.*`, `<idioma>/app-store/search-results.*` y
/// `<idioma>/google-play/feature-graphic.*`. Solo PNG o JPEG. null: no es
/// una imagen que se importe.
(String lang, ImportShotKind kind)? shotKindOf(
    List<String> segments, Set<String> langs) {
  if (segments.length < 3) return null;
  final name = segments.last.toLowerCase();
  final dot = name.lastIndexOf('.');
  if (dot < 0) return null;
  final ext = name.substring(dot + 1);
  if (!const {'png', 'jpg', 'jpeg'}.contains(ext)) return null;
  final stem = name.substring(0, dot);
  final dirs = segments.sublist(0, segments.length - 1);
  for (var i = dirs.length - 1; i >= 0; i--) {
    if (!langs.contains(dirs[i])) continue;
    final rest = dirs.sublist(i + 1).join('/');
    final kind = switch ((rest, stem)) {
      ('app-store/iphone', _) => ImportShotKind.iphone,
      ('app-store/ipad-13', _) => ImportShotKind.ipad,
      ('app-store', 'header') => ImportShotKind.appleHeader,
      ('app-store', 'search-results') => ImportShotKind.appleSearch,
      ('google-play', 'feature-graphic') => ImportShotKind.googleFeature,
      ('google-play/tablet-7', _) => ImportShotKind.googleTablet7,
      ('google-play/tablet-10', _) => ImportShotKind.googleTablet10,
      ('google-play', _) => ImportShotKind.google,
      _ => null,
    };
    if (kind != null) return (dirs[i], kind);
  }
  return null;
}

/// Lo que se importó y lo que se saltó, para enseñarlo antes de guardar.
class DraftImportResult {
  const DraftImportResult({
    required this.listing,
    required this.shots,
    required this.textEdits,
    required this.newLocales,
    required this.slots,
    required this.images,
    required this.skipped,
  });

  final ListingDraft listing;
  final AppScreenshots shots;

  /// Campos de texto que cambian respecto a la tienda.
  final int textEdits;

  /// Idiomas que la tienda no tenía (`App Store: it`, `Google Play: ja-JP`…).
  final List<String> newLocales;

  /// Ranuras de imágenes que se sustituyen.
  final List<ShotSlot> slots;
  final int images;

  /// Avisos legibles de lo que no se importó o habrá que revisar.
  final List<String> skipped;
}

const _devicePlatforms = ['IPHONE_APP_STORE', 'IPAD_APP_STORE'];

String _dirOf(ImportShotKind k) => switch (k) {
      ImportShotKind.iphone => 'app-store/iphone',
      ImportShotKind.ipad => 'app-store/ipad-13',
      ImportShotKind.appleHeader => 'app-store/header',
      ImportShotKind.appleSearch => 'app-store/search-results',
      ImportShotKind.google => 'google-play',
      ImportShotKind.googleFeature => 'google-play/feature-graphic',
      ImportShotKind.googleTablet7 => 'google-play/tablet-7',
      ImportShotKind.googleTablet10 => 'google-play/tablet-10',
    };

/// Une las fichas y las imágenes al borrador de la app.
///
/// [apple] y [google] son las fichas leídas ahora de cada tienda (null: la
/// app no está en esa tienda o no se pudo leer; entonces esa tienda se
/// salta y se avisa con [appleError] o [googleError] si se sabe por qué).
/// [appleGroups] son los grupos de imágenes de App Store. El borrador que
/// ya hubiera se conserva salvo en los campos y ranuras que se importan.
DraftImportResult importDraft({
  required List<ImportedLocale> locales,
  required ListingDraft draft,
  required AppScreenshots shots,
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
  String? appleError,
  String? googleError,
  List<ImportedShot> images = const [],
  List<AppleShotGroup> appleGroups = const [],
  bool hasApple = true,
  bool hasGoogle = true,
}) {
  var next = draft;
  var out = shots;
  final touched = <DraftKey>{};
  final added = <String>[];
  final skipped = <String>[];
  final slots = <ShotSlot>[];

  // ------------------------------------------------------------ Textos
  final applePlatform = draft.pendingVersion?.platform ?? apple?.platform;
  final appleReady = apple != null &&
      (apple.editableVersion != null || draft.pendingVersion != null);
  if (hasApple && apple == null) {
    skipped.add('App Store: no se pudo leer la ficha'
        '${appleError == null ? '' : ' ($appleError)'}; textos sin importar.');
  } else if (hasApple && !appleReady) {
    skipped.add('App Store: no hay versión editable; prepara una versión '
        'antes de importar los textos.');
  }
  if (hasGoogle && google == null) {
    skipped.add('Google Play: no se pudo leer la ficha'
        '${googleError == null ? '' : ' ($googleError)'}; textos sin importar.');
  }

  ListingDraft put(Store store, String? platform, String locale, ListingField f,
      String value, String current) {
    final key =
        DraftKey(store: store, platform: platform, locale: locale, field: f);
    final before = next.edits[key];
    final result =
        next.withEdit(key, before?.base ?? current, value, current: current);
    if (result.edits.containsKey(key)) {
      touched.add(key);
    } else {
      touched.remove(key);
    }
    return result;
  }

  final seen = <(Store, String), String>{};
  bool firstFor(Store store, String locale, String lang) {
    final other = seen[(store, locale)];
    if (other == null) {
      seen[(store, locale)] = lang;
      return true;
    }
    skipped.add('$lang: ${store == Store.apple ? 'App Store' : 'Google Play'} '
        '$locale ya viene de $other; se ignora.');
    return false;
  }

  final notEditable = <ListingField>{};
  for (final loc in locales) {
    final aLoc = loc.appleLocale;
    if (hasApple &&
        appleReady &&
        aLoc != null &&
        loc.apple.isNotEmpty &&
        firstFor(Store.apple, aLoc, loc.lang)) {
      final now = apple.locales[aLoc]?.values;
      if (now == null && !next.newLocales.containsKey((Store.apple, aLoc))) {
        next = next.withNewLocale(Store.apple, aLoc, null);
        added.add('App Store: $aLoc');
      }
      for (final e in loc.apple.entries) {
        // Lo mismo que la pantalla deja escribir (nombre y subtítulo
        // necesitan la información de la app editable).
        if (!fieldEditable(e.key, apple, next)) {
          notEditable.add(e.key);
          continue;
        }
        next = put(Store.apple, applePlatform, aLoc, e.key, e.value,
            now?[e.key] ?? '');
      }
    }
    final gLoc = loc.googleLocale;
    if (hasGoogle &&
        google != null &&
        gLoc != null &&
        loc.google.isNotEmpty &&
        firstFor(Store.google, gLoc, loc.lang)) {
      final now = google.locales[gLoc];
      if (now == null && !next.newLocales.containsKey((Store.google, gLoc))) {
        next = next.withNewLocale(Store.google, gLoc, null);
        added.add('Google Play: $gLoc');
      }
      for (final e in loc.google.entries) {
        next = put(Store.google, null, gLoc, e.key, e.value, now?[e.key] ?? '');
      }
    }
  }
  if (notEditable.isNotEmpty) {
    skipped.add('App Store: ${notEditable.map((f) => f.apiKey).join(', ')} '
        'no se pueden editar ahora; no se importan.');
  }

  // ------------------------------------------------------------ Imágenes
  final byLang = {for (final l in locales) l.lang: l};
  final groups = <(String, ImportShotKind), List<LibraryImage>>{};
  for (final s in images) {
    groups.putIfAbsent((s.lang, s.kind), () => []).add(s.image);
  }
  final keys = groups.keys.toList()
    ..sort((a, b) {
      final c = a.$1.compareTo(b.$1);
      return c != 0 ? c : a.$2.index.compareTo(b.$2.index);
    });

  void place(ShotSlot slot, List<LibraryImage> imgs) {
    out = imgs.fold(out, (a, i) => a.withImage(i));
    out = out.withSlot(slot, [for (final i in imgs) i.id]);
    slots.add(slot);
  }

  for (final k in keys) {
    final (lang, kind) = k;
    final imgs = groups[k]!..sort((a, b) => a.fileName.compareTo(b.fileName));
    final loc = byLang[lang];
    final where = '$lang/${_dirOf(kind)}';
    var cappedWarned = false;
    // Más imágenes que las que admite la ranura: se avisa y van las primeras.
    List<LibraryImage> capped(int max) {
      if (imgs.length <= max) return imgs;
      if (!cappedWarned) {
        cappedWarned = true;
        skipped.add('$where: ${imgs.length} imágenes, máximo $max; se '
            'importan las $max primeras.');
      }
      return imgs.take(max).toList();
    }

    if (kind.isGoogle) {
      final gLoc = loc?.googleLocale;
      if (!hasGoogle || gLoc == null) {
        skipped.add('$where: sin idioma de Google Play.');
        continue;
      }
      final type = switch (kind) {
        ImportShotKind.google => 'phoneScreenshots',
        ImportShotKind.googleTablet7 => 'sevenInchScreenshots',
        ImportShotKind.googleTablet10 => 'tenInchScreenshots',
        _ => 'featureGraphic',
      };
      final bad = [
        for (final i in imgs)
          for (final p in googleImageIssues(i, type)) '${i.fileName}: $p'
      ];
      if (bad.isNotEmpty) skipped.add('$where: ${bad.join(', ')}');
      final max = googleMaxImages(type);
      if (imgs.length > max) {
        skipped.add('$where: ${imgs.length} imágenes, máximo $max; se '
            'importan las $max primeras.');
      }
      if (type == 'phoneScreenshots' && imgs.length < kGoogleMinPhoneShots) {
        skipped.add('$where: ${imgs.length} imágenes, mínimo '
            '$kGoogleMinPhoneShots.');
      }
      place(ShotSlot(Store.google, gLoc, type), imgs.take(max).toList());
      continue;
    }

    final aLoc = loc?.appleLocale;
    if (!hasApple || aLoc == null) {
      skipped.add('$where: sin idioma de App Store.');
      continue;
    }
    final placement = switch (kind) {
      ImportShotKind.appleHeader => kAppleHeader,
      ImportShotKind.appleSearch => kAppleSearch,
      _ => kAppleScreenshot,
    };
    bool fits(AppleShotGroup g) =>
        imgs.every((i) => appleImageIssues(i, g).isEmpty);
    // Capturas: un dispositivo, el de la carpeta. Cabecera y búsqueda: la
    // misma imagen en cada grupo que la admita (en App Store hoy solo hay
    // uno, `DEFAULT_PROFILE`, para cualquier dispositivo).
    final platforms = switch (kind) {
      ImportShotKind.iphone => const ['IPHONE_APP_STORE'],
      ImportShotKind.ipad => const ['IPAD_APP_STORE'],
      _ => const [..._devicePlatforms, kAppleAnyPlatform],
    };
    var placed = false;
    final why = <String>[];
    for (final platform in platforms) {
      final candidates = sortAppleShotGroups([
        for (final g in appleGroups)
          if (g.platform == platform && g.placementType == placement) g
      ]);
      final fitting = candidates.where(fits).firstOrNull;
      if (placement != kAppleScreenshot) {
        // Una imagen promocional que no cabe en un dispositivo no se pone.
        if (fitting == null) {
          for (final g in candidates) {
            final issues = {
              for (final i in imgs) ...appleImageIssues(i, g),
            };
            why.add('${g.id}: ${issues.join('; ')}');
          }
          continue;
        }
        place(ShotSlot(Store.apple, aLoc, fitting.slotId),
            capped(fitting.maxCount));
        placed = true;
        continue;
      }
      final group = fitting ?? candidates.firstOrNull;
      if (group == null) continue;
      final bad = [
        for (final i in imgs)
          for (final p in appleImageIssues(i, group)) '${i.fileName}: $p'
      ];
      if (bad.isNotEmpty) {
        skipped.add('$where (${group.id}): ${bad.join(', ')}');
      }
      place(ShotSlot(Store.apple, aLoc, group.slotId), capped(group.maxCount));
      placed = true;
    }
    if (!placed) {
      final sizes = imgs.map((i) => '${i.width}×${i.height}').toSet();
      skipped.add('$where: App Store no admite ${sizes.join(', ')} en '
          'ningún dispositivo; no se importa.'
          '${why.isEmpty ? ' App Store no ofrece este tipo de imagen.' : ' ${why.join(' · ')}'}');
    }
  }
  if (images.isNotEmpty) {
    for (final l in locales) {
      if (!groups.keys.any((k) => k.$1 == l.lang)) {
        skipped.add('${l.lang}: sin imágenes en la carpeta.');
      }
    }
  }

  return DraftImportResult(
    listing: next,
    shots: out,
    textEdits: touched.length,
    newLocales: added,
    slots: slots,
    images: images.length,
    skipped: skipped,
  );
}
