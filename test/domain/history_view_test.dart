import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Vista del historial (rediseño de pantallas, fase 8): tipo de cada envío,
// cómo terminó, búsqueda y grupos por día. Solo leen lo ya guardado.

HistoryEntry _entry({
  String? kind,
  DateTime? date,
  int changed = 1,
  int failed = 0,
  String name = 'Atlas · Pro',
  List<Map<String, dynamic>> details = const [],
}) =>
    HistoryEntry(
      date: date ?? DateTime(2026, 12, 10, 18, 2),
      appId: 'a',
      productKey: 'p',
      productName: name,
      store: Store.apple,
      changed: changed,
      failed: failed,
      details: details,
      kind: kind,
    );

void main() {
  test('tipo: precios, descuentos, textos, versiones y capturas', () {
    expect(
        historyKind(_entry(details: [
          {'iso2': 'ES', 'ok': true}
        ])),
        HistoryKind.prices);
    expect(historyKind(_entry()), HistoryKind.prices);
    expect(
        historyKind(_entry(details: [
          {'type': 'discount', 'ok': true}
        ])),
        HistoryKind.discounts);
    expect(historyKind(_entry(kind: 'texts')), HistoryKind.texts);
    expect(historyKind(_entry(kind: 'versions')), HistoryKind.versions);
    expect(historyKind(_entry(kind: 'screenshots')), HistoryKind.screenshots);
  });

  test('cómo terminó: aplicado, parcial o falló', () {
    expect(historyOutcome(_entry(changed: 3)), HistoryOutcome.applied);
    expect(historyOutcome(_entry(changed: 0)), HistoryOutcome.applied);
    expect(
        historyOutcome(_entry(changed: 2, failed: 1)), HistoryOutcome.partial);
    expect(
        historyOutcome(_entry(changed: 0, failed: 2)), HistoryOutcome.failed);
  });

  test('búsqueda en el nombre y en el detalle, sin mayúsculas', () {
    final e = _entry(name: 'Atlas · Pro anual', details: [
      {'iso2': 'ES', 'currency': 'EUR', 'ok': true},
      {'locale': 'fr-FR', 'field': 'appleDescription', 'message': 'Límite'},
    ]);
    expect(historyMatches(e, ''), isTrue);
    expect(historyMatches(e, 'atlas'), isTrue);
    expect(historyMatches(e, 'PRO ANUAL'), isTrue);
    expect(historyMatches(e, 'eur'), isTrue);
    expect(historyMatches(e, 'fr-fr'), isTrue);
    expect(historyMatches(e, 'límite'), isTrue);
    expect(historyMatches(e, 'mosaico'), isFalse);
  });

  test('por día, en el orden del historial', () {
    final a = _entry(date: DateTime(2026, 12, 10, 18, 2));
    final b = _entry(date: DateTime(2026, 12, 10, 9, 0));
    final c = _entry(date: DateTime(2026, 12, 9, 19, 30));
    final d = _entry(date: DateTime(2026, 11, 30, 8, 0));
    final days = historyByDay([a, b, c, d]);
    expect([
      for (final g in days) g.day
    ], [
      DateTime(2026, 12, 10),
      DateTime(2026, 12, 9),
      DateTime(2026, 11, 30),
    ]);
    expect(days.first.entries, [a, b]);
    expect(days[1].entries, [c]);
    expect(historyByDay(const []), isEmpty);
  });
}
