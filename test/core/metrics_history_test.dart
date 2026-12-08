import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Histórico local de cifras (spec historico-local-metricas): filtrar,
// combinar refrescos y guardar. Lógica pura, sin red.

DateTime _d(int m, int d, [int y = 2026]) => DateTime.utc(y, m, d);

Span<int> _day(int m, int d, int v) => Span(_d(m, d), _d(m, d), v);

int _add(int a, int b) => a + b;

void main() {
  group('filterSeries', () {
    final series = MetricSeries<int>(spans: [
      Span(_d(10, 1), _d(10, 31), 100), // un mes de Apple
      _day(11, 1, 5),
      _day(11, 2, 7),
      _day(11, 3, 0),
    ]);

    test('suma los días dentro del periodo', () {
      final f =
          filterSeries(series, (from: _d(11, 1), through: _d(11, 3)), _add);
      expect(f.value, 12);
      expect(f.partial, false);
      expect(f.through, isNull);
    });

    test('un mes que el periodo corta no se reparte: parcial', () {
      final f =
          filterSeries(series, (from: _d(10, 15), through: _d(11, 2)), _add);
      expect(f.value, 12);
      expect(f.partial, true);
    });

    test('un periodo sin ningún dato es null, nunca 0', () {
      final f =
          filterSeries(series, (from: _d(12, 1), through: _d(12, 7)), _add);
      expect(f.value, isNull);
    });

    test('un día fallido dentro del periodo lo deja parcial', () {
      final s = MetricSeries<int>(
          spans: [_day(11, 1, 5), _day(11, 3, 1)], failed: {_d(11, 2)});
      final f = filterSeries(s, (from: _d(11, 1), through: _d(11, 3)), _add);
      expect(f.value, 6);
      expect(f.partial, true);
      // Fuera del periodo no cuenta.
      expect(
          filterSeries(s, (from: _d(11, 3), through: _d(11, 3)), _add).partial,
          false);
    });

    test('días recientes sin publicar: «datos hasta», no parcial', () {
      final s = MetricSeries<int>(
          spans: [_day(12, 5, 2), _day(12, 6, 3)],
          pending: {_d(12, 7), _d(12, 8)});
      final f = filterSeries(s, (from: _d(12, 1), through: _d(12, 8)), _add);
      expect(f.value, 5);
      expect(f.partial, false);
      expect(f.through, _d(12, 6));
    });
  });

  group('merge', () {
    test('lo nuevo sustituye a lo guardado en sus días', () {
      final old = MetricSeries<int>(spans: [_day(11, 1, 5), _day(11, 2, 7)]);
      final fresh = MetricSeries<int>(spans: [_day(11, 2, 9), _day(11, 3, 1)]);
      final merged = old.merge(fresh);
      expect([for (final s in merged.spans) s.value], [5, 9, 1]);
    });

    test('un día que ahora falla conserva su dato y no queda fallido', () {
      final old = MetricSeries<int>(spans: [_day(11, 1, 5)]);
      final fresh = MetricSeries<int>(
          spans: [_day(11, 2, 1)], failed: {_d(11, 1), _d(11, 3)});
      final merged = old.merge(fresh);
      expect([for (final s in merged.spans) s.value], [5, 1]);
      expect(merged.failed, {_d(11, 3)});
    });

    test(
        'días que Apple ya no da día a día se conservan: un mes nuevo no '
        'los sustituye si ya están todos', () {
      final days = [for (var d = 1; d <= 30; d++) _day(11, d, 1)];
      final old = MetricSeries<int>(spans: days);
      final fresh = MetricSeries<int>(spans: [Span(_d(11, 1), _d(11, 30), 30)]);
      final merged = old.merge(fresh);
      expect(merged.spans, hasLength(30));
      // Si faltan días, el mes entero manda.
      final partial = MetricSeries<int>(spans: days.skip(1).toList());
      expect(partial.merge(fresh).spans.single.value, 30);
    });
  });

  test('ratingAt: la puntuación del último día del periodo con valor', () {
    final ratings = [
      RatingPoint(_d(11, 1), const Rating(average: 4.1, count: 10)),
      RatingPoint(_d(11, 20), const Rating(average: 4.3, count: 12)),
    ];
    expect(ratingAt(ratings, (from: _d(11, 1), through: _d(11, 19)))?.average,
        4.1);
    expect(ratingAt(ratings, (from: _d(11, 1), through: _d(12, 1)))?.count, 12);
    expect(ratingAt(ratings, (from: _d(10, 1), through: _d(10, 31))), isNull);
  });

  test('se guarda y se lee igual; otra versión se descarta', () {
    final history = MetricsHistory(
      store: Store.apple,
      syncedAt: DateTime.utc(2026, 12, 8, 9),
      products: {
        '1': ProductHistory(
          downloads: MetricSeries(
              spans: [_day(11, 1, 5), Span(_d(10, 1), _d(10, 31), 100)],
              failed: {_d(11, 2)},
              pending: {_d(12, 8)}),
          revenue: MetricSeries(spans: [
            Span(_d(11, 1), _d(11, 1), const {'USD': 1.5, 'EUR': 2})
          ]),
          ratings: [
            RatingPoint(_d(11, 1), const Rating(average: 4.5, count: 3)),
            RatingPoint(_d(11, 2), const Rating(average: 4.4)),
          ],
          sku: 'SKU1',
          revenueUnattributed: true,
        ),
      },
    );
    final back = MetricsHistory.fromJson(history.toJson());
    final p = back.products['1']!;
    expect(back.store, Store.apple);
    expect(back.syncedAt, history.syncedAt);
    expect([
      for (final s in p.downloads.spans) (s.from, s.through, s.value)
    ], [
      (_d(10, 1), _d(10, 31), 100),
      (_d(11, 1), _d(11, 1), 5),
    ]);
    expect(p.downloads.failed, {_d(11, 2)});
    expect(p.downloads.pending, {_d(12, 8)});
    expect(p.revenue.spans.single.value, {'USD': 1.5, 'EUR': 2.0});
    expect(p.ratings.first.rating.count, 3);
    expect(p.ratings.last.rating.count, isNull);
    expect(p.sku, 'SKU1');
    expect(p.revenueUnattributed, true);
    expect(() => MetricsHistory.fromJson({...history.toJson(), 'v': 99}),
        throwsFormatException);
    expect(() => MetricsHistory.fromJson('basura'), throwsFormatException);
  });

  group('summarizePortfolio', () {
    final history = MetricsHistory(store: Store.apple, products: {
      '1': ProductHistory(
        downloads: MetricSeries(spans: [
          for (var d = 1; d <= 8; d++) _day(12, d, d),
        ]),
        revenue: MetricSeries(spans: [
          Span(_d(12, 1), _d(12, 1), const {'USD': 10}),
          Span(_d(12, 8), _d(12, 8), const {'EUR': 9}),
        ]),
        ratings: [RatingPoint(_d(12, 8), const Rating(average: 4.8, count: 7))],
      ),
    });
    const data = LocalData(apps: [
      LinkedApp(id: 'a', name: 'A', appleAppId: '1'),
      LinkedApp(id: 'b', name: 'B', appleAppId: '2'),
    ]);

    test('cada periodo filtra el mismo histórico', () {
      final now = DateTime(2026, 12, 8, 12);
      PortfolioOverview of(PortfolioPeriod p) => summarizePortfolio(
          data: data, apple: history, google: null, period: p, now: now);
      final week = of(PortfolioPeriod.week);
      expect(week.apps['a']![Store.apple]!.downloads, 36);
      expect(week.apps['a']![Store.apple]!.rating?.average, 4.8);
      expect(week.apps['a']![Store.apple]!.revenue!.usd, greaterThan(10));
      // Una app enlazada sin histórico todavía: sin cifra, no 0.
      expect(week.apps['b']![Store.apple]!.downloads, isNull);
      expect(of(PortfolioPeriod.all).availableWindow,
          (from: _d(12, 1), through: _d(12, 8)));
    });
  });
}
