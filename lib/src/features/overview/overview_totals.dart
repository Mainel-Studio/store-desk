import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../local_repositories.dart';
import 'admob_overview.dart';
import 'estimate_provider.dart';
import 'overview_page.dart'
    show
        OverviewMetricPair,
        OverviewUsdKpi,
        adsNote,
        kOverviewCompactBelow,
        usdChange;
import 'trend_changes.dart';
import 'trend_chart.dart';
import 'trend_provider.dart';

// El bloque de arriba del Resumen, el mismo para todas las apps y para una:
// periodo, totales, gráfico y cambios (spec grafico-resumen).

/// El selector de periodo y sus fechas.
class PortfolioFilter extends StatelessWidget {
  const PortfolioFilter({
    super.key,
    required this.period,
    required this.window,
    required this.onChanged,
  });

  final PortfolioPeriod period;
  final PortfolioWindow? window;
  final ValueChanged<PortfolioPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final formats = DateFormat.yMMMd(l.localeName);
    final range = window;
    String label(PortfolioPeriod p) => switch (p) {
          PortfolioPeriod.week => l.portfolioWeek,
          PortfolioPeriod.month => l.portfolioMonth,
          PortfolioPeriod.quarter => l.portfolioQuarter,
          PortfolioPeriod.year => l.portfolioYear,
          PortfolioPeriod.all => l.portfolioAll,
        };
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.md),
      child: Wrap(
        spacing: DeskSpace.sm,
        runSpacing: DeskSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(l.portfolioPeriod, style: DeskType.semibold(13)),
          Semantics(
            label: l.portfolioPeriod,
            child: DeskSelect<PortfolioPeriod>(
              key: const ValueKey('portfolio-period'),
              value: period,
              options: {for (final p in PortfolioPeriod.values) p: label(p)},
              onChanged: onChanged,
            ),
          ),
          if (range != null)
            Text(
              period == PortfolioPeriod.all
                  ? '${l.portfolioHistory}: ${formats.format(range.from)} – ${formats.format(range.through)}'
                  : '${formats.format(range.from)} – ${formats.format(range.through)}',
              key: const ValueKey('portfolio-effective-range'),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

/// Los totales del periodo. Cada cifra enseña su gráfico al pulsarla y lo
/// oculta al volver a pulsarla; debajo del gráfico van los cambios.
class OverviewTotals extends ConsumerWidget {
  const OverviewTotals({
    super.key,
    this.appId,
    required this.period,
    required this.total,
    this.window,
    this.ads,
    this.loading = false,
    this.failed = false,
    this.errors = const {},
  });

  /// Null: todas las apps.
  final String? appId;
  final PortfolioPeriod period;

  /// Null mientras no hay cifras del periodo.
  final PortfolioMetrics? total;

  /// Los días de [total].
  final PortfolioWindow? window;
  final AdsFigure? ads;
  final bool loading;
  final bool failed;

  /// Los fallos al descargar el histórico, por tienda: las cifras son las
  /// guardadas.
  final Map<Store, Object> errors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final figures = total;
    final ads = this.ads;
    // Sin histórico guardado no hay nada que dibujar: las cifras no se pulsan.
    final canChart =
        figures != null && ref.watch(trendAvailableProvider(appId));
    final chosen = ref.watch(trendMetricProvider);
    final metric = !canChart
        ? null
        : chosen == TrendMetric.ads && ads == null
            ? TrendMetric.downloads
            : chosen;
    final window = this.window;
    final estimates = {
      if (window != null)
        for (final store in kEstimatedStores)
          if (ref.watch(estimatedDownloadsProvider((appId, store, window)))
              case final e?)
            store: e,
    };
    final downloads = withEstimate(figures?.downloads, estimates.values);
    final revenue = figures?.revenue;
    Widget card(bool compact) => DecoratedBox(
          decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(DeskRadius.lg)),
          child: Padding(
            padding: const EdgeInsets.all(DeskSpace.lg),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    const ExcludeSemantics(
                      child:
                          Icon(Icons.bar_chart_outlined, size: DeskSize.icon),
                    ),
                    const SizedBox(width: DeskSpace.xs),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                            appId == null
                                ? l.portfolioTotals
                                : l.overviewAppTotals,
                            style: DeskType.semibold(15)),
                      ),
                    ),
                  ]),
                  if (loading) ...[
                    const SizedBox(height: DeskSpace.sm),
                    const LinearProgressIndicator(),
                  ],
                  for (final MapEntry(key: store, value: e)
                      in errors.entries) ...[
                    const SizedBox(height: DeskSpace.sm),
                    Text(
                        '${store.label}: '
                        '${l.overviewRefreshFailed(errorText(l, e))}',
                        key: ValueKey('metrics-error-${store.name}'),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.error)),
                  ],
                  if (failed) ...[
                    const SizedBox(height: DeskSpace.sm),
                    Text(l.overviewNoData, style: muted),
                  ],
                  if (figures != null) ...[
                    const SizedBox(height: DeskSpace.lg),
                    OverviewMetricPair(
                      compact: compact,
                      customPeriod: true,
                      selected: metric,
                      onSelect: !canChart
                          ? null
                          : (m) => ref
                              .read(settingsStoreProvider)
                              .setOverviewChart(m == metric ? null : m),
                      downloads: downloads == null
                          ? const Unavailable<int>(
                              UnavailableReason.noPeriodData)
                          : Value(downloads),
                      revenue: revenue == null
                          ? const Unavailable<Revenue>(
                              UnavailableReason.noPeriodData)
                          : Value(revenue),
                      downloadsPartial: figures.downloadsPartial,
                      revenuePartial: figures.revenuePartial,
                      downloadsThrough: figures.downloadsThrough,
                      revenueThrough: figures.revenueThrough,
                      // Cada tienda publica hasta un día distinto: una línea por tienda.
                      downloadsEstimate: estimates.isEmpty
                          ? null
                          : [
                              for (final MapEntry(key: store, value: e)
                                  in estimates.entries)
                                '${estimateNote(l, e)} · ${store.label}',
                            ].join('\n'),
                      downloadsEstimated: estimates.isEmpty
                          ? null
                          : estimates.values
                              .fold<int>(0, (n, e) => n + e.value),
                      downloadsChange: figures.downloadsChange,
                      revenueChange: figures.revenueChange,
                      extra: ads == null
                          ? null
                          : OverviewUsdKpi(
                              compact: compact,
                              label: l.admobAds,
                              usd: ads.usd,
                              change: usdChange(ads.usd, ads.previousUsd),
                              note: adsNote(l, ads),
                            ),
                    ),
                  ],
                  if (metric != null) ...[
                    const SizedBox(height: DeskSpace.md),
                    TrendSection(appId: appId, period: period, metric: metric),
                  ],
                ]),
          ),
        );
    final adaptive = LayoutBuilder(
        builder: (_, c) => card(c.maxWidth < kOverviewCompactBelow));
    if (metric == null) return adaptive;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          adaptive,
          const SizedBox(height: DeskSpace.md),
          TrendChanges(appId: appId, period: period, metric: metric),
        ]);
  }
}
