import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../l10n.dart';

// Textos y colores del gráfico del Resumen y de su tabla de cambios.

/// Colores de las líneas, en orden fijo. App Store y Google Play llevan los de
/// su tienda; Microsoft Store, el tercero, porque su azul no se distingue del
/// de App Store. Comprobados para daltonismo entre vecinos.
List<Color> trendColors(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const [
            Color(0xff4da3ff),
            Color(0xff30d158),
            Color(0xffb48cff),
            Color(0xffff9f0a),
            Color(0xffff7eb6),
          ]
        : const [
            Color(0xff0066cc),
            Color(0xff1f7a34),
            Color(0xff8a3ffc),
            Color(0xffb25000),
            Color(0xffc2186b),
          ];

/// El periodo anterior y «Otras».
Color trendGrey(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xff8e8e93)
        : const Color(0xff8e8e93);

String trendMetricLabel(AppLocalizations l, TrendMetric m) => switch (m) {
      TrendMetric.downloads => l.trendDownloads,
      TrendMetric.revenue => l.trendRevenue,
      TrendMetric.ads => l.admobAds,
    };

/// Una cifra de [metric]. [average] es una media diaria: con un decimal en
/// descargas cuando es pequeña.
String trendValue(AppLocalizations l, TrendMetric metric, double v,
    {bool average = false}) {
  if (metric != TrendMetric.downloads) return money(l, v, 'USD', decimals: 2);
  final small = average && v.abs() < 100 && v != v.roundToDouble();
  return NumberFormat.decimalPatternDigits(
          locale: l.localeName, decimalDigits: small ? 1 : 0)
      .format(v);
}

String shortDay(AppLocalizations l, DateTime d) =>
    DateFormat.MMMd(l.localeName).format(d);

/// Los días de un punto: «10 dic», «8 dic – 14 dic», «diciembre de 2026». Uno
/// recortado por el periodo dice sus días, no el mes entero.
String bucketLabel(AppLocalizations l, MetricTrend trend, int i) {
  final w = trend.buckets[i];
  return switch (trend.bucket) {
    TrendBucket.day => shortDay(l, w.from),
    _ when trend.isCut(i) =>
      l.trendWeekOf(shortDay(l, w.from), shortDay(l, w.through)),
    TrendBucket.week =>
      l.trendWeekOf(shortDay(l, w.from), shortDay(l, w.through)),
    TrendBucket.month => DateFormat.yMMMM(l.localeName).format(w.from),
    TrendBucket.year => DateFormat.y(l.localeName).format(w.from),
  };
}

/// Qué se envió: «Precios · 42 países», «Versiones · 2.0».
String changeLabel(AppLocalizations l, ChangeMarker m) {
  final kind = switch (m.kind) {
    HistoryKind.prices => l.historyKindPrices,
    HistoryKind.discounts => l.historyKindDiscounts,
    HistoryKind.texts => l.historyKindTexts,
    HistoryKind.versions => l.historyKindVersions,
    HistoryKind.screenshots => l.historyKindScreenshots,
    HistoryKind.games => l.navGames,
    HistoryKind.pages => l.navPages,
  };
  final detail = m.version ??
      (m.countries > 0
          ? l.changesCountries(m.countries)
          : m.locales > 0
              ? l.changesLocales(m.locales)
              : null);
  return detail == null ? kind : '$kind · $detail';
}

String changeStores(ChangeMarker m) => [
      for (final s in Store.values)
        if (m.stores.contains(s)) s.label
    ].join(', ');

/// El número de un cambio, igual en el gráfico y en la tabla.
class ChangePin extends StatelessWidget {
  const ChangePin(this.label, {super.key, this.on = false});
  final String label;
  final bool on;

  static const size = 20.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: size),
      height: size,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
          color: on ? scheme.primary : scheme.onSurface,
          borderRadius: BorderRadius.circular(size / 2)),
      // Con el ancho de su texto: sin esto ocuparía todo el hueco.
      child: Center(
        widthFactor: 1,
        child: Text(label,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
                fontSize: 11,
                height: 1,
                fontWeight: FontWeight.w700,
                color: scheme.surfaceContainerLowest)),
      ),
    );
  }
}
