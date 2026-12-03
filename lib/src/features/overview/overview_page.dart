import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show
        AppOverview,
        Failed,
        Metric,
        Rating,
        Store,
        StoreOverview,
        Unavailable,
        UnavailableReason,
        Value;

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../domain/models.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'overview_provider.dart';

/// Resumen de una app: una tarjeta por tienda con estado, descargas,
/// ingresos y puntuación (CA-1..CA-7, CA-10, CA-13).
class OverviewPage extends ConsumerStatefulWidget {
  const OverviewPage({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends ConsumerState<OverviewPage> {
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
              d.valueOrNull?.appleVendorNumber,
              d.valueOrNull?.googleReportsBucket,
            )), (previous, next) {
      if (previous != null && previous != next) {
        ref.read(overviewProvider(id).notifier).refresh(force: true);
      }
    });
    final shot = ref.watch(overviewProvider(id));
    final refreshing = ref.watch(overviewRefreshingProvider(id));
    final error = ref.watch(overviewRefreshErrorProvider(id));
    final overview = shot.valueOrNull;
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
                onPressed: () => ref
                    .read(overviewProvider(id).notifier)
                    .refresh(force: true),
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
            child: OverviewCards(overview: overview),
          ),
      ],
    );
  }
}

/// Las tarjetas App Store y Google Play de una foto del Resumen; también las
/// usa el Resumen de todas las apps.
class OverviewCards extends StatelessWidget {
  const OverviewCards({super.key, required this.overview});
  final AppOverview overview;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final side = c.maxWidth >= 640;
        // Lado a lado, la puntuación y la fecha van al pie de cada tarjeta:
        // así quedan a la misma altura en las dos.
        final apple = _StoreCard(
            store: overview.apple, title: 'App Store', pinFoot: side);
        final google = _StoreCard(
            store: overview.google, title: 'Google Play', pinFoot: side);
        if (!side) {
          return Column(children: [
            apple,
            const SizedBox(height: DeskSpace.md),
            google,
          ]);
        }
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: apple),
            const SizedBox(width: DeskSpace.md),
            Expanded(child: google),
          ]),
        );
      });
}

class _StoreCard extends ConsumerWidget {
  const _StoreCard(
      {required this.store, required this.title, this.pinFoot = false});
  final StoreOverview store;
  final String title;

  /// La tarjeta tiene alto fijo (lado a lado): el hueco que sobra va encima
  /// de la puntuación, no bajo la fecha.
  final bool pinFoot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final linked = store.linked;
    final until = store.dataUntil;
    return Semantics(
      container: true,
      label: title,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(DeskRadius.lg),
        ),
        child: Padding(
          padding: const EdgeInsets.all(DeskSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: pinFoot ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Row(children: [
                ExcludeSemantics(
                  child: Icon(
                      store.store == Store.apple ? Icons.apple : Icons.android,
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
              // Las dos cifras del periodo, lado a lado: lo que más se mira.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Kpi(
                        label: l.overviewDownloads,
                        metric: store.downloads,
                        show: (v) =>
                            NumberFormat.decimalPattern(l.localeName).format(v),
                      ),
                    ),
                    VerticalDivider(
                        width: DeskSpace.xl,
                        thickness: 1,
                        color: theme.dividerColor),
                    Expanded(
                      child: _Kpi(
                        label: l.overviewRevenue,
                        metric: store.revenue,
                        show: (r) => money(l, r.usd, 'USD', decimals: 2),
                        note: (r) => r.unconverted.isEmpty
                            ? null
                            : l.overviewUnconverted(r.unconverted.entries
                                .map((e) =>
                                    money(l, e.value, e.key, decimals: 2))
                                .join(' · ')),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DeskSpace.md),
              if (pinFoot) const Spacer(),
              Divider(height: 1, thickness: 1, color: theme.dividerColor),
              const SizedBox(height: DeskSpace.sm),
              _RatingRow(metric: store.rating),
              const SizedBox(height: DeskSpace.md),
              Text(
                !linked
                    ? l.overviewNotLinkedHint
                    : until == null
                        ? l.overviewNoData
                        : l.overviewDataUntil(_day(l, until)),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ),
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
  });
  final String label;
  final Metric<T> metric;
  final String Function(T) show;
  final String? Function(T)? note;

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: muted)),
        const SizedBox(height: DeskSpace.xxs),
        SizedBox(
          height: _kpiValueHeight,
          child: Align(
            alignment: AlignmentDirectional.bottomStart,
            // En una tarjeta estrecha la cifra se encoge, nunca se corta.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.bottomStart,
              child: value,
            ),
          ),
        ),
        ..._notes(context, ref, metric, note),
      ],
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
    String? Function(T)? note) {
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
      extra.add(Text(n,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: DeskStatus.of(context).warning)));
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
        _ => null,
      };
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
                  ref.read(openAccountsRequestProvider.notifier).state++,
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

String _day(AppLocalizations l, DateTime d) =>
    DateFormat.MMMd(l.localeName).format(d);

String _dateTime(AppLocalizations l, DateTime t) =>
    DateFormat.MMMd(l.localeName).add_Hm().format(t.toLocal());
