import '../core/listing_text.dart';
import '../core/models.dart';
import '../core/screenshots.dart';
import 'screenshot_service.dart';
import 'screenshot_status.dart';

// Resúmenes de la pantalla «Versiones» (rediseño de pantallas, fase 4):
// cómo están las capturas y los textos de la versión en cada tienda e
// idiomas que piden atención. Solo calculan con lo ya leído y guardado: no
// leen las tiendas ni cambian el borrador. Lo que se envía lo deciden
// siempre `planScreenshots` y `planListingChanges`.

/// Capturas o imágenes promocionales (cabecera y búsqueda de App Store;
/// gráfico destacado, icono y banner de TV de Google Play).
enum VersionShotKind { screenshots, promo }

/// Cómo están las capturas de una tienda, por idiomas.
class VersionShotsSummary {
  const VersionShotsSummary({
    required this.read,
    this.locales = 0,
    this.complete = 0,
    this.changed = 0,
    this.missing = 0,
    this.problems = 0,
    this.withDraft = 0,
  });

  /// La tienda se ha leído: [locales] y [complete] valen. Si no, solo
  /// cuenta lo que dice el borrador.
  final bool read;

  /// Idiomas que cuentan: los de la tienda y los del borrador.
  final int locales;

  /// Idiomas sin nada que falte ni problemas.
  final int complete;

  /// Idiomas con algún cambio sin aplicar.
  final int changed;

  /// Idiomas con alguna obligatoria vacía.
  final int missing;

  /// Idiomas con algún problema en el borrador.
  final int problems;

  /// Idiomas con borrador.
  final int withDraft;
}

bool _ofKind(Store store, String slot, VersionShotKind kind) {
  final promo = store == Store.apple
      ? applePlacementTypeOf(slot) != kAppleScreenshot
      : kGooglePromoTypes.contains(slot);
  return promo == (kind == VersionShotKind.promo);
}

/// Ranuras de [store] que se miran: las de la tienda leída y las del
/// borrador.
List<String> _slots(AppScreenshots shots, Store store,
    {AppleShotsState? apple, bool Function(String)? keep}) {
  final read = store == Store.apple
      ? [for (final g in apple?.groups ?? const <AppleShotGroup>[]) g.slotId]
      : kGoogleImageTypes;
  return {
    ...read,
    for (final k in shots.draft.keys)
      if (k.store == store) k.slot,
  }.where((s) => keep == null || keep(s)).toList();
}

/// Estado por idioma de las casillas de [store] que pasan [keep].
Map<String, ShotLocaleStatus> _byLocale(AppScreenshots shots, Store store,
    {AppleShotsState? apple,
    GoogleShotsSnapshot? google,
    bool Function(String)? keep}) {
  final slots = _slots(shots, store, apple: apple, keep: keep);
  return {
    for (final loc
        in shotLocales(shots, apple: apple, google: google, stores: {store}))
      loc: shotLocaleStatus([
        for (final s in slots)
          shotCellStatus(ShotSlot(store, loc, s), shots,
              apple: apple, google: google)
      ]),
  };
}

/// Resume las capturas ([kind]) de [store] con lo leído ([apple],
/// [google]; null si no se ha leído) y el borrador.
VersionShotsSummary versionShotsSummary(
  AppScreenshots shots,
  Store store,
  VersionShotKind kind, {
  AppleShotsState? apple,
  GoogleShotsSnapshot? google,
}) {
  final byLocale = _byLocale(shots, store,
      apple: apple, google: google, keep: (s) => _ofKind(store, s, kind));
  final drafted = {
    for (final k in shots.draft.keys)
      if (k.store == store && _ofKind(store, k.slot, kind)) k.locale
  };
  int count(bool Function(ShotLocaleStatus) test) =>
      byLocale.values.where(test).length;
  return VersionShotsSummary(
    read: store == Store.apple ? apple != null : google != null,
    locales: byLocale.length,
    complete: count((s) => !s.incomplete && !s.hasProblems),
    changed: count((s) => s.hasChanges),
    missing: count((s) => s.incomplete),
    problems: count((s) => s.hasProblems),
    withDraft: drafted.length,
  );
}

/// Un idioma de una tienda con capturas que faltan o con problemas.
class VersionShotsAttention {
  const VersionShotsAttention(this.locale, this.store,
      {this.missing = 0, this.problems = 0});
  final String locale;
  final Store store;

  /// Ranuras obligatorias vacías.
  final int missing;

  /// Ranuras con algún problema en el borrador.
  final int problems;
}

/// Idiomas de [stores] con alguna obligatoria vacía o algún problema, por
/// idioma y después por tienda.
List<VersionShotsAttention> versionShotsAttention(
  AppScreenshots shots,
  Set<Store> stores, {
  AppleShotsState? apple,
  GoogleShotsSnapshot? google,
}) {
  final out = <VersionShotsAttention>[];
  for (final store in Store.values) {
    if (!stores.contains(store)) continue;
    final byLocale = _byLocale(shots, store, apple: apple, google: google);
    for (final e in byLocale.entries) {
      if (!e.value.incomplete && !e.value.hasProblems) continue;
      out.add(VersionShotsAttention(e.key, store,
          missing: e.value.missing, problems: e.value.problems));
    }
  }
  out.sort((a, b) {
    final c = a.locale.compareTo(b.locale);
    return c != 0 ? c : a.store.index.compareTo(b.store.index);
  });
  return out;
}

/// Cómo están unos campos de texto en una tienda.
class VersionTextsSummary {
  const VersionTextsSummary({
    this.withText,
    this.locales,
    this.draftLocales = 0,
    this.draftFields = 0,
  });

  /// Idiomas con todos los campos con texto (contando el borrador); null si
  /// la ficha no se ha leído.
  final int? withText;

  /// Idiomas de la ficha leída (y los nuevos del borrador); null si no se
  /// ha leído.
  final int? locales;

  /// Idiomas con algún campo en el borrador.
  final int draftLocales;

  /// Campos en el borrador.
  final int draftFields;
}

/// Resume [fields] (todos de la misma tienda) con el borrador y, en App
/// Store, la ficha leída ([apple]).
VersionTextsSummary versionTextsSummary(
  ListingDraft draft,
  Set<ListingField> fields, {
  AppleListingSnapshot? apple,
}) {
  final store = fields.isEmpty ? Store.apple : fields.first.store;
  bool samePlatform(DraftKey k) =>
      k.store != Store.apple ||
      apple == null ||
      k.platform == null ||
      k.platform == apple.platform;
  final edits = [
    for (final e in draft.edits.entries)
      if (fields.contains(e.key.field) && samePlatform(e.key)) e
  ];
  final pending = (
    draftLocales: {for (final e in edits) e.key.locale}.length,
    draftFields: edits.length,
  );
  if (apple == null || store != Store.apple) {
    return VersionTextsSummary(
        draftLocales: pending.draftLocales, draftFields: pending.draftFields);
  }
  final locales = {
    ...apple.locales.keys,
    for (final k in draft.newLocales.keys)
      if (k.$1 == Store.apple) k.$2,
  };
  String value(String loc, ListingField f) {
    for (final e in edits) {
      if (e.key.locale == loc && e.key.field == f) return e.value.value;
    }
    return apple.locales[loc]?.values[f] ?? '';
  }

  final withText = locales
      .where((loc) => fields.every((f) => value(loc, f).trim().isNotEmpty))
      .length;
  return VersionTextsSummary(
    withText: withText,
    locales: locales.length,
    draftLocales: pending.draftLocales,
    draftFields: pending.draftFields,
  );
}
