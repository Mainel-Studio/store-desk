// Resumen para los widgets de escritorio e inicio (spec widgets-metricas):
// descargas e ingresos del portafolio por día, sacados del histórico local.
// La app lo guarda en el App Group cada vez que el histórico cambia; el
// widget solo lee este fichero y suma el rango que el usuario eligió. Nunca
// pide nada a la red ni lee credenciales.
//
// Lógica pura: sin disco ni red.

import '../core/ad_history.dart';
import '../core/install_estimate.dart' show StoreApp;
import '../core/local_data.dart';
import '../core/metrics_history.dart';
import '../core/models.dart';
import '../core/overview.dart';
import '../core/rate_tables.dart';
import 'ad_revenue.dart';
import 'pending_drafts.dart';

/// Formato del fichero que lee el widget. Si cambia, el widget de Swift
/// (`WidgetSnapshot.swift`) cambia con él. Una clave nueva y opcional (como
/// `ads`, `pendingDrafts` o `estimates`) no lo cambia: el widget la lee como opcional y
/// uno anterior la ignora.
const kWidgetSnapshotVersion = 1;

/// Días hacia atrás que guarda el resumen: el rango más largo que ofrece el
/// widget (90 días, 91 contando hoy) y otros tantos antes, para comparar con
/// el periodo anterior (FTD cambio-frente-periodo-anterior).
const kWidgetSnapshotDays = 182;

/// Un tramo de días con la suma de todas las apps. Casi siempre es un día;
/// Apple da meses enteros para las fechas que ya no tienen informe diario.
class WidgetSpan {
  const WidgetSpan(
      {required this.from,
      required this.through,
      this.downloads,
      this.revenue,
      this.ads});
  final DateTime from;
  final DateTime through;

  /// Null: ninguna app tiene dato de descargas en este tramo.
  final int? downloads;

  /// Ingresos netos (ventas menos devoluciones) en US$. Null: ninguna app
  /// tiene dato de ingresos en este tramo, que no es lo mismo que 0.
  final double? revenue;

  /// Anuncios de AdMob en US$ (apps de iOS y Android enlazadas). Null: AdMob
  /// no está conectado o no tiene dato en este tramo; 0 es un tramo sin
  /// ganancias.
  final double? ads;

  Map<String, Object?> toJson() => {
        'from': _day(from),
        'through': _day(through),
        if (downloads case final d?) 'downloads': d,
        if (revenue case final r?) 'revenue': _round(r),
        if (ads case final a?) 'ads': _round(a),
      };
}

class WidgetSnapshot {
  const WidgetSnapshot({
    required this.generatedAt,
    required this.spans,
    this.syncedAt,
    this.failed = const {},
    this.revenueMissing = const {},
    this.revenueUnconverted = false,
    this.adsConnected = false,
    this.adsUnconverted = false,
    this.pendingDraftCount = 0,
    this.estimates = const [],
  });

  final DateTime generatedAt;

  /// El refresco más antiguo de las tiendas que aportan datos: lo que el
  /// widget enseña como «actualizado».
  final DateTime? syncedAt;

  /// Tramos sin solaparse, ordenados por fecha.
  final List<WidgetSpan> spans;

  /// Días que fallaron al descargarse: un rango que los incluye es parcial.
  final Set<DateTime> failed;

  /// Tiendas con apps enlazadas que no dan ningún ingreso (p. ej. Google sin
  /// permiso de datos financieros). El widget lo avisa en vez de enseñar 0.
  final Set<Store> revenueMissing;

  /// Alguna moneda no tenía tipo de cambio y quedó fuera de la suma.
  final bool revenueUnconverted;

  /// AdMob está conectado: el widget distingue «sin anuncios en el periodo»
  /// («—») de «sin AdMob» (no enseña la cifra).
  final bool adsConnected;

  /// Algún importe de anuncios no tenía tipo de cambio y quedó fuera.
  final bool adsUnconverted;

  /// Borradores locales por aplicar de todas las apps ([pendingDrafts]). El
  /// widget mediano lo enseña; 0 no se escribe.
  final int pendingDraftCount;

  /// Descargas estimadas con Firebase de los días sin publicar, un mapa por
  /// ficha de tienda. Van aparte de [spans]: el widget las suma al total y dice
  /// cuántas son, pero no las compara. Por ficha, para que redondee igual que
  /// la app.
  final List<Map<DateTime, double>> estimates;

  bool get isEmpty => spans.isEmpty;

  Map<String, Object?> toJson() => {
        'v': kWidgetSnapshotVersion,
        'generatedAt': generatedAt.toUtc().toIso8601String(),
        if (syncedAt case final at?) 'syncedAt': at.toUtc().toIso8601String(),
        'currency': 'USD',
        'revenueMissing': [for (final s in revenueMissing) s.name]..sort(),
        'revenueUnconverted': revenueUnconverted,
        if (adsConnected) 'ads': true,
        if (adsUnconverted) 'adsUnconverted': true,
        if (pendingDraftCount > 0) 'pendingDrafts': pendingDraftCount,
        if (estimates.isNotEmpty)
          'estimates': [
            for (final days in estimates)
              {
                for (final MapEntry(key: day, value: n) in days.entries)
                  _day(day): n,
              },
          ],
        'failed': [for (final d in failed) _day(d)]..sort(),
        'spans': [for (final s in spans) s.toJson()],
      };
}

/// El resumen de [data] con los históricos [apple] y [google] para los
/// últimos [kWidgetSnapshotDays] días hasta [now].
///
/// Una app enlazada en las dos tiendas suma las dos. Dos apps con la misma
/// ficha de tienda cuentan una sola vez, igual que en el portafolio.
///
/// [adHistory] es el histórico de AdMob, o null si no hay cuenta enlazada: así
/// el resumen no lleva anuncios. [estimates] son las descargas estimadas por
/// ficha y día ([estimatesByProduct]).
WidgetSnapshot buildWidgetSnapshot({
  required LocalData data,
  required MetricsHistory? apple,
  required MetricsHistory? google,
  MetricsHistory? microsoft,
  required DateTime now,
  AdHistory? adHistory,
  Map<StoreApp, Map<DateTime, double>> estimates = const {},
}) {
  final through = DateTime.utc(now.year, now.month, now.day);
  final from = through.subtract(const Duration(days: kWidgetSnapshotDays - 1));
  final rates = data.ratesFor(null);
  final table = RateTableVersion(
      number: rates.version, date: now, plr: rates.plr, fx: rates.fx);

  bool inside(DateTime a, DateTime b) =>
      !a.isBefore(from) && !b.isAfter(through);
  bool inWindow(DateTime d) => inside(d, d);

  final downloads = <(DateTime, DateTime), int>{};
  final amounts = <(DateTime, DateTime), Map<String, double>>{};
  final failed = <DateTime>{};
  final revenueMissing = <Store>{};
  final synced = <DateTime>[];
  final seen = <(Store, String)>{};

  for (final (store, history) in [
    (Store.apple, apple),
    (Store.google, google),
    (Store.microsoft, microsoft),
  ]) {
    var linked = false, anyDownloads = false, anyRevenue = false;
    for (final app in data.apps) {
      final id = app.idIn(store);
      if (id == null || id.isEmpty || !seen.add((store, id))) continue;
      linked = true;
      final product = history?.products[id];
      if (product == null) continue;
      for (final s in product.downloads.spans) {
        if (!inside(s.from, s.through)) continue;
        downloads.update((s.from, s.through), (v) => v + s.value,
            ifAbsent: () => s.value);
      }
      if (product.downloads.spans.isNotEmpty) anyDownloads = true;
      if (product.revenue.spans.isNotEmpty) anyRevenue = true;
      for (final s in product.revenue.spans) {
        if (!inside(s.from, s.through)) continue;
        amounts.update((s.from, s.through), (v) => addAmounts(v, s.value),
            ifAbsent: () => s.value);
      }
      failed
        ..addAll(product.downloads.failed.where(inWindow))
        ..addAll(product.revenue.failed.where(inWindow));
    }
    if (linked && history?.syncedAt != null) synced.add(history!.syncedAt!);
    // Descargas sin ningún ingreso: la tienda no los da (permiso).
    if (anyDownloads && !anyRevenue) revenueMissing.add(store);
  }

  final ads = <(DateTime, DateTime), Map<String, double>>{};
  if (adHistory != null) {
    for (final MapEntry(key: span, value: m)
        in adEarningsBySpan(adHistory, data.apps).entries) {
      if (inside(span.$1, span.$2)) ads[span] = m;
    }
  }

  var unconverted = false;
  var adsUnconvertedAny = false;
  final keys = {...downloads.keys, ...amounts.keys, ...ads.keys}.toList()
    ..sort(
        (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  final spans = <WidgetSpan>[
    for (final k in keys)
      WidgetSpan(
        from: k.$1,
        through: k.$2,
        downloads: downloads[k],
        revenue: switch (amounts[k]) {
          null => null,
          final m => () {
              final r = sumUsd(m, table);
              if (r.unconverted.isNotEmpty) unconverted = true;
              return r.usd;
            }(),
        },
        ads: switch (ads[k]) {
          null => null,
          final m => () {
              final r = sumUsd(m, table);
              if (r.unconverted.isNotEmpty) adsUnconvertedAny = true;
              return r.usd;
            }(),
        },
      ),
  ];

  synced.sort();
  return WidgetSnapshot(
    generatedAt: now,
    syncedAt: synced.isEmpty ? null : synced.first,
    spans: spans,
    failed: failed,
    revenueMissing: revenueMissing,
    revenueUnconverted: unconverted,
    adsConnected: adHistory != null,
    adsUnconverted: adsUnconvertedAny,
    pendingDraftCount: pendingDrafts(data).length,
    estimates: [
      for (final days in estimates.values)
        if ({
          for (final MapEntry(key: day, value: n) in days.entries)
            if (inWindow(day)) day: n,
        }
            case final own when own.isNotEmpty)
          own,
    ],
  );
}

String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

double _round(double v) => (v * 100).roundToDouble() / 100;
