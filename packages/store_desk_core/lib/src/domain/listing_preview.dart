import '../ports/listing_writing.dart';
import '../core/listing_text.dart';
import '../core/models.dart';
import 'listing_service.dart';

/// Quita del borrador las entradas cuyo valor ya coincide con el de la tienda
/// (la consola lo cambió a lo mismo): no son cambio ni conflicto. Las de otra
/// plataforma, las de idiomas que la lectura no tiene y las de una tienda sin
/// lectura se conservan.
ListingDraft pruneUnchanged(
  ListingDraft d, {
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
  MicrosoftListingSnapshot? microsoft,
}) {
  String? current(DraftKey k) {
    switch (k.store) {
      case Store.apple:
        if (apple == null) return null;
        if (k.platform != null &&
            apple.platform != null &&
            k.platform != apple.platform) {
          return null;
        }
        final loc = apple.locales[k.locale];
        return loc == null ? null : (loc.values[k.field] ?? '');
      case Store.google:
        final loc = google?.locales[k.locale];
        return loc == null ? null : (loc[k.field] ?? '');
      case Store.microsoft:
        final loc = microsoft?.locales[k.locale];
        return loc == null ? null : (loc[k.field] ?? '');
    }
  }

  final edits = Map.of(d.edits)
    ..removeWhere((k, v) => current(k) != null && v.value == current(k));
  return edits.length == d.edits.length ? d : d.copyWith(edits: edits);
}

/// Simulación del borrador de textos: la única que usan la app, la CLI y el
/// MCP (CA-12: el mismo cambio en cualquier superficie).
///
/// Poda lo que ya iguala a la tienda, planea, pasa `reconcile` contra las
/// mismas lecturas y añade las celdas que no entran porque falta un
/// obligatorio que nadie ha escrito. No envía nada.
class ListingPreview {
  ListingPreview({
    required this.plan,
    required this.draft,
    this.missing = const [],
  });
  final ListingPlan plan;

  /// Borrador con el que se calculó (ya sin lo que iguala a la tienda).
  final ListingDraft draft;

  /// Celdas obligatorias vacías de un idioma nuevo que no pasan por el plan.
  final List<ListingSkip> missing;

  List<ListingSkip> get skipped => [...plan.skipped, ...missing];
}

ListingPreview previewListingPlan(
  LinkedApp app, {
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
  MicrosoftListingSnapshot? microsoft,
  required ListingDraft draft,
  required ListingRequests requests,
}) {
  final pruned =
      pruneUnchanged(draft, apple: apple, google: google, microsoft: microsoft);
  final plan = reconcile(
    planListingChanges(app,
        apple: apple,
        google: google,
        microsoft: microsoft,
        draft: pruned,
        requests: requests),
    apple: apple,
    google: google,
    microsoft: microsoft,
  );
  final known = {for (final s in plan.skipped) s.key};
  final missing = <ListingSkip>[
    for (final e in validateListing(
            apple: apple, google: google, microsoft: microsoft, draft: pruned)
        .entries)
      for (final i in e.value)
        if (i.kind == ListingIssueKind.missingRequired &&
            !pruned.edits.containsKey(e.key) &&
            !known.contains(e.key))
          ListingSkip(key: e.key, reason: 'missingRequired: ${i.detail}'),
  ]..sort((a, b) => a.key.toKeyString().compareTo(b.key.toKeyString()));
  return ListingPreview(plan: plan, draft: pruned, missing: missing);
}

/// Versión propuesta: la publicada con el último componente +1
/// (1.4.2 -> 1.4.3). Sin un número al final no se inventa nada.
String nextVersionString(String published) {
  final m = RegExp(r'^(.*?)(\d+)$').firstMatch(published.trim());
  if (m == null) return '';
  return '${m[1]}${BigInt.parse(m[2]!) + BigInt.one}';
}
