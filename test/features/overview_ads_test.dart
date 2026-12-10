import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/accounts/admob_association.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Anuncios de AdMob en el Resumen (spec admob-ciclo2, CA2 y CA7, rehecho en
// FTD admob-ignorar-apps): dentro de cada tarjeta de tienda, los anuncios de
// esa plataforma en US$; en el Resumen de todas las apps, el total de la app
// (iOS y Android). Sin AdMob, o sin app de esa plataforma, no sale nada.

final _now = DateTime(2026, 12, 3, 10, 30);

const _app = LinkedApp(
    id: 'a', name: 'Orbit', appleAppId: '1', googlePackage: 'com.orbit');
const _tiles = LinkedApp(id: 'b', name: 'Tiles', appleAppId: '2');

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  final LocalData data;
  @override
  Future<LocalData> load() async => data;
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

/// Refresco que no termina: la prueba no necesita la red.
Future<AppOverview> _neverRefresh({
  required LinkedApp app,
  required LocalData data,
  required AscClient? asc,
  required PlayClient? play,
  required DateTime now,
  AppOverview? previous,
}) =>
    Completer<AppOverview>().future;

StoreOverview _store(Store s, Metric<Revenue> revenue) => StoreOverview(
      store: s,
      linked: true,
      published: const Value(true),
      downloads: const Value(10),
      revenue: revenue,
      rating: const Unavailable<Rating>(UnavailableReason.noRatings),
      dataUntil: DateTime.utc(2026, 12, 1),
    );

/// Ventas de 456.78 (App Store) y 100 (Google Play).
AppOverview _shot() => AppOverview(
      appId: 'a',
      apple: _store(
          Store.apple, const Value(Revenue(usd: 456.78, unconverted: {}))),
      google:
          _store(Store.google, const Value(Revenue(usd: 100, unconverted: {}))),
      refreshedAt: _now.subtract(const Duration(minutes: 5)),
    );

/// AdMob de iOS: 60 US$ en los 30 días que acaban el 1 de diciembre y 40 en
/// los 30 anteriores.
AdApp _iosAds() => AdApp(
      name: 'Orbit iOS',
      platform: AdPlatform.ios,
      storeId: '1',
      earnings: MetricSeries(spans: [
        Span(DateTime.utc(2026, 10, 3), DateTime.utc(2026, 11, 1),
            {'USD': 40.0}),
        Span(DateTime.utc(2026, 11, 10), DateTime.utc(2026, 12, 1),
            {'USD': 60.0}),
      ]),
    );

/// AdMob de Android: 25 US$ en los 30 días que acaban el 1 de diciembre y 10
/// en los 30 anteriores.
AdApp _androidAds() => AdApp(
      name: 'Orbit Android',
      platform: AdPlatform.android,
      storeId: 'com.orbit',
      earnings: MetricSeries(spans: [
        Span(DateTime.utc(2026, 10, 3), DateTime.utc(2026, 11, 1),
            {'USD': 10.0}),
        Span(DateTime.utc(2026, 11, 10), DateTime.utc(2026, 12, 1),
            {'USD': 25.0}),
      ]),
    );

AdHistory _history({
  bool ios = true,
  bool android = true,
  DateTime? syncedAt,
}) =>
    AdHistory(
      publisherId: 'pub-1',
      syncedAt: syncedAt ?? DateTime.utc(2026, 12, 10),
      apps: {
        if (ios) 'ca-ios': _iosAds(),
        if (android) 'ca-and': _androidAds(),
      },
    );

Future<void> _pump(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(1280, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// El Resumen de una app (la de [_app]), con su foto y el histórico de AdMob.
Future<void> _openApp(WidgetTester tester, AdHistory? history,
    {AppOverview? shot}) async {
  final data = LocalData(
    apps: const [_app],
    lastAppId: 'a',
    overviews: {'a': shot ?? _shot()},
  );
  await _pump(
      tester,
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(_MemoryStore(data)),
          credentialsProvider.overrideWith(_NoCredentials.new),
          overviewRefresherProvider.overrideWithValue(_neverRefresh),
          overviewClockProvider.overrideWithValue(() => _now),
          admobHistoryProvider.overrideWith((ref) async => history),
          productsProvider
              .overrideWith((ref) async => const ProductsResult([])),
        ],
        child: const StoreDeskApp(),
      ));
}

/// El Resumen de todas las apps (sin app elegida) con dos apps: [_app] con
/// ventas de 200 US\$ y [_tiles] sin ventas ni anuncios.
Future<void> _openPortfolio(WidgetTester tester, AdHistory? history) async {
  final data = LocalData(apps: const [_app, _tiles]);
  await _pump(
      tester,
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(_MemoryStore(data)),
          credentialsProvider.overrideWith(_NoCredentials.new),
          overviewRefresherProvider.overrideWithValue(_neverRefresh),
          overviewClockProvider.overrideWithValue(() => _now),
          admobHistoryProvider.overrideWith((ref) async => history),
          portfolioOverviewProvider.overrideWith((ref, period) async {
            return PortfolioOverview(portfolioWindow(period, _now), {
              'a': {
                Store.apple: PortfolioMetrics(
                    downloads: 20,
                    revenue: const Revenue(usd: 200, unconverted: {})),
                Store.google: const PortfolioMetrics(downloads: 21),
              },
              'b': {Store.apple: const PortfolioMetrics(downloads: 27)},
            }, availableWindow: (
              from: DateTime.utc(2024, 5, 3),
              through: DateTime.utc(2026, 11, 26)
            ));
          }),
          productsProvider
              .overrideWith((ref) async => const ProductsResult([])),
        ],
        child: const StoreDeskApp(),
      ));
}

Future<String> _usd(double v) async =>
    money(await AppLocalizations.delegate.load(const Locale('es')), v, 'USD',
        decimals: 2);

// Cambio: «+50 %» o «−20 %» (signo menos real) según el idioma.
Finder _change(int p, {required bool up}) {
  final sign = up ? '+' : '−';
  return find.byWidgetPredicate((w) =>
      w is Text &&
      RegExp('^\\$sign\\s?$p\\s?%\$').hasMatch(w.data?.trim() ?? ''));
}

void main() {
  testWidgets(
      'cada tarjeta de tienda muestra los anuncios de su plataforma en US\$, '
      'y no hay fila aparte de Ventas + anuncios', (tester) async {
    await _openApp(tester, _history());

    // App Store: iOS (60). Google Play: Android (25).
    expect(find.text(await _usd(60)), findsOneWidget);
    expect(find.text(await _usd(25)), findsOneWidget);
    expect(find.text('Anuncios'), findsNWidgets(2));
    expect(find.text('Ventas + anuncios'), findsNothing);
    // Sincronizado el 10 de diciembre: ningún periodo es estimado.
    expect(find.text('estimado'), findsNothing);
  });

  testWidgets('solo con anuncios de iOS, Google Play no muestra ninguno',
      (tester) async {
    await _openApp(tester, _history(android: false));

    expect(find.text(await _usd(60)), findsOneWidget);
    expect(find.text('Anuncios'), findsOneWidget);
    expect(find.text(await _usd(25)), findsNothing);
  });

  testWidgets('una app ignorada de AdMob no aparece en su tienda',
      (tester) async {
    await _openApp(tester, _history().withIgnored('ca-ios', true));

    expect(find.text(await _usd(60)), findsNothing);
    expect(find.text(await _usd(25)), findsOneWidget);
    expect(find.text('Anuncios'), findsOneWidget);
  });

  testWidgets('sin cuenta de AdMob no aparece ningún anuncio', (tester) async {
    await _openApp(tester, null);

    expect(find.text('Anuncios'), findsNothing);
    expect(find.text('Ventas + anuncios'), findsNothing);
  });

  testWidgets('un periodo que toca los últimos 3 días lleva la marca estimado',
      (tester) async {
    // Sincronizado el 3 de diciembre: el periodo que acaba el 1 de
    // diciembre toca los días que AdMob aún puede cambiar.
    await _openApp(tester, _history(syncedAt: DateTime.utc(2026, 12, 3)));

    expect(find.text('estimado'), findsWidgets);
  });

  testWidgets(
      'cada cifra de anuncios muestra su cambio frente a los 30 días '
      'anteriores', (tester) async {
    await _openApp(tester, _history());

    // iOS: 60 frente a 40, +50 %. Android: 25 frente a 10, +150 %.
    expect(_change(50, up: true), findsOneWidget);
    expect(_change(150, up: true), findsOneWidget);
  });

  testWidgets(
      'en el Resumen de todas las apps, cada tarjeta de tienda de la app '
      'muestra los anuncios de su plataforma, sin fila aparte', (tester) async {
    await _openPortfolio(tester, _history());

    final orbit = find.byKey(const ValueKey('overview-app-a'));
    Finder inOrbit(Finder f) => find.descendant(of: orbit, matching: f);
    // App Store: iOS (60). Google Play: Android (25). Ningún total aparte.
    expect(inOrbit(find.text(await _usd(60))), findsOneWidget);
    expect(inOrbit(find.text(await _usd(25))), findsOneWidget);
    expect(inOrbit(find.text(await _usd(85))), findsNothing);
    expect(inOrbit(find.text('Anuncios')), findsNWidgets(2));
    expect(inOrbit(find.text('Ventas')), findsNothing);
    // Las ventas de 200 US\$ solo en la tarjeta de App Store.
    expect(inOrbit(find.text(await _usd(200))), findsOneWidget);
    // Cambio frente al periodo anterior: iOS +50 %, Android +150 %.
    expect(inOrbit(_change(50, up: true)), findsOneWidget);
    expect(inOrbit(_change(150, up: true)), findsOneWidget);
    // Tiles no tiene AdMob: no muestra nada de anuncios.
    final tiles = find.byKey(const ValueKey('overview-app-b'));
    expect(find.descendant(of: tiles, matching: find.text('Anuncios')),
        findsNothing);
  });

  testWidgets(
      'el total de todas las apps muestra la suma de anuncios de las apps, '
      'con su cambio', (tester) async {
    await _openPortfolio(tester, _history());

    final total = find.byKey(const ValueKey('portfolio-totals'));
    Finder inTotal(Finder f) => find.descendant(of: total, matching: f);
    // 60 (iOS) + 25 (Android) de Orbit; Tiles no tiene AdMob.
    expect(inTotal(find.text('Anuncios')), findsOneWidget);
    expect(inTotal(find.text(await _usd(85))), findsOneWidget);
    // 85 frente a 50 (40 + 10) el periodo anterior: +70 %.
    expect(inTotal(_change(70, up: true)), findsOneWidget);
  });

  testWidgets('en el Resumen de todas las apps, sin AdMob no hay anuncios',
      (tester) async {
    await _openPortfolio(tester, null);

    expect(find.text('Anuncios'), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('portfolio-totals')),
            matching: find.text('Anuncios')),
        findsNothing);
  });
}
