import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../games/games_labels.dart';
import '../pages/pages_labels.dart';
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
        HistoryKind.games => l.navGames,
        HistoryKind.pages => l.navPages,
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
    final history =
        ref.watch(localDataProvider).value?.history ?? const <HistoryEntry>[];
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
    final columns = _HistoryColumns.measure(context, [
      for (final k in HistoryKind.values) _kindLabel(l, k)
    ], [
      l.historyApplied,
      l.historyPartial,
      l.historyFailedOutcome,
    ]);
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
                                    kind: _kindLabel(l, kinds[h]!),
                                    columns: columns),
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

/// Ancho de las columnas «tipo» y «resultado» de las entradas, medido con
/// la etiqueta más larga de cada una: así el nombre y el resultado empiezan
/// en el mismo sitio en todas las filas, sea cual sea el tipo.
class _HistoryColumns {
  const _HistoryColumns({required this.kind, required this.outcome});
  final double kind;
  final double outcome;

  /// Por debajo de este ancho de fila (teléfono) las columnas dejan de ser
  /// fijas y las píldoras se recortan antes que desbordar.
  double get minRow => kind + outcome + 160;

  static _HistoryColumns measure(
      BuildContext context, List<String> kinds, List<String> outcomes) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    double widest(List<String> labels, FontWeight weight) {
      var width = 0.0;
      for (final t in labels) {
        painter.text = TextSpan(
            text: t,
            style: TextStyle(
                fontSize: 12,
                fontWeight: weight,
                fontFeatures: const [FontFeature.tabularFigures()]));
        painter.layout();
        if (painter.width > width) width = painter.width;
      }
      return width.ceilToDouble() + DeskStatusPill.horizontalPadding * 2;
    }

    final kind = widest(kinds, FontWeight.w400);
    // El resultado puede ir con fondo (letra más gruesa): se mide así.
    final outcome = 8 + DeskSpace.xxs + widest(outcomes, FontWeight.w600);
    painter.dispose();
    return _HistoryColumns(kind: kind, outcome: outcome);
  }
}

/// Una entrada: tienda, tipo, nombre y resultado; se abre para ver el
/// detalle de siempre.
class _HistoryTile extends StatelessWidget {
  const _HistoryTile(
      {super.key,
      required this.entry,
      required this.kind,
      required this.columns});
  final HistoryEntry entry;
  final String kind;
  final _HistoryColumns columns;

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
      // Columnas fijas (tipo · nombre · resultado) para que todo quede
      // alineado entre filas; en un teléfono las píldoras se recortan antes
      // que desbordar.
      title: LayoutBuilder(builder: (context, constraints) {
        final fixed = constraints.maxWidth >= columns.minRow;
        final kindPill =
            DeskStatusPill(state: DeskCellState.absent, label: kind);
        final outcomePill = Row(mainAxisSize: MainAxisSize.min, children: [
          DeskStatusDot(state: state),
          const SizedBox(width: DeskSpace.xxs),
          Flexible(child: DeskStatusPill(state: state, label: outcome)),
        ]);
        return Row(children: [
          if (fixed)
            SizedBox(
                width: columns.kind,
                child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: kindPill))
          else
            Flexible(child: kindPill),
          const SizedBox(width: DeskSpace.xs),
          Expanded(
              flex: 3,
              child: Text(h.productName, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: DeskSpace.xs),
          if (fixed)
            SizedBox(
                width: columns.outcome,
                child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: outcomePill))
          else
            Flexible(child: outcomePill),
        ]);
      }),
      // El tipo va en una píldora con relleno a los lados: la segunda línea
      // empieza donde empieza su texto.
      subtitle: Padding(
        padding: const EdgeInsetsDirectional.only(
            start: DeskStatusPill.horizontalPadding),
        child: Text([
          time,
          l.historyChanged(h.changed),
          if (h.failed > 0) l.historyFailed(h.failed),
          if ((h.kind == 'texts' ||
                  h.kind == 'versions' ||
                  h.kind == 'screenshots' ||
                  h.kind == 'games' ||
                  h.kind == 'pages') &&
              h.details.any((d) => d['outcome'] == 'unknown'))
            l.historyUnknownOutcome,
          if (h.rateTableName != null && h.rateTableVersion != null)
            h.rateTableVersion == 0
                ? l.historyTableFactory(h.rateTableName!)
                : l.historyTable(h.rateTableName!, h.rateTableVersion!),
        ].join(' · ')),
      ),
      children: [
        if (h.kind == 'texts')
          for (final d in h.details) _TextsDetail(detail: d)
        else if (h.kind == 'versions')
          for (final d in h.details) _VersionsDetail(detail: d)
        else if (h.kind == 'screenshots')
          for (final d in h.details) _ScreenshotsDetail(detail: d)
        else if (h.kind == 'games')
          for (final d in h.details)
            _StepDetail(detail: d, title: gameHistoryLine(l, d))
        else if (h.kind == 'pages')
          for (final d in h.details)
            _StepDetail(
                detail: d,
                title: pageHistoryLine(l, d),
                message: pageReasonText(l, '${d['message'] ?? ''}'))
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

/// Un paso de Juegos o de Páginas.
class _StepDetail extends StatelessWidget {
  const _StepDetail({required this.detail, required this.title, this.message});
  final Map<String, dynamic> detail;
  final String title;

  /// Null: el mensaje guardado, tal cual.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final status = DeskStatus.of(context);
    final unknown = detail['ok'] == null && detail['outcome'] == 'unknown';
    final ok = detail['ok'] == true;
    final message = this.message ?? '${detail['message'] ?? ''}';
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
      title: Text(title),
      subtitle: unknown
          ? Text(l.listingHistoryUnknown)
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
