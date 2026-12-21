// Histórico local de cifras por día (spec historico-local-metricas): lo que
// dijeron las tiendas de cada app, guardado en el dispositivo. Los filtros de
// fechas solo filtran este histórico; nunca piden nada a la red.
//
// Lógica pura: sin disco ni red.

import 'models.dart';
import 'overview.dart' show Rating;

/// Formato del histórico guardado. Otro formato se reconstruye desde la copia
/// local de informes. 2: los ingresos restan las devoluciones; 3: las
/// instalaciones de Google cuentan los eventos de instalación; 4: un día ya
/// publicado sin filas es 0 también en Google y Microsoft, no un hueco.
const kMetricsHistoryVersion = 4;

/// Un tramo de días con un valor. Casi siempre es un solo día; Apple solo da
/// meses o años enteros para las fechas que ya no tienen informe diario.
class Span<T> {
  const Span(this.from, this.through, this.value);
  final DateTime from;
  final DateTime through;
  final T value;

  bool get singleDay => from == through;
}

/// La puntuación media de un día. [Rating.count] es null si la tienda no da
/// el número de valoraciones (Google).
class RatingPoint {
  const RatingPoint(this.day, this.rating);
  final DateTime day;
  final Rating rating;
}

/// Lo que se sabe de una cifra a lo largo del tiempo.
class MetricSeries<T> {
  const MetricSeries({
    this.spans = const [],
    this.failed = const {},
    this.pending = const {},
  });

  /// Tramos sin solaparse, ordenados por fecha.
  final List<Span<T>> spans;

  /// Días que deberían tener dato y fallaron al descargarse: se vuelven a
  /// pedir en el siguiente refresco y, mientras, la cifra va «parcial».
  final Set<DateTime> failed;

  /// Días recientes que la tienda aún no ha publicado: no son un fallo.
  final Set<DateTime> pending;

  bool get isEmpty => spans.isEmpty && failed.isEmpty && pending.isEmpty;

  /// Si todos los días de [from] a [through] tienen dato guardado y ninguno
  /// falló.
  bool covers(DateTime from, DateTime through) {
    if (failed.any((d) => !d.isBefore(from) && !d.isAfter(through))) {
      return false;
    }
    var day = from;
    for (final s in spans) {
      if (s.through.isBefore(day)) continue;
      if (s.from.isAfter(day)) return false;
      day = DateTime.utc(s.through.year, s.through.month, s.through.day + 1);
      if (day.isAfter(through)) return true;
    }
    return false;
  }

  /// Combina el histórico guardado ([this]) con lo que llegó en un refresco
  /// ([fresh]): lo nuevo sustituye a lo guardado en los días que cubre; un
  /// día que ahora falló conserva su dato anterior si lo tenía.
  MetricSeries<T> merge(MetricSeries<T> fresh) {
    // Un mes o un año nuevo cuyos días ya están todos guardados uno a uno no
    // los sustituye: se perdería detalle sin ganar nada.
    final incoming = [
      for (final s in fresh.spans)
        if (s.singleDay || !_coveredBy(s, spans)) s,
    ];
    final kept = [
      for (final old in spans)
        if (!incoming.any((s) => _overlaps(s, old))) old,
    ];
    final all = [...kept, ...incoming]
      ..sort((a, b) => a.from.compareTo(b.from));
    bool covered(DateTime day) =>
        all.any((s) => !day.isBefore(s.from) && !day.isAfter(s.through));
    return MetricSeries(
      spans: all,
      failed: {
        for (final d in fresh.failed)
          if (!covered(d)) d
      },
      pending: {
        for (final d in fresh.pending)
          if (!covered(d)) d
      },
    );
  }
}

/// Si los días de [span] están todos en [spans] como días sueltos.
bool _coveredBy(Span span, List<Span> spans) {
  var day = span.from;
  final inside = [
    for (final s in spans)
      if (s.singleDay && _overlaps(s, span)) s,
  ]..sort((a, b) => a.from.compareTo(b.from));
  for (final s in inside) {
    if (s.from.isAfter(day)) return false;
    if (!s.through.isBefore(day)) {
      day = DateTime.utc(s.through.year, s.through.month, s.through.day + 1);
    }
    if (day.isAfter(span.through)) return true;
  }
  return false;
}

bool _overlaps(Span a, Span b) =>
    !a.from.isAfter(b.through) && !b.from.isAfter(a.through);

/// El histórico de una app en una tienda.
class ProductHistory {
  const ProductHistory({
    this.downloads = const MetricSeries(),
    this.revenue = const MetricSeries(),
    this.ratings = const [],
    this.sku,
    this.revenueUnattributed = false,
  });

  final MetricSeries<int> downloads;

  /// Ingresos brutos por moneda, sin convertir: la conversión a US$ se hace
  /// al filtrar, con las tablas de ese momento.
  final MetricSeries<Map<String, double>> revenue;

  /// Una puntuación por día, ordenadas por fecha.
  final List<RatingPoint> ratings;

  /// SKU de la app en App Store Connect: con él se atribuyen las compras
  /// dentro de la app. Se guarda para no perderlo si un refresco no lo lee.
  final String? sku;

  /// Apple: no se pudo saber el SKU, así que los ingresos de compras dentro
  /// de la app pueden faltar.
  final bool revenueUnattributed;

  /// Lo guardado con el refresco [fresh] encima.
  ProductHistory merge(ProductHistory fresh) => ProductHistory(
        downloads: downloads.merge(fresh.downloads),
        revenue: revenue.merge(fresh.revenue),
        ratings: _mergeRatings(ratings, fresh.ratings),
        sku: fresh.sku ?? sku,
        revenueUnattributed: fresh.revenueUnattributed,
      );
}

List<RatingPoint> _mergeRatings(
    List<RatingPoint> old, List<RatingPoint> fresh) {
  final byDay = {
    for (final p in old) p.day: p,
    for (final p in fresh) p.day: p
  };
  return byDay.values.toList()..sort((a, b) => a.day.compareTo(b.day));
}

/// El histórico de una cuenta de tienda (un número de vendedor de Apple o un
/// bucket de Google): una entrada por app enlazada, con su identificador en
/// la tienda (Apple ID o paquete).
class MetricsHistory {
  const MetricsHistory({
    required this.store,
    this.products = const {},
    this.syncedAt,
  });

  final Store store;
  final Map<String, ProductHistory> products;

  /// Último refresco que terminó, o null si nunca se ha leído.
  final DateTime? syncedAt;

  // ------------------------------------------------------------------ JSON

  Map<String, Object?> toJson() => {
        'v': kMetricsHistoryVersion,
        'store': store.name,
        if (syncedAt case final at?) 'syncedAt': at.toUtc().toIso8601String(),
        'products': {
          for (final MapEntry(:key, :value) in products.entries)
            key: _productJson(value),
        },
      };

  /// Lanza [FormatException] si no es un histórico de esta versión.
  static MetricsHistory fromJson(Object? json) {
    try {
      final m = json! as Map;
      if (m['v'] != kMetricsHistoryVersion) {
        throw const FormatException('metrics history version');
      }
      final store = Store.values.byName(m['store']! as String);
      final at = m['syncedAt'];
      return MetricsHistory(
        store: store,
        syncedAt: at == null ? null : DateTime.parse(at as String),
        products: {
          for (final MapEntry(:key, :value) in (m['products']! as Map).entries)
            key as String: _productFromJson(value),
        },
      );
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('invalid metrics history: $e');
    }
  }
}

String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime _parseDay(Object? raw) {
  final d = DateTime.parse(raw! as String);
  return DateTime.utc(d.year, d.month, d.day);
}

Map<String, Object?> _seriesJson<T>(
        MetricSeries<T> s, Object? Function(T) encode) =>
    {
      // [desde, hasta (si no es el mismo día), valor]
      's': [
        for (final span in s.spans)
          [
            _day(span.from),
            if (!span.singleDay) _day(span.through),
            encode(span.value),
          ],
      ],
      if (s.failed.isNotEmpty) 'f': (s.failed.map(_day).toList()..sort()),
      if (s.pending.isNotEmpty) 'p': (s.pending.map(_day).toList()..sort()),
    };

MetricSeries<T> _seriesFromJson<T>(Object? json, T Function(Object?) decode) {
  final m = json! as Map;
  return MetricSeries<T>(
    spans: [
      for (final raw in m['s']! as List)
        switch (raw) {
          [final from, final value] =>
            Span(_parseDay(from), _parseDay(from), decode(value)),
          [final from, final through, final value] =>
            Span(_parseDay(from), _parseDay(through), decode(value)),
          _ => throw const FormatException('span'),
        },
    ]..sort((a, b) => a.from.compareTo(b.from)),
    failed: {for (final d in (m['f'] as List?) ?? const []) _parseDay(d)},
    pending: {for (final d in (m['p'] as List?) ?? const []) _parseDay(d)},
  );
}

Map<String, Object?> _productJson(ProductHistory p) => {
      'downloads': _seriesJson<int>(p.downloads, (v) => v),
      'revenue': _seriesJson<Map<String, double>>(p.revenue, (v) => v),
      'ratings': [
        for (final r in p.ratings)
          [
            _day(r.day),
            r.rating.average,
            if (r.rating.count case final c?) c,
          ],
      ],
      if (p.sku case final sku?) 'sku': sku,
      if (p.revenueUnattributed) 'revenueUnattributed': true,
    };

ProductHistory _productFromJson(Object? json) {
  final m = json! as Map;
  return ProductHistory(
    downloads: _seriesFromJson<int>(m['downloads'], (v) => (v! as num).toInt()),
    revenue: _seriesFromJson<Map<String, double>>(
        m['revenue'],
        (v) => {
              for (final MapEntry(:key, :value) in (v! as Map).entries)
                key as String: (value as num).toDouble(),
            }),
    ratings: [
      for (final raw in (m['ratings'] as List?) ?? const [])
        switch (raw) {
          [final day, final num avg] =>
            RatingPoint(_parseDay(day), Rating(average: avg.toDouble())),
          [final day, final num avg, final num count] => RatingPoint(
              _parseDay(day),
              Rating(average: avg.toDouble(), count: count.toInt())),
          _ => throw const FormatException('rating'),
        },
    ]..sort((a, b) => a.day.compareTo(b.day)),
    sku: m['sku'] as String?,
    revenueUnattributed: m['revenueUnattributed'] == true,
  );
}

// ---------------------------------------------------------------- Filtrar

typedef DayWindow = ({DateTime from, DateTime through});

/// Una cifra de un periodo, calculada solo con el histórico.
class PeriodFigure<T> {
  const PeriodFigure({this.value, this.partial = false, this.through});

  /// Null: ningún día del periodo tiene dato.
  final T? value;

  /// Algún día del periodo falló, o un tramo (mes o año de Apple) cae solo
  /// en parte dentro del periodo y no se puede repartir.
  final bool partial;

  /// Último día con dato cuando los días más recientes del periodo aún no
  /// están publicados. Null si los datos llegan al final del periodo.
  final DateTime? through;
}

/// Suma los tramos de [series] dentro de [window] con [add].
PeriodFigure<T> filterSeries<T>(
    MetricSeries<T> series, DayWindow window, T Function(T, T) add) {
  T? total;
  var partial = false;
  DateTime? last;
  for (final s in series.spans) {
    if (s.through.isBefore(window.from) || s.from.isAfter(window.through)) {
      continue;
    }
    if (s.from.isBefore(window.from) || s.through.isAfter(window.through)) {
      // Un mes o un año de Apple que el periodo corta: no se reparte.
      partial = true;
      continue;
    }
    total = total == null ? s.value : add(total, s.value);
    if (last == null || s.through.isAfter(last)) last = s.through;
  }
  bool inWindow(DateTime d) =>
      !d.isBefore(window.from) && !d.isAfter(window.through);
  if (series.failed.any(inWindow)) partial = true;
  DateTime? through;
  if (last != null && last.isBefore(window.through)) {
    final waiting = series.pending.any((d) => inWindow(d) && d.isAfter(last!));
    if (waiting) through = last;
  }
  return PeriodFigure(value: total, partial: partial, through: through);
}

/// La puntuación al final de [window]: la del último día con valor que no
/// pasa del periodo. Null si no hay ninguna.
Rating? ratingAt(List<RatingPoint> ratings, DayWindow window) {
  Rating? best;
  for (final p in ratings) {
    if (p.day.isAfter(window.through)) break;
    best = p.rating;
  }
  return best;
}

/// Primer y último día con actividad (descargas o ingresos) de [products].
DayWindow? activityBounds(Iterable<ProductHistory> products) {
  DateTime? from, through;
  void add(Span s) {
    if (from == null || s.from.isBefore(from!)) from = s.from;
    if (through == null || s.through.isAfter(through!)) through = s.through;
  }

  for (final p in products) {
    for (final s in p.downloads.spans) {
      if (s.value != 0) add(s);
    }
    for (final s in p.revenue.spans) {
      if (s.value.values.any((v) => v != 0)) add(s);
    }
  }
  return from == null ? null : (from: from!, through: through!);
}

int addCounts(int a, int b) => a + b;

Map<String, double> addAmounts(Map<String, double> a, Map<String, double> b) {
  final out = {...a};
  b.forEach((k, v) => out.update(k, (x) => x + v, ifAbsent: () => v));
  return out;
}

/// JSON de una serie de importes por moneda, en el formato del histórico.
Map<String, Object?> amountSeriesToJson(MetricSeries<Map<String, double>> s) =>
    _seriesJson<Map<String, double>>(s, (v) => v);

/// Lee una serie escrita con [amountSeriesToJson].
MetricSeries<Map<String, double>> amountSeriesFromJson(Object? json) =>
    _seriesFromJson<Map<String, double>>(
        json,
        (v) => {
              for (final MapEntry(:key, :value) in (v! as Map).entries)
                key as String: (value as num).toDouble(),
            });
