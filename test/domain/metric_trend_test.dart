import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Evolución de una cifra y efecto de cada cambio (spec grafico-resumen).

DateTime _d(int y, int m, int d) => DateTime.utc(y, m, d);
final _now = DateTime(2026, 12, 22, 15);
final _today = _d(2026, 12, 22);

List<Span<double>> _daily(DateTime from, DateTime through,
        [double Function(DateTime)? value]) =>
    [
      for (var d = from;
          !d.isAfter(through);
          d = DateTime.utc(d.year, d.month, d.day + 1))
        Span(d, d, value?.call(d) ?? 10),
    ];

TrendSource _source(List<Span<double>> spans,
        {String app = 'a', Store store = Store.apple}) =>
    TrendSource(appId: app, store: store, spans: spans);

HistoryEntry _entry(DateTime date,
        {String app = 'a',
        Store store = Store.apple,
        String? kind,
        int changed = 1,
        List<Map<String, dynamic>> details = const []}) =>
    HistoryEntry(
        date: date,
        appId: app,
        productKey: 'p',
        productName: 'P',
        store: store,
        changed: changed,
        failed: 0,
        details: details,
        kind: kind);

void main() {
  group('buildTrend', () {
    test('CA1: los puntos de un periodo suman lo mismo que el total', () {
      final apple = MetricsHistory(store: Store.apple, products: {
        '1': ProductHistory(
            downloads: MetricSeries(spans: [
          for (final s in _daily(_d(2026, 1, 1), _today, (d) => d.day + 0.0))
            Span(s.from, s.through, s.value.toInt()),
        ])),
      });
      const app = LinkedApp(id: 'a', name: 'A', appleAppId: '1');
      const data = LocalData(apps: [app]);
      final table = RateTableVersion(number: 0, date: _now, plr: {}, fx: {});
      final sources = trendSources(
          data: const LocalDataApps([app]),
          histories: [apple],
          ads: null,
          metric: TrendMetric.downloads,
          table: table);
      for (final (period, bucket) in [
        (PortfolioPeriod.week, TrendBucket.day),
        (PortfolioPeriod.month, TrendBucket.day),
        (PortfolioPeriod.quarter, TrendBucket.week),
        (PortfolioPeriod.all, TrendBucket.month),
      ]) {
        final trend = buildTrend(sources: sources, period: period, now: _now);
        final total = summarizePortfolio(
                data: data,
                apple: apple,
                google: null,
                period: period,
                now: _now)
            .total
            .downloads;
        expect(trend.bucket, bucket);
        expect(
            trend.lines.single.points
                .fold<double>(0, (a, p) => a + (p.value ?? 0)),
            total);
        expect(trend.lines.single.points.every((p) => p.complete), isTrue);
      }
    });

    test('CA2: el total se corta donde deja de publicar una tienda', () {
      final trend = buildTrend(sources: [
        _source(_daily(_d(2026, 10, 1), _d(2026, 12, 21))),
        _source(_daily(_d(2026, 10, 1), _d(2026, 12, 18)), store: Store.google),
      ], period: PortfolioPeriod.month, now: _now);
      double? at(DateTime d) =>
          trend.lines.single.points[trend.indexOf(d)].value;
      expect(at(_d(2026, 12, 18)), 20);
      expect(at(_d(2026, 12, 19)), isNull);
      expect(at(_d(2026, 12, 22)), isNull);
      expect(trend.through, {
        Store.apple: _d(2026, 12, 21),
        Store.google: _d(2026, 12, 18),
      });
    });

    test('un día sin dato en medio es un hueco; un 0 es un 0', () {
      final spans =
          _daily(_d(2026, 12, 1), _today, (d) => d == _d(2026, 12, 20) ? 0 : 10)
            ..removeWhere((s) => s.from == _d(2026, 12, 18));
      final trend = buildTrend(
          sources: [_source(spans)], period: PortfolioPeriod.week, now: _now);
      final points = trend.lines.single.points;
      expect(points[trend.indexOf(_d(2026, 12, 18))].value, isNull);
      expect(points[trend.indexOf(_d(2026, 12, 20))].value, 0);
    });

    test('una app más nueva no deja huecos en el total anterior a ella', () {
      final trend = buildTrend(sources: [
        _source(_daily(_d(2026, 1, 1), _today)),
        _source(_daily(_d(2026, 12, 10), _today), app: 'b'),
      ], period: PortfolioPeriod.month, now: _now);
      final points = trend.lines.single.points;
      expect(points[trend.indexOf(_d(2026, 12, 9))].value, 10);
      expect(points[trend.indexOf(_d(2026, 12, 10))].value, 20);
    });

    test('una fuente que acabó antes del periodo no lo vacía', () {
      final trend = buildTrend(sources: [
        _source(_daily(_d(2026, 1, 1), _today)),
        _source(_daily(_d(2026, 1, 1), _d(2026, 3, 1)), app: 'b'),
      ], period: PortfolioPeriod.month, now: _now);
      expect(trend.lines.single.points.last.value, 10);
    });

    test('CA3: un bloque anual lleva «Todo» a años y nunca se reparte', () {
      final source = _source([
        Span(_d(2024, 1, 1), _d(2024, 12, 31), 1000),
        Span(_d(2025, 1, 1), _d(2025, 12, 26), 2000),
        ..._daily(_d(2025, 12, 27), _today),
      ]);
      final all =
          buildTrend(sources: [source], period: PortfolioPeriod.all, now: _now);
      expect(all.bucket, TrendBucket.year);
      expect(all.lines.single.points.map((p) => p.value), [1000, 2050, 3560]);
      expect(all.previous, isNull);
      // El mes que el bloque corta queda incompleto, sin su parte.
      final year = buildTrend(
          sources: [source], period: PortfolioPeriod.year, now: _now);
      expect(year.lines.single.points.first.complete, isFalse);
      expect(year.lines.single.points.first.value, 50);
      expect(year.previous, isNull);
      // Diciembre de 2025 empieza el 22 y el de 2026 acaba el 22.
      expect([for (var i = 0; i < 13; i++) year.isCut(i)],
          [true, ...List.filled(11, false), true]);
    });

    test('una semana a la que le faltan días queda incompleta', () {
      final trend = buildTrend(
          sources: [_source(_daily(_d(2026, 1, 1), _d(2026, 12, 18)))],
          period: PortfolioPeriod.quarter,
          now: _now);
      expect(trend.buckets, hasLength(13));
      expect(trend.isCut(12), isFalse);
      expect(trend.lines.single.points.last.value, 30);
      expect(trend.lines.single.points.last.complete, isFalse);
    });

    test('el periodo anterior va punto a punto, solo con el total', () {
      final sources = [
        _source(_daily(_d(2026, 1, 1), _today,
            (d) => d.isBefore(_d(2026, 12, 15)) ? 5 : 10)),
      ];
      final trend =
          buildTrend(sources: sources, period: PortfolioPeriod.week, now: _now);
      expect(trend.previous!.map((p) => p.value), List.filled(8, 5));
      expect(trend.previousWindow,
          (from: _d(2026, 12, 7), through: _d(2026, 12, 14)));
      expect(
          buildTrend(
                  sources: sources,
                  period: PortfolioPeriod.week,
                  now: _now,
                  grouping: TrendGrouping.store)
              .previous,
          isNull);
    });

    test('por app: las mayores, en el orden de las apps, y el resto junto', () {
      final ids = ['a', 'b', 'c', 'd', 'e', 'f'];
      final trend = buildTrend(
          sources: [
            for (final (i, id) in ids.indexed)
              _source(_daily(_d(2026, 1, 1), _today, (_) => i + 1), app: id),
          ],
          period: PortfolioPeriod.week,
          now: _now,
          grouping: TrendGrouping.app,
          appOrder: ids);
      expect(trend.lines.map((l) => l.appId), ['c', 'd', 'e', 'f', null]);
      expect(trend.lines.last.others, isTrue);
      expect(trend.lines.last.points.first.value, 3);
    });
  });

  group('trendSources', () {
    final table =
        RateTableVersion(number: 1, date: _now, plr: {}, fx: {'EUR': 0.5});

    test('ingresos en US\$ y una ficha repetida cuenta una vez', () {
      final history = MetricsHistory(store: Store.google, products: {
        'com.a': ProductHistory(
            revenue: MetricSeries(spans: [
          Span(_today, _today, const {'USD': 1.0, 'EUR': 2.0}),
        ])),
      });
      final sources = trendSources(
          data: const LocalDataApps([
            LinkedApp(id: 'a', name: 'A', googlePackage: 'com.a'),
            LinkedApp(id: 'b', name: 'B', googlePackage: 'com.a'),
          ]),
          histories: [history],
          ads: null,
          metric: TrendMetric.revenue,
          table: table);
      expect(sources.single.appId, 'a');
      expect(sources.single.sum((from: _today, through: _today)).value, 5);
    });

    test('anuncios: por plataforma, sin las ignoradas ni las sin asociar', () {
      AdApp ad(AdPlatform p, String? id) => AdApp(
          name: 'x',
          platform: p,
          storeId: id,
          earnings: MetricSeries(spans: [
            Span(_today, _today, const {'USD': 3.0})
          ]));
      final sources = trendSources(
          data: const LocalDataApps([
            LinkedApp(
                id: 'a', name: 'A', appleAppId: '1', googlePackage: 'com.a'),
          ]),
          histories: const [],
          ads: AdHistory(publisherId: 'p', apps: {
            'i': ad(AdPlatform.ios, '1'),
            'g': ad(AdPlatform.android, 'com.a'),
            'n': ad(AdPlatform.android, null),
            'x': ad(AdPlatform.ios, '1'),
          }, ignored: const {
            'x'
          }),
          metric: TrendMetric.ads,
          table: table);
      expect(sources.map((s) => s.store).toList(), [Store.apple, Store.google]);
    });
  });

  group('changeMarkers', () {
    final window = (from: _d(2026, 12, 1), through: _today);

    test('una marca por día, app y tipo, con sus tiendas y su detalle', () {
      final markers = changeMarkers(
          [
            _entry(DateTime(2026, 12, 10, 18), details: [
              {'iso2': 'US', 'ok': true},
              {'iso2': 'ES', 'ok': true},
              {'iso2': 'FR', 'ok': false},
            ]),
            _entry(DateTime(2026, 12, 10, 9), store: Store.google, details: [
              {'iso2': 'US', 'ok': true},
            ]),
            _entry(DateTime(2026, 12, 5, 9), kind: 'versions', details: [
              {'version': '2.0', 'ok': true},
            ]),
            _entry(DateTime(2026, 11, 30, 9)),
            _entry(DateTime(2026, 12, 6), changed: 0),
            _entry(DateTime(2026, 12, 6), app: 'otra'),
          ],
          window,
          {'a'});
      expect(markers, hasLength(2));
      expect(markers.first.version, '2.0');
      expect(markers.last.day, _d(2026, 12, 10));
      expect(markers.last.kind, HistoryKind.prices);
      expect(markers.last.stores, {Store.apple, Store.google});
      expect(markers.last.countries, 2);
    });
  });

  group('effectOf', () {
    ChangeMarker marker(DateTime day,
            [Set<Store> stores = const {Store.apple}]) =>
        ChangeMarker(
            day: day, appId: 'a', kind: HistoryKind.prices, stores: stores);
    final day = _d(2026, 12, 10);
    double step(DateTime d) => d.isBefore(day)
        ? 10
        : d == day
            ? 999
            : 15;

    test('CA4: 7 días a cada lado, sin el día, solo su app y sus tiendas', () {
      final effect = effectOf(marker(day), [
        _source(_daily(_d(2026, 11, 1), _today, step)),
        _source(_daily(_d(2026, 11, 1), _today, (_) => 500), app: 'b'),
        _source(_daily(_d(2026, 11, 1), _today, (_) => 500),
            store: Store.google),
      ]);
      expect((effect.before, effect.after), (10, 15));
      expect(effect.change!.percent, 50);
      expect(effect.waiting, isFalse);
    });

    test('faltan días publicados: espera', () {
      final effect = effectOf(marker(day, {Store.apple, Store.google}), [
        _source(_daily(_d(2026, 11, 1), _today, step)),
        _source(_daily(_d(2026, 11, 1), _d(2026, 12, 16)), store: Store.google),
      ]);
      expect(effect.waiting, isTrue);
      expect(effect.change, isNull);
    });

    test('sin 7 días anteriores no se compara', () {
      final effect = effectOf(
          marker(day), [_source(_daily(_d(2026, 12, 5), _today, step))]);
      expect(effect.change, isNull);
      expect(effect.waiting, isFalse);
      expect(effectOf(marker(day), const []).change, isNull);
    });
  });

  test('la elección del gráfico se guarda y se lee', () {
    const data = LocalData();
    expect(data.toJson().containsKey('overviewChart'), isFalse);
    final hidden = data.copyWith(overviewChart: '');
    expect(LocalData.fromJson(hidden.toJson()).overviewChart, '');
    expect(hidden.withSelection('a', null).overviewChart, '');
    expect(hidden.withReportAccess().overviewChart, '');
  });
}
