import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Resumen para los widgets (spec widgets-metricas): totales por día de todas
// las apps, sacados solo del histórico local.

DateTime _d(int m, int d, [int y = 2026]) => DateTime.utc(y, m, d);

void main() {
  final now = DateTime(2026, 12, 8, 9);

  final apple = MetricsHistory(
    store: Store.apple,
    syncedAt: DateTime.utc(2026, 12, 8, 7),
    products: {
      '1': ProductHistory(
        downloads: MetricSeries(
          spans: [
            Span(_d(9, 1), _d(9, 30), 300), // un mes de Apple
            Span(_d(12, 6), _d(12, 6), 4),
            Span(_d(12, 7), _d(12, 7), 6),
            Span(_d(1, 1, 2025), _d(1, 1, 2025), 99), // fuera del resumen
          ],
          failed: {_d(12, 5)},
        ),
        revenue: MetricSeries(spans: [
          Span(_d(12, 6), _d(12, 6), const {'USD': 10, 'XXX': 3}),
          // Ingresos netos: un día con más devoluciones que ventas.
          Span(_d(12, 7), _d(12, 7), const {'USD': -2.5}),
        ]),
      ),
    },
  );
  final google = MetricsHistory(
    store: Store.google,
    syncedAt: DateTime.utc(2026, 12, 8, 6),
    products: {
      'com.a': ProductHistory(
        downloads: MetricSeries(spans: [Span(_d(12, 7), _d(12, 7), 5)]),
      ),
    },
  );
  const data = LocalData(apps: [
    LinkedApp(id: 'a', name: 'A', appleAppId: '1', googlePackage: 'com.a'),
    // La misma ficha de Apple en otra app: no cuenta dos veces.
    LinkedApp(id: 'b', name: 'B', appleAppId: '1'),
  ]);

  test('suma las dos tiendas por día y deja fuera lo antiguo', () {
    final s =
        buildWidgetSnapshot(data: data, apple: apple, google: google, now: now);
    final byFrom = {for (final x in s.spans) x.from: x};
    expect(byFrom.keys, [_d(9, 1), _d(12, 6), _d(12, 7)]);
    expect(byFrom[_d(9, 1)]!.through, _d(9, 30));
    expect(byFrom[_d(9, 1)]!.downloads, 300);
    expect(byFrom[_d(12, 6)]!.downloads, 4);
    expect(byFrom[_d(12, 7)]!.downloads, 11);
    expect(byFrom[_d(12, 7)]!.revenue, -2.5);
    expect(byFrom[_d(9, 1)]!.revenue, isNull);
    expect(s.failed, {_d(12, 5)});
    expect(s.revenueUnconverted, true);
    expect(s.syncedAt, DateTime.utc(2026, 12, 8, 6));
  });

  test('Google sin ingresos se avisa, no se cuenta como 0', () {
    final s =
        buildWidgetSnapshot(data: data, apple: apple, google: google, now: now);
    expect(s.revenueMissing, {Store.google});
    final json = s.toJson();
    expect(json['revenueMissing'], ['google']);
    final spans = json['spans']! as List;
    expect(spans.first,
        {'from': '2026-09-01', 'through': '2026-09-30', 'downloads': 300});
  });

  test('sin histórico: resumen vacío', () {
    final s =
        buildWidgetSnapshot(data: data, apple: null, google: null, now: now);
    expect(s.isEmpty, true);
    expect(s.syncedAt, isNull);
    expect(s.revenueMissing, isEmpty);
  });
}
