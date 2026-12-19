import '../core/listing_text.dart';
import '../core/models.dart';

// Estado de cada idioma de «Textos» y lo pendiente de cada tienda
// (rediseño de pantallas, fase 5). Solo calcula con el borrador, lo leído y
// los avisos de `validateListing`; lo que se envía lo decide siempre
// `planListingChanges`.

/// Cómo está un idioma de una tienda en el borrador.
class ListingLocaleStatus {
  const ListingLocaleStatus({
    this.changes = 0,
    this.issues = 0,
    this.blocking = false,
    this.isNew = false,
  });

  /// Campos cuyo borrador difiere de la tienda.
  final int changes;

  /// Avisos de sus campos (límite, obligatorio, URL, palabras clave…).
  final int issues;

  /// Algún aviso impide aplicar.
  final bool blocking;

  /// Idioma que se añade al aplicar.
  final bool isNew;

  bool get hasChanges => changes > 0 || isNew;
  bool get hasIssues => issues > 0;
}

/// Estado de [locale] en [store] (y [platform] en App Store) con los valores
/// de la tienda ([values]), el borrador y los avisos ya calculados.
ListingLocaleStatus listingLocaleStatus({
  required Store store,
  String? platform,
  required String locale,
  required Map<ListingField, String> values,
  required ListingDraft draft,
  required Map<DraftKey, List<ListingIssue>> validation,
  bool isNew = false,
}) {
  var changes = 0;
  for (final e in draft.edits.entries) {
    final k = e.key;
    if (k.store != store || k.locale != locale || k.platform != platform) {
      continue;
    }
    if (e.value.value != (values[k.field] ?? '')) changes++;
  }
  var issues = 0;
  var blocking = false;
  for (final f in ListingField.forStore(store)) {
    final list = validation[DraftKey(
            store: store, platform: platform, locale: locale, field: f)] ??
        const <ListingIssue>[];
    issues += list.length;
    blocking = blocking || list.any((i) => i.kind.blocking);
  }
  return ListingLocaleStatus(
      changes: changes, issues: issues, blocking: blocking, isNew: isNew);
}

/// Lo pendiente de una tienda: idiomas, campos, idiomas nuevos y, en App
/// Store, la versión que se crea al aplicar.
class ListingStorePending {
  const ListingStorePending({
    this.locales = 0,
    this.fields = 0,
    this.newLocales = 0,
    this.pendingVersion = false,
  });

  /// Idiomas con algún campo cambiado o que se añaden.
  final int locales;

  /// Campos cuyo borrador difiere de la tienda.
  final int fields;
  final int newLocales;
  final bool pendingVersion;

  /// Cuántas cosas se aplicarían: campos, idiomas nuevos y la versión.
  int get count => fields + newLocales + (pendingVersion ? 1 : 0);
  bool get isEmpty => count == 0;
}

/// Lo pendiente de [store] con lo leído ([apple] o [google]; null si no se
/// ha leído, y entonces cuenta todo el borrador). En App Store solo cuenta
/// la plataforma que se ve, como el resto de la pantalla.
ListingStorePending listingStorePending(
  Store store,
  ListingDraft draft, {
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
  MicrosoftListingSnapshot? microsoft,
}) {
  final platform = store == Store.apple
      ? draft.pendingVersion?.platform ?? apple?.platform
      : null;
  String? current(DraftKey k) => switch (store) {
        Store.apple =>
          apple == null ? null : apple.locales[k.locale]?.values[k.field] ?? '',
        Store.google =>
          google == null ? null : google.locales[k.locale]?[k.field] ?? '',
        Store.microsoft => microsoft == null
            ? null
            : microsoft.locales[k.locale]?[k.field] ?? '',
      };
  final changed = [
    for (final e in draft.edits.entries)
      if (e.key.store == store &&
          (store != Store.apple || e.key.platform == platform) &&
          e.value.value != current(e.key))
        e.key
  ];
  final fresh = [
    for (final k in draft.newLocales.keys)
      if (k.$1 == store) k.$2
  ];
  return ListingStorePending(
    locales: {for (final k in changed) k.locale, ...fresh}.length,
    fields: changed.length,
    newLocales: fresh.length,
    pendingVersion: store == Store.apple && draft.pendingVersion != null,
  );
}

/// Si un campo es de la versión (sale con ella) y no de toda la ficha. En
/// App Store, los de la versión y el texto promocional (vive en la versión
/// aunque se puede cambiar siempre); la ficha de Google Play es de toda la
/// app.
bool listingFieldOfVersion(ListingField f) =>
    f.scope == ListingScope.version || f.scope == ListingScope.always;
