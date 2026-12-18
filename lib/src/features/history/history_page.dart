import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../design_system/desk_layout.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../providers.dart';
import '../../l10n.dart';
import '../listing/listing_flow.dart' show listingFieldLabel;
import '../overview/overview_provider.dart' show overviewClockProvider;
import '../versions/prepare_release.dart' show releaseHistoryLine;
import '../versions/screenshots_panel.dart' show shotSlotLine;

/// Historial: lo enviado a las tiendas, por día, con filtros por tipo,
/// «Solo con fallos» y búsqueda (rediseño de pantallas, fase 8). Cada
/// entrada se abre para ver su detalle, como siempre.
class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _search = TextEditingController();

  /// Tipo elegido; null, todos.
  HistoryKind? _kind;
  bool _onlyFailed = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static String _kindLabel(AppLocalizations l, HistoryKind k) => switch (k) {
        HistoryKind.prices => l.historyKindPrices,
        HistoryKind.discounts => l.historyKindDiscounts,
        HistoryKind.texts => l.historyKindTexts,
        HistoryKind.versions => l.historyKindVersions,
        HistoryKind.screenshots => l.historyKindScreenshots,
      };

  String _dayLabel(AppLocalizations l, DateTime day) {
    final now = ref.read(overviewClockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return l.historyToday;
    if (day == DateTime(today.year, today.month, today.day - 1)) {
      return l.historyYesterday;
    }
    return DateFormat.yMMMd(l.localeName).format(day);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final history = ref.watch(localDataProvider).valueOrNull?.history ??
        const <HistoryEntry>[];
    // Posición contada desde la más vieja: no cambia al llegar entradas
    // nuevas (van delante), así cada entrada conserva si estaba abierta.
    final index = {
      for (final (i, h) in history.indexed) h: history.length - 1 - i
    };
    final kinds = {for (final h in history) h: historyKind(h)};
    final counts = <HistoryKind, int>{};
    for (final k in kinds.values) {
      counts[k] = (counts[k] ?? 0) + 1;
    }
    final failedCount = history.where((h) => h.failed > 0).length;
    final shown = [
      for (final h in history)
        if ((_kind == null || kinds[h] == _kind) &&
            (!_onlyFailed || h.failed > 0) &&
            historyMatches(h, _search.text))
          h,
    ];
    final toolbar = Padding(
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.md),
      child: Wrap(
        spacing: DeskSpace.sm,
        runSpacing: DeskSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: TextField(
              key: const ValueKey('history-search'),
              controller: _search,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                  prefixIcon:
                      const Icon(Icons.search, size: DeskSize.smallIcon),
                  hintText: l.historySearch,
                  isDense: true),
              onChanged: (_) => setState(() {}),
            ),
          ),
          DeskFilterChips<HistoryKind?>(
            options: [
              DeskFilterOption(null, l.historyFilterAll, history.length,
                  key: const ValueKey('history-filter-all')),
              for (final k in HistoryKind.values)
                // Solo los tipos que hay (o el elegido).
                if ((counts[k] ?? 0) > 0 || k == _kind)
                  DeskFilterOption(k, _kindLabel(l, k), counts[k] ?? 0,
                      key: ValueKey('history-filter-${k.name}')),
            ],
            selected: _kind,
            onSelected: (k) => setState(() => _kind = k),
          ),
          FilterChip(
            key: const ValueKey('history-only-failed'),
            label: Text('${l.historyOnlyFailed} · $failedCount'),
            selected: _onlyFailed,
            onSelected: (v) => setState(() => _onlyFailed = v),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(title: l.historyTitle),
        if (history.isNotEmpty) toolbar,
        Expanded(
          child: history.isEmpty
              ? DeskEmptyState(message: l.historyEmpty)
              : shown.isEmpty
                  ? DeskEmptyState(message: l.historyNoMatches)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                          DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.xl),
                      children: [
                        for (final (i, day) in historyByDay(shown).indexed) ...[
                          if (i > 0) const SizedBox(height: DeskSpace.lg),
                          DeskGroup(
                            header: _dayLabel(l, day.day),
                            children: [
                              for (final h in day.entries)
                                _HistoryTile(
                                    key: ValueKey('history-entry-${index[h]}'),
                                    entry: h,
                                    kind: _kindLabel(l, kinds[h]!)),
                            ],
                          ),
                        ],
                      ],
                    ),
        ),
      ],
    );
  }
}

/// Una entrada: tienda, tipo, nombre y resultado; se abre para ver el
/// detalle de siempre.
class _HistoryTile extends StatelessWidget {
  const _HistoryTile({super.key, required this.entry, required this.kind});
  final HistoryEntry entry;
  final String kind;

  @override
  Widget build(BuildContext context) {
    final h = entry;
    final l = context.l10n;
    final labels = MaterialLocalizations.of(context);
    final time = labels.formatTimeOfDay(TimeOfDay.fromDateTime(h.date));
    final theme = Theme.of(context);
    final status = DeskStatus.of(context);
    final (state, outcome) = switch (historyOutcome(h)) {
      HistoryOutcome.applied => (DeskCellState.same, l.historyApplied),
      HistoryOutcome.partial => (DeskCellState.missing, l.historyPartial),
      HistoryOutcome.failed => (DeskCellState.problem, l.historyFailedOutcome),
    };
    return ExpansionTile(
      leading: Icon(
          switch (h.store) {
            Store.apple => Icons.apple,
            Store.google => Icons.android,
            Store.microsoft => Icons.window,
          },
          size: DeskSize.icon),
      // En un teléfono las píldoras se recortan antes que desbordar.
      title: Row(children: [
        Flexible(
            child: DeskStatusPill(state: DeskCellState.absent, label: kind)),
        const SizedBox(width: DeskSpace.xs),
        Expanded(
            flex: 3,
            child: Text(h.productName, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: DeskSpace.xs),
        DeskStatusDot(state: state),
        const SizedBox(width: DeskSpace.xxs),
        Flexible(child: DeskStatusPill(state: state, label: outcome)),
      ]),
      subtitle: Text([
        time,
        l.historyChanged(h.changed),
        if (h.failed > 0) l.historyFailed(h.failed),
        if ((h.kind == 'texts' ||
                h.kind == 'versions' ||
                h.kind == 'screenshots') &&
            h.details.any((d) => d['outcome'] == 'unknown'))
          l.historyUnknownOutcome,
        if (h.rateTableName != null && h.rateTableVersion != null)
          h.rateTableVersion == 0
              ? l.historyTableFactory(h.rateTableName!)
              : l.historyTable(h.rateTableName!, h.rateTableVersion!),
      ].join(' · ')),
      children: [
        if (h.kind == 'texts')
          for (final d in h.details) _TextsDetail(detail: d)
        else if (h.kind == 'versions')
          for (final d in h.details) _VersionsDetail(detail: d)
        else if (h.kind == 'screenshots')
          for (final d in h.details) _ScreenshotsDetail(detail: d)
        else
          for (final d in h.details)
            ListTile(
              dense: true,
              contentPadding: const EdgeInsetsDirectional.only(
                  start: DeskSpace.xl + DeskSpace.sm, end: DeskSpace.md),
              leading: Icon(d['ok'] == true ? Icons.check_circle : Icons.error,
                  color: d['ok'] == true
                      ? status.success
                      : theme.colorScheme.error,
                  size: DeskSize.smallIcon),
              title: Text(d['type'] == 'discount'
                  ? (d['action'] == 'remove'
                          ? l.discountRemoved
                          : l.discountCreated) +
                      (d['percent'] != null ? ' −${d['percent']} %' : '')
                  : countryName(context, '${d['iso2']}')),
              subtitle: d['error'] != null ? Text('${d['error']}') : null,
              trailing: Text(
                  style: DeskType.numeric,
                  d['type'] == 'discount'
                      ? '${d['start'] ?? '—'} → ${d['end'] ?? '—'}'
                      : '${d['from'] ?? '—'} → ${d['to'] ?? '—'} ${d['currency'] ?? ''}'),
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
