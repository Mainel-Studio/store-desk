// Evolución de una cifra y qué pasó tras cada cambio (spec grafico-resumen).
// Solo lee el histórico local y el Historial: sin disco ni red.

import '../core/ad_history.dart';
import '../core/install_estimate.dart' show StoreApp;
import '../core/metrics_history.dart';
import '../core/models.dart';
import '../core/overview.dart';
import '../core/period_change.dart';
import '../core/rate_tables.dart';
import 'ad_revenue.dart';
import 'history_view.dart';
import 'portfolio_overview.dart';

/// La cifra del gráfico. Los importes van en US\$.
enum TrendMetric { downloads, revenue, ads }

/// Lo que abarca cada punto.
enum TrendBucket { day, week, month, year }

/// Cómo se separa el total en líneas.
enum TrendGrouping { total, store, app }

/// Líneas de app que se ven antes de juntar el resto en «Otras».
const kTrendMaxApps = 4;

/// Días que se comparan a cada lado de un cambio.
const kChangeEffectDays = 7;

/// Una cifra de una app en una tienda, por tramos de días.
class TrendSource {
  TrendSource({
    required this.appId,
    required this.store,
    required List<Span<double>> spans,
    this.estimates = const {},
  })  : _days = {
          for (final s in spans)
            if (s.singleDay) s.from: s.value,
        },
        _blocks = [
          for (final s in spans)
            if (!s.singleDay) s,
        ],
        _all = spans;

  final String appId;
  final Store store;
  final Map<DateTime, double> _days;

  /// Días posteriores al último publicado, estimados con Firebase. No entran
  /// en ninguna suma ni comparación: solo se dibujan aparte.
  final Map<DateTime, double> estimates;

  /// Meses o años de Apple que no se pueden repartir por días.
  final List<Span<double>> _blocks;
  final List<Span<double>> _all;

  /// Primer y último día con dato. Una fuente siempre tiene alguno.
  late final DateTime first =
      _all.map((s) => s.from).reduce((a, b) => a.isBefore(b) ? a : b);
  late final DateTime last =
      _all.map((s) => s.through).reduce((a, b) => a.isAfter(b) ? a : b);

  /// Primer día con una cifra distinta de 0; null si todas son 0.
  DateTime? get firstActive {
    DateTime? out;
    for (final s in _all) {
      if (s.value != 0 && (out == null || s.from.isBefore(out))) out = s.from;
    }
    return out;
  }

  bool blocksIn(DayWindow w) => _blocks
      .any((b) => !b.through.isBefore(w.from) && !b.from.isAfter(w.through));

  /// La suma de [w]. `value` es null sin ningún día con dato; `complete` es
  /// falso si falta alguno desde el primer dato de la fuente, o si un bloque
  /// de Apple cae solo en parte dentro.
  ({double? value, bool complete}) sum(DayWindow w) {
    double? total;
    var complete = true;
    var day = w.from.isBefore(first) ? first : w.from;
    while (!day.isAfter(w.through)) {
      final value = _days[day];
      if (value != null) {
        total = (total ?? 0) + value;
        day = _next(day);
        continue;
      }
      final block = _blocks
          .where((b) => !day.isBefore(b.from) && !day.isAfter(b.through))
          .firstOrNull;
      if (block == null) {
        complete = false;
        day = _next(day);
        continue;
      }
      if (block.from.isBefore(w.from) || block.through.isAfter(w.through)) {
        complete = false;
      } else {
        total = (total ?? 0) + block.value;
      }
      day = _next(block.through);
    }
    return (value: total, complete: complete);
  }
}

DateTime _next(DateTime d) => DateTime.utc(d.year, d.month, d.day + 1);
DateTime _plus(DateTime d, int days) =>
    DateTime.utc(d.year, d.month, d.day + days);

/// Las fuentes de [metric] de las apps de [data]. Una ficha enlazada en dos
/// apps cuenta solo en la primera, como en [summarizePortfolio].
List<TrendSource> trendSources({
  required LocalDataApps data,
  required Iterable<MetricsHistory> histories,
  required AdHistory? ads,
  required TrendMetric metric,
  required RateTableVersion table,
  Map<StoreApp, Map<DateTime, double>> estimates = const {},
}) {
  final out = <TrendSource>[];
  void add(String appId, Store store, List<Span<double>> spans,
      [Map<DateTime, double> estimates = const {}]) {
    if (spans.isEmpty) return;
    out.add(TrendSource(
        appId: appId, store: store, spans: spans, estimates: estimates));
  }

  List<Span<double>> usd(MetricSeries<Map<String, double>> s) => [
        for (final span in s.spans)
          Span(span.from, span.through, sumUsd(span.value, table).usd),
      ];

  if (metric == TrendMetric.ads) {
    if (ads == null) return out;
    for (final MapEntry(key: id, value: ad) in ads.apps.entries) {
      if (ads.ignored.contains(id)) continue;
      final store = switch (ad.platform) {
        AdPlatform.ios => Store.apple,
        AdPlatform.android => Store.google,
        AdPlatform.other => null,
      };
      final appId = linkedAppFor(id, ad, ads, data.all);
      if (store == null || appId == null) continue;
      if (!data.shown.any((a) => a.id == appId)) continue;
      add(appId, store, usd(ad.earnings));
    }
    return out;
  }
  final seen = <(Store, String)>{};
  for (final app in data.shown) {
    for (final history in histories) {
      final id = switch (history.store) {
        Store.apple => app.appleAppId,
        Store.google => app.googlePackage,
        Store.microsoft => app.microsoftStoreId,
      };
      if (id == null || id.isEmpty || !seen.add((history.store, id))) continue;
      final product = history.products[id];
      if (product == null) continue;
      add(
          app.id,
          history.store,
          metric == TrendMetric.revenue
              ? usd(product.revenue)
              : [
                  for (final s in product.downloads.spans)
                    Span(s.from, s.through, s.value.toDouble()),
                ],
          metric == TrendMetric.downloads
              ? estimates[(history.store, id)] ?? const {}
              : const {});
    }
  }
  return out;
}

/// Las apps enlazadas y, de ellas, las que se muestran (una en el Resumen de
/// una app).
class LocalDataApps {
  const LocalDataApps(this.all, [List<LinkedApp>? shown])
      : shown = shown ?? all;
  final List<LinkedApp> all;
  final List<LinkedApp> shown;
}

/// Un punto de una línea.
class TrendPoint {
  const TrendPoint(this.value, {this.complete = true});

  /// Null: sin dato (no publicado, fallido o que no se puede repartir).
  final double? value;

  /// Falso si al tramo le falta algún día.
  final bool complete;
}

/// Una línea: el total, una tienda ([store]), una app ([appId]) o el resto de
/// las apps ([others]).
class TrendLine {
  const TrendLine(this.points,
      {this.store,
      this.appId,
      this.others = false,
      this.estimates = const {},
      this.estimatesPartial = false});
  final List<TrendPoint> points;

  /// Valor estimado de los puntos sin dato que se pueden estimar, por su
  /// posición. Solo por días.
  final Map<int, double> estimates;

  /// A las estimaciones les falta alguna app o tienda que no se puede estimar.
  final bool estimatesPartial;
  final Store? store;
  final String? appId;
  final bool others;
}

class MetricTrend {
  const MetricTrend({
    required this.window,
    required this.bucket,
    required this.buckets,
    required this.lines,
    this.previous,
    this.previousWindow,
    this.through = const {},
  });

  final DayWindow window;
  final TrendBucket bucket;

  /// Los días de cada punto, dentro de [window].
  final List<DayWindow> buckets;
  final List<TrendLine> lines;

  /// El periodo anterior, punto a punto con [buckets]. Solo con el total.
  final List<TrendPoint>? previous;
  final DayWindow? previousWindow;

  /// Último día con dato de las tiendas que no llegan al final del periodo.
  final Map<Store, DateTime> through;

  bool get isEmpty =>
      lines.every((l) => l.points.every((p) => p.value == null));

  /// Si el periodo recorta el tramo [i]: el mes o el año en el que empieza o
  /// acaba, o la última semana.
  bool isCut(int i) {
    final b = buckets[i];
    return switch (bucket) {
      TrendBucket.day => false,
      TrendBucket.week => b.through != _plus(b.from, 6),
      TrendBucket.month => b.from.day != 1 || _next(b.through).day != 1,
      TrendBucket.year => b.from != DateTime.utc(b.from.year) ||
          b.through != DateTime.utc(b.from.year, 12, 31),
    };
  }

  /// El tramo en el que cae [day], o -1.
  int indexOf(DateTime day) => buckets
      .indexWhere((b) => !day.isBefore(b.from) && !day.isAfter(b.through));
}

TrendBucket _bucketFor(
    PortfolioPeriod period, DayWindow window, Iterable<TrendSource> sources) {
  switch (period) {
    case PortfolioPeriod.week:
    case PortfolioPeriod.month:
      return TrendBucket.day;
    case PortfolioPeriod.quarter:
      return TrendBucket.week;
    case PortfolioPeriod.year:
      return TrendBucket.month;
    case PortfolioPeriod.all:
      if (sources.any((s) => s.blocksIn(window))) return TrendBucket.year;
      final days = window.through.difference(window.from).inDays;
      return days <= 31
          ? TrendBucket.day
          : days <= 92
              ? TrendBucket.week
              : TrendBucket.month;
  }
}

List<DayWindow> _split(DayWindow w, TrendBucket bucket) {
  final out = <DayWindow>[];
  for (var from = w.from; !from.isAfter(w.through);) {
    final end = switch (bucket) {
      TrendBucket.day => from,
      TrendBucket.week => _plus(from, 6),
      TrendBucket.month => DateTime.utc(from.year, from.month + 1, 0),
      TrendBucket.year => DateTime.utc(from.year, 12, 31),
    };
    final through = end.isAfter(w.through) ? w.through : end;
    out.add((from: from, through: through));
    from = _next(through);
  }
  return out;
}

/// Suma [sources] en [w]. En un día, si a una le falta el dato no hay suma:
/// parecería una caída.
TrendPoint _point(
    Iterable<TrendSource> sources, DayWindow w, TrendBucket bucket) {
  double? total;
  var complete = true;
  for (final s in sources) {
    if (s.first.isAfter(w.through)) continue;
    final part = s.sum(w);
    complete &= part.complete;
    if (part.value case final v?) total = (total ?? 0) + v;
  }
  if (bucket == TrendBucket.day && !complete) total = null;
  return TrendPoint(total, complete: complete);
}

/// El valor estimado de cada día de [buckets] sin dato, si alguna fuente lo
/// estima. Suma lo que hay, como la cifra de encima; `partial` dice si falta
/// alguna fuente con descargas en el periodo.
({Map<int, double> values, bool partial}) _estimates(
    Iterable<TrendSource> sources, List<DayWindow> buckets) {
  final window = (from: buckets.first.from, through: buckets.last.through);
  final active = {
    for (final s in sources)
      if ((s.sum(window).value ?? 0) > 0) s,
  };
  final values = <int, double>{};
  var partial = false;
  for (final (i, b) in buckets.indexed) {
    final day = b.from;
    final due = sources.where((s) => !s.first.isAfter(day)).toList();
    if (due.every((s) => s._days[day] != null)) continue;
    if (due.every((s) => s.estimates[day] == null)) continue;
    var total = 0.0;
    for (final s in due) {
      final v = s._days[day] ?? s.estimates[day];
      total += v ?? 0;
      partial |= v == null && active.contains(s);
    }
    values[i] = total;
  }
  return (values: values, partial: partial);
}

/// Un año antes; el 29 de febrero pasa a ser 28.
DateTime _yearBefore(DateTime d) {
  final end = DateTime.utc(d.year - 1, d.month + 1, 0).day;
  return DateTime.utc(d.year - 1, d.month, d.day > end ? end : d.day);
}

/// La evolución de [sources] en [period], que acaba en [now].
MetricTrend buildTrend({
  required List<TrendSource> sources,
  required PortfolioPeriod period,
  required DateTime now,
  TrendGrouping grouping = TrendGrouping.total,
  List<String> appOrder = const [],
}) {
  var window = portfolioWindow(period, now);
  if (period == PortfolioPeriod.all) {
    final starts = sources.map((s) => s.firstActive).nonNulls;
    if (starts.isNotEmpty) {
      window = (
        from: starts.reduce((a, b) => a.isBefore(b) ? a : b),
        through: window.through
      );
    } else {
      window = portfolioWindow(PortfolioPeriod.month, now);
    }
  }
  // Una fuente que acabó antes del periodo no dice nada de él; contarla
  // dejaría el total sin ningún punto.
  final live = [
    for (final s in sources)
      if (!s.last.isBefore(window.from) && !s.first.isAfter(window.through)) s,
  ];
  final bucket = _bucketFor(period, window, live);
  final buckets = _split(window, bucket);
  List<TrendPoint> points(Iterable<TrendSource> part) =>
      [for (final b in buckets) _point(part, b, bucket)];
  TrendLine line(Iterable<TrendSource> part,
      {Store? store, String? appId, bool others = false}) {
    final estimated = bucket == TrendBucket.day
        ? _estimates(part, buckets)
        : (values: const <int, double>{}, partial: false);
    return TrendLine(points(part),
        store: store,
        appId: appId,
        others: others,
        estimates: estimated.values,
        estimatesPartial: estimated.partial);
  }

  final lines = <TrendLine>[];
  switch (grouping) {
    case TrendGrouping.total:
      if (live.isNotEmpty) lines.add(line(live));
    case TrendGrouping.store:
      for (final store in Store.values) {
        final part = live.where((s) => s.store == store);
        if (part.isNotEmpty) {
          lines.add(line(part, store: store));
        }
      }
    case TrendGrouping.app:
      final totals = <String, double>{};
      for (final s in live) {
        totals.update(s.appId, (v) => v + (s.sum(window).value ?? 0),
            ifAbsent: () => s.sum(window).value ?? 0);
      }
      final ranked = totals.keys.toList()
        ..sort((a, b) => totals[b]!.compareTo(totals[a]!));
      final top = (ranked.length > kTrendMaxApps + 1
              ? ranked.take(kTrendMaxApps)
              : ranked)
          .toList()
        // El orden de las apps, no el de la cifra: así cada una conserva su
        // color al cambiar de periodo.
        ..sort((a, b) => appOrder.indexOf(a).compareTo(appOrder.indexOf(b)));
      for (final id in top) {
        lines.add(line(live.where((s) => s.appId == id), appId: id));
      }
      final rest = live.where((s) => !top.contains(s.appId));
      if (rest.isNotEmpty) lines.add(line(rest, others: true));
  }

  List<TrendPoint>? previous;
  DayWindow? previousWindow;
  if (grouping == TrendGrouping.total && period != PortfolioPeriod.all) {
    final days = window.through.difference(window.from).inDays + 1;
    DateTime back(DateTime d) =>
        bucket == TrendBucket.month ? _yearBefore(d) : _plus(d, -days);
    final shifted = [
      for (final b in buckets)
        _point(live, (from: back(b.from), through: back(b.through)), bucket),
    ];
    if (shifted.any((p) => p.value != null)) {
      previous = [
        for (final p in shifted)
          p.complete ? p : const TrendPoint(null, complete: false),
      ];
      if (previous.every((p) => p.value == null)) {
        previous = null;
      } else {
        previousWindow =
            (from: back(window.from), through: back(window.through));
      }
    }
  }

  final through = <Store, DateTime>{};
  for (final s in live) {
    if (!s.last.isBefore(window.through)) continue;
    through.update(s.store, (d) => s.last.isBefore(d) ? s.last : d,
        ifAbsent: () => s.last);
  }
  return MetricTrend(
    window: window,
    bucket: bucket,
    buckets: buckets,
    lines: lines,
    previous: previous,
    previousWindow: previousWindow,
    through: through,
  );
}

// ---------------------------------------------------------------- Cambios

/// Un cambio enviado desde Store Desk: lo de un día, una app y un tipo.
class ChangeMarker {
  const ChangeMarker({
    required this.day,
    required this.appId,
    required this.kind,
    required this.stores,
    this.countries = 0,
    this.locales = 0,
    this.version,
  });
  final DateTime day;
  final String appId;
  final HistoryKind kind;
  final Set<Store> stores;

  /// Países con precio nuevo (precios) e idiomas tocados (textos y capturas).
  final int countries;
  final int locales;

  /// La versión preparada, si es una sola.
  final String? version;
}

/// Los cambios de [history] dentro de [window], del más viejo al más nuevo.
/// Un envío en el que no se aplicó nada no cuenta.
List<ChangeMarker> changeMarkers(
    Iterable<HistoryEntry> history, DayWindow window, Set<String> appIds) {
  final groups = <(DateTime, String, HistoryKind), List<HistoryEntry>>{};
  for (final e in history) {
    if (e.changed <= 0 || !appIds.contains(e.appId)) continue;
    final local = e.date.toLocal();
    final day = DateTime.utc(local.year, local.month, local.day);
    if (day.isBefore(window.from) || day.isAfter(window.through)) continue;
    groups.putIfAbsent((day, e.appId, historyKind(e)), () => []).add(e);
  }
  final out = [
    for (final MapEntry(key: (day, appId, kind), value: entries)
        in groups.entries)
      () {
        Set<String> applied(String key) => {
              for (final e in entries)
                for (final d in e.details)
                  if (d['ok'] == true && '${d[key] ?? ''}'.isNotEmpty)
                    '${d[key]}',
            };
        final versions = applied('version');
        return ChangeMarker(
          day: day,
          appId: appId,
          kind: kind,
          stores: {for (final e in entries) e.store},
          countries: kind == HistoryKind.prices ? applied('iso2').length : 0,
          locales: kind == HistoryKind.texts || kind == HistoryKind.screenshots
              ? applied('locale').length
              : 0,
          version: kind == HistoryKind.versions && versions.length == 1
              ? versions.single
              : null,
        );
      }(),
  ];
  return out
    ..sort((a, b) {
      final byDay = a.day.compareTo(b.day);
      if (byDay != 0) return byDay;
      final byApp = a.appId.compareTo(b.appId);
      return byApp != 0 ? byApp : a.kind.index.compareTo(b.kind.index);
    });
}

/// La media diaria antes y después de un cambio.
class ChangeEffect {
  const ChangeEffect({this.before, this.after, this.waiting = false});
  final double? before;
  final double? after;

  /// Las tiendas aún no han publicado todos los días posteriores.
  final bool waiting;

  PeriodChange? get change => before == null || after == null
      ? null
      : PeriodChange.between(after!, before!);
}

/// Compara los [kChangeEffectDays] días de antes y de después de [marker] en
/// las fuentes de su app y sus tiendas. El día del cambio no cuenta: es mitad
/// antes y mitad después.
ChangeEffect effectOf(ChangeMarker marker, Iterable<TrendSource> sources) {
  final own = [
    for (final s in sources)
      if (s.appId == marker.appId && marker.stores.contains(s.store)) s,
  ];
  if (own.isEmpty) return const ChangeEffect();
  final before = (
    from: _plus(marker.day, -kChangeEffectDays),
    through: _plus(marker.day, -1)
  );
  final after = (
    from: _plus(marker.day, 1),
    through: _plus(marker.day, kChangeEffectDays)
  );
  if (own.any((s) => s.last.isBefore(after.through))) {
    return const ChangeEffect(waiting: true);
  }
  double? mean(DayWindow w) {
    var total = 0.0;
    for (final s in own) {
      final part = s.sum(w);
      // Sin los 7 días enteros la media no se puede comparar.
      if (s.first.isAfter(w.from) || !part.complete || part.value == null) {
        return null;
      }
      total += part.value!;
    }
    return total / kChangeEffectDays;
  }

  final b = mean(before), a = mean(after);
  return b == null || a == null
      ? const ChangeEffect()
      : ChangeEffect(before: b, after: a);
}
