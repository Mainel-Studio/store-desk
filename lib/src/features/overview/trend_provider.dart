import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../providers.dart';
import '../accounts/admob_association.dart';
import 'admob_overview.dart' show adsRateTable;
import 'estimate_provider.dart';
import 'overview_provider.dart';

// Datos del gráfico del Resumen (spec grafico-resumen). Todo sale del
// histórico local: nada de aquí pide datos a las tiendas.

/// Lo que se dibuja: una app (null, todas), un periodo, una cifra y cómo se
/// separa.
typedef TrendKey = ({
  String? appId,
  PortfolioPeriod period,
  TrendMetric metric,
  TrendGrouping grouping,
});

/// La cifra elegida; null si el gráfico está oculto. La primera vez,
/// descargas.
final trendMetricProvider = Provider<TrendMetric?>((ref) {
  final saved =
      ref.watch(localDataProvider.select((d) => d.value?.overviewChart));
  if (saved == '') return null;
  return TrendMetric.values.where((m) => m.name == saved).firstOrNull ??
      TrendMetric.downloads;
});

/// Las fuentes de una cifra, de una app o de todas.
final trendSourcesProvider = Provider.autoDispose
    .family<List<TrendSource>, (String?, TrendMetric)>((ref, key) {
  final (appId, metric) = key;
  final histories = ref.watch(metricsHistoryProvider).value;
  final ads =
      metric == TrendMetric.ads ? ref.watch(admobHistoryProvider).value : null;
  final data = ref.watch(localDataProvider).value;
  if (data == null || histories == null) return const [];
  final app = data.apps.where((a) => a.id == appId).firstOrNull;
  if (appId != null && app == null) return const [];
  return trendSources(
    data: LocalDataApps(data.apps, app == null ? null : [app]),
    histories:
        [histories.apple, histories.google, histories.microsoft].nonNulls,
    ads: ads,
    metric: metric,
    // La misma tabla que las cifras de encima.
    table: adsRateTable(data, app?.settings.rateTableId),
    googleEstimates: metric == TrendMetric.downloads
        ? ref.watch(downloadEstimatesProvider)
        : const {},
  );
});

/// Si hay histórico de descargas o ingresos que dibujar.
final trendAvailableProvider = Provider.autoDispose.family<bool, String?>((ref,
        appId) =>
    ref
        .watch(trendSourcesProvider((appId, TrendMetric.downloads)))
        .isNotEmpty ||
    ref.watch(trendSourcesProvider((appId, TrendMetric.revenue))).isNotEmpty);

final trendProvider =
    Provider.autoDispose.family<MetricTrend, TrendKey>((ref, key) {
  final apps = ref.watch(localDataProvider).value?.apps ?? const <LinkedApp>[];
  return buildTrend(
    sources: ref.watch(trendSourcesProvider((key.appId, key.metric))),
    period: key.period,
    now: ref.watch(overviewClockProvider)(),
    grouping: key.grouping,
    appOrder: [for (final a in apps) a.id],
  );
});

/// Un cambio con su número (el mismo en el gráfico y en la tabla) y su efecto.
typedef NumberedChange = ({
  int number,
  ChangeMarker marker,
  ChangeEffect effect,
});

/// Los cambios del periodo, del más viejo al más nuevo.
final trendChangesProvider = Provider.autoDispose
    .family<List<NumberedChange>, (String?, PortfolioPeriod, TrendMetric)>(
        (ref, key) {
  final (appId, period, metric) = key;
  final data = ref.watch(localDataProvider).value;
  if (data == null) return const [];
  final window = ref.watch(trendProvider((
    appId: appId,
    period: period,
    metric: metric,
    grouping: TrendGrouping.total
  )).select((t) => t.window));
  final sources = ref.watch(trendSourcesProvider((appId, metric)));
  final markers = changeMarkers(data.history, window,
      appId == null ? {for (final a in data.apps) a.id} : {appId});
  return [
    for (final (i, m) in markers.indexed)
      (number: i + 1, marker: m, effect: effectOf(m, sources)),
  ];
});

/// Las cifras de una app en un periodo, con su tabla de cambio. Null si no hay
/// histórico guardado de ninguna de sus tiendas.
final appPortfolioProvider = Provider.autoDispose
    .family<PortfolioOverview?, (String, PortfolioPeriod)>((ref, key) {
  final (appId, period) = key;
  final histories = ref.watch(metricsHistoryProvider).value;
  final data = ref.watch(localDataProvider).value;
  final app = data?.apps.where((a) => a.id == appId).firstOrNull;
  if (histories == null || data == null || app == null) return null;
  final all = summarizePortfolio(
    data: data.copyWith(apps: [
      app
    ], defaultRateTableId: app.settings.rateTableId ?? data.defaultRateTableId),
    apple: histories.apple,
    google: histories.google,
    microsoft: histories.microsoft,
    period: period,
    now: ref.watch(overviewClockProvider)(),
  );
  // Una tienda sin histórico no entra: su tarjeta dice por qué falta.
  final known = {
    for (final MapEntry(key: store, value: m) in all.apps[appId]!.entries)
      if (switch (store) {
            Store.apple => histories.apple?.products[app.appleAppId],
            Store.google => histories.google?.products[app.googlePackage],
            Store.microsoft =>
              histories.microsoft?.products[app.microsoftStoreId],
          } !=
          null)
        store: m,
  };
  if (known.values.every((m) => m.downloads == null && m.revenue == null)) {
    return null;
  }
  return PortfolioOverview(all.window, {appId: known},
      availableWindow: all.availableWindow);
});
