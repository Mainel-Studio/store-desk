import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/overview/overview_page.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/features/overview/trend_chart.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Gráfico del Resumen (spec grafico-resumen): se enseña y se oculta con las
// cifras, y los cambios se comparan antes y después.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

class _Saved extends MetricsHistoryNotifier {
  _Saved(this.saved);
  final MetricsHistories saved;
  @override
  Future<MetricsHistories> build() async => saved;
  @override
  Future<void> sync({bool force = false}) async {}
}

final _now = DateTime(2026, 12, 22, 10);
const _orbit = LinkedApp(
    id: 'a', name: 'Orbit', appleAppId: '1', googlePackage: 'com.orbit');
const _tiles = LinkedApp(id: 'b', name: 'Tiles', appleAppId: '2');

ProductHistory _product(int Function(DateTime) value) => ProductHistory(
      downloads: MetricSeries(spans: [
        for (var d = DateTime.utc(2026, 9, 1);
            d.isBefore(DateTime.utc(2026, 12, 22));
            d = DateTime.utc(d.year, d.month, d.day + 1))
          Span(d, d, value(d)),
      ], pending: {
        DateTime.utc(2026, 12, 22)
      }),
    );

/// Orbit pasa de 10 a 15 descargas al día en App Store el 10 de diciembre.
final _histories = MetricsHistories(
  apple: MetricsHistory(store: Store.apple, syncedAt: _now, products: {
    '1': _product((d) => d.isBefore(DateTime.utc(2026, 12, 10)) ? 10 : 15),
    '2': _product((_) => 100),
  }),
  google: MetricsHistory(
      store: Store.google,
      syncedAt: _now,
      products: {'com.orbit': _product((_) => 7)}),
);

HistoryEntry _sent(DateTime date) => HistoryEntry(
      date: date,
      appId: 'a',
      productKey: 'p',
      productName: 'Orbit · Pro',
      store: Store.apple,
      changed: 2,
      failed: 0,
      details: const [
        {'iso2': 'US', 'ok': true},
        {'iso2': 'ES', 'ok': true},
      ],
    );

late _MemoryStore _store;

Future<void> _open(WidgetTester tester,
    {String? app,
    String? chart,
    Size size = const Size(1280, 1400),
    MetricsHistories? histories}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _store = _MemoryStore(LocalData(
      apps: const [_orbit, _tiles],
      lastAppId: app,
      overviewChart: chart,
      history: [
        _sent(DateTime(2026, 12, 20, 9)),
        _sent(DateTime(2026, 12, 10, 9)),
      ]));
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_store),
      credentialsProvider.overrideWith(_NoCredentials.new),
      metricsHistoryProvider
          .overrideWith(() => _Saved(histories ?? _histories)),
      overviewRefresherProvider.overrideWithValue((
              {required app,
              required data,
              required asc,
              required play,
              required now,
              previous}) =>
          Completer<AppOverview>().future),
      overviewClockProvider.overrideWithValue(() => _now),
      productsProvider.overrideWith((ref) async => const ProductsResult([])),
    ],
    child: const StoreDeskApp(),
  ));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

final _chart = find.byKey(const ValueKey('trend-chart'));
final _changes = find.byKey(const ValueKey('overview-changes'));
Finder _metric(TrendMetric m) => find.byKey(ValueKey('trend-metric-${m.name}'));

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('CA5: la cifra elegida oculta el gráfico y se recuerda',
      (tester) async {
    await _open(tester);
    expect(_chart, findsOneWidget);
    expect(_changes, findsOneWidget);
    await _tap(tester, _metric(TrendMetric.downloads));
    expect(_chart, findsNothing);
    expect(_changes, findsNothing);
    expect(_store.data.overviewChart, '');
    // Las cifras siguen; otra cifra vuelve a abrirlo.
    expect(find.byType(OverviewMetricPair), findsWidgets);
    await _tap(tester, _metric(TrendMetric.revenue));
    expect(_changes, findsOneWidget);
    expect(_store.data.overviewChart, 'revenue');
    await _tap(tester, _metric(TrendMetric.downloads));
    expect(_chart, findsOneWidget);
    expect(_store.data.overviewChart, 'downloads');
  });

  testWidgets('guardado como oculto, abre oculto', (tester) async {
    await _open(tester, chart: '');
    expect(_metric(TrendMetric.downloads), findsOneWidget);
    expect(_chart, findsNothing);
  });

  testWidgets('los cambios comparan solo su app y sus tiendas', (tester) async {
    await _open(tester);
    final first = find.byKey(const ValueKey('change-row-1'));
    Finder inFirst(String t) =>
        find.descendant(of: first, matching: find.text(t));
    expect(inFirst('Precios · 2 países'), findsOneWidget);
    expect(inFirst('Orbit · App Store'), findsOneWidget);
    expect(inFirst('10'), findsOneWidget);
    expect(inFirst('15'), findsOneWidget);
    expect(inFirst('+50\u00a0%'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('change-row-2')),
            matching: find.text('Faltan días para comparar')),
        findsOneWidget);
  });

  testWidgets('CA6: el Resumen de una app enseña sus totales y su gráfico',
      (tester) async {
    await _open(tester, app: 'a');
    expect(find.text('Totales de la app'), findsOneWidget);
    expect(_chart, findsOneWidget);
    // 18 días a 10, 12 a 15 y 30 a 7: sin las 100 diarias de Tiles.
    expect(find.text('570'), findsOneWidget);
    expect(find.byKey(const ValueKey('trend-group-store')), findsOneWidget);
    expect(find.byKey(const ValueKey('trend-group-app')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('trend-group-store')));
    expect(find.text('Este periodo'), findsNothing);
  });

  testWidgets('sin histórico, el Resumen de una app sigue como antes',
      (tester) async {
    await _open(tester, app: 'a', histories: const MetricsHistories());
    expect(find.byType(OverviewPage), findsOneWidget);
    expect(find.text('Totales de la app'), findsNothing);
    expect(find.byKey(const ValueKey('portfolio-period')), findsNothing);
    expect(_chart, findsNothing);
  });

  testWidgets('las flechas recorren el gráfico y Esc lo suelta',
      (tester) async {
    await _open(tester, app: 'a');
    final tooltip = find.byKey(const ValueKey('trend-tooltip'));
    Focus.of(tester.element(_chart)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(tooltip, findsOneWidget);
    expect(find.descendant(of: tooltip, matching: find.text('21 dic')),
        findsOneWidget);
    expect(find.descendant(of: tooltip, matching: find.text('22')),
        findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(tooltip, findsNothing);
  });

  testWidgets('en un teléfono nada se desborda', (tester) async {
    await _open(tester, app: 'a', size: const Size(390, 2400));
    expect(_chart, findsOneWidget);
    expect(find.byKey(const ValueKey('change-row-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('el eje usa pasos redondos y baja de 0 con devoluciones', () {
    expect(trendAxis(0, 142), (min: 0, max: 150, step: 50));
    expect(trendAxis(0, 0), (min: 0, max: 4, step: 1));
    final negative = trendAxis(-12, 90);
    expect(negative.min, lessThanOrEqualTo(-12));
    expect(negative.max, greaterThanOrEqualTo(90));
  });
}
