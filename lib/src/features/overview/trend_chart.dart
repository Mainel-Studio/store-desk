import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'overview_page.dart' show ChangeIndicator;
import 'trend_labels.dart';
import 'trend_provider.dart';

/// Una línea ya con su nombre y su color.
typedef _Series = ({
  String name,
  Color color,
  List<TrendPoint> points,
  Map<int, double> estimates,
});

/// El gráfico de una cifra con su leyenda, cómo se separa y hasta cuándo hay
/// datos (spec grafico-resumen).
class TrendSection extends ConsumerStatefulWidget {
  const TrendSection(
      {super.key,
      required this.appId,
      required this.period,
      required this.metric});
  final String? appId;
  final PortfolioPeriod period;
  final TrendMetric metric;

  @override
  ConsumerState<TrendSection> createState() => _TrendSectionState();
}

class _TrendSectionState extends ConsumerState<TrendSection> {
  var _grouping = TrendGrouping.total;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted =
        TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant);
    final sources =
        ref.watch(trendSourcesProvider((widget.appId, widget.metric)));
    // Separar solo si hay más de una línea que ver.
    final choices = {
      TrendGrouping.total: l.trendTotal,
      if ({for (final s in sources) s.store}.length > 1)
        TrendGrouping.store: l.trendByStore,
      if ({for (final s in sources) s.appId}.length > 1)
        TrendGrouping.app: l.trendByApp,
    };
    final grouping =
        choices.containsKey(_grouping) ? _grouping : TrendGrouping.total;
    final trend = ref.watch(trendProvider((
      appId: widget.appId,
      period: widget.period,
      metric: widget.metric,
      grouping: grouping
    )));
    final changes = ref.watch(
        trendChangesProvider((widget.appId, widget.period, widget.metric)));
    final apps =
        ref.watch(localDataProvider).value?.apps ?? const <LinkedApp>[];
    final colors = trendColors(context);
    final grey = trendGrey(context);
    // Con pocas apps cada una tiene siempre su color, se vean o no todas.
    final fixed = apps.length <= colors.length;
    final series = <_Series>[
      for (final (i, line) in trend.lines.indexed)
        (
          name: line.others
              ? l.trendOthers
              : line.store?.label ??
                  apps
                      .where((a) => a.id == line.appId)
                      .map((a) => a.name)
                      .firstOrNull ??
                  l.trendThisPeriod,
          color: line.others
              ? grey
              : colors[(line.store?.index ??
                      (line.appId == null
                          ? 0
                          : fixed
                              ? apps.indexWhere((a) => a.id == line.appId)
                              : i)) %
                  colors.length],
          points: line.points,
          estimates: line.estimates,
        ),
    ];
    final before = trend.previousWindow;
    final legend = [
      for (final s in series) (s.name, s.color),
      if (before != null)
        (
          l.trendWeekOf(shortDay(l, before.from), shortDay(l, before.through)),
          grey
        ),
    ];
    // Si todas acaban el mismo día, ya lo dice la cifra de arriba.
    final notes = [
      if (trend.through.values.toSet().length > 1 ||
          trend.through.length < {for (final s in sources) s.store}.length)
        for (final MapEntry(key: store, value: day) in trend.through.entries)
          '${store.label}: ${l.overviewDataUntil(shortDay(l, day))}',
    ];
    final dashed = trend.bucket != TrendBucket.day &&
        trend.lines.any((s) => s.points.indexed.any((p) =>
            p.$2.value != null && (!p.$2.complete || trend.isCut(p.$1))));
    final estimated = trend.lines.any((s) => s.estimates.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: DeskSpace.md,
          runSpacing: DeskSpace.xs,
          children: [
            Wrap(
              spacing: DeskSpace.md,
              runSpacing: DeskSpace.xxs,
              children: [
                if (!trend.isEmpty)
                  for (final (name, color) in legend)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      _Swatch(color),
                      const SizedBox(width: DeskSpace.xs - 2),
                      Flexible(
                          child: Text(name,
                              style: muted, overflow: TextOverflow.ellipsis)),
                    ]),
              ],
            ),
            if (choices.length > 1)
              _Segments(
                label: l.trendGrouping,
                options: choices,
                selected: grouping,
                onSelected: (g) => setState(() => _grouping = g),
              ),
          ],
        ),
        const SizedBox(height: DeskSpace.xs),
        if (trend.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: DeskSpace.xl),
            child: Text(l.overviewNoData,
                textAlign: TextAlign.center, style: muted),
          )
        else
          _TrendChart(
              // Otro periodo u otra cifra es otro gráfico: el cursor empieza
              // de nuevo.
              key: ValueKey((widget.appId, widget.period, widget.metric)),
              trend: trend,
              metric: widget.metric,
              series: series,
              changes: changes,
              appNames: widget.appId == null
                  ? {for (final a in apps) a.id: a.name}
                  : const {}),
        if (notes.isNotEmpty) Text(notes.join(' · '), style: muted),
        if (dashed) Text(l.trendPartialNote, style: muted),
        if (estimated)
          Text(
              trend.lines.any((s) => s.estimatesPartial)
                  ? '${l.trendEstimateNote} ${l.trendEstimatePartial}'
                  : l.trendEstimateNote,
              style: muted),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
      width: 14,
      height: 3,
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)));
}

/// Elección de una entre pocas, en una sola pieza.
class _Segments extends StatelessWidget {
  const _Segments(
      {required this.label,
      required this.options,
      required this.selected,
      required this.onSelected});
  final String label;
  final Map<TrendGrouping, String> options;
  final TrendGrouping selected;
  final ValueChanged<TrendGrouping> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
            color: scheme.outlineVariant,
            borderRadius: BorderRadius.circular(DeskRadius.md)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final MapEntry(:key, value: text) in options.entries)
            Flexible(
                child: Semantics(
              button: true,
              selected: key == selected,
              child: Material(
                color: key == selected
                    ? scheme.surfaceContainerLowest
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(DeskRadius.sm),
                child: InkWell(
                  key: ValueKey('trend-group-${key.name}'),
                  borderRadius: BorderRadius.circular(DeskRadius.sm),
                  onTap: () => onSelected(key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: DeskSpace.sm, vertical: 5),
                    child: Text(text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: key == selected
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant)),
                  ),
                ),
              ),
            )),
        ]),
      ),
    );
  }
}

/// Marcas y etiquetas redondas del eje: de [min] a [max] en pasos de [step].
({double min, double max, double step}) trendAxis(double low, double high) {
  final min = math.min(0.0, low), max = math.max(0.0, high);
  final span = max - min;
  if (span <= 0) return (min: 0, max: 4, step: 1);
  final raw = span / 4;
  final power = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = [1, 2, 2.5, 5, 10]
          .firstWhere((m) => m * power >= raw * 0.999)
          .toDouble() *
      power;
  return (
    min: (min / step + 1e-9).floor() * step,
    max: (max / step - 1e-9).ceil() * step,
    step: step
  );
}

class _TrendChart extends StatefulWidget {
  const _TrendChart(
      {super.key,
      required this.trend,
      required this.metric,
      required this.series,
      required this.changes,
      required this.appNames});
  final MetricTrend trend;
  final TrendMetric metric;
  final List<_Series> series;
  final List<NumberedChange> changes;

  /// Nombres para los cambios; vacío en el Resumen de una app.
  final Map<String, String> appNames;

  @override
  State<_TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<_TrendChart> {
  static const _height = 260.0, _top = 30.0, _bottom = 24.0, _right = 16.0;

  /// El punto que se está leyendo.
  int? _cursor;

  int get _count => widget.trend.buckets.length;

  void _move(int? i) {
    if (i != _cursor) setState(() => _cursor = i);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final now = _cursor;
    switch (e.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _move(now == null ? _count - 1 : math.max(0, now - 1));
      case LogicalKeyboardKey.arrowRight:
        _move(now == null ? 0 : math.min(_count - 1, now + 1));
      case LogicalKeyboardKey.escape when now != null:
        _move(null);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final trend = widget.trend;
    final values = [
      for (final s in widget.series)
        for (final p in s.points)
          if (p.value case final v?) v,
      for (final s in widget.series) ...s.estimates.values,
      for (final p in trend.previous ?? const <TrendPoint>[])
        if (p.value case final v?) v,
    ];
    final axis = trendAxis(values.fold(0, math.min), values.fold(0, math.max));
    final labelStyle = TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        color: theme.colorScheme.onSurfaceVariant,
        fontFeatures: const [FontFeature.tabularFigures()]);
    final digits = axis.step >= 1 && axis.step == axis.step.roundToDouble()
        ? 0
        : axis.step >= .1
            ? 1
            : 2;
    final yFormat = NumberFormat.decimalPatternDigits(
        locale: l.localeName, decimalDigits: digits);
    TextPainter text(String s) => TextPainter(
        text: TextSpan(text: s, style: labelStyle),
        textDirection: Directionality.of(context),
        maxLines: 1)
      ..layout();
    final ticks = [
      for (var v = axis.min; v <= axis.max + axis.step / 2; v += axis.step)
        (v, text(yFormat.format(v.abs() < axis.step / 1e6 ? 0 : v))),
    ];
    final left = ticks.fold(0.0, (w, t) => math.max(w, t.$2.width)) + 10;
    final xLabels = [
      for (final b in trend.buckets)
        text(switch (trend.bucket) {
          TrendBucket.day || TrendBucket.week => shortDay(l, b.from),
          TrendBucket.month => _count > 13
              ? DateFormat.yMMM(l.localeName).format(b.from)
              : DateFormat.MMM(l.localeName).format(b.from),
          TrendBucket.year => DateFormat.y(l.localeName).format(b.from),
        }),
    ];
    final range =
        '${shortDay(l, trend.window.from)} – ${shortDay(l, trend.window.through)}';
    final cursor = _cursor != null && _cursor! < _count ? _cursor : null;
    return Semantics(
      container: true,
      label: l.trendSemantics(trendMetricLabel(l, widget.metric), range),
      value: cursor == null ? null : _spoken(l, cursor),
      child: Focus(
        onKeyEvent: _key,
        onFocusChange: (on) {
          if (!on) _move(null);
        },
        child: Builder(builder: (context) {
          final focused = Focus.of(context).hasPrimaryFocus;
          return LayoutBuilder(builder: (context, c) {
            final width = c.maxWidth;
            final plot = Rect.fromLTRB(left, _top,
                math.max(left + 1, width - _right), _height - _bottom);
            double x(int i) => _count == 1
                ? plot.center.dx
                : plot.left + plot.width * i / (_count - 1);
            int nearest(double dx) => _count == 1
                ? 0
                : ((dx - plot.left) / plot.width * (_count - 1))
                    .round()
                    .clamp(0, _count - 1);
            final pins = _pins(x);
            return SizedBox(
              height: _height,
              child: MouseRegion(
                onHover: (e) => _move(nearest(e.localPosition.dx)),
                onExit: (_) => _move(null),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _move(nearest(d.localPosition.dx)),
                  onHorizontalDragUpdate: (d) =>
                      _move(nearest(d.localPosition.dx)),
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(
                      child: CustomPaint(
                        key: const ValueKey('trend-chart'),
                        painter: _TrendPainter(
                          plot: plot,
                          axis: axis,
                          ticks: ticks,
                          xLabels: xLabels,
                          series: widget.series,
                          previous: trend.previous,
                          cut: {
                            for (var i = 0; i < _count; i++)
                              if (trend.isCut(i)) i
                          },
                          pins: [for (final p in pins) p.x],
                          cursor: cursor,
                          grid: theme.dividerColor,
                          grey: trendGrey(context),
                          ink: theme.colorScheme.onSurfaceVariant,
                          surface: theme.colorScheme.surfaceContainer,
                          focus: focused ? theme.colorScheme.primary : null,
                        ),
                      ),
                    ),
                    for (final p in pins)
                      Positioned(
                        left: p.x - 24,
                        width: 48,
                        top: 4,
                        child: Center(
                          child: GestureDetector(
                            onTap: () => _move(p.index),
                            child: ChangePin(p.label,
                                key: ValueKey('trend-pin-${p.label}'),
                                on: p.index == cursor),
                          ),
                        ),
                      ),
                    if (cursor != null) _tooltip(context, cursor, x, width),
                  ]),
                ),
              ),
            );
          });
        }),
      ),
    );
  }

  /// Los números de los cambios sobre el gráfico; los que se pisarían van
  /// juntos: «3–5».
  List<({double x, int index, String label})> _pins(double Function(int) x) {
    final out = <({double x, int index, int first, int last})>[];
    for (final c in widget.changes) {
      final i = widget.trend.indexOf(c.marker.day);
      if (i < 0) continue;
      final at = x(i);
      if (out.isNotEmpty && at - out.last.x < ChangePin.size + 14) {
        final p = out.removeLast();
        out.add((x: p.x, index: p.index, first: p.first, last: c.number));
      } else {
        out.add((x: at, index: i, first: c.number, last: c.number));
      }
    }
    return [
      for (final p in out)
        (
          x: p.x,
          index: p.index,
          label: p.first == p.last ? '${p.first}' : '${p.first}–${p.last}'
        ),
    ];
  }

  String _show(AppLocalizations l, TrendPoint p, [double? estimate]) {
    final v = p.value;
    if (v == null) {
      return estimate == null
          ? '—'
          : l.trendEstimatePoint(
              trendValue(l, widget.metric, estimate.roundToDouble()));
    }
    final text = trendValue(l, widget.metric, v);
    return p.complete ? text : '$text (${l.trendPartialPoint})';
  }

  String _spoken(AppLocalizations l, int i) => [
        bucketLabel(l, widget.trend, i),
        for (final s in widget.series)
          '${s.name}: ${_show(l, s.points[i], s.estimates[i])}',
        for (final c in _at(i)) changeLabel(l, c.marker),
      ].join('. ');

  List<NumberedChange> _at(int i) => [
        for (final c in widget.changes)
          if (widget.trend.indexOf(c.marker.day) == i) c,
      ];

  Widget _tooltip(
      BuildContext context, int i, double Function(int) x, double width) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted =
        TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant);
    // En el teléfono va estrecha y abajo, donde menos línea tapa.
    final narrow = width < 480;
    final box = narrow ? math.min(196.0, width * .6) : 232.0;
    final at = x(i);
    final leftSide = at + 12 + box > width;
    final before = widget.trend.previous?[i];
    final changes = _at(i);
    Widget row(Color color, String name, TrendPoint p, [double? estimate]) =>
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(children: [
            _Swatch(color),
            const SizedBox(width: DeskSpace.xs - 2),
            Expanded(
                child: Text(name,
                    style: muted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis)),
            const SizedBox(width: DeskSpace.xs),
            Text(_show(l, p, estimate),
                style: DeskType.numeric
                    .copyWith(fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        );
    return Positioned(
      left: leftSide ? math.max(0, at - 12 - box) : at + 12,
      top: narrow ? null : _top + 4,
      bottom: narrow ? _bottom + 4 : null,
      width: box,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Container(
            key: const ValueKey('trend-tooltip'),
            padding: const EdgeInsets.all(DeskSpace.sm - 2),
            decoration: BoxDecoration(
              color: theme.popupMenuTheme.color ?? theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(DeskRadius.md),
              border: Border.all(color: theme.dividerColor),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x26000000),
                    blurRadius: 14,
                    offset: Offset(0, 4))
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(bucketLabel(l, widget.trend, i),
                    style: DeskType.semibold(12)),
                for (final s in widget.series)
                  row(s.color, s.name, s.points[i], s.estimates[i]),
                if (before != null)
                  row(trendGrey(context), l.trendPrevious, before),
                for (final c in changes.take(3)) ...[
                  const SizedBox(height: DeskSpace.xs - 2),
                  Row(children: [
                    ChangePin('${c.number}'),
                    const SizedBox(width: DeskSpace.xs - 2),
                    Expanded(
                        child: Text(
                            [
                              changeLabel(l, c.marker),
                              if (widget.appNames[c.marker.appId] case final a?)
                                a,
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12))),
                    if (c.effect.change case final change?)
                      ChangeIndicator(
                          top: 0,
                          change: change,
                          difference: (v) =>
                              trendValue(l, widget.metric, v + 0.0)),
                  ]),
                ],
                if (changes.length > 3)
                  Text(l.trendMoreChanges(changes.length - 3), style: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.plot,
    required this.axis,
    required this.ticks,
    required this.xLabels,
    required this.series,
    required this.previous,
    required this.cut,
    required this.pins,
    required this.cursor,
    required this.grid,
    required this.grey,
    required this.ink,
    required this.surface,
    required this.focus,
  });

  final Rect plot;
  final ({double min, double max, double step}) axis;
  final List<(double, TextPainter)> ticks;
  final List<TextPainter> xLabels;
  final List<_Series> series;
  final List<TrendPoint>? previous;

  /// Tramos que el periodo recorta: no se comparan con uno entero.
  final Set<int> cut;
  final List<double> pins;
  final int? cursor;
  final Color grid, grey, ink, surface;
  final Color? focus;

  double _x(int i) => xLabels.length == 1
      ? plot.center.dx
      : plot.left + plot.width * i / (xLabels.length - 1);
  double _y(double v) =>
      plot.bottom - plot.height * (v - axis.min) / (axis.max - axis.min);

  void _dashes(Canvas canvas, Offset a, Offset b, Paint paint) {
    final length = (b - a).distance;
    if (length == 0) return;
    final unit = (b - a) / length;
    for (var d = 0.0; d < length; d += 7) {
      canvas.drawLine(a + unit * d, a + unit * math.min(d + 4, length), paint);
    }
  }

  void _line(Canvas canvas, List<TrendPoint> points, Color color, double width,
      {bool end = false}) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    Offset? at(int i) => i < 0 || i >= points.length || points[i].value == null
        ? null
        : Offset(_x(i), _y(points[i].value!));
    bool whole(int i) => points[i].complete && !cut.contains(i);
    final path = Path();
    var open = false;
    for (var i = 0; i < points.length; i++) {
      final p = at(i);
      if (p == null) {
        open = false;
        continue;
      }
      final before = at(i - 1);
      if (before != null && !(whole(i) && whole(i - 1))) {
        _dashes(canvas, before, p, paint);
        open = false;
      }
      if (open) {
        path.lineTo(p.dx, p.dy);
      } else {
        path.moveTo(p.dx, p.dy);
        open = true;
      }
      // Un punto suelto entre huecos no tiene línea que lo enseñe.
      if (before == null && at(i + 1) == null) _dot(canvas, p, color, 3);
    }
    canvas.drawPath(path, paint);
    if (!end) return;
    final last = points.lastIndexWhere((p) => p.value != null);
    if (last >= 0) _dot(canvas, at(last)!, color, 4);
  }

  /// Los días estimados: discontinua desde el último dato real, con un
  /// círculo hueco al final.
  void _estimated(Canvas canvas, _Series s) {
    final paint = Paint()
      ..color = s.color
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    Offset? last;
    for (final i in s.estimates.keys.toList()..sort()) {
      final p = Offset(_x(i), _y(s.estimates[i]!));
      final before =
          i == 0 ? null : s.points[i - 1].value ?? s.estimates[i - 1];
      if (before != null) {
        _dashes(canvas, Offset(_x(i - 1), _y(before)), p, paint);
      }
      last = p;
    }
    if (last case final p?) _hollow(canvas, p, s.color);
  }

  void _hollow(Canvas canvas, Offset p, Color color) {
    _dot(canvas, p, color, 4);
    canvas.drawCircle(p, 2.2, Paint()..color = surface);
  }

  void _dot(Canvas canvas, Offset p, Color color, double r) {
    canvas.drawCircle(p, r + 2, Paint()..color = surface);
    canvas.drawCircle(p, r, Paint()..color = color);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final thin = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final (v, label) in ticks) {
      final y = _y(v);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), thin);
      label.paint(
          canvas, Offset(plot.left - 8 - label.width, y - label.height / 2));
    }
    final widest = xLabels.fold(0.0, (w, t) => math.max(w, t.width)) + 14;
    final gap = plot.width / math.max(1, xLabels.length - 1);
    final every = math.max(1, (widest / gap).ceil());
    // Contadas desde el final: el día más reciente siempre lleva fecha.
    for (var i = xLabels.length - 1; i >= 0; i -= every) {
      final t = xLabels[i];
      final x = (_x(i) - t.width / 2).clamp(0.0, size.width - t.width);
      t.paint(canvas, Offset(x, plot.bottom + 7));
    }
    final mark = Paint()
      ..color = ink.withValues(alpha: .6)
      ..strokeWidth = 1;
    for (final x in pins) {
      _dashes(canvas, Offset(x, plot.top - 5), Offset(x, plot.bottom), mark);
    }
    if (cursor case final i?) {
      canvas.drawLine(Offset(_x(i), plot.top - 5), Offset(_x(i), plot.bottom),
          Paint()..color = ink);
    }
    if (previous case final p?) _line(canvas, p, grey, 1.5);
    for (final s in series) {
      _estimated(canvas, s);
      _line(canvas, s.points, s.color, 2, end: true);
    }
    if (cursor case final i?) {
      for (final s in series) {
        if (s.points[i].value case final v?) {
          _dot(canvas, Offset(_x(i), _y(v)), s.color, 4);
        } else if (s.estimates[i] case final v?) {
          _hollow(canvas, Offset(_x(i), _y(v)), s.color);
        }
      }
    }
    if (focus case final c?) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Offset.zero & size, const Radius.circular(DeskRadius.md)),
          Paint()
            ..color = c
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) => true;
}
