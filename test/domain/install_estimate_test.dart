import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Estimación de descargas recientes con Firebase (spec estimacion-firebase).

DateTime _d(int m, int d) => DateTime.utc(2026, m, d);

MetricSeries<int> _published(DateTime from, DateTime through, int value) =>
    MetricSeries(spans: [
      for (var d = from;
          !d.isAfter(through);
          d = d.add(const Duration(days: 1)))
        Span(d, d, value),
    ]);

Map<DateTime, int> _opens(DateTime from, DateTime through, int value) => {
      for (var d = from;
          !d.isAfter(through);
          d = d.add(const Duration(days: 1)))
        d: value,
    };

class _Source implements FirstOpensSource {
  _Source(this.streams, this.counts, {this.failing = const {}});
  final Map<String, List<AnalyticsApp>> streams;
  final Map<String, Map<DateTime, int>> counts;
  final Set<String> failing;
  int listed = 0;

  @override
  Future<List<String>> properties() async {
    listed++;
    return streams.keys.toList();
  }

  @override
  Future<List<AnalyticsApp>> apps(String property) async =>
      failing.contains(property)
          ? throw ApiException(403, 'denied')
          : streams[property]!;

  @override
  Future<Map<String, Map<DateTime, int>>> firstOpens(
          String property, Set<String> streamIds, int days) async =>
      failing.contains(property)
          ? throw ApiException(403, 'denied')
          : {
              for (final id in streamIds)
                if (counts[id] case final c?) id: c,
            };
}

AnalyticsApp _app(String property, String stream, String id,
        [Store store = Store.google]) =>
    AnalyticsApp(property: property, streamId: stream, app: (store, id));

StoreApp _play(String id) => (Store.google, id);
const _a = LinkedApp(id: 'a', name: 'A', googlePackage: 'com.a');
const _b = LinkedApp(id: 'b', name: 'B', googlePackage: 'com.b');

void main() {
  group('estimateInstalls', () {
    test('CA1: solo los días posteriores al último publicado', () {
      final e = estimateInstalls(_published(_d(11, 1), _d(12, 19), 30),
          _opens(_d(11, 12), _d(12, 23), 20));
      expect(e.keys, [_d(12, 20), _d(12, 21), _d(12, 22), _d(12, 23)]);
      expect(e.values, everyElement(closeTo(30, 1e-9)));
    });

    test('CA2: el ajuste no cuenta los días anteriores a llevar Firebase', () {
      final opens = {
        ..._opens(_d(11, 12), _d(12, 9), 0),
        ..._opens(_d(12, 10), _d(12, 21), 10),
      };
      final e = estimateInstalls(_published(_d(11, 1), _d(12, 19), 20), opens);
      expect(e[_d(12, 20)], closeTo(20, 1e-9));
    });

    test('CA2: con pocos días o pocas aperturas no se ajusta', () {
      expect(
          estimateInstalls(_published(_d(11, 1), _d(12, 19), 30),
              _opens(_d(12, 15), _d(12, 20), 10)),
          {_d(12, 20): 10.0});
      expect(
          estimateInstalls(_published(_d(11, 1), _d(12, 19), 30),
              _opens(_d(12, 9), _d(12, 20), 1)),
          {_d(12, 20): 1.0});
    });

    test('sin nada publicado o sin aperturas no hay estimación', () {
      expect(
          estimateInstalls(
              const MetricSeries(), _opens(_d(12, 1), _d(12, 20), 5)),
          isEmpty);
      expect(
          estimateInstalls(_published(_d(12, 1), _d(12, 19), 3),
              _opens(_d(12, 1), _d(12, 20), 0)),
          isEmpty);
    });
  });

  test('lo guardado se lee igual y otra versión se rechaza', () {
    final data = FirstOpens(apps: [
      _app('properties/1', '7', 'com.a')
    ], opens: {
      _play('com.a'): {_d(12, 1): 4},
      (Store.apple, 'com.a'): {_d(12, 1): 6},
    }, appsReadAt: _d(12, 2), syncedAt: _d(12, 3));
    final back = FirstOpens.fromJson(data.toJson());
    expect(back.toJson(), data.toJson());
    expect(back.opens, data.opens);
    expect(() => FirstOpens.fromJson({...data.toJson(), 'v': 0}),
        throwsFormatException);
    expect(() => FirstOpens.fromJson({'v': 1}), throwsFormatException);
  });

  group('syncFirstOpens', () {
    final now = _d(12, 24);

    test('enlaza por paquete y no repite la búsqueda antes de un día',
        () async {
      final source = _Source({
        'properties/1': [
          _app('properties/1', '7', 'com.a'),
          _app('properties/1', '8', 'com.otra'),
        ],
      }, {
        '7': {_d(12, 23): 4},
        '8': {_d(12, 23): 9},
      });
      final first =
          await syncFirstOpens(source: source, apps: const [_a], now: now);
      expect(first.error, isNull);
      expect(first.data.opens, {
        _play('com.a'): {_d(12, 23): 4}
      });
      await syncFirstOpens(
          source: source,
          apps: const [_a],
          previous: first.data,
          now: now.add(const Duration(hours: 2)));
      expect(source.listed, 1);
      await syncFirstOpens(
          source: source,
          apps: const [_a],
          previous: first.data,
          now: now.add(const Duration(hours: 25)));
      expect(source.listed, 2);
    });

    test('CA5: una propiedad que falla conserva lo que se sabía', () async {
      final a = _app('properties/1', '7', 'com.a');
      final b = _app('properties/2', '9', 'com.b');
      final result = await syncFirstOpens(
          source: _Source({
            'properties/1': [a],
            'properties/2': [b],
          }, {
            '7': {_d(12, 23): 4},
          }, failing: {
            'properties/2'
          }),
          apps: const [_a, _b],
          previous: FirstOpens(apps: [
            b
          ], opens: {
            _play('com.b'): {_d(12, 22): 2}
          }),
          now: now,
          force: true);
      expect(result.error, isA<ApiException>());
      expect(result.data.opens, {
        _play('com.a'): {_d(12, 23): 4},
        _play('com.b'): {_d(12, 22): 2},
      });
    });

    test('un paquete en dos propiedades cuenta una vez', () async {
      final result = await syncFirstOpens(
          source: _Source({
            'properties/1': [_app('properties/1', '7', 'com.a')],
            'properties/2': [_app('properties/2', '9', 'com.a')],
          }, {
            '7': {_d(12, 23): 4},
            '9': {_d(12, 23): 1},
          }),
          apps: const [_a],
          now: now);
      expect(result.data.opens[_play('com.a')], {_d(12, 23): 4});
    });
  });

  test('CA7: iOS y Android con el mismo id no se mezclan', () async {
    const app = LinkedApp(
        id: 'a',
        name: 'A',
        googlePackage: 'com.a',
        appleAppId: '1',
        bundleId: 'com.a');
    final result = await syncFirstOpens(
        source: _Source({
          'properties/1': [
            _app('properties/1', '7', 'com.a'),
            _app('properties/1', '8', 'com.a', Store.apple),
          ],
        }, {
          '7': _opens(_d(11, 12), _d(12, 23), 20),
          '8': _opens(_d(11, 12), _d(12, 23), 10),
        }),
        apps: const [app],
        now: _d(12, 24));
    MetricsHistory history(Store store, String id, int day, int value) =>
        MetricsHistory(store: store, syncedAt: _d(12, 24), products: {
          id: ProductHistory(
              downloads: _published(_d(11, 1), _d(12, day), value)),
        });
    final estimates = estimatesByProduct(
        [
          history(Store.apple, '1', 22, 15),
          history(Store.google, 'com.a', 20, 30),
        ],
        result.data,
        const [app]);
    final window = (from: _d(12, 1), through: _d(12, 24));
    final apple = sumEstimates(const [app], Store.apple, estimates, window)!;
    final google = sumEstimates(const [app], Store.google, estimates, window)!;
    expect((apple.value, apple.from, apple.of), (15, _d(12, 23), 1));
    expect((google.value, google.from, google.of), (90, _d(12, 21), 1));
  });

  group('sumEstimates', () {
    const again = LinkedApp(id: 'a2', name: 'A2', googlePackage: 'com.a');
    const ios = LinkedApp(id: 'c', name: 'C', appleAppId: '1');
    final estimates = {
      _play('com.a'): {_d(12, 21): 10.4, _d(12, 22): 10.4}
    };

    test('dice cuántas apps de Google la tienen, sin repetir fichas', () {
      final e = sumEstimates([_a, again, _b, ios], Store.google, estimates,
          (from: _d(12, 1), through: _d(12, 24)))!;
      expect((e.value, e.apps, e.of), (21, 1, 2));
      expect((e.from, e.through), (_d(12, 21), _d(12, 22)));
    });

    test('fuera del periodo no hay nada', () {
      expect(
          sumEstimates([_a], Store.google, estimates,
              (from: _d(12, 1), through: _d(12, 20))),
          isNull);
    });
  });

  group('gráfico', () {
    final now = DateTime(2026, 12, 24, 10);
    TrendSource source(String app, DateTime through,
            {Store store = Store.google,
            Map<DateTime, double> estimates = const {}}) =>
        TrendSource(appId: app, store: store, estimates: estimates, spans: [
          for (var d = _d(9, 1);
              !d.isAfter(through);
              d = d.add(const Duration(days: 1)))
            Span(d, d, 10.0),
        ]);
    final estimated =
        source('a', _d(12, 20), estimates: {_d(12, 21): 5, _d(12, 22): 6});

    test('CA3: los puntos reales no cambian y la estimación va aparte', () {
      final trend = buildTrend(
          sources: [estimated], period: PortfolioPeriod.week, now: now);
      final plain = buildTrend(
          sources: [source('a', _d(12, 20))],
          period: PortfolioPeriod.week,
          now: now);
      final line = trend.lines.single;
      expect([for (final p in line.points) p.value],
          [for (final p in plain.lines.single.points) p.value]);
      expect(line.estimates, {
        trend.indexOf(_d(12, 21)): 5.0,
        trend.indexOf(_d(12, 22)): 6.0,
      });
      expect(trend.through, plain.through);
    });

    test('CA3: el efecto de un cambio sigue esperando el dato real', () {
      final marker = ChangeMarker(
          day: _d(12, 15),
          appId: 'a',
          kind: HistoryKind.prices,
          stores: const {Store.google});
      expect(effectOf(marker, [estimated]).waiting, isTrue);
    });

    test('un total suma lo publicado y lo estimado, y dice si falta algo', () {
      final apple = source('a', _d(12, 21), store: Store.apple);
      final total = buildTrend(
          sources: [estimated, apple], period: PortfolioPeriod.week, now: now);
      // El 21 es Apple real más Google estimado; el 22 falta Apple.
      expect(total.lines.single.estimates, {
        total.indexOf(_d(12, 21)): 15.0,
        total.indexOf(_d(12, 22)): 6.0,
      });
      expect(total.lines.single.estimatesPartial, isTrue);
      final without = buildTrend(
          sources: [estimated, source('b', _d(12, 20))],
          period: PortfolioPeriod.week,
          now: now);
      expect(without.lines.single.estimates.values, [5.0, 6.0]);
      expect(without.lines.single.estimatesPartial, isTrue);
    });

    test('por tienda se estima cada una por su cuenta', () {
      final trend = buildTrend(sources: [
        estimated,
        source('b', _d(12, 20), estimates: {_d(12, 21): 1, _d(12, 22): 2}),
        source('a', _d(12, 23), store: Store.apple),
      ], period: PortfolioPeriod.week, now: now, grouping: TrendGrouping.store);
      final google = trend.lines.singleWhere((l) => l.store == Store.google);
      expect(google.estimates.values, [6.0, 8.0]);
      expect(google.estimatesPartial, isFalse);
      final apple = trend.lines.singleWhere((l) => l.store == Store.apple);
      expect(apple.estimates, isEmpty);
    });

    test('una app sin descargas no cuenta como que falta', () {
      final idle = TrendSource(
          appId: 'b',
          store: Store.google,
          spans: [Span(_d(12, 18), _d(12, 18), 0.0)]);
      final trend = buildTrend(
          sources: [estimated, idle], period: PortfolioPeriod.week, now: now);
      expect(trend.lines.single.estimates.values, [5.0, 6.0]);
      expect(trend.lines.single.estimatesPartial, isFalse);
    });

    test('por semanas no se estima', () {
      final trend = buildTrend(
          sources: [estimated], period: PortfolioPeriod.quarter, now: now);
      expect(trend.lines.single.estimates, isEmpty);
    });
  });
}
