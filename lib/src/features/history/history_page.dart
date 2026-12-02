import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/store_theme.dart';
import '../../design_system/desk_layout.dart';
import '../../domain/models.dart';
import '../../providers.dart';
import '../../l10n.dart';

class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(localDataProvider).valueOrNull?.history ??
        const <HistoryEntry>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(title: context.l10n.historyTitle),
        Expanded(
          child: history.isEmpty
              ? DeskEmptyState(message: context.l10n.historyEmpty)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                      DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.xl),
                  children: [
                    DeskGroup(children: [
                      for (var i = 0; i < history.length; i++)
                        Builder(builder: (context) {
                          final h = history[i];
                          final labels = MaterialLocalizations.of(context);
                          final day = labels.formatShortDate(h.date);
                          final time = labels
                              .formatTimeOfDay(TimeOfDay.fromDateTime(h.date));
                          final date = '$day $time';
                          final theme = Theme.of(context);
                          final status = DeskStatus.of(context);
                          return ExpansionTile(
                            leading: Icon(
                                h.store == Store.apple
                                    ? Icons.apple
                                    : Icons.android,
                                size: DeskSize.icon),
                            title: Text(h.productName),
                            subtitle: Text([
                              date,
                              context.l10n.historyChanged(h.changed),
                              if (h.failed > 0)
                                context.l10n.historyFailed(h.failed),
                              if (h.rateTableName != null &&
                                  h.rateTableVersion != null)
                                h.rateTableVersion == 0
                                    ? context.l10n
                                        .historyTableFactory(h.rateTableName!)
                                    : context.l10n.historyTable(
                                        h.rateTableName!, h.rateTableVersion!),
                            ].join(' · ')),
                            children: [
                              for (final d in h.details)
                                ListTile(
                                  dense: true,
                                  contentPadding:
                                      const EdgeInsetsDirectional.only(
                                          start: DeskSpace.xl + DeskSpace.sm,
                                          end: DeskSpace.md),
                                  leading: Icon(
                                      d['ok'] == true
                                          ? Icons.check_circle
                                          : Icons.error,
                                      color: d['ok'] == true
                                          ? status.success
                                          : theme.colorScheme.error,
                                      size: DeskSize.smallIcon),
                                  title: Text(d['type'] == 'discount'
                                      ? (d['action'] == 'remove'
                                              ? context.l10n.discountRemoved
                                              : context.l10n.discountCreated) +
                                          (d['percent'] != null
                                              ? ' −${d['percent']} %'
                                              : '')
                                      : countryName(context, '${d['iso2']}')),
                                  subtitle: d['error'] != null
                                      ? Text('${d['error']}')
                                      : null,
                                  trailing: Text(
                                      style: DeskType.numeric,
                                      d['type'] == 'discount'
                                          ? '${d['start'] ?? '—'} → ${d['end'] ?? '—'}'
                                          : '${d['from'] ?? '—'} → ${d['to'] ?? '—'} ${d['currency'] ?? ''}'),
                                ),
                            ],
                          );
                        }),
                    ]),
                  ],
                ),
        ),
      ],
    );
  }
}
