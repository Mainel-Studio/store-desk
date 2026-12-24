import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';

// La tabla de precios regionales y sus piezas.

class FallbackFxBanner extends StatelessWidget {
  const FallbackFxBanner({super.key, required this.rows});
  final List<PriceRow> rows;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final names = rows.take(8).map((r) => r.iso2).join(', ');
    final l = context.l10n;
    final more = rows.length > 8 ? l.andMore(rows.length - 8) : '';
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
          color: cs.errorContainer, borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Icon(Icons.warning_amber_rounded, color: cs.onErrorContainer),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l.fallbackFxBanner(rows.length, '$names$more'),
            style: TextStyle(color: cs.onErrorContainer),
          ),
        ),
      ]),
    );
  }
}

List<String> _priceColumnLabels(AppLocalizations l) => [
      l.colPpp,
      l.colFactor,
      l.colCurrent,
      l.colProposed,
      '≈ US\$',
      l.colVsBase,
    ];
const _priceColumnFlex = [2, 2, 4, 5, 2, 2];
const _countryFlex = 4;
const _totalTableFlex = 21;
const _proposedColumn = 3;

List<String> _priceValues(AppLocalizations l, PriceRow row, double base) {
  final current = row.current;
  final proposed = row.proposed;
  final usd = row.proposedUsd;
  final pct =
      (usd != null && base > 0) ? ((usd / base - 1) * 100).round() : null;
  return [
    row.plr.toStringAsFixed(2),
    row.factor.toStringAsFixed(2),
    current == null ? '—' : money(l, current.amount, current.currency),
    proposed == null
        ? l.noExchangeRate
        : money(l, proposed.amount, proposed.currency,
                decimals: proposed.decimals) +
            (proposed.atMinimum ? ' ${l.minimumShort}' : ''),
    usd?.toStringAsFixed(2) ?? '',
    pct == null ? '' : '${pct > 0 ? '+' : ''}$pct %',
  ];
}

TextStyle? _priceNumberStyle(ThemeData theme, {bool changed = false}) =>
    theme.textTheme.bodyMedium?.merge(DeskType.numeric).copyWith(
          fontWeight: changed ? FontWeight.w700 : FontWeight.w400,
        );

class RegionalPriceTable extends StatefulWidget {
  const RegionalPriceTable({
    super.key,
    required this.rows,
    required this.base,
    required this.excluded,
    required this.onChecked,
  });

  final List<PriceRow> rows;
  final double base;
  final Set<String> excluded;

  /// null: no se elige nada (modo consulta) y no hay casillas.
  final void Function(PriceRow, bool)? onChecked;

  @override
  State<RegionalPriceTable> createState() => _RegionalPriceTableState();
}

class _RegionalPriceTableState extends State<RegionalPriceTable> {
  final _horizontal = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final labels = _priceColumnLabels(l);
    final values = [
      for (final row in widget.rows) _priceValues(l, row, widget.base)
    ];
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    var minFlexUnit = 28.0;
    for (var i = 0; i < labels.length; i++) {
      painter.text = TextSpan(
        text: labels[i],
        style: theme.textTheme.labelMedium,
      );
      painter.layout();
      var width = painter.width;
      for (var j = 0; j < values.length; j++) {
        painter.text = TextSpan(
          text: values[j][i],
          style: _priceNumberStyle(
            theme,
            changed: i == _proposedColumn && widget.rows[j].changes,
          ),
        );
        painter.layout();
        // El propuesto que cambia va en una píldora, con relleno a los lados.
        final pill = i == _proposedColumn && widget.rows[j].changes
            ? DeskStatusPill.horizontalPadding * 2
            : 0.0;
        if (painter.width + pill > width) width = painter.width + pill;
      }
      final unit = (width.ceil() + DeskSpace.xs) / _priceColumnFlex[i];
      if (unit > minFlexUnit) minFlexUnit = unit;
    }
    painter.dispose();
    final minWidth =
        DeskSize.row + DeskSpace.md * 2 + minFlexUnit * _totalTableFlex;
    return LayoutBuilder(builder: (context, constraints) {
      final scrolls = constraints.maxWidth < minWidth;
      return Scrollbar(
        controller: _horizontal,
        thumbVisibility: scrolls,
        scrollbarOrientation: ScrollbarOrientation.top,
        child: SingleChildScrollView(
          controller: _horizontal,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.only(top: scrolls ? DeskSpace.xs : 0),
          child: SizedBox(
            width: scrolls ? minWidth : constraints.maxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HeaderRow(selectable: widget.onChecked != null),
                if (widget.rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(DeskSpace.xl),
                    child: Text(l.noMatchingRegions),
                  ),
                for (var i = 0; i < widget.rows.length; i++)
                  _PriceRowView(
                    row: widget.rows[i],
                    values: values[i],
                    selectable: widget.onChecked != null,
                    checked: widget.onChecked != null &&
                        widget.rows[i].changes &&
                        !widget.excluded.contains(widget.rows[i].iso2),
                    onChecked: widget.rows[i].changes
                        ? (value) =>
                            widget.onChecked?.call(widget.rows[i], value)
                        : null,
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.selectable});

  /// Deja el hueco de las casillas.
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelMedium;
    final labels = _priceColumnLabels(context.l10n);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: DeskSpace.md,
        vertical: DeskSpace.xs,
      ),
      child: Row(children: [
        if (selectable) const SizedBox(width: DeskSize.row),
        Expanded(
            flex: _countryFlex,
            child: Text(context.l10n.country, style: style)),
        for (var i = 0; i < labels.length; i++)
          Expanded(
            flex: _priceColumnFlex[i],
            child: Text(labels[i],
                style: style, textAlign: TextAlign.right, maxLines: 1),
          ),
      ]),
    );
  }
}

class _PriceRowView extends StatelessWidget {
  const _PriceRowView(
      {required this.row,
      required this.values,
      required this.checked,
      required this.selectable,
      this.onChecked});
  final PriceRow row;
  final List<String> values;
  final bool checked;

  /// Lleva casilla.
  final bool selectable;
  final ValueChanged<bool>? onChecked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = row;
    final strings = context.l10n;
    final country = countryName(context, r.iso2);
    return Container(
      constraints: const BoxConstraints(minHeight: DeskSize.row),
      decoration: BoxDecoration(
        color: checked
            ? theme.colorScheme.primaryContainer.withValues(alpha: .6)
            : theme.colorScheme.surface,
        border: Border(
            bottom:
                BorderSide(color: theme.dividerColor.withValues(alpha: .7))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: DeskSpace.md),
      child: Row(children: [
        if (selectable)
          SizedBox(
            width: DeskSize.row,
            child: Semantics(
              label: country,
              child: Checkbox(
                value: checked,
                onChanged:
                    onChecked == null ? null : (v) => onChecked!(v ?? false),
              ),
            ),
          ),
        Expanded(
          flex: _countryFlex,
          child: LayoutBuilder(builder: (context, constraints) {
            if (constraints.maxWidth < 72) {
              return Tooltip(message: country, child: Text(r.iso2));
            }
            return Row(children: [
              Container(
                width: 26,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 1),
                decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(DeskRadius.xs)),
                child: Text(r.iso2,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ),
              const SizedBox(width: DeskSpace.xs),
              Expanded(child: Text(country, overflow: TextOverflow.ellipsis)),
            ]);
          }),
        ),
        for (var i = 0; i < values.length; i++)
          Expanded(
            flex: _priceColumnFlex[i],
            child: i == _proposedColumn && r.changes
                // Precio nuevo: la píldora de «cambio» de las pantallas de
                // revisión, con la letra de las cifras.
                ? Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Semantics(
                      label: strings.changedPrice(values[i]),
                      excludeSemantics: true,
                      child: DeskStatusPill(
                        state: DeskCellState.changed,
                        label: values[i],
                        style: _priceNumberStyle(theme, changed: true),
                      ),
                    ),
                  )
                : Text(
                    values[i],
                    style: _priceNumberStyle(theme),
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.right,
                  ),
          ),
      ]),
    );
  }
}

/// A short label in front of a compact field, on one line.
class PricingInlineField extends StatelessWidget {
  const PricingInlineField(
      {super.key, required this.label, required this.child, this.width = 64});
  final String label;
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: Text(label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13)),
          ),
          const SizedBox(width: DeskSpace.xs),
          SizedBox(width: width, child: child),
        ]),
      );
}
