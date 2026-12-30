import '../core/models.dart';

// Vista del historial (rediseño de pantallas, fase 8): tipo de cada envío,
// cómo terminó, búsqueda y grupos por día. Solo leen las entradas ya
// guardadas; no cambian cómo se escriben.

/// Qué se envió en una entrada del historial.
enum HistoryKind {
  prices,
  discounts,
  texts,
  versions,
  screenshots,
  games,
  pages
}

/// El tipo de [e]: el de `kind` si lo trae; si no, precios o descuentos
/// según el detalle (las entradas de siempre no llevan `kind`).
HistoryKind historyKind(HistoryEntry e) => switch (e.kind) {
      'texts' => HistoryKind.texts,
      'versions' => HistoryKind.versions,
      'screenshots' => HistoryKind.screenshots,
      'games' => HistoryKind.games,
      'pages' => HistoryKind.pages,
      _ when e.details.any((d) => d['type'] == 'discount') =>
        HistoryKind.discounts,
      _ => HistoryKind.prices,
    };

/// Cómo terminó un envío.
enum HistoryOutcome { applied, partial, failed }

/// Sin fallos, aplicado; con fallos y algún cambio, parcial; solo fallos,
/// falló.
HistoryOutcome historyOutcome(HistoryEntry e) => e.failed == 0
    ? HistoryOutcome.applied
    : e.changed > 0
        ? HistoryOutcome.partial
        : HistoryOutcome.failed;

/// Si [query] está en el nombre (app y producto) o en algún valor del
/// detalle, sin distinguir mayúsculas. Vacía, todas.
bool historyMatches(HistoryEntry e, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  if (e.productName.toLowerCase().contains(q)) return true;
  for (final d in e.details) {
    for (final v in d.values) {
      if (v != null && '$v'.toLowerCase().contains(q)) return true;
    }
  }
  return false;
}

/// Las entradas de un día (fecha local, sin hora).
class HistoryDay {
  const HistoryDay(this.day, this.entries);
  final DateTime day;
  final List<HistoryEntry> entries;
}

/// [entries] agrupadas por día local, en su orden (el historial va del más
/// nuevo al más viejo).
List<HistoryDay> historyByDay(List<HistoryEntry> entries) {
  final days = <HistoryDay>[];
  for (final e in entries) {
    final local = e.date.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    if (days.isNotEmpty && days.last.day == day) {
      days.last.entries.add(e);
    } else {
      days.add(HistoryDay(day, [e]));
    }
  }
  return days;
}
