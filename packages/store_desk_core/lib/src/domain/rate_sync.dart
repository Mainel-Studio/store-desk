// Descarga de tipos de cambio e índices en Ajustes › PPP: de lo que da una
// fuente pública a líneas `CÓDIGO;valor` que se mezclan en el editor, igual
// que un CSV importado. Lógica pura: la red la ponen los adaptadores.

import '../core/countries.dart';
import '../core/rate_tables.dart';
import '../ports/rate_sources.dart';

/// Lo que una descarga aporta a un editor de la tabla.
class RateSyncResult {
  const RateSyncResult({
    required this.values,
    required this.missing,
    this.updated,
    this.year,
  });

  /// Código (ISO2 o moneda) -> valor, solo los que la tabla acepta.
  final Map<String, double> values;

  /// Códigos que la tabla usa y la fuente no da: se quedan como estaban.
  final List<String> missing;

  /// Fecha de los tipos de cambio (solo para divisas).
  final DateTime? updated;

  /// Año más reciente de los índices (solo para índices).
  final int? year;

  /// Las líneas para mezclar en el editor con `mergeRateLines`.
  String get lines =>
      values.entries.map((e) => '${e.key};${e.value}').join('\n');
}

/// Tipos de cambio para la tabla: las monedas que conoce, sin el dólar (vale
/// siempre 1), redondeados a 6 cifras significativas.
RateSyncResult fxSyncResult(FxDownload d) {
  final values = <String, double>{};
  for (final code in kKnownCurrencies) {
    if (code == 'USD') continue;
    final v = d.perUsd[code];
    if (v == null || !v.isFinite || v <= 0) continue;
    values[code] = _significant(v, 6);
  }
  final missing = (kKnownCurrencies.toSet()
        ..remove('USD')
        ..removeAll(values.keys))
      .toList()
    ..sort();
  return RateSyncResult(
      values: _sorted(values), missing: missing, updated: d.updated);
}

/// Índices para la tabla, por ISO2 de los países que conoce. EE. UU. queda
/// en 1 aunque la fuente no lo dé exacto. Redondeados a 3 decimales.
RateSyncResult plrSyncResult(PriceLevelDownload d) {
  final values = <String, double>{};
  final years = <int>[];
  for (final c in kCountries) {
    final v = d.byIso3[c.iso3];
    if (v == null || !v.isFinite || v <= 0) continue;
    values[c.iso2] = c.iso2 == 'US' ? 1.0 : _decimals(v, 3);
    final y = d.years[c.iso3];
    if (y != null) years.add(y);
  }
  final missing = [
    for (final c in kCountries)
      if (!values.containsKey(c.iso2)) c.iso2
  ]..sort();
  return RateSyncResult(
    values: _sorted(values),
    missing: missing,
    year: years.isEmpty ? null : years.reduce((a, b) => a > b ? a : b),
  );
}

Map<String, double> _sorted(Map<String, double> m) =>
    {for (final k in m.keys.toList()..sort()) k: m[k]!};

double _decimals(double v, int n) {
  final s = v.toStringAsFixed(n);
  return double.parse(s);
}

double _significant(double v, int n) => double.parse(v.toStringAsPrecision(n));
