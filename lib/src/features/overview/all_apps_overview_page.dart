import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'overview_page.dart' show OverviewCards;
import 'overview_provider.dart';
import 'overview_totals.dart';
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
              d.value?.appleVendorNumber,
              d.value?.googleReportsBucket,
              d.value?.defaultRateTableId,
              d.value?.rateTables,
              d.value?.apps
                  .map((a) => (a.id, a.appleAppId, a.googlePackage).toString())
                  .join('|'),
            )), (previous, next) {
      if (previous != null && previous != next) _refreshAll(force: true);
    });
    final apps =
        ref.watch(localDataProvider).value?.apps ?? const <LinkedApp>[];
    final creds = ref.watch(credentialsProvider).value;
    final refreshing = ref.watch(metricsSyncingProvider) ||
        apps.any((a) => ref.watch(overviewRefreshingProvider(a.id)));
    final historyError = ref.watch(metricsSyncErrorProvider);
    final portfolio =
        apps.isEmpty ? null : ref.watch(portfolioOverviewProvider(_period));
    // «Pendiente de aplicar» va entre los totales y la primera app.
    final pending = ref.watch(localDataProvider.select((d) {
      final data = d.value;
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
          PortfolioFilter(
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
                      return OverviewTotals(
                          key: const ValueKey('portfolio-totals'),
                          period: _period,
                          total: shown?.total,
                          window: shown?.window,
                          loading: portfolio.isLoading,
                          failed: portfolio.hasError,
                          errors: historyError,
                          ads: shown == null
                              ? null
                              : ref.watch(adsPortfolioTotalProvider((
                                  current: shown.window,
                                  previous: previousPortfolioWindow(
                                      _period, shown.window)
                                ))));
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
    final snapshot = ref.watch(overviewProvider(app.id)).value;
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
