import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show
        AppOverview,
        Failed,
        Metric,
        Rating,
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
        final apple = _StoreCard(store: overview.apple, title: 'App Store');
        final google = _StoreCard(store: overview.google, title: 'Google Play');
        if (c.maxWidth < 640) {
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
  const _StoreCard({required this.store, required this.title});
  final StoreOverview store;
  final String title;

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
          padding: const EdgeInsets.all(DeskSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(color: linked ? null : muted)),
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
              const SizedBox(height: DeskSpace.sm),
              _Figure(
                label: l.overviewDownloads,
                metric: store.downloads,
                show: (v) =>
                    NumberFormat.decimalPattern(l.localeName).format(v),
              ),
              _Figure(
                label: l.overviewRevenue,
                metric: store.revenue,
                show: (r) => money(l, r.usd, 'USD', decimals: 2),
                note: (r) => r.unconverted.isEmpty
                    ? null
                    : l.overviewUnconverted(r.unconverted.entries
                        .map((e) => money(l, e.value, e.key, decimals: 2))
                        .join(' · ')),
              ),
              _Figure(
                label: l.overviewRating,
                metric: store.rating,
                show: (r) => _rating(l, r),
              ),
              if (linked) ...[
                const SizedBox(height: DeskSpace.sm),
                Text(
                  until == null
                      ? l.overviewNoData
                      : l.overviewDataUntil(_day(l, until)),
                  style: theme.textTheme.bodySmall,
                ),
              ],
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

/// Una cifra de la tarjeta: su valor, gris con el motivo, o el error de la
/// tienda con el último valor bueno marcado como antiguo.
class _Figure<T> extends ConsumerWidget {
  const _Figure({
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
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final error = theme.colorScheme.error;
    final (String text, bool grey) = switch (metric) {
      Value(:final value) => (show(value), false),
      Unavailable(reason: UnavailableReason.noRatings) => (
          l.overviewNoRatings,
          true
        ),
      Failed(:final stale?) => ('${show(stale)} (${l.overviewOld})', true),
      _ => ('—', true),
    };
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
              Text(why,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted)),
              TextButton(
                onPressed: () =>
                    ref.read(openAccountsRequestProvider.notifier).state++,
                child: Text(l.overviewOpenAccounts),
              ),
            ],
          ));
        }
      case Failed(:final message):
        extra.add(Text(message,
            style: theme.textTheme.bodySmall?.copyWith(color: error)));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DeskSpace.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Expanded(child: Text(label, style: TextStyle(color: muted))),
            Text(text,
                style: DeskType.numeric.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: grey ? muted : null)),
          ]),
          ...extra,
        ],
      ),
    );
  }
}

String _rating(AppLocalizations l, Rating r) {
  final avg = NumberFormat('0.0', l.localeName).format(r.average);
  final count = r.count;
  if (count == null) return '$avg ★';
  return '$avg ★ (${NumberFormat.decimalPattern(l.localeName).format(count)})';
}

String _day(AppLocalizations l, DateTime d) =>
    DateFormat.MMMd(l.localeName).format(d);

String _dateTime(AppLocalizations l, DateTime t) =>
    DateFormat.MMMd(l.localeName).add_Hm().format(t.toLocal());
