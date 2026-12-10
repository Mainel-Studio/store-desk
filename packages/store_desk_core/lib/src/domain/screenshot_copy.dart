import '../core/models.dart';
import '../core/screenshots.dart';

// «Copiar las capturas de un idioma a otros» (rediseño de pantallas, fase 3).
// Solo calcula el borrador nuevo: no lee las tiendas ni envía nada. Lo que se
// envía lo sigue decidiendo `planScreenshots`, que vuelve a comprobarlo todo.

/// Qué hacer con un idioma de destino que ya tiene capturas.
enum ShotCopyMode {
  /// No tocarlo: solo se rellenan las ranuras vacías.
  fillEmpty,

  /// Sustituir las suyas por las del origen.
  replace,
}

/// Una ranura está vacía si no tiene capturas en la tienda ([inStore]) ni
/// borrador. Un borrador vacío (quitar todas) no cuenta como vacía.
bool shotSlotEmpty(AppScreenshots shots, ShotSlot slot,
        {required int inStore}) =>
    inStore == 0 && !shots.draft.containsKey(slot);

/// Borrador después de copiar y cuánto cambia.
class ShotCopyResult {
  const ShotCopyResult(this.shots,
      {required this.locales, required this.images, required this.replaced});
  final AppScreenshots shots;

  /// Idiomas de destino que cambian.
  final int locales;

  /// Imágenes que se ponen en el borrador (cada ranura cuenta las suyas).
  final int images;

  /// Ranuras de destino que ya tenían capturas o borrador y se sustituyen.
  final int replaced;

  bool get changesNothing => locales == 0;
}

/// Copia el borrador de [from] en [slots] de [store] a los idiomas [to].
/// Las ranuras sin borrador en el origen no copian nada. [inStore] dice
/// cuántas capturas hay en la tienda (sin lectura, 0).
ShotCopyResult copyShotsToLocales(
  AppScreenshots shots, {
  required Store store,
  required String from,
  required Iterable<String> slots,
  required Iterable<String> to,
  ShotCopyMode mode = ShotCopyMode.fillEmpty,
  int Function(String locale, String slot)? inStore,
}) {
  var out = shots;
  final changed = <String>{};
  var images = 0;
  var replaced = 0;
  for (final slot in slots.toSet()) {
    final source = shots.draft[ShotSlot(store, from, slot)];
    if (source == null) continue;
    for (final loc in to.toSet()) {
      if (loc == from) continue;
      final target = ShotSlot(store, loc, slot);
      final empty =
          shotSlotEmpty(shots, target, inStore: inStore?.call(loc, slot) ?? 0);
      if (!empty && mode == ShotCopyMode.fillEmpty) continue;
      final now = shots.draft[target];
      if (now != null && _same(now, source)) continue;
      out = out.withSlot(target, source);
      changed.add(loc);
      images += source.length;
      if (!empty) replaced++;
    }
  }
  return ShotCopyResult(out,
      locales: changed.length, images: images, replaced: replaced);
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
