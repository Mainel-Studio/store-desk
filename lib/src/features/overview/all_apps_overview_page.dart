import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../apps/app_icon.dart';
import '../apps/apps_page.dart' show AppsEmptyState;
import 'overview_page.dart' show OverviewCards;
import 'overview_provider.dart';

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
  void _refreshAll({bool force = false}) {
    if (force) ref.invalidate(portfolioOverviewProvider);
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
    final refreshing =
        apps.any((a) => ref.watch(overviewRefreshingProvider(a.id)));
    final portfolio =
        apps.isEmpty ? null : ref.watch(portfolioOverviewProvider(_period));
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
        Expanded(
          child: apps.isEmpty
              ? AppsEmptyState(
                  connected: creds?.apple != null || creds?.google != null)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                      DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.xl),
                  itemCount: apps.length + 1,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: DeskSpace.xl),
                  itemBuilder: (_, i) {
                    if (i == 0) {
                      return _PortfolioHeader(
                          period: _period,
                          result: portfolio!,
                          onChanged: (period) =>
                              setState(() => _period = period));
                    }
                    final app = apps[i - 1];
                    return _AppEntry(
                        key: ValueKey('overview-app-${app.id}'),
                        app: app,
                        metrics: _visiblePortfolio(portfolio)?.apps[app.id] ??
                            const <Store, PortfolioMetrics>{});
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
  const _AppEntry({super.key, required this.app, required this.metrics});
  final LinkedApp app;
  final Map<Store, PortfolioMetrics> metrics;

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
          OverviewCards(overview: overview, portfolioMetrics: metrics),
      ],
    );
  }
}

class _PortfolioHeader extends StatelessWidget {
  const _PortfolioHeader(
      {required this.period, required this.result, required this.onChanged});
  final PortfolioPeriod period;
  final AsyncValue<PortfolioOverview> result;
  final ValueChanged<PortfolioPeriod> onChanged;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final portfolio = _visiblePortfolio(result);
    final total = portfolio?.total;
    final downloads = total?.downloads;
    final revenue = total?.revenue;
    final formats = DateFormat.yMMMd(l.localeName);
    String label(PortfolioPeriod p) => switch (p) {
          PortfolioPeriod.week => l.portfolioWeek,
          PortfolioPeriod.month => l.portfolioMonth,
          PortfolioPeriod.quarter => l.portfolioQuarter,
          PortfolioPeriod.year => l.portfolioYear,
          PortfolioPeriod.all => l.portfolioAll,
        };
    return DecoratedBox(
      decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(DeskRadius.lg)),
      child: Padding(
          padding: const EdgeInsets.all(DeskSpace.lg),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: DeskSpace.md,
                children: [
                  Semantics(
                      header: true,
                      child: Text(l.portfolioTotals,
                          style: theme.textTheme.titleMedium)),
                  DropdownButton<PortfolioPeriod>(
                      key: const ValueKey('portfolio-period'),
                      value: period,
                      onChanged: (p) {
                        if (p != null) onChanged(p);
                      },
                      items: [
                        for (final p in PortfolioPeriod.values)
                          DropdownMenuItem(value: p, child: Text(label(p)))
                      ]),
                ]),
            if (result.isLoading) const LinearProgressIndicator(),
            if (result.hasError) Text(l.overviewNoData),
            if (portfolio != null) ...[
              Text(
                  period == PortfolioPeriod.all
                      ? l.portfolioHistory
                      : '${formats.format(portfolio.window.from)} – ${formats.format(portfolio.window.through)}',
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: DeskSpace.xs),
              Wrap(spacing: DeskSpace.xl, runSpacing: DeskSpace.xs, children: [
                _Total(
                    label: l.portfolioDownloads,
                    value: downloads == null
                        ? '—'
                        : NumberFormat.decimalPattern(l.localeName)
                            .format(downloads),
                    partial: total!.downloadsPartial && downloads != null),
                _Total(
                    label: l.portfolioRevenue,
                    value: revenue == null
                        ? '—'
                        : money(l, revenue.usd, 'USD', decimals: 2),
                    partial: total.revenuePartial && revenue != null),
              ]),
              if (downloads == null || revenue == null) Text(l.overviewNoData),
              if (revenue != null && revenue.unconverted.isNotEmpty)
                Text(l.overviewUnconverted(revenue.unconverted.entries
                    .map((e) => money(l, e.value, e.key, decimals: 2))
                    .join(' · '))),
            ],
          ])),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(
      {required this.label, required this.value, required this.partial});
  final String label;
  final String value;
  final bool partial;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          if (partial) Text(context.l10n.portfolioPartial),
        ],
      );
}
