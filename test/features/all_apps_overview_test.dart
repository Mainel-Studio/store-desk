import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/features/overview/overview_page.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Resumen de todas las apps (FTD resumen-todas-las-apps): sin app elegida,
// una entrada por app con icono, nombre y las tarjetas del Resumen.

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

final _now = DateTime(2026, 12, 3, 10, 30);

const _orbit = LinkedApp(
    id: 'a', name: 'Orbit', appleAppId: '1', googlePackage: 'com.orbit');
const _tiles = LinkedApp(id: 'b', name: 'Tiles', appleAppId: '2');

StoreOverview _store(Store s, int downloads) => StoreOverview(
      store: s,
      linked: true,
      published: const Value(true),
      downloads: Value(downloads),
      revenue: const Value(Revenue(usd: 10, unconverted: {})),
      rating: const Value(Rating(average: 4.5, count: 10)),
      dataUntil: DateTime.utc(2026, 12, 1),
    );

AppOverview _shot(String id, int downloads,
        {Duration age = const Duration(minutes: 5)}) =>
    AppOverview(
      appId: id,
      apple: _store(Store.apple, downloads),
      google: id == 'b'
          ? const StoreOverview.notLinked(Store.google)
          : _store(Store.google, downloads + 1),
      refreshedAt: _now.subtract(age),
    );

/// Refresco que anota qué app se pidió y espera a que la prueba lo complete.
class _Refresher {
  final asked = <String>[];
  final pending = <String, Completer<AppOverview>>{};
  Future<AppOverview> call({
    required LinkedApp app,
    required LocalData data,
    required AscClient? asc,
    required PlayClient? play,
    required DateTime now,
    AppOverview? previous,
  }) {
    asked.add(app.id);
    return (pending[app.id] = Completer<AppOverview>()).future;
  }
}

late _Refresher _refresher;
late _MemoryStore _local;

Future<void> _open(WidgetTester tester, LocalData data,
    {Future<PortfolioOverview> Function(PortfolioPeriod)?
        loadPortfolio}) async {
  tester.view.physicalSize = const Size(1280, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _refresher = _Refresher();
  _local = _MemoryStore(data);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_local),
      credentialsProvider.overrideWith(_NoCredentials.new),
      overviewRefresherProvider.overrideWithValue(_refresher.call),
      portfolioOverviewProvider.overrideWith((ref, period) async {
        if (loadPortfolio != null) return loadPortfolio(period);
        final base = period == PortfolioPeriod.week ? 3 : 20;
        return PortfolioOverview(portfolioWindow(period, _now), {
          'a': {
            Store.apple: PortfolioMetrics(
                downloads: base,
                revenue: Revenue(usd: base * 10.0, unconverted: {})),
            Store.google: PortfolioMetrics(downloads: base + 1),
          },
          'b': {Store.apple: PortfolioMetrics(downloads: base + 7)},
        }, availableWindow: (
          from: DateTime.utc(2024, 5, 3),
          through: DateTime.utc(2026, 11, 26)
        ));
      }),
      overviewClockProvider.overrideWithValue(() => _now),
      productsProvider.overrideWith((ref) async => const ProductsResult([])),
    ],
    child: const StoreDeskApp(),
  ));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

List<String> _navLabels(WidgetTester tester) => [
      for (final i in tester.widget<SideNav>(find.byType(SideNav)).items)
        i.label
    ];

void main() {
  testWidgets('sin app elegida: Resumen primero y abierto, con cada app',
      (tester) async {
    await _open(
        tester,
        LocalData(
            apps: const [_orbit, _tiles],
            overviews: {'a': _shot('a', 1234), 'b': _shot('b', 77)}));
    expect(_navLabels(tester), ['Resumen', 'Apps', 'Historial']);
    expect(tester.widget<SideNav>(find.byType(SideNav)).selectedIndex, 0);
    expect(find.text('Orbit'), findsWidgets);
    expect(find.text('Tiles'), findsWidgets);
    // Las mismas tarjetas del Resumen de una app, por app.
    expect(find.text('20'), findsOneWidget);
    expect(find.text('21'), findsOneWidget);
    expect(find.text('27'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('overview-app-a')),
            matching: find.text('App Store')),
        findsOneWidget);
    // Una tienda en la que la app no está no tiene tarjeta.
    expect(find.text('No enlazada'), findsNothing);
    // Fotos recientes: no se pide nada a las tiendas.
    expect(_refresher.asked, isEmpty);
  });

  testWidgets('range changes both the portfolio total and app figures',
      (tester) async {
    await _open(
        tester,
        LocalData(
            apps: const [_orbit, _tiles],
            overviews: {'a': _shot('a', 999), 'b': _shot('b', 888)}));
    expect(find.text('68'), findsOneWidget);
    expect(find.text('200,00 USD'), findsNWidgets(2));
    expect(find.text('20'), findsOneWidget);
    expect(find.text('999'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('portfolio-period')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('7 días').last);
    await tester.pumpAndSettle();
    expect(find.text('68'), findsNothing);
    expect(find.text('20'), findsNothing);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
    expect(find.text('200,00 USD'), findsNothing);
    expect(find.text('30,00 USD'), findsNWidgets(2));
    expect(find.text('4,5'), findsNWidgets(3));
  });

  testWidgets('global filter precedes cards and displays actual history dates',
      (tester) async {
    await _open(tester,
        LocalData(apps: const [_orbit], overviews: {'a': _shot('a', 123)}));
    final selector = find.byKey(const ValueKey('portfolio-period'));
    final range = find.byKey(const ValueKey('portfolio-effective-range'));
    final metrics = find.byType(OverviewMetricPair).first;
    expect(tester.getBottomLeft(selector).dy,
        lessThan(tester.getTopLeft(metrics).dy));
    expect(tester.widget<Text>(range).data, contains('3 dic 2026'));
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todo').last);
    await tester.pumpAndSettle();
    final displayed = tester.widget<Text>(range).data!;
    expect(displayed, contains('3 may 2024'));
    expect(displayed, contains('26 nov 2026'));
    expect(displayed, isNot(contains('2008')));
  });

  testWidgets(
      'refreshing keeps the saved figures on screen: the period only '
      'filters the local history', (tester) async {
    var count = 0;
    await _open(
      tester,
      LocalData(apps: const [_orbit], overviews: {'a': _shot('a', 4)}),
      loadPortfolio: (period) async {
        count++;
        return PortfolioOverview(portfolioWindow(period, _now), {
          'a': {
            Store.apple: const PortfolioMetrics(
                downloads: 1234, revenue: Revenue(usd: 240.5, unconverted: {}))
          },
        });
      },
    );
    expect(find.text('240,50 USD'), findsNWidgets(2));
    await tester.tap(find.text('Actualizar todas'));
    await tester.pump();
    await tester.pump();
    expect(find.text('240,50 USD'), findsNWidgets(2));
    expect(count, 1);
  });

  testWidgets('a period that cannot be read never shows figures',
      (tester) async {
    await _open(
      tester,
      LocalData(apps: const [_orbit], overviews: {'a': _shot('a', 4)}),
      loadPortfolio: (period) async => throw StateError('unreadable'),
    );
    expect(find.text('240,50 USD'), findsNothing);
    expect(find.text('Sin datos en el periodo'), findsWidgets);
  });

  testWidgets('aggregate figures are visible before app metadata loads',
      (tester) async {
    await _open(tester, LocalData(apps: const [_orbit, _tiles]));
    expect(_refresher.asked, containsAll(['a', 'b']));
    expect(find.text('68'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('27'), findsOneWidget);
  });

  testWidgets('al abrir solo se refrescan las apps con foto antigua o sin foto',
      (tester) async {
    await _open(
        tester,
        LocalData(apps: const [
          _orbit,
          _tiles,
          LinkedApp(id: 'c', name: 'Nueva', appleAppId: '3'),
        ], overviews: {
          'a': _shot('a', 1, age: const Duration(minutes: 59)),
          'b': _shot('b', 2, age: const Duration(minutes: 61)),
        }));
    expect(_refresher.asked.toSet(), {'b', 'c'});
    // La app sin foto enseña la carga hasta la primera respuesta.
    expect(find.text('Cargando el resumen…'), findsOneWidget);
    expect(find.text('Actualizando…'), findsOneWidget);
  });

  testWidgets('«Actualizar todas» pide todas, también las recientes',
      (tester) async {
    await _open(
        tester,
        LocalData(
            apps: const [_orbit, _tiles],
            overviews: {'a': _shot('a', 1), 'b': _shot('b', 2)}));
    expect(_refresher.asked, isEmpty);
    await tester.tap(find.text('Actualizar todas'));
    await tester.pump();
    await tester.pump();
    expect(_refresher.asked.toSet(), {'a', 'b'});
    expect(find.text('Actualizando…'), findsOneWidget);

    _refresher.pending['a']!.complete(_shot('a', 500));
    _refresher.pending['b']!.complete(_shot('b', 600));
    await tester.pump();
    await tester.pump();
    expect(find.text('20'), findsOneWidget);
    expect(find.text('27'), findsOneWidget);
    expect(find.text('Actualizar todas'), findsOneWidget);
  });

  testWidgets('pulsar la cabecera de una app abre su Resumen', (tester) async {
    await _open(
        tester,
        LocalData(
            apps: const [_orbit, _tiles],
            overviews: {'a': _shot('a', 1), 'b': _shot('b', 2)}));
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('overview-app-b')),
        matching: find.text('Tiles')));
    await tester.pumpAndSettle();
    expect(_local.data.lastAppId, 'b');
    expect(find.byTooltip('Volver a las apps'), findsOneWidget);
    expect(_navLabels(tester).first, 'Resumen');
    expect(tester.widget<SideNav>(find.byType(SideNav)).selectedIndex, 0);
    expect(find.text('Actualizar todas'), findsNothing);
  });

  testWidgets('el fallo de una app se ve en su entrada y no tapa las demás',
      (tester) async {
    await _open(
        tester,
        LocalData(apps: const [
          _orbit,
          _tiles
        ], overviews: {
          'a': _shot('a', 10),
          'b': _shot('b', 20, age: const Duration(hours: 2)),
        }));
    _refresher.pending['b']!.completeError(Exception('sin red'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('sin red'), findsOneWidget);
    // Las cifras de las dos siguen a la vista.
    expect(find.text('20'), findsOneWidget);
    expect(find.text('27'), findsOneWidget);
  });

  testWidgets('el lector recorre cada app entera, tarjeta a tarjeta',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(
        tester,
        LocalData(
            apps: const [_orbit, _tiles],
            overviews: {'a': _shot('a', 1234), 'b': _shot('b', 77)}));
    final order = <String>[];
    void walk(SemanticsNode n) {
      if (n.label.isNotEmpty) order.add(n.label);
      n
          .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
          .forEach(walk);
    }

    walk(tester
        .binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
    final text = order.join('\n');
    // Orbit entera (sus dos tiendas) antes que la cabecera de Tiles.
    final tiles = text.indexOf('Abrir Tiles');
    expect(text.indexOf('21'), lessThan(tiles));
    expect(
        text.lastIndexOf('Puntuación', tiles), greaterThan(text.indexOf('21')));
    expect(text.indexOf('27'), greaterThan(tiles));
    semantics.dispose();
  });

  testWidgets('sin apps: solo Apps, que invita a traerlas', (tester) async {
    await _open(tester, const LocalData());
    expect(_navLabels(tester), ['Apps', 'Historial']);
    expect(find.text('Actualizar todas'), findsNothing);
  });

  testWidgets('sin apps en Apps: al llegar las primeras sigue en Apps',
      (tester) async {
    await _open(tester, const LocalData());
    final container =
        ProviderScope.containerOf(tester.element(find.byType(StoreDeskApp)));
    await tester.runAsync(() => container
        .read(localDataProvider.notifier)
        .mutate((d) => d.copyWith(apps: const [_orbit])));
    await tester.pump();
    await tester.pump();
    expect(_navLabels(tester), ['Resumen', 'Apps', 'Historial']);
    expect(tester.widget<SideNav>(find.byType(SideNav)).selectedIndex, 1);
    expect(find.text('Actualizar todas'), findsNothing);
  });

  testWidgets('la tecla Tab llega a cada app y Enter la abre', (tester) async {
    await _open(tester,
        LocalData(apps: const [_orbit], overviews: {'a': _shot('a', 1)}));
    for (var i = 0; i < 60; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final ctx = FocusManager.instance.primaryFocus?.context;
      var onEntry = false;
      ctx?.visitAncestorElements((e) {
        final w = e.widget;
        if (w is Semantics && w.properties.label == 'Abrir Orbit') {
          onEntry = true;
          return false;
        }
        return true;
      });
      if (onEntry) {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(_local.data.lastAppId, 'a');
        return;
      }
    }
    fail('El foco nunca llegó a la cabecera de Orbit');
  });
}
