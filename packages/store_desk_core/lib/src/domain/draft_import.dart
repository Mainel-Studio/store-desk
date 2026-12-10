// «Importar borrador» (02-DOCS/wiki/ftd/importar-borrador.md): textos de un
// JSON de fichas y capturas de una carpeta pasan al borrador local de una
// app. No lee ni escribe en las tiendas; solo prepara lo que luego se simula
// y se aplica con los botones de siempre.

import '../core/listing_text.dart';
import '../core/models.dart';
import '../core/screenshots.dart';
import 'screenshot_service.dart' show appleImageIssues, googleImageIssues;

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

/// Tipo de captura según su carpeta.
enum ImportShotKind { iphone, ipad, google }

/// Una imagen ya copiada a la biblioteca, con su idioma y tipo.
class ImportedShot {
  const ImportedShot(this.lang, this.kind, this.image);
  final String lang;
  final ImportShotKind kind;
  final LibraryImage image;
}

/// Tipo de captura de una ruta relativa a la carpeta elegida, si está en
/// `<idioma>/app-store/iphone/`, `<idioma>/app-store/ipad-13/` o
/// `<idioma>/google-play/` y es PNG o JPEG. null: no es una captura.
(String lang, ImportShotKind kind)? shotKindOf(
    List<String> segments, Set<String> langs) {
  if (segments.length < 3) return null;
  final name = segments.last.toLowerCase();
  if (!(name.endsWith('.png') ||
      name.endsWith('.jpg') ||
      name.endsWith('.jpeg'))) {
    return null;
  }
  final dirs = segments.sublist(0, segments.length - 1);
  for (var i = dirs.length - 1; i >= 0; i--) {
    if (!langs.contains(dirs[i])) continue;
    final rest = dirs.sublist(i + 1).join('/');
    final kind = switch (rest) {
      'app-store/iphone' => ImportShotKind.iphone,
      'app-store/ipad-13' => ImportShotKind.ipad,
      'google-play' => ImportShotKind.google,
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

  /// Idiomas que la tienda no tenía (`apple:it`, `google:ja-JP`…).
  final List<String> newLocales;

  /// Ranuras de capturas que se sustituyen.
  final List<ShotSlot> slots;
  final int images;

  /// Avisos legibles de lo que no se importó o habrá que revisar.
  final List<String> skipped;
}

const _devicePlatform = {
  ImportShotKind.iphone: 'IPHONE_APP_STORE',
  ImportShotKind.ipad: 'IPAD_APP_STORE',
};

/// Une las fichas y las capturas al borrador de la app.
///
/// [apple] y [google] son las fichas leídas ahora de cada tienda (null: la
/// app no está en esa tienda o no se pudo leer; entonces esa tienda se
/// salta). [appleGroups] son los grupos de capturas de App Store. El
/// borrador que ya hubiera se conserva salvo en los campos y ranuras que
/// se importan.
DraftImportResult importDraft({
  required List<ImportedLocale> locales,
  required ListingDraft draft,
  required AppScreenshots shots,
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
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
    skipped.add('App Store: no se pudo leer la ficha; textos sin importar.');
  } else if (hasApple && !appleReady) {
    skipped.add('App Store: no hay versión editable; prepara una versión '
        'antes de importar los textos.');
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

  for (final loc in locales) {
    final aLoc = loc.appleLocale;
    if (hasApple && appleReady && aLoc != null && loc.apple.isNotEmpty) {
      final now = apple.locales[aLoc]?.values;
      if (now == null && !next.newLocales.containsKey((Store.apple, aLoc))) {
        next = next.withNewLocale(Store.apple, aLoc, null);
        added.add('App Store: $aLoc');
      }
      for (final e in loc.apple.entries) {
        next = put(Store.apple, applePlatform, aLoc, e.key, e.value,
            now?[e.key] ?? '');
      }
    }
    final gLoc = loc.googleLocale;
    if (hasGoogle && google != null && gLoc != null && loc.google.isNotEmpty) {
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
  if (hasGoogle && google == null) {
    skipped.add('Google Play: no se pudo leer la ficha; textos sin importar.');
  }

  // ------------------------------------------------------------ Capturas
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
  for (final k in keys) {
    final (lang, kind) = k;
    final imgs = groups[k]!..sort((a, b) => a.fileName.compareTo(b.fileName));
    final loc = byLang[lang];
    final ShotSlot slot;
    if (kind == ImportShotKind.google) {
      final gLoc = loc?.googleLocale;
      if (!hasGoogle || gLoc == null) {
        skipped.add('$lang/google-play: sin idioma de Google Play.');
        continue;
      }
      final bad = [
        for (final i in imgs)
          for (final p in googleImageIssues(i)) '${i.fileName}: $p'
      ];
      if (bad.isNotEmpty) {
        skipped.add('$lang/google-play: ${bad.join(', ')}');
      }
      slot = ShotSlot(Store.google, gLoc, 'phoneScreenshots');
    } else {
      final aLoc = loc?.appleLocale;
      final dir = kind == ImportShotKind.iphone ? 'iphone' : 'ipad-13';
      if (!hasApple || aLoc == null) {
        skipped.add('$lang/app-store/$dir: sin idioma de App Store.');
        continue;
      }
      final candidates = sortAppleShotGroups([
        for (final g in appleGroups)
          if (g.platform == _devicePlatform[kind]) g
      ]);
      final group = candidates
              .where((g) => imgs.every((i) => appleImageIssues(i, g).isEmpty))
              .firstOrNull ??
          candidates.firstOrNull;
      if (group == null) {
        skipped.add('$lang/app-store/$dir: App Store no ofrece ese '
            'dispositivo.');
        continue;
      }
      final bad = [
        for (final i in imgs)
          for (final p in appleImageIssues(i, group)) '${i.fileName}: $p'
      ];
      if (bad.isNotEmpty) {
        skipped.add('$lang/app-store/$dir (${group.id}): ${bad.join(', ')}');
      }
      if (imgs.length > group.maxCount) {
        skipped.add('$lang/app-store/$dir: ${imgs.length} imágenes, '
            'máximo ${group.maxCount}.');
      }
      slot = ShotSlot(Store.apple, aLoc, group.id);
    }
    out = imgs.fold(out, (a, i) => a.withImage(i));
    out = out.withSlot(slot, [for (final i in imgs) i.id]);
    slots.add(slot);
  }
  for (final l in locales) {
    if (!groups.keys.any((k) => k.$1 == l.lang) && images.isNotEmpty) {
      skipped.add('${l.lang}: sin capturas en la carpeta.');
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
