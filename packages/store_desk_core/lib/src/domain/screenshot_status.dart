import '../core/models.dart';
import '../core/screenshots.dart';
import 'screenshot_service.dart';

// Estado de las capturas por casilla (tienda, idioma, ranura) y por idioma,
// para la vista «Capturas: todos los idiomas». Solo calcula a partir de lo
// que ya está leído y guardado: no lee las tiendas ni cambia el borrador.
// Lo que de verdad se envía lo decide siempre `planScreenshots`.

/// Cómo está una casilla.
enum ShotCellKind {
  /// Igual que en la tienda (sin borrador o con el mismo).
  same,

  /// El borrador no aplicado cambia lo que hay en la tienda.
  changed,

  /// Ranura obligatoria que queda vacía.
  missing,

  /// El borrador tiene una imagen que no sirve o no se puede aplicar.
  problem,

  /// El idioma no existe en esa tienda (o la tienda no se ha leído).
  absent,
}

/// Estado de una casilla, con cuántas imágenes hay en la tienda y en el
/// borrador.
class ShotCellStatus {
  const ShotCellStatus(this.kind, {this.inStore, this.inDraft});
  final ShotCellKind kind;

  /// Imágenes en la tienda; null si el idioma no está o no se ha leído.
  final int? inStore;

  /// Imágenes en el borrador; null si la ranura no tiene borrador.
  final int? inDraft;

  @override
  bool operator ==(Object other) =>
      other is ShotCellStatus &&
      other.kind == kind &&
      other.inStore == inStore &&
      other.inDraft == inDraft;

  @override
  int get hashCode => Object.hash(kind, inStore, inDraft);

  @override
  String toString() => 'ShotCellStatus(${kind.name}, $inStore, $inDraft)';
}

/// Estado de [slot] frente a lo leído de las tiendas ([apple], [google];
/// null si no se ha leído).
ShotCellStatus shotCellStatus(
  ShotSlot slot,
  AppScreenshots shots, {
  AppleShotsState? apple,
  GoogleShotsSnapshot? google,
}) {
  final want = shots.draft[slot];
  final isApple = slot.store == Store.apple;
  final read = isApple ? apple != null : google != null;
  // Google lee solo las ranuras que hacen falta: una sin leer de un idioma
  // de la ficha no es un problema (al simular se lee).
  final unread = !isApple && (google?.unread(slot.locale, slot.slot) ?? false);

  // Lo que hay en la tienda, en la forma en que se compara con el borrador:
  // id de imagen local (Apple, por `appleAssets`) o sha256 (Google).
  List<String>? now;
  var required = false;
  List<String> Function(LibraryImage) issues = (_) => const [];
  var max = 0;
  var min = 0;
  var known = true;
  if (isApple) {
    final group = apple?.group(slot.slot);
    known = group != null;
    if (apple != null && apple.localeIds.containsKey(slot.locale)) {
      final toLocal = {
        for (final e in shots.appleAssets.entries) e.value: e.key
      };
      now = [
        for (final p in apple.inSlot(slot.locale, slot.slot))
          (toLocal[p.imageId] ?? '?${p.imageId}').replaceFirst('creative:', '')
      ];
    }
    if (group != null) {
      required = group.required;
      issues = (img) => appleImageIssues(img, group);
      max = group.maxCount;
    }
  } else {
    if (google != null && google.shots.containsKey((slot.locale, slot.slot))) {
      now = [
        for (final s in google.of(slot.locale, slot.slot))
          s.sha256 ?? '?${s.id}'
      ];
    }
    known = kGoogleImageTypes.contains(slot.slot);
    issues = (img) => googleImageIssues(img, slot.slot);
    max = googleMaxImages(slot.slot);
    min = slot.slot == 'phoneScreenshots' ? kGoogleMinPhoneShots : 0;
  }
  final inStore = now?.length;

  if (want == null) {
    if (now == null) return const ShotCellStatus(ShotCellKind.absent);
    return ShotCellStatus(
        required && now.isEmpty ? ShotCellKind.missing : ShotCellKind.same,
        inStore: inStore);
  }
  ShotCellStatus as(ShotCellKind k) =>
      ShotCellStatus(k, inStore: inStore, inDraft: want.length);

  final bad = want.any((id) {
        final img = shots.image(id);
        return img == null || (read && known && issues(img).isNotEmpty);
      }) ||
      (read && ((now == null && !unread) || !known)) ||
      (read && max > 0 && want.length > max) ||
      (want.isNotEmpty && want.length < min);
  if (bad) return as(ShotCellKind.problem);
  if (now != null && _same(now, want)) return as(ShotCellKind.same);
  if (required && want.isEmpty) return as(ShotCellKind.missing);
  return as(ShotCellKind.changed);
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Resumen de las casillas de un idioma.
class ShotLocaleStatus {
  const ShotLocaleStatus(
      {this.changed = 0, this.missing = 0, this.problems = 0});
  final int changed;
  final int missing;
  final int problems;

  bool get hasChanges => changed > 0;
  bool get incomplete => missing > 0;
  bool get hasProblems => problems > 0;
}

/// Suma las casillas de un idioma.
ShotLocaleStatus shotLocaleStatus(Iterable<ShotCellStatus> cells) {
  int count(ShotCellKind k) => cells.where((c) => c.kind == k).length;
  return ShotLocaleStatus(
    changed: count(ShotCellKind.changed),
    missing: count(ShotCellKind.missing),
    problems: count(ShotCellKind.problem),
  );
}

/// Idiomas de las capturas: los de las tiendas en [stores] y los del
/// borrador, sin repetir y ordenados.
List<String> shotLocales(
  AppScreenshots shots, {
  AppleShotsState? apple,
  GoogleShotsSnapshot? google,
  Set<Store> stores = const {Store.apple, Store.google},
}) =>
    {
      if (stores.contains(Store.apple)) ...?apple?.localeIds.keys,
      if (stores.contains(Store.google)) ...?google?.locales,
      for (final s in shots.draft.keys)
        if (stores.contains(s.store)) s.locale,
    }.toList()
      ..sort();

/// Lo que falta por aplicar: idiomas, ranuras e imágenes distintas.
class ShotPendingSummary {
  const ShotPendingSummary(
      {required this.locales, required this.slots, required this.images});
  final int locales;
  final int slots;
  final int images;

  bool get isEmpty => slots == 0;

  @override
  bool operator ==(Object other) =>
      other is ShotPendingSummary &&
      other.locales == locales &&
      other.slots == slots &&
      other.images == images;

  @override
  int get hashCode => Object.hash(locales, slots, images);

  @override
  String toString() => 'ShotPendingSummary($locales, $slots, $images)';
}

/// Resume el borrador de [shots]; con [store], solo lo de esa tienda.
ShotPendingSummary shotPendingSummary(AppScreenshots shots, {Store? store}) {
  final draft = {
    for (final e in shots.draft.entries)
      if (store == null || e.key.store == store) e.key: e.value,
  };
  return ShotPendingSummary(
    locales: {for (final s in draft.keys) s.locale}.length,
    slots: draft.length,
    images: {for (final ids in draft.values) ...ids}.length,
  );
}
