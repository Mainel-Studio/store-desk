import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Descarga de tipos de cambio e índices (Ajustes › PPP): de lo que da la
// fuente a las líneas del editor.

void main() {
  test('tipos: solo monedas conocidas, sin USD, a 6 cifras significativas', () {
    final r = fxSyncResult((
      perUsd: const {
        'USD': 1.0,
        'EUR': 0.8612345678,
        'JPY': 152.123456,
        'XXX': 9.0,
        'GBP': 0,
        'CHF': double.nan,
      },
      updated: DateTime.utc(2026, 12, 12),
    ));
    expect(r.values, {'EUR': 0.861235, 'JPY': 152.123});
    expect(r.missing, containsAll(['GBP', 'CHF']));
    expect(r.missing, isNot(contains('USD')));
    expect(r.updated, DateTime.utc(2026, 12, 12));
    expect(r.lines, 'EUR;0.861235\nJPY;152.123');
  });

  test('índices: ISO3 a ISO2, EE. UU. = 1, 3 decimales y año más reciente', () {
    final r = plrSyncResult((
      byIso3: const {'USA': 0.9999, 'ESP': 0.6451, 'IND': 0.23, 'WLD': 0.7},
      years: const {'ESP': 2025, 'IND': 2024},
    ));
    expect(r.values, {'ES': 0.645, 'IN': 0.23, 'US': 1.0});
    expect(r.year, 2025);
    expect(r.missing, isNot(contains('ES')));
    expect(r.missing, contains('MX'));
  });

  test('las líneas se mezclan sobre lo que se edita, como un CSV', () {
    final r = plrSyncResult((byIso3: const {'ESP': 0.7}, years: const {}));
    final merged = mergeRateLines('MX;0.5\nES;0.6', r.lines,
        validCodes: {for (final c in kCountries) c.iso2});
    expect(merged.text, 'MX;0.5\nES;0.7');
    expect(merged.imported, 1);
    expect(r.year, isNull);
  });
}
