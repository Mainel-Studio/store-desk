import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'overview_page.dart' show ChangeIndicator;
import 'trend_labels.dart';
import 'trend_provider.dart';

/// «Cambios en este periodo»: lo enviado desde Store Desk, con la media diaria
/// de antes y de después (spec grafico-resumen).
class TrendChanges extends ConsumerStatefulWidget {
  const TrendChanges(
      {super.key,
      required this.appId,
      required this.period,
      required this.metric});
  final String? appId;
  final PortfolioPeriod period;
  final TrendMetric metric;

  @override
  ConsumerState<TrendChanges> createState() => _TrendChangesState();
}

class _TrendChangesState extends ConsumerState<TrendChanges> {
  /// Filas antes de «Ver todos»: un año puede tener muchas.
  static const _short = 8;
  var _all = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted =
        TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant);
    final changes = ref.watch(
        trendChangesProvider((widget.appId, widget.period, widget.metric)));
    final apps = {
      for (final a
          in ref.watch(localDataProvider).value?.apps ?? const <LinkedApp>[])
        a.id: a.name
    };
    // Al recortar se quedan los más recientes; el número no cambia.
    final shown = _all || changes.length <= _short
        ? changes
        : changes.sublist(changes.length - _short);
    final subtitle = switch (widget.metric) {
      TrendMetric.downloads => l.changesSubtitleDownloads,
      TrendMetric.revenue => l.changesSubtitleRevenue,
      TrendMetric.ads => l.changesSubtitleAds,
    };
    return DecoratedBox(
      key: const ValueKey('overview-changes'),
      decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(DeskRadius.lg)),
      child: Padding(
        padding: const EdgeInsets.all(DeskSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: DeskSpace.md,
              runSpacing: DeskSpace.xxs,
              children: [
                Semantics(
                    header: true,
                    child: Text(l.changesTitle, style: DeskType.semibold(13))),
                if (changes.isNotEmpty) Text(subtitle, style: muted),
              ],
            ),
            const SizedBox(height: DeskSpace.xs),
            if (changes.isEmpty)
              Text(l.changesEmpty, style: muted)
            else ...[
              LayoutBuilder(builder: (context, c) {
                final wide = c.maxWidth >= 640;
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (wide) _head(l, muted),
                      for (final (i, change) in shown.indexed) ...[
                        if (wide || i > 0)
                          Divider(
                              height: 1,
                              thickness: 1,
                              color: theme.dividerColor),
                        _ChangeRow(
                          key: ValueKey('change-row-${change.number}'),
                          change: change,
                          metric: widget.metric,
                          app: widget.appId == null
                              ? apps[change.marker.appId]
                              : null,
                          wide: wide,
                        ),
                      ],
                    ]);
              }),
              if (shown.length < changes.length)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                      onPressed: () => setState(() => _all = true),
                      child: Text(l.changesShowAll(changes.length))),
                ),
              const SizedBox(height: DeskSpace.xs),
              Text(l.changesNote, style: muted),
            ],
          ],
        ),
      ),
    );
  }

  Widget _head(AppLocalizations l, TextStyle style) => Padding(
        padding: const EdgeInsets.symmetric(vertical: DeskSpace.xxs),
        child: Row(children: [
          const SizedBox(width: _ChangeRow.pin),
          SizedBox(
              width: _ChangeRow.date, child: Text(l.changesDate, style: style)),
          Expanded(flex: 4, child: Text(l.changesChange, style: style)),
          Expanded(flex: 5, child: Text(l.changesWhere, style: style)),
          for (final t in [
            l.changesBefore,
            l.changesAfter,
            l.changesDifference
          ])
            Expanded(
                flex: 3,
                child: Text(t,
                    style: style,
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis)),
        ]),
      );
}

class _ChangeRow extends StatelessWidget {
  const _ChangeRow(
      {super.key,
      required this.change,
      required this.metric,
      required this.app,
      required this.wide});
  final NumberedChange change;
  final TrendMetric metric;

  /// El nombre de la app; null en el Resumen de una sola.
  final String? app;
  final bool wide;

  static const pin = 40.0, date = 72.0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final mutedColor = theme.colorScheme.onSurfaceVariant;
    final m = change.marker;
    final effect = change.effect;
    String value(double v) => trendValue(l, metric, v, average: true);
    final diff = effect.change;
    final where = [if (app case final a?) a, changeStores(m)].join(' · ');
    final missing = effect.waiting ? l.changesWaiting : l.changesNoData;
    final pinBox = SizedBox(
        width: pin,
        child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ChangePin('${change.number}')));
    final strong = DeskType.semibold(13);
    if (!wide) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: DeskSpace.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 32, child: pinBox),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(changeLabel(l, m), style: strong),
                Text('${shortDay(l, m.day)} · $where',
                    style: TextStyle(fontSize: 12, color: mutedColor)),
                Text(
                    diff == null
                        ? missing
                        : '${value(effect.before!)} → ${value(effect.after!)}',
                    style: DeskType.numeric.copyWith(
                        fontSize: 12, color: diff == null ? mutedColor : null)),
              ],
            ),
          ),
          if (diff != null) ...[
            const SizedBox(width: DeskSpace.xs),
            ChangeIndicator(
                top: 0, change: diff, difference: (v) => value(v + 0.0)),
          ],
        ]),
      );
    }
    Widget end(Widget child) => Expanded(
        flex: 3,
        child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(fit: BoxFit.scaleDown, child: child)));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DeskSpace.xs),
      child: Row(children: [
        pinBox,
        SizedBox(
            width: date,
            child:
                Text(shortDay(l, m.day), style: const TextStyle(fontSize: 13))),
        Expanded(flex: 4, child: Text(changeLabel(l, m), style: strong)),
        Expanded(
            flex: 5,
            child:
                Text(where, style: TextStyle(fontSize: 13, color: mutedColor))),
        if (diff == null)
          Expanded(
              flex: 9,
              child: Text(missing,
                  textAlign: TextAlign.end,
                  style: TextStyle(fontSize: 13, color: mutedColor)))
        else ...[
          end(Text(value(effect.before!),
              style: DeskType.numeric.copyWith(fontSize: 13))),
          end(Text(value(effect.after!),
              style: DeskType.numeric.copyWith(fontSize: 13))),
          end(ChangeIndicator(
              top: 0, change: diff, difference: (v) => value(v + 0.0))),
        ],
      ]),
    );
  }
}
