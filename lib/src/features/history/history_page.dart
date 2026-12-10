import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../design_system/desk_layout.dart';
import '../../providers.dart';
import '../../l10n.dart';
import '../listing/listing_flow.dart' show listingFieldLabel;
import '../versions/prepare_release.dart' show releaseHistoryLine;
import '../versions/screenshots_panel.dart' show shotSlotLine;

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
                              if ((h.kind == 'texts' ||
                                      h.kind == 'versions' ||
                                      h.kind == 'screenshots') &&
                                  h.details
                                      .any((d) => d['outcome'] == 'unknown'))
                                context.l10n.historyUnknownOutcome,
                              if (h.rateTableName != null &&
                                  h.rateTableVersion != null)
                                h.rateTableVersion == 0
                                    ? context.l10n
                                        .historyTableFactory(h.rateTableName!)
                                    : context.l10n.historyTable(
                                        h.rateTableName!, h.rateTableVersion!),
                            ].join(' · ')),
                            children: [
                              if (h.kind == 'texts')
                                for (final d in h.details)
                                  _TextsDetail(detail: d)
                              else if (h.kind == 'versions')
                                for (final d in h.details)
                                  _VersionsDetail(detail: d)
                              else if (h.kind == 'screenshots')
                                for (final d in h.details)
                                  _ScreenshotsDetail(detail: d)
                              else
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
                                                : context
                                                    .l10n.discountCreated) +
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

/// Un cambio de textos del historial: idioma y campo, antes → después y, si
/// falló, el mensaje de la tienda tal cual.
/// Un paso de «Preparar versión» (tipo de publicación, build, despliegue o
/// borrador de Google).
class _VersionsDetail extends StatelessWidget {
  const _VersionsDetail({required this.detail});
  final Map<String, dynamic> detail;

  @override
  Widget build(BuildContext context) {
    final status = DeskStatus.of(context);
    final unknown = detail['ok'] == null && detail['outcome'] == 'unknown';
    final ok = detail['ok'] == true;
    final message = '${detail['message'] ?? ''}';
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsetsDirectional.only(
          start: DeskSpace.xl + DeskSpace.sm, end: DeskSpace.md),
      leading: Icon(
          unknown
              ? Icons.help_outline
              : ok
                  ? Icons.check_circle
                  : Icons.error,
          color: unknown
              ? status.warning
              : ok
                  ? status.success
                  : Theme.of(context).colorScheme.error,
          size: DeskSize.smallIcon),
      title: Text(
          '${detail['version'] ?? ''} · ${releaseHistoryLine(context.l10n, detail)}'),
      subtitle: unknown
          ? Text(context.l10n.listingHistoryUnknown)
          : message.isEmpty
              ? null
              : Text(message),
    );
  }
}

class _ScreenshotsDetail extends StatelessWidget {
  const _ScreenshotsDetail({required this.detail});
  final Map<String, dynamic> detail;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final status = DeskStatus.of(context);
    final unknown = detail['ok'] == null && detail['outcome'] == 'unknown';
    final ok = detail['ok'] == true;
    final message = '${detail['message'] ?? ''}';
    final store =
        Store.values.where((s) => s.name == detail['store']).firstOrNull ??
            Store.apple;
    final slot = ShotSlot(store, '${detail['locale']}', '${detail['slot']}');
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsetsDirectional.only(
          start: DeskSpace.xl + DeskSpace.sm, end: DeskSpace.md),
      leading: Icon(
          unknown
              ? Icons.help_outline
              : ok
                  ? Icons.check_circle
                  : Icons.error,
          color: unknown
              ? status.warning
              : ok
                  ? status.success
                  : Theme.of(context).colorScheme.error,
          size: DeskSize.smallIcon),
      title: Text('${shotSlotLine(l, slot)} · '
          '${l.shotsPlanCounts(_int(detail['before']), _int(detail['after']))}'),
      subtitle: unknown
          ? Text(l.listingHistoryUnknown)
          : message.isEmpty
              ? null
              : Text(message),
    );
  }

  static int _int(Object? v) => v is int ? v : 0;
}

class _TextsDetail extends StatelessWidget {
  const _TextsDetail({required this.detail});
  final Map<String, dynamic> detail;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final ok = detail['ok'] == true;
    // Entradas nuevas: `ok` null + `outcome: unknown`. Las viejas no lo traen.
    final unknown = detail['ok'] == null && detail['outcome'] == 'unknown';
    final field = '${detail['field']}';
    final label = field == 'version'
        ? l.listingHistoryVersion('${detail['after']}')
        : '${detail['locale']} · ${_fieldLabel(l, field)}';
    final message = '${detail['message'] ?? ''}';
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsetsDirectional.only(
          start: DeskSpace.xl + DeskSpace.sm, end: DeskSpace.md),
      leading: Icon(
          unknown
              ? Icons.help_outline
              : ok
                  ? Icons.check_circle
                  : Icons.error,
          color: unknown
              ? DeskStatus.of(context).warning
              : ok
                  ? DeskStatus.of(context).success
                  : theme.colorScheme.error,
          size: DeskSize.smallIcon),
      title: Text(label),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (field != 'version')
            Text('${detail['before']} → ${detail['after']}',
                maxLines: 3, overflow: TextOverflow.ellipsis),
          if (unknown) Text(l.listingHistoryUnknown),
          if (message.isNotEmpty) Text(message),
        ],
      ),
    );
  }

  static String _fieldLabel(AppLocalizations l, String name) {
    for (final f in ListingField.values) {
      if (f.name == name) return listingFieldLabel(l, f);
    }
    return name;
  }
}
