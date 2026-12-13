import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_locale_list.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../l10n_locales.dart';
import 'screenshots_labels.dart';

// «Capturas: todos los idiomas» (rediseño, fase 1): un idioma por fila y,
// por columnas, los dispositivos de cada tienda con el estado de cada
// casilla. Solo enseña: tocar una casilla abre su editor.

/// Una columna de la matriz: una ranura de una tienda.
class ShotMatrixColumn {
  const ShotMatrixColumn(this.store, this.slot, this.label);
  final Store store;
  final String slot;
  final String label;
}

/// Las columnas de una tienda, con su alcance («Versión 2.4.0» o «Toda la
/// ficha»).
class ShotMatrixStore {
  const ShotMatrixStore(this.store, this.scope, this.columns, {this.version});
  final Store store;
  final VersionScope scope;
  final String? version;
  final List<ShotMatrixColumn> columns;
}

/// Filtros de la matriz.
enum ShotMatrixFilter { all, changed, incomplete, problems }

/// Estado de diseño de una casilla de capturas.
DeskCellState shotCellState(ShotCellKind k) => switch (k) {
      ShotCellKind.same => DeskCellState.same,
      ShotCellKind.changed => DeskCellState.changed,
      ShotCellKind.missing => DeskCellState.missing,
      ShotCellKind.problem => DeskCellState.problem,
      ShotCellKind.absent => DeskCellState.absent,
    };

/// Texto de una casilla: «6», «6 → 8», «Falta», «Problema» o «—».
String shotCellLabel(AppLocalizations l, ShotCellStatus s) => switch (s.kind) {
      ShotCellKind.same => '${s.inStore ?? s.inDraft ?? 0}',
      ShotCellKind.changed =>
        s.inStore == null ? '${s.inDraft}' : '${s.inStore} → ${s.inDraft}',
      ShotCellKind.missing => l.shotsCellMissing,
      ShotCellKind.problem => l.shotsCellProblem,
      ShotCellKind.absent => '—',
    };

class ShotsMatrix extends StatefulWidget {
  const ShotsMatrix({
    super.key,
    required this.stores,
    required this.locales,
    required this.cell,
    required this.onOpen,
    this.mainOnly,
    this.onMainOnly,
    this.selected,
    this.onSelected,
  });

  final List<ShotMatrixStore> stores;

  /// Filas, en orden.
  final List<String> locales;
  final ShotCellStatus Function(ShotSlot slot) cell;
  final ValueChanged<ShotSlot> onOpen;

  /// «Solo dispositivos principales»; null si no hay nada que esconder.
  final bool? mainOnly;
  final ValueChanged<bool>? onMainOnly;

  /// Filas marcadas; null si la matriz no deja seleccionar.
  final Set<String>? selected;
  final ValueChanged<Set<String>>? onSelected;

  @override
  State<ShotsMatrix> createState() => _ShotsMatrixState();
}

class _ShotsMatrixState extends State<ShotsMatrix> {
  final _search = TextEditingController();
  var _filter = ShotMatrixFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Filas que se ven ahora (las del último build).
  var _shown = const <String>[];

  /// Cambia el filtro o la búsqueda y deja marcadas solo las filas que se
  /// siguen viendo: las acciones de la selección nunca tocan filas ocultas.
  void _changed(VoidCallback change) {
    setState(change);
    final sel = widget.selected;
    if (sel == null || sel.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final keep = sel.where(_shown.contains).toSet();
      if (keep.length != sel.length) widget.onSelected?.call(keep);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final columns = [for (final s in widget.stores) ...s.columns];
    final cells = {
      for (final loc in widget.locales)
        loc: [
          for (final c in columns) widget.cell(ShotSlot(c.store, loc, c.slot))
        ],
    };
    final status = {
      for (final e in cells.entries) e.key: shotLocaleStatus(e.value)
    };
    bool keep(String loc, ShotMatrixFilter f) => switch (f) {
          ShotMatrixFilter.all => true,
          ShotMatrixFilter.changed => status[loc]!.hasChanges,
          ShotMatrixFilter.incomplete => status[loc]!.incomplete,
          ShotMatrixFilter.problems => status[loc]!.hasProblems,
        };
    int count(ShotMatrixFilter f) =>
        widget.locales.where((loc) => keep(loc, f)).length;
    final query = _search.text.trim().toLowerCase();
    final shown = [
      for (final loc in widget.locales)
        if (keep(loc, _filter) &&
            (loc.toLowerCase().contains(query) ||
                localeName(context, loc).toLowerCase().contains(query)))
          loc
    ];
    _shown = shown;

    final mainOnly = widget.mainOnly;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: TextField(
              key: const ValueKey('shots-search'),
              controller: _search,
              onChanged: (_) => _changed(() {}),
              decoration: InputDecoration(
                labelText: l.shotsSearchLabel,
                hintText: l.shotsSearchHint,
                prefixIcon: const Icon(Icons.search, size: DeskSize.smallIcon),
              ),
            ),
          ),
        ),
        const SizedBox(height: DeskSpace.sm),
        Wrap(
          spacing: DeskSpace.md,
          runSpacing: DeskSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DeskFilterChips<ShotMatrixFilter>(
              selected: _filter,
              onSelected: (f) => _changed(() => _filter = f),
              options: [
                for (final (f, label) in [
                  (ShotMatrixFilter.all, l.shotsFilterAll),
                  (ShotMatrixFilter.changed, l.shotsFilterChanged),
                  (ShotMatrixFilter.incomplete, l.shotsFilterIncomplete),
                  (ShotMatrixFilter.problems, l.shotsFilterProblems),
                ])
                  DeskFilterOption(f, label, count(f),
                      key: ValueKey('shots-filter-${f.name}')),
              ],
            ),
            if (mainOnly != null)
              MergeSemantics(
                child: InkWell(
                  key: const ValueKey('shots-main-only'),
                  borderRadius: BorderRadius.circular(DeskRadius.sm),
                  onTap: () => widget.onMainOnly?.call(!mainOnly),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Checkbox(
                      value: mainOnly,
                      onChanged: (v) => widget.onMainOnly?.call(v ?? false),
                    ),
                    Flexible(child: Text(l.shotsMainDevicesOnly)),
                    const SizedBox(width: DeskSpace.xs),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: DeskSpace.md),
        if (columns.isEmpty || widget.locales.isEmpty)
          Text(l.shotsNoLocales)
        else ...[
          _table(context, columns, shown, cells),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: DeskSpace.sm),
              child: Text(l.shotsNoMatch),
            ),
        ],
        const SizedBox(height: DeskSpace.sm),
        DefaultTextStyle.merge(
          style: theme.textTheme.bodySmall,
          child: Wrap(
            spacing: DeskSpace.md,
            runSpacing: DeskSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(l.shotsShown(shown.length, widget.locales.length)),
              Text(l.shotsLegend),
              for (final (state, pill, text) in [
                (DeskCellState.same, '6', l.shotsLegendSame),
                (DeskCellState.changed, '6 → 8', l.shotsLegendChanged),
                (
                  DeskCellState.missing,
                  l.shotsCellMissing,
                  l.shotsLegendMissing
                ),
                (
                  DeskCellState.problem,
                  l.shotsCellProblem,
                  l.shotsLegendProblem
                ),
                (DeskCellState.absent, '—', l.shotsLegendAbsent),
              ])
                Row(mainAxisSize: MainAxisSize.min, children: [
                  DeskStatusPill(state: state, label: pill),
                  const SizedBox(width: DeskSpace.xxs),
                  Flexible(child: Text(text)),
                ]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _table(BuildContext context, List<ShotMatrixColumn> columns,
      List<String> shown, Map<String, List<ShotCellStatus>> cells) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final line = BorderSide(color: theme.colorScheme.outlineVariant);
    final head = theme.textTheme.labelMedium;
    const chevronW = DeskSize.button;
    const minCell = 96.0;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.fromBorderSide(line),
        borderRadius: BorderRadius.circular(DeskRadius.md),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DeskRadius.md),
        child: LayoutBuilder(builder: (context, c) {
          final sel = widget.selected;
          final selectW = sel == null ? 0.0 : DeskSpace.s40;
          final localeW = c.maxWidth < 600 ? 104.0 : 170.0;
          final cellW = math.max(minCell,
              (c.maxWidth - selectW - localeW - chevronW) / columns.length);
          final width = selectW + localeW + chevronW + cellW * columns.length;

          void select(String loc, bool on) => widget.onSelected
              ?.call(on ? {...?sel, loc} : ({...?sel}..remove(loc)));
          final marked = shown.where((loc) => sel?.contains(loc) ?? false);
          final allValue = marked.isEmpty
              ? false
              : marked.length == shown.length
                  ? true
                  : null;

          Widget headCell(Widget child, {double? w, Key? key}) => Container(
                key: key,
                width: w ?? cellW,
                padding: const EdgeInsets.all(DeskSpace.xs),
                decoration: BoxDecoration(border: Border(left: line)),
                child: child,
              );

          void openFirst(String loc) {
            final s = cells[loc]!;
            var j = s.indexWhere((x) => x.kind != ShotCellKind.absent);
            if (j < 0) j = 0;
            final col = columns[j];
            widget.onOpen(ShotSlot(col.store, loc, col.slot));
          }

          final rows = <Widget>[
            // Tiendas, con su alcance.
            Container(
              decoration: BoxDecoration(border: Border(bottom: line)),
              child: Row(children: [
                SizedBox(width: selectW + localeW),
                for (final s in widget.stores)
                  headCell(
                    w: cellW * s.columns.length,
                    Wrap(
                      spacing: DeskSpace.xs,
                      runSpacing: DeskSpace.xxs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        DeskStoreLabel(s.store,
                            style: theme.textTheme.titleSmall),
                        DeskScopeTag(scope: s.scope, version: s.version),
                      ],
                    ),
                  ),
                const SizedBox(width: chevronW),
              ]),
            ),
            // Dispositivos.
            Container(
              decoration: BoxDecoration(border: Border(bottom: line)),
              child: IntrinsicHeight(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (sel != null)
                        SizedBox(
                          width: selectW,
                          child: Checkbox(
                            key: const ValueKey('shots-select-all'),
                            tristate: true,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            value: allValue,
                            semanticLabel: l.shotsSelectAll,
                            onChanged: shown.isEmpty
                                ? null
                                : (_) => widget.onSelected?.call(
                                    allValue == true
                                        ? sel.difference(shown.toSet())
                                        : {...sel, ...shown}),
                          ),
                        ),
                      Container(
                        width: localeW,
                        alignment: AlignmentDirectional.centerStart,
                        padding: const EdgeInsets.symmetric(
                            horizontal: DeskSpace.sm),
                        child: Text(l.shotsLocale, style: head),
                      ),
                      for (final col in columns)
                        headCell(
                          key: ValueKey(
                              'shots-col-${col.store.name}-${col.slot}'),
                          Center(
                            child: Text(col.label,
                                textAlign: TextAlign.center,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: head),
                          ),
                        ),
                      const SizedBox(width: chevronW),
                    ]),
              ),
            ),
            for (final loc in shown)
              Container(
                key: ValueKey('shots-row-$loc'),
                decoration: BoxDecoration(border: Border(bottom: line)),
                child: Row(children: [
                  if (sel != null)
                    SizedBox(
                      width: selectW,
                      child: Checkbox(
                        key: ValueKey('shots-select-$loc'),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        value: sel.contains(loc),
                        semanticLabel: l.shotsSelectLocale(loc),
                        onChanged: (v) => select(loc, v ?? false),
                      ),
                    ),
                  InkWell(
                    key: ValueKey('shots-open-$loc'),
                    onTap: () => openFirst(loc),
                    child: Container(
                      width: localeW,
                      height: DeskSize.row,
                      alignment: AlignmentDirectional.centerStart,
                      padding:
                          const EdgeInsets.symmetric(horizontal: DeskSpace.sm),
                      child: DeskLocaleName(loc),
                    ),
                  ),
                  for (final (j, col) in columns.indexed)
                    _cell(
                      context,
                      ShotSlot(col.store, loc, col.slot),
                      cells[loc]![j],
                      cellW,
                      line,
                    ),
                  SizedBox(
                    width: chevronW,
                    child: IconButton(
                      tooltip: l.shotsOpenLocale(loc),
                      onPressed: () => openFirst(loc),
                      icon: const Icon(Icons.chevron_right,
                          size: DeskSize.smallIcon),
                    ),
                  ),
                ]),
              ),
          ];
          return SingleChildScrollView(
            key: const ValueKey('shots-matrix-scroll'),
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rows,
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _cell(BuildContext context, ShotSlot slot, ShotCellStatus s,
      double width, BorderSide line) {
    final l = context.l10n;
    final absent = s.kind == ShotCellKind.absent;
    return InkWell(
      key:
          ValueKey('shots-cell-${slot.store.name}-${slot.locale}-${slot.slot}'),
      onTap: absent ? null : () => widget.onOpen(slot),
      child: Container(
        width: width,
        height: DeskSize.row,
        alignment: Alignment.center,
        decoration: BoxDecoration(border: Border(left: line)),
        child: DeskStatusPill(
            state: shotCellState(s.kind), label: shotCellLabel(l, s)),
      ),
    );
  }
}

/// Tipos de Google que la matriz enseña sin pedir todos los dispositivos.
const kGoogleMainShotTypes = {
  'phoneScreenshots',
  'sevenInchScreenshots',
  'tenInchScreenshots',
};

/// Qué enseña la matriz de una tienda: los tipos que se pueden elegir, el
/// elegido y las columnas. [hidden] dice si quedan dispositivos sin usar
/// fuera de la vista (se ven con «todos los dispositivos»).
({
  List<String> kinds,
  String kind,
  List<ShotMatrixColumn> apple,
  List<ShotMatrixColumn> google,
  bool hidden,
}) shotMatrixLayout(
  AppLocalizations l, {
  required Store store,
  required AppScreenshots shots,
  required AppleShotsState? apple,
  required GoogleShotsSnapshot? google,
  required String wantedKind,
  required bool allDevices,
}) {
  // Solo los tipos de la tienda que se ve.
  final kinds = [
    'shots',
    if (store == Store.apple)
      for (final k in [kAppleHeader, kAppleSearch])
        if (apple?.groups.any((g) => g.placementType == k) ?? false) k,
    if (store == Store.google) ...kGooglePromoTypes,
  ];
  final kind = kinds.contains(wantedKind) ? wantedKind : 'shots';
  final googlePromo = kGooglePromoTypes.contains(kind);

  // Columnas de App Store: los grupos del tipo, como en el editor.
  var hidden = false;
  final appleColumns = <ShotMatrixColumn>[];
  if (store == Store.apple && apple != null && !googlePromo) {
    final type = kind == 'shots' ? kAppleScreenshot : kind;
    for (final g in sortAppleShotGroups([
      for (final g in apple.groups)
        if (g.placementType == type) g
    ])) {
      final used = shots.draft.keys
              .any((k) => k.store == Store.apple && k.slot == g.slotId) ||
          apple.localeIds.keys
              .any((loc) => apple.inSlot(loc, g.slotId).isNotEmpty);
      if (!allDevices && !g.main && !used) {
        hidden = true;
        continue;
      }
      appleColumns.add(ShotMatrixColumn(
          Store.apple,
          g.slotId,
          g.required
              ? '${appleDeviceName(l, g, g.id)}\n${l.shotsRequired}'
              : appleDeviceName(l, g, g.id)));
    }
  }

  // Columnas de Google Play: los tipos de captura o el promocional.
  final googleColumns = <ShotMatrixColumn>[];
  if (store == Store.google && (kind == 'shots' || googlePromo)) {
    for (final t in googlePromo ? [kind] : kGoogleShotTypes) {
      final used =
          shots.draft.keys.any((k) => k.store == Store.google && k.slot == t) ||
              (google?.shots.entries
                      .any((e) => e.key.$2 == t && e.value.isNotEmpty) ??
                  false);
      if (!googlePromo &&
          !allDevices &&
          !kGoogleMainShotTypes.contains(t) &&
          !used) {
        hidden = true;
        continue;
      }
      googleColumns
          .add(ShotMatrixColumn(Store.google, t, googleShotTypeLabel(l, t)));
    }
  }
  return (
    kinds: kinds,
    kind: kind,
    apple: appleColumns,
    google: googleColumns,
    hidden: hidden,
  );
}
