import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../apps/app_icon.dart';
import '../accounts/admob_association.dart';
import '../apps/apps_page.dart' show AppsEmptyState;
import 'admob_overview.dart';
import 'overview_page.dart'
    show OverviewCards, OverviewMetricPair, OverviewUsdKpi, adsNote, usdChange;
import 'overview_provider.dart';
import 'pending_drafts_card.dart';

// Do not show cached numbers from a different account during reload/errors.
PortfolioOverview? _visiblePortfolio(AsyncValue<PortfolioOverview>? value) =>
    value is AsyncData<PortfolioOverview> && !value.isLoading
        ? value.value
        : null;

/// Resumen de todas las apps, cuando no hay ninguna elegida: una entrada por
/// app con su icono, su nombre y las mismas tarjetas del Resumen de la app.
///
/// Totals and app figures use the same selected date range.
class AllAppsOverviewPage extends ConsumerStatefulWidget {
  const AllAppsOverviewPage({super.key});

  @override
  ConsumerState<AllAppsOverviewPage> createState() =>
      _AllAppsOverviewPageState();
}

class _AllAppsOverviewPageState extends ConsumerState<AllAppsOverviewPage> {
  var _period = PortfolioPeriod.month;

  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  /// Al abrir: cada app se refresca si su foto falta o tiene más de una hora,
  /// la misma regla que el Resumen de una app (CA-15). [force] las pide todas.
  ///
  /// Las cifras del periodo salen del histórico local: se descarga si falta o
  /// es antiguo, y siempre con [force]. Cambiar el periodo no descarga nada.
  void _refreshAll({bool force = false}) {
    ref.read(metricsHistoryProvider.future).then((_) {
      if (mounted) {
        ref.read(metricsHistoryProvider.notifier).sync(force: force);
      }
    }, onError: (_) {});
    ref.read(localDataProvider.future).then((data) {
      if (!mounted) return;
      for (final app in data.apps) {
        ref.read(overviewProvider(app.id).future).then((_) {
          if (mounted) {
            ref.read(overviewProvider(app.id).notifier).refresh(force: force);
          }
        }, onError: (_) {});
      }
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // Volver desde Ajustes o Historial cuenta como abrir.
    ref.listen(workspaceVisitProvider, (_, __) => _refreshAll());
    // Un acceso a informes nuevo o cambiado vuelve a pedir las cifras.
    ref.listen(
        localDataProvider.select((d) => (
              d.valueOrNull?.appleVendorNumber,
              d.valueOrNull?.googleReportsBucket,
              d.valueOrNull?.defaultRateTableId,
              d.valueOrNull?.rateTables,
              d.valueOrNull?.apps
                  .map((a) => (a.id, a.appleAppId, a.googlePackage).toString())
                  .join('|'),
            )), (previous, next) {
      if (previous != null && previous != next) _refreshAll(force: true);
    });
    final apps =
        ref.watch(localDataProvider).valueOrNull?.apps ?? const <LinkedApp>[];
    final creds = ref.watch(credentialsProvider).valueOrNull;
    final refreshing = ref.watch(metricsSyncingProvider) ||
        apps.any((a) => ref.watch(overviewRefreshingProvider(a.id)));
    final historyError = ref.watch(metricsSyncErrorProvider);
    final portfolio =
        apps.isEmpty ? null : ref.watch(portfolioOverviewProvider(_period));
    // «Pendiente de aplicar» va entre los totales y la primera app.
    final pending = ref.watch(localDataProvider.select((d) {
      final data = d.valueOrNull;
      return data != null && pendingDrafts(data).isNotEmpty;
    }));
    final firstApp = pending ? 2 : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(
          title: l.navOverview,
          subtitle: apps.isEmpty ? null : l.appCount(apps.length),
          actions: [
            if (refreshing)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox.square(
                  dimension: DeskSize.smallIcon,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: DeskSpace.xs),
                Text(l.overviewRefreshing),
              ])
            else if (apps.isNotEmpty)
              TextButton.icon(
                onPressed: () => _refreshAll(force: true),
                icon: const Icon(Icons.refresh, size: DeskSize.icon),
                label: Text(l.overviewRefreshAll),
              ),
          ],
        ),
        const AdMobUnassignedBanner(),
        if (portfolio != null)
          _PortfolioFilter(
            period: _period,
            window: _period == PortfolioPeriod.all
                ? _visiblePortfolio(portfolio)?.availableWindow
                : _visiblePortfolio(portfolio)?.window ??
                    portfolioWindow(
                        _period, ref.watch(overviewClockProvider)()),
            onChanged: (period) => setState(() => _period = period),
          ),
        Expanded(
          child: apps.isEmpty
              ? AppsEmptyState(
                  connected: creds?.apple != null || creds?.google != null)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                      DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.xl),
                  itemCount: apps.length + firstApp,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: DeskSpace.xl),
                  itemBuilder: (_, i) {
                    if (i == 0) {
                      final shown = _visiblePortfolio(portfolio!);
                      return _PortfolioHeader(
                          key: const ValueKey('portfolio-totals'),
                          result: portfolio,
                          error: historyError,
                          adsWindow: shown == null
                              ? null
                              : (
                                  current: shown.window,
                                  previous: previousPortfolioWindow(
                                      _period, shown.window)
                                ));
                    }
                    if (i < firstApp) return const PendingDraftsCard();
                    final app = apps[i - firstApp];
                    final shown = _visiblePortfolio(portfolio);
                    return _AppEntry(
                        key: ValueKey('overview-app-${app.id}'),
                        app: app,
                        metrics: shown?.apps[app.id] ??
                            const <Store, PortfolioMetrics>{},
                        window: shown?.window,
                        previous: shown == null
                            ? null
                            : previousPortfolioWindow(_period, shown.window));
                  },
                ),
        ),
      ],
    );
  }
}

/// Una app del listado: cabecera con icono y nombre (abre la app) y sus
/// tarjetas, o el estado de carga si aún no hay foto.
class _AppEntry extends ConsumerWidget {
  const _AppEntry({
    super.key,
    required this.app,
    required this.metrics,
    this.window,
    this.previous,
  });
  final LinkedApp app;
  final Map<Store, PortfolioMetrics> metrics;

  /// El periodo de [metrics] y el anterior para comparar; null mientras no
  /// hay cifras del periodo.
  final PortfolioWindow? window;
  final PortfolioWindow? previous;

  AppOverview _periodOnly() {
    StoreOverview placeholder(
            Store store, String? identifier) =>
        identifier == null
            ? StoreOverview.notLinked(store)
            : StoreOverview(
                store: store,
                linked: true,
                published: const Unavailable(UnavailableReason.noPeriodData),
                downloads: const Unavailable(UnavailableReason.noPeriodData),
                revenue: const Unavailable(UnavailableReason.noPeriodData),
                rating: const Unavailable(UnavailableReason.noPeriodData));
    return AppOverview(
        appId: app.id,
        apple: placeholder(Store.apple, app.appleAppId),
        google: placeholder(Store.google, app.googlePackage),
        microsoft: placeholder(Store.microsoft, app.microsoftStoreId),
        refreshedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final snapshot = ref.watch(overviewProvider(app.id)).valueOrNull;
    final hasPeriodData =
        metrics.values.any((m) => m.downloads != null || m.revenue != null);
    final overview = snapshot ?? (hasPeriodData ? _periodOnly() : null);
    final refreshing = ref.watch(overviewRefreshingProvider(app.id));
    final error = ref.watch(overviewRefreshErrorProvider(app.id));
    // Los anuncios van en cada tarjeta de tienda, en el periodo elegido.
    final period = window;
    final AdsWindow? ads =
        period == null ? null : (current: period, previous: previous);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            button: true,
            header: true,
            label: l.overviewOpenApp(app.name),
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(DeskRadius.md),
              onTap: () => selectAppAndProduct(ref, app.id, null),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: DeskSpace.xxs, horizontal: DeskSpace.xxs),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AppIconView(app: app, size: 32),
                  const SizedBox(width: DeskSpace.sm),
                  Flexible(
                    child: Text(app.name,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: DeskSpace.xxs),
                  Icon(Icons.chevron_right,
                      size: DeskSize.icon,
                      color: theme.colorScheme.onSurfaceVariant),
                  if (refreshing) ...[
                    const SizedBox(width: DeskSpace.xs),
                    const SizedBox.square(
                      dimension: DeskSize.smallIcon,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xxs),
            child: Text(l.overviewRefreshFailed(errorText(l, error)),
                style: TextStyle(color: theme.colorScheme.error)),
          ),
        const SizedBox(height: DeskSpace.sm),
        if (overview == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: DeskSpace.md),
            child: Row(children: [
              const SizedBox.square(
                dimension: DeskSize.smallIcon,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: DeskSpace.sm),
              Text(l.overviewLoading),
            ]),
          )
        else
          OverviewCards(
              overview: overview, portfolioMetrics: metrics, adsWindow: ads),
      ],
    );
  }
}

class _PortfolioFilter extends StatelessWidget {
  const _PortfolioFilter({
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

class _PortfolioHeader extends ConsumerWidget {
  const _PortfolioHeader(
      {super.key, required this.result, this.error = const {}, this.adsWindow});
  final AsyncValue<PortfolioOverview> result;

  /// El periodo de los anuncios de todas las apps; null sin periodo.
  final AdsWindow? adsWindow;

  /// Los fallos al descargar el histórico, por tienda: las cifras son las
  /// guardadas.
  final Map<Store, Object> error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final portfolio = _visiblePortfolio(result);
    final total = portfolio?.total;
    final downloads = total?.downloads;
    final revenue = total?.revenue;
    final adsIn = adsWindow;
    final ads =
        adsIn == null ? null : ref.watch(adsPortfolioTotalProvider(adsIn));
    return DecoratedBox(
      decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(DeskRadius.lg)),
      child: Padding(
          padding: const EdgeInsets.all(DeskSpace.lg),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const ExcludeSemantics(
                child: Icon(Icons.bar_chart_outlined, size: DeskSize.icon),
              ),
              const SizedBox(width: DeskSpace.xs),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(l.portfolioTotals, style: DeskType.semibold(15)),
                ),
              ),
            ]),
            if (result.isLoading) ...[
              const SizedBox(height: DeskSpace.sm),
              const LinearProgressIndicator(),
            ],
            for (final MapEntry(key: store, value: e) in error.entries) ...[
              const SizedBox(height: DeskSpace.sm),
              Text(
                  '${store.label}: '
                  '${l.overviewRefreshFailed(errorText(l, e))}',
                  key: ValueKey('metrics-error-${store.name}'),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.error)),
            ],
            if (result.hasError) ...[
              const SizedBox(height: DeskSpace.sm),
              Text(l.overviewNoData,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
            if (portfolio != null) ...[
              const SizedBox(height: DeskSpace.lg),
              OverviewMetricPair(
                customPeriod: true,
                downloads: downloads == null
                    ? const Unavailable<int>(UnavailableReason.noPeriodData)
                    : Value(downloads),
                revenue: revenue == null
                    ? const Unavailable<Revenue>(UnavailableReason.noPeriodData)
                    : Value(revenue),
                downloadsPartial: total!.downloadsPartial,
                revenuePartial: total.revenuePartial,
                downloadsThrough: total.downloadsThrough,
                revenueThrough: total.revenueThrough,
                downloadsChange: total.downloadsChange,
                revenueChange: total.revenueChange,
                extra: ads == null
                    ? null
                    : OverviewUsdKpi(
                        label: l.admobAds,
                        usd: ads.usd,
                        change: usdChange(ads.usd, ads.previousUsd),
                        note: adsNote(l, ads),
                      ),
              ),
            ],
          ])),
    );
  }
}
