import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'admob_overview.dart';
import 'estimate_provider.dart';
import 'overview_provider.dart';
import 'overview_totals.dart';
import 'pending_drafts_card.dart';
import 'trend_provider.dart';

/// Resumen de una app: una tarjeta por tienda con estado, descargas,
/// ingresos y puntuación (CA-1..CA-7, CA-10, CA-13).
class OverviewPage extends ConsumerStatefulWidget {
  const OverviewPage({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends ConsumerState<OverviewPage> {
  var _period = PortfolioPeriod.month;

  @override
  void initState() {
    super.initState();
    _refreshOnOpen();
  }

  @override
  void didUpdateWidget(OverviewPage old) {
    super.didUpdateWidget(old);
    if (old.app.id != widget.app.id) _refreshOnOpen();
  }

  /// Al abrir: refresca si la foto falta o tiene más de una hora (CA-15).
  void _refreshOnOpen() {
    final id = widget.app.id;
    ref.read(overviewProvider(id).future).then((_) {
      if (mounted) ref.read(overviewProvider(id).notifier).refresh();
    }, onError: (_) {});
    ref.read(metricsHistoryProvider.future).then((_) {
      if (mounted) ref.read(metricsHistoryProvider.notifier).sync();
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.app.id;
    final l = context.l10n;
    // Volver desde Ajustes o Historial cuenta como abrir (CA-15).
    ref.listen(workspaceVisitProvider, (_, __) => _refreshOnOpen());
    // Un acceso a informes nuevo o cambiado vuelve a pedir las cifras.
    ref.listen(
        localDataProvider.select((d) => (
              d.value?.appleVendorNumber,
              d.value?.googleReportsBucket,
            )), (previous, next) {
      if (previous != null && previous != next) {
        ref.read(overviewProvider(id).notifier).refresh(force: true);
      }
    });
    final shot = ref.watch(overviewProvider(id));
    final refreshing = ref.watch(overviewRefreshingProvider(id));
    final error = ref.watch(overviewRefreshErrorProvider(id));
    final overview = shot.value;
    // Con histórico de la app, la página va por periodos; sin él, las
    // tarjetas de siempre con los 30 días de cada tienda.
    final portfolio = ref.watch(appPortfolioProvider((id, _period)));
    final AdsWindow? ads = portfolio == null
        ? null
        : (
            current: portfolio.window,
            previous: previousPortfolioWindow(_period, portfolio.window)
          );
    return ListView(
      padding: const EdgeInsets.only(bottom: DeskSpace.xl),
      children: [
        DeskPageHeader(
          title: l.navOverview,
          subtitle: overview == null
              ? null
              : l.overviewUpdatedAt(_dateTime(l, overview.refreshedAt)),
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
            else
              TextButton.icon(
                onPressed: () {
                  ref.read(overviewProvider(id).notifier).refresh(force: true);
                  // El histórico local también: es de donde salen los
                  // periodos del Resumen de todas las apps.
                  if (ref.read(metricsHistoryProvider).hasValue) {
                    ref.read(metricsHistoryProvider.notifier).sync(force: true);
                  }
                },
                icon: const Icon(Icons.refresh, size: DeskSize.icon),
                label: Text(l.overviewRefresh),
              ),
          ],
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.md),
            child: Text(l.overviewRefreshFailed(errorText(l, error)),
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        if (portfolio != null) ...[
          PortfolioFilter(
            period: _period,
            window: _period == PortfolioPeriod.all
                ? portfolio.availableWindow
                : portfolio.window,
            onChanged: (p) => setState(() => _period = p),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.md),
            child: OverviewTotals(
                appId: id,
                period: _period,
                total: portfolio.total,
                window: portfolio.window,
                ads: ref.watch(adsAppTotalProvider((id, ads!)))),
          ),
        ],
        if (overview == null)
          Padding(
            padding: const EdgeInsets.all(DeskSpace.xxl),
            child: Column(children: [
              const CircularProgressIndicator(),
              const SizedBox(height: DeskSpace.md),
              Text(l.overviewLoading),
            ]),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DeskSpace.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OverviewCards(
                    overview: overview,
                    portfolioMetrics: portfolio?.apps[id],
                    adsWindow: ads),
                // Sin borradores no ocupa nada, ni el hueco.
                if (_hasPending(ref, id)) ...[
                  const SizedBox(height: DeskSpace.xl),
                  PendingDraftsCard(appId: id),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

bool _hasPending(WidgetRef ref, String appId) =>
    ref.watch(localDataProvider.select((d) {
      final data = d.value;
      return data != null && pendingDrafts(data, appId: appId).isNotEmpty;
    }));

/// Por debajo de este ancho, las cifras del Resumen van en filas y con avisos
/// cortos.
const kOverviewCompactBelow = 640.0;

/// Las tarjetas App Store y Google Play de una foto del Resumen; también las
/// usa el Resumen de todas las apps.
///
/// Cada tarjeta son tres franjas: cabecera con las cifras, puntuación y pie.
/// Lado a lado, cada franja mide lo mismo en las dos tarjetas, así líneas,
/// puntuación y fecha quedan a la misma altura aunque una lleve avisos.
class OverviewCards extends StatelessWidget {
  const OverviewCards(
      {super.key,
      required this.overview,
      this.portfolioMetrics,
      this.adsWindow});
  final Map<Store, PortfolioMetrics>? portfolioMetrics;

  /// En el Resumen de todas las apps, el periodo de los anuncios; null mientras
  /// no hay periodo. En el de una app no se usa: van los 30 días de la tienda.
  final AdsWindow? adsWindow;
  final AppOverview overview;

  static const _gap = DeskSpace.md;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        // Solo las tiendas enlazadas: una tarjeta vacía de una tienda en la
        // que la app no está no dice nada.
        final cards = [
          for (final s in overview.linkedStores)
            (store: s, title: s.store.label),
        ];
        if (cards.isEmpty) {
          return Text(context.l10n.overviewNoStoreLinked,
              key: const ValueKey('overview-no-store'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant));
        }
        // Los anuncios de cada tienda: en el Resumen de la app, siempre; en
        // el de todas las apps, cuando ya hay periodo.
        final adsAppId = portfolioMetrics == null || adsWindow != null
            ? overview.appId
            : null;
        if (c.maxWidth < kOverviewCompactBelow) {
          return Column(children: [
            for (final (i, card) in cards.indexed) ...[
              if (i > 0) const SizedBox(height: _gap),
              _StoreCard(
                  store: card.store,
                  title: card.title,
                  portfolio: portfolioMetrics,
                  adsAppId: adsAppId,
                  adsWindow: adsWindow),
            ],
          ]);
        }
        // Un nodo propio por app: el orden de las franjas vale dentro de él y
        // no se mezcla con las de otras apps del Resumen de todas.
        return Semantics(
            container: true,
            explicitChildNodes: true,
            child: Column(children: [
              for (final band in _Band.values)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, card) in cards.indexed) ...[
                        if (i > 0) const SizedBox(width: _gap),
                        Expanded(
                          // El lector de pantalla recorre una tarjeta entera
                          // antes de la otra, no franja por franja.
                          child: Semantics(
                            container: true,
                            sortKey: OrdinalSortKey(
                                (i * _Band.values.length + band.index)
                                    .toDouble()),
                            child: _CardBand(
                                band: band,
                                store: card.store,
                                title: card.title,
                                portfolio: portfolioMetrics,
                                adsAppId: adsAppId,
                                adsWindow: adsWindow),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ]));
      });
}

/// Las franjas de una tarjeta de tienda, de arriba abajo.
enum _Band { figures, rating, foot }

/// Una tarjeta entera, cuando va sola (ventana estrecha).
class _StoreCard extends StatelessWidget {
  const _StoreCard(
      {required this.store,
      required this.title,
      this.portfolio,
      this.adsAppId,
      this.adsWindow});
  final Map<Store, PortfolioMetrics>? portfolio;
  final StoreOverview store;
  final String title;
  final String? adsAppId;
  final AdsWindow? adsWindow;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final band in _Band.values)
              _CardBand(
                  compact: true,
                  adsWindow: adsWindow,
                  band: band,
                  store: store,
                  title: title,
                  portfolio: portfolio,
                  adsAppId: adsAppId),
          ],
        ),
      );
}

/// Una franja de una tarjeta de tienda con su trozo de fondo: la primera
/// redondea arriba, la última abajo, y juntas se ven como una tarjeta.
class _CardBand extends ConsumerWidget {
  const _CardBand(
      {required this.band,
      required this.store,
      required this.title,
      this.portfolio,
      this.adsAppId,
      this.adsWindow,
      this.compact = false});
  final Map<Store, PortfolioMetrics>? portfolio;

  /// En una ventana estrecha, las cifras van una debajo de otra.
  final bool compact;
  final _Band band;
  final StoreOverview store;
  final String title;

  /// La app cuyos anuncios de esta tienda se muestran; null sin anuncios.
  final String? adsAppId;
  final AdsWindow? adsWindow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    const r = Radius.circular(DeskRadius.lg);
    final first = band == _Band.values.first;
    final last = band == _Band.values.last;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.vertical(
            top: first ? r : Radius.zero, bottom: last ? r : Radius.zero),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(DeskSpace.lg, first ? DeskSpace.lg : 0,
            DeskSpace.lg, last ? DeskSpace.lg : 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: switch (band) {
            _Band.figures => _figures(context, ref),
            _Band.rating => [
                Divider(height: 1, thickness: 1, color: theme.dividerColor),
                const SizedBox(height: DeskSpace.sm),
                // Con periodo, la puntuación sale del histórico local: la
                // del último día del periodo con valor.
                _RatingRow(
                    metric: switch (portfolio?[store.store]?.rating) {
                  final rating? when store.linked => Value(rating),
                  _ => store.rating,
                }),
                const SizedBox(height: DeskSpace.md),
              ],
            _Band.foot => [
                if (portfolio == null || !store.linked) _foot(context)
              ],
          },
        ),
      ),
    );
  }

  /// Los días que la tienda no ha publicado, estimados con Firebase.
  EstimatedDownloads? _estimate(WidgetRef ref) {
    final appId = adsAppId, window = adsWindow?.current;
    if (appId == null || window == null) return null;
    return ref.watch(estimatedDownloadsProvider((appId, store.store, window)));
  }

  List<Widget> _figures(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final linked = store.linked;
    final rangeMetric = portfolio?[store.store];
    final estimate = _estimate(ref);
    final downloads = withEstimate(rangeMetric?.downloads, [estimate].nonNulls);
    final revenue = rangeMetric?.revenue;
    final range = portfolio != null;
    final inactive = !store.linked ||
        switch (store.published) {
          Value(value: false) => true,
          _ => false,
        };
    // Una app sin publicar sin nada en el periodo lleva el guion de la
    // tienda, no un 0: un 0 diría que se publicó y nadie la descargó.
    final noDownloads = downloads == null || downloads == 0;
    final noRevenue =
        revenue == null || (revenue.usd == 0 && revenue.unconverted.isEmpty);
    // Los anuncios de la plataforma de esta tienda, en sus 30 días (los de
    // la tienda, que acaban en su último día con datos).
    final adsApp = adsAppId;
    final until = store.dataUntil;
    final platform = switch (store.store) {
      Store.apple => AdPlatform.ios,
      Store.google => AdPlatform.android,
      // AdMob no tiene plataforma de Windows.
      Store.microsoft => null,
    };
    final adsIn = adsWindow;
    final ads = adsApp == null || platform == null
        ? null
        : adsIn != null
            ? ref.watch(adsForStoreInProvider((adsApp, platform, adsIn)))
            : until == null
                ? null
                : ref.watch(adsForStoreProvider((adsApp, platform, until)));
    return [
      Row(children: [
        ExcludeSemantics(
          child: Icon(StoreIdentity.of(context, store.store).icon,
              size: DeskSize.icon,
              color: linked ? theme.colorScheme.onSurface : muted),
        ),
        const SizedBox(width: DeskSpace.xs),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title,
                style: DeskType.semibold(15)
                    .copyWith(color: linked ? null : muted)),
          ),
        ),
        _Badge(store: store),
      ]),
      if (store.published case Failed(:final message))
        Padding(
          padding: const EdgeInsets.only(top: DeskSpace.xxs),
          child: Text(message,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.error)),
        ),
      const SizedBox(height: DeskSpace.lg),
      OverviewMetricPair(
        compact: compact,
        downloads: !range || (inactive && noDownloads)
            ? store.downloads
            : downloads == null
                ? _missing(rangeMetric, store.downloads)
                : Value(downloads),
        revenue: !range || (inactive && noRevenue)
            ? store.revenue
            : revenue == null
                ? _missing(rangeMetric, store.revenue)
                : Value(revenue),
        customPeriod: range,
        downloadsPartial: rangeMetric?.downloadsPartial ?? false,
        revenuePartial: rangeMetric?.revenuePartial ?? false,
        downloadsThrough: rangeMetric?.downloadsThrough,
        revenueThrough: rangeMetric?.revenueThrough,
        downloadsEstimate: estimate == null ? null : estimateNote(l, estimate),
        downloadsEstimated: estimate?.value,
        downloadsChange:
            range ? rangeMetric?.downloadsChange : store.downloadsChange,
        revenueChange: range ? rangeMetric?.revenueChange : store.revenueChange,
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
      const SizedBox(height: DeskSpace.md),
    ];
  }

  /// Por qué falta una cifra del periodo: sin histórico de esta tienda, el
  /// motivo de la tienda (falta la cuenta, el bucket…), que se puede arreglar.
  static Metric<T> _missing<T>(PortfolioMetrics? range, Metric<T> saved) =>
      range == null && saved is Unavailable<T>
          ? saved
          : Unavailable<T>(UnavailableReason.noPeriodData);

  Widget _foot(BuildContext context) {
    final l = context.l10n;
    final until = store.dataUntil;
    return Text(
      !store.linked
          ? l.overviewNotLinkedHint
          : until == null
              ? l.overviewNoData
              : l.overviewDataUntil(_day(l, until)),
      style: Theme.of(context)
          .textTheme
          .bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

/// Estado de publicación de la tienda en la cabecera de la tarjeta.
class _Badge extends StatelessWidget {
  const _Badge({required this.store});
  final StoreOverview store;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (!store.linked) {
      return DeskStatusLabel(text: l.overviewNotLinked, on: false);
    }
    return switch (store.published) {
      Value(value: true) =>
        DeskStatusLabel(text: l.overviewPublished, on: true),
      Value(value: false) =>
        DeskStatusLabel(text: l.overviewNotPublished, on: false),
      Failed(stale: true) => DeskStatusLabel(
          text: '${l.overviewPublished} (${l.overviewOld})', on: true),
      Failed(stale: false) => DeskStatusLabel(
          text: '${l.overviewNotPublished} (${l.overviewOld})', on: false),
      _ => DeskStatusLabel(text: l.overviewStatusUnknown, on: false),
    };
  }
}

/// Shared download/revenue pair for both the portfolio and store cards.
class OverviewMetricPair extends StatelessWidget {
  const OverviewMetricPair({
    super.key,
    required this.downloads,
    required this.revenue,
    this.customPeriod = false,
    this.downloadsPartial = false,
    this.revenuePartial = false,
    this.downloadsThrough,
    this.revenueThrough,
    this.downloadsEstimate,
    this.downloadsEstimated,
    this.downloadsChange,
    this.revenueChange,
    this.extra,
    this.selected,
    this.onSelect,
    this.compact = false,
  });

  /// Una fila por cifra en vez de una columna, para el teléfono. El aviso de
  /// las estimadas se queda en cuántas son y se abre entero al pulsarlo.
  final bool compact;

  /// Con [onSelect], cada cifra es un botón que enseña su gráfico ([selected]
  /// es la que se ve). La tercera es la de anuncios.
  final TrendMetric? selected;
  final ValueChanged<TrendMetric>? onSelect;

  /// Change against the previous period; null hides the indicator.
  final PeriodChange? downloadsChange;
  final PeriodChange? revenueChange;

  /// Una tercera cifra al final de la fila, con su divisor (anuncios).
  final Widget? extra;

  /// Last day with data when the newest days are not published yet: shown
  /// as "Data up to" instead of a partial warning.
  final DateTime? downloadsThrough;
  final DateTime? revenueThrough;

  /// Cuántas de [downloads] son estimadas, ya en texto.
  final String? downloadsEstimate;

  /// El número de [downloadsEstimate], para el aviso corto.
  final int? downloadsEstimated;

  final Metric<int> downloads;
  final Metric<Revenue> revenue;
  final bool customPeriod;
  final bool downloadsPartial;
  final bool revenuePartial;

  Widget _choice(TrendMetric metric, Widget child) {
    final select = onSelect;
    return select == null
        ? child
        : _MetricChoice(
            key: ValueKey('trend-metric-${metric.name}'),
            on: metric == selected,
            onTap: () => select(metric),
            child: child);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    String count(num v) => NumberFormat.decimalPattern(l.localeName).format(v);
    final until = [
      if (downloadsPartial) l.portfolioPartial,
      if (downloadsThrough case final day?) l.overviewDataUntil(_day(l, day)),
    ].join(' · ').nullIfEmpty;
    final full = [until, downloadsEstimate].nonNulls.join('\n').nullIfEmpty;
    final estimated = compact ? downloadsEstimated : null;
    final figures = [
      _choice(
          TrendMetric.downloads,
          _Kpi(
            compact: compact,
            label: customPeriod ? l.portfolioDownloads : l.overviewDownloads,
            metric: downloads,
            change: downloadsChange,
            difference: count,
            note: (_) => estimated == null
                ? full
                : [
                    // Que falte un informe se ve siempre: la cifra es menor.
                    if (downloadsPartial) l.portfolioPartial,
                    l.estimateShort(count(estimated)),
                  ].join(' · '),
            details: estimated == null ? null : full,
            show: count,
          )),
      _choice(
          TrendMetric.revenue,
          _Kpi(
            compact: compact,
            label: customPeriod ? l.portfolioRevenue : l.overviewRevenue,
            metric: revenue,
            change: revenueChange,
            difference: (v) => money(l, v.toDouble(), 'USD', decimals: 2),
            show: (r) => money(l, r.usd, 'USD', decimals: 2),
            note: (r) => [
              if (revenuePartial) l.portfolioPartial,
              if (revenueThrough case final day?)
                l.overviewDataUntil(_day(l, day)),
              if (r.unconverted.isNotEmpty)
                l.overviewUnconverted(r.unconverted.entries
                    .map((e) => money(l, e.value, e.key, decimals: 2))
                    .join(' · ')),
            ].join(' · ').nullIfEmpty,
          )),
      if (extra case final e?) _choice(TrendMetric.ads, e),
    ];
    final line = Theme.of(context).dividerColor;
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, figure) in figures.indexed) ...[
            if (i > 0) Divider(height: DeskSpace.md, thickness: 1, color: line),
            figure,
          ],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, figure) in figures.indexed) ...[
            if (i > 0)
              VerticalDivider(width: DeskSpace.xl, thickness: 1, color: line),
            Expanded(child: figure),
          ],
        ],
      ),
    );
  }
}

/// Una cifra que se pulsa para ver u ocultar su gráfico.
class _MetricChoice extends StatelessWidget {
  const _MetricChoice(
      {super.key, required this.on, required this.onTap, required this.child});
  final bool on;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(DeskRadius.md),
      side: BorderSide(
          color: on ? scheme.primary : Colors.transparent, width: 1.5),
    );
    return Semantics(
      button: true,
      selected: on,
      hint: on ? l.trendHideHint : l.trendShowHint,
      child: Material(
        color: on ? scheme.surfaceContainerLowest : Colors.transparent,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(DeskSpace.xs),
            child:
                Align(alignment: AlignmentDirectional.topStart, child: child),
          ),
        ),
      ),
    );
  }
}

/// Alto de la línea de la cifra grande: un guion o un valor antiguo ocupan
/// lo mismo y las dos columnas quedan alineadas.
const _kpiValueHeight = 36.0;

/// Una cifra grande del periodo: su valor; un guion gris pequeño con el
/// motivo si falta; o el error de la tienda con el último valor bueno
/// marcado como antiguo.
class _Kpi<T> extends ConsumerWidget {
  const _Kpi({
    required this.label,
    required this.metric,
    required this.show,
    this.note,
    this.details,
    this.change,
    this.difference,
    this.compact = false,
  });

  /// En una fila: el nombre y los avisos a la izquierda, la cifra a la derecha.
  final bool compact;
  final String label;
  final Metric<T> metric;
  final String Function(T) show;
  final String? Function(T)? note;

  /// El aviso entero cuando [note] es uno corto: se abre al pulsarlo.
  final String? details;
  final PeriodChange? change;

  /// Formats a difference when there is no percentage (previous was 0).
  final String Function(num)? difference;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final big = DeskType.semibold(28).copyWith(
        letterSpacing: -0.5,
        fontFeatures: const [FontFeature.tabularFigures()]);
    final Widget value = switch (metric) {
      Value(:final value) => Text(show(value), style: big),
      Failed(:final stale?) => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(show(stale), style: big.copyWith(color: muted)),
            const SizedBox(width: DeskSpace.xs),
            _OldTag(),
          ],
        ),
      _ => _Dash(),
    };
    final side = compact
        ? AlignmentDirectional.bottomEnd
        : AlignmentDirectional.bottomStart;
    final name = Text(label, style: TextStyle(fontSize: 12, color: muted));
    final figure = SizedBox(
      height: _kpiValueHeight,
      child: Align(
        alignment: side,
        // En una tarjeta estrecha la cifra se encoge, nunca se corta.
        child: FittedBox(fit: BoxFit.scaleDown, alignment: side, child: value),
      ),
    );
    final trend = switch (change) {
      final c? when metric is Value<T> =>
        ChangeIndicator(change: c, difference: difference),
      _ => null,
    };
    final notes = _notes(context, ref, metric, note,
        details: details == null ? null : (title: label, text: details!));
    if (compact) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [name, ...notes],
            ),
          ),
          const SizedBox(width: DeskSpace.sm),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [figure, if (trend != null) trend],
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        name,
        const SizedBox(height: DeskSpace.xxs),
        figure,
        if (trend != null) trend,
        ...notes,
      ],
    );
  }
}

/// El cambio de una cifra frente al periodo anterior, en pequeño: flecha
/// verde hacia arriba con la mejora, roja hacia abajo con el empeoramiento,
/// o «Estable».
class ChangeIndicator extends StatelessWidget {
  const ChangeIndicator(
      {super.key,
      required this.change,
      this.difference,
      this.top = DeskSpace.xxs});
  final PeriodChange change;

  /// Aire por encima; 0 en una fila, a la altura del resto del texto.
  final double top;
  final String Function(num)? difference;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final amount = switch (change.percent) {
      final p? => NumberFormat.percentPattern(l.localeName).format(p / 100),
      null => difference?.call(change.difference) ??
          NumberFormat.decimalPattern(l.localeName).format(change.difference),
    };
    final (icon, color, text, semantics) = switch (change.trend) {
      ChangeTrend.up => (
          Icons.arrow_upward_rounded,
          DeskStatus.of(context).success,
          '+$amount',
          l.changeUpSemantics(amount),
        ),
      ChangeTrend.down => (
          Icons.arrow_downward_rounded,
          theme.colorScheme.error,
          '−$amount',
          l.changeDownSemantics(amount),
        ),
      ChangeTrend.stable => (
          Icons.trending_flat_rounded,
          theme.colorScheme.onSurfaceVariant,
          // Stable needs no words: the flat grey arrow says it.
          null,
          l.changeStableSemantics,
        ),
    };
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Semantics(
        label: semantics,
        excludeSemantics: true,
        child: Row(
          key: ValueKey('change-${change.trend.name}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            if (text != null) ...[
              const SizedBox(width: 2),
              Text(text,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ],
          ],
        ),
      ),
    );
  }
}

/// La puntuación: cinco estrellas rellenas según la media, la media y el
/// número de valoraciones; o el motivo de que falte.
class _RatingRow extends ConsumerWidget {
  const _RatingRow({required this.metric});
  final Metric<Rating> metric;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final figure = DeskType.semibold(18)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    String avg(Rating r) => NumberFormat('0.0', l.localeName).format(r.average);
    final List<Widget> line = switch (metric) {
      Value(:final value) => [
          _Stars(average: value.average, color: DeskBrand.rating),
          const SizedBox(width: DeskSpace.xs),
          Text(avg(value), style: figure),
          if (value.count case final count?) ...[
            const SizedBox(width: DeskSpace.xs),
            Text(l.overviewRatingCount(count),
                style: TextStyle(fontSize: 13, color: muted)),
          ],
        ],
      Failed(:final stale?) => [
          _Stars(average: stale.average, color: muted.withValues(alpha: .55)),
          const SizedBox(width: DeskSpace.xs),
          Text(avg(stale), style: figure.copyWith(color: muted)),
          const SizedBox(width: DeskSpace.xs),
          _OldTag(),
        ],
      Unavailable(reason: UnavailableReason.noRatings) => [
          Text(l.overviewNoRatings,
              style: TextStyle(fontSize: 15, color: muted)),
        ],
      _ => [_Dash()],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l.overviewRating, style: TextStyle(fontSize: 12, color: muted)),
        const SizedBox(height: DeskSpace.xxs),
        SizedBox(
          height: 26,
          // En una tarjeta estrecha la línea entera se encoge, nunca se sale.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: line,
            ),
          ),
        ),
        ..._notes(context, ref, metric, null),
      ],
    );
  }
}

/// Una cifra que falta: un guion gris pequeño que el lector de pantalla lee
/// como «No disponible»; el motivo, si lo hay, va debajo.
class _Dash extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text('—',
      semanticsLabel: context.l10n.overviewUnavailable,
      style: TextStyle(
          fontSize: 18, color: Theme.of(context).colorScheme.onSurfaceVariant));
}

/// Marca de valor antiguo (la tienda falló y se ve el último bueno): una
/// etiqueta pequeña, para que no se lea como dato al día.
class _OldTag extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: muted.withValues(alpha: .5)),
        borderRadius: BorderRadius.circular(DeskRadius.xs),
      ),
      child: Text(context.l10n.overviewOld,
          style: TextStyle(fontSize: 11, color: muted)),
    );
  }
}

/// Cinco estrellas con la parte de la media rellena (4,6 → cuatro y tres
/// quintos). Solo decoración: la media va escrita al lado.
class _Stars extends StatelessWidget {
  const _Stars({required this.average, required this.color});
  final double average;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final track =
        Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: .25);
    Widget row(Color c) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 5; i++)
              Icon(Icons.star_rounded, size: 20, color: c),
          ],
        );
    return ExcludeSemantics(
      child: Stack(children: [
        row(track),
        ClipRect(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: (average / 5).clamp(0.0, 1.0),
            heightFactor: 1,
            child: row(color),
          ),
        ),
      ]),
    );
  }
}

/// Lo que acompaña a una cifra: monedas sin convertir, el motivo de que
/// falte con el acceso a Ajustes › Cuentas, o el mensaje de la tienda.
List<Widget> _notes<T>(BuildContext context, WidgetRef ref, Metric<T> metric,
    String? Function(T)? note,
    {({String title, String text})? details}) {
  final l = context.l10n;
  final theme = Theme.of(context);
  final muted = theme.colorScheme.onSurfaceVariant;
  final extra = <Widget>[];
  // El aviso de monedas sin convertir vale también para el valor antiguo.
  final shown = switch (metric) {
    Value(:final value) => value,
    Failed(:final stale?) => stale,
    _ => null,
  };
  if (shown != null) {
    final n = note?.call(shown);
    if (n != null) {
      extra.add(details == null
          ? Text(n,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: DeskStatus.of(context).warning))
          : _ShortNote(text: n, title: details.title, details: details.text));
    }
  }
  switch (metric) {
    case Value():
      break;
    case Unavailable(:final reason):
      final why = switch (reason) {
        UnavailableReason.missingVendor => l.overviewMissingVendor,
        UnavailableReason.missingBucket => l.overviewMissingBucket,
        UnavailableReason.noPermission => l.overviewNoPermission,
        UnavailableReason.noAccount => l.overviewNoAccount,
        _ => null,
      };
      if (reason == UnavailableReason.noPeriodData) {
        extra.add(Text(l.overviewNoData,
            style: theme.textTheme.bodySmall?.copyWith(color: muted)));
      }
      if (why != null) {
        extra.add(Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: DeskSpace.xs,
          children: [
            Text(why, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
            TextButton(
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, DeskSize.compactRow),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              onPressed: () =>
                  ref.read(openAccountsRequestProvider.notifier).value++,
              child: Text(l.overviewOpenAccounts),
            ),
          ],
        ));
      }
    case Failed(:final message):
      extra.add(Text(message,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.error)));
  }
  return extra;
}

/// Un aviso corto que se abre entero al pulsarlo.
class _ShortNote extends StatelessWidget {
  const _ShortNote(
      {required this.text, required this.title, required this.details});
  final String text;
  final String title;
  final String details;

  @override
  Widget build(BuildContext context) {
    final color = DeskStatus.of(context).warning;
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        key: const ValueKey('estimate-details'),
        borderRadius: BorderRadius.circular(DeskRadius.sm),
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, line) in details.split('\n').indexed) ...[
                    if (i > 0) const SizedBox(height: DeskSpace.sm),
                    Text(line),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l10n.close),
              ),
            ],
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: DeskSize.compactRow),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: color)),
            ),
            const SizedBox(width: DeskSpace.xxs),
            Icon(Icons.info_outline, size: 14, color: color),
          ]),
        ),
      ),
    );
  }
}

String _day(AppLocalizations l, DateTime d) =>
    DateFormat.MMMd(l.localeName).format(d);

String _dateTime(AppLocalizations l, DateTime t) =>
    DateFormat.MMMd(l.localeName).add_Hm().format(t.toLocal());

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

/// Una cifra en US\$ con el mismo formato que las demás del Resumen: los
/// anuncios de una tienda o de una app, y las ventas de una app.
class OverviewUsdKpi extends ConsumerWidget {
  const OverviewUsdKpi({
    super.key,
    required this.label,
    required this.usd,
    this.change,
    this.note,
    this.compact = false,
  });

  /// Igual que en [OverviewMetricPair], que la lleva dentro.
  final bool compact;
  final String label;

  /// Null si no hay datos en el periodo: se ve un guion.
  final double? usd;
  final PeriodChange? change;
  final String? note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    String usdText(num v) => money(l, v.toDouble(), 'USD', decimals: 2);
    return _Kpi<double>(
      compact: compact,
      label: label,
      metric: usd == null
          ? const Unavailable<double>(UnavailableReason.noPeriodData)
          : Value(usd!),
      show: usdText,
      difference: usdText,
      change: change,
      note: (_) => note,
    );
  }
}

/// El cambio en US\$ de una cifra frente al periodo anterior; null si falta
/// alguna de las dos.
PeriodChange? usdChange(double? now, double? before) =>
    now == null || before == null ? null : PeriodChange.between(now, before);

/// Lo que acompaña a una cifra de anuncios: que aún puede cambiar, y los
/// importes sin convertir. Null si no hay nada que decir.
String? adsNote(AppLocalizations l, AdsFigure ads) {
  final lines = [
    if (ads.estimated) l.admobEstimated,
    if (ads.unconverted.isNotEmpty)
      l.overviewUnconverted(ads.unconverted.entries
          .map((e) => money(l, e.value, e.key, decimals: 2))
          .join(' · ')),
  ];
  return lines.isEmpty ? null : lines.join(' · ');
}
