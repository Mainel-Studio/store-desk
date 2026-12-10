import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/accounts/admob_association.dart';
import 'package:store_desk/src/features/overview/overview_page.dart'
    show OverviewAdsRow, previousSales;
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Tarjetas de anuncios en el Resumen de una app (spec admob-ciclo2, CA2 y
// CA7): «Ventas», «Anuncios» y «Ventas + anuncios» en US$, con el cambio
// frente al periodo anterior. Sin cuenta de AdMob, no aparece ninguna.

final _now = DateTime(2026, 12, 3, 10, 30);

const _app = LinkedApp(
    id: 'a', name: 'Orbit', appleAppId: '1', googlePackage: 'com.orbit');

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

class _Refresher {
  Future<AppOverview> call({
    required LinkedApp app,
    required LocalData data,
    required AscClient? asc,
    required PlayClient? play,
    required DateTime now,
    AppOverview? previous,
  }) =>
      Future.value(_shot());
}

StoreOverview _store(Store s, Metric<Revenue> revenue,
        {DateTime? until, Revenue? before}) =>
    StoreOverview(
      store: s,
      linked: true,
      published: const Value(true),
      downloads: const Value(10),
      revenue: revenue,
      rating: const Unavailable<Rating>(UnavailableReason.noRatings),
      dataUntil: until ?? DateTime.utc(2026, 12, 1),
      previousRevenue: before,
    );

/// Ventas de 456.78 (App Store) y 100 (Google Play): 556.78 US$.
AppOverview _shot({Revenue? previousApple, Revenue? previousGoogle}) =>
    AppOverview(
      appId: 'a',
      apple: _store(
          Store.apple, const Value(Revenue(usd: 456.78, unconverted: {})),
          before: previousApple),
      google: _store(
          Store.google, const Value(Revenue(usd: 100, unconverted: {})),
          before: previousGoogle),
      refreshedAt: _now.subtract(const Duration(minutes: 5)),
    );

/// 60 US$ de anuncios entre el 2 de noviembre y el 1 de diciembre.
AdHistory _history({DateTime? syncedAt}) => AdHistory(
      publisherId: 'pub-1',
      syncedAt: syncedAt ?? DateTime.utc(2026, 12, 10),
      apps: {
        'ca-1': AdApp(
          name: 'Orbit Ads',
          storeId: 'com.orbit',
          earnings: MetricSeries(spans: [
            // 40 US$ en los 30 días anteriores (3 oct a 1 nov).
            Span(DateTime.utc(2026, 10, 3), DateTime.utc(2026, 11, 1),
                {'USD': 40.0}),
            Span(DateTime.utc(2026, 11, 2), DateTime.utc(2026, 12, 1),
                {'USD': 60.0}),
          ]),
        ),
      },
    );

Future<void> _open(WidgetTester tester, AdHistory? history,
    {AppOverview? shot}) async {
  tester.view.physicalSize = const Size(1280, 860);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final data = LocalData(
    apps: const [_app],
    lastAppId: 'a',
    overviews: {'a': shot ?? _shot()},
  );
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_MemoryStore(data)),
      credentialsProvider.overrideWith(_NoCredentials.new),
      overviewRefresherProvider.overrideWithValue(_Refresher().call),
      overviewClockProvider.overrideWithValue(() => _now),
      admobHistoryProvider.overrideWith((ref) async => history),
      productsProvider.overrideWith((ref) async => const ProductsResult([])),
    ],
    child: const StoreDeskApp(),
  ));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<String> _usd(double v) async =>
    money(await AppLocalizations.delegate.load(const Locale('es')), v, 'USD',
        decimals: 2);

void main() {
  test('las ventas anteriores salen de previousRevenue también cuando bajan',
      () {
    final o = AppOverview(
      appId: 'a',
      apple: _store(
          Store.apple, const Value(Revenue(usd: 500, unconverted: {})),
          before: const Revenue(usd: 1000, unconverted: {})),
      google: _store(
          Store.google, const Value(Revenue(usd: 100, unconverted: {})),
          before: const Revenue(usd: 80, unconverted: {})),
      refreshedAt: _now,
    );
    expect(previousSales(o), 1080);
    final drop = PeriodChange.between(600, previousSales(o)!)!;
    expect(drop.trend, ChangeTrend.down);
  });

  testWidgets(
      'con AdMob enlazada, el Resumen muestra Ventas, Anuncios y '
      'Ventas + anuncios en US\$', (tester) async {
    await _open(tester, _history());

    expect(find.text('Ventas'), findsOneWidget);
    expect(find.text('Anuncios'), findsOneWidget);
    expect(find.text('Ventas + anuncios'), findsOneWidget);
    expect(find.text(await _usd(60)), findsOneWidget);
    expect(find.text(await _usd(556.78 + 60)), findsOneWidget);
    // Sincronizado el 10 de diciembre: el periodo que acaba el 1 no es estimado.
    expect(find.text('estimado'), findsNothing);
  });

  testWidgets('sin cuenta de AdMob no aparece ninguna fila de anuncios',
      (tester) async {
    await _open(tester, null);

    expect(find.text('Anuncios'), findsNothing);
    expect(find.text('Ventas + anuncios'), findsNothing);
  });

  testWidgets(
      'un periodo que toca los últimos 3 días lleva la marca '
      'estimado', (tester) async {
    // Sincronizado el 3 de diciembre: el periodo que acaba el 1 de
    // diciembre toca los días que AdMob aún puede cambiar.
    await _open(tester, _history(syncedAt: DateTime.utc(2026, 12, 3)));

    expect(find.text('estimado'), findsWidgets);
  });

  // Cambio: «+50 %» o «−20 %» (signo menos real) según el idioma.
  Finder change(int p, {required bool up}) {
    final sign = up ? '+' : '\u2212';
    return find.byWidgetPredicate((w) =>
        w is Text &&
        RegExp('^\\$sign\\s?$p\\s?%\$').hasMatch(w.data?.trim() ?? ''));
  }

  testWidgets(
      'Anuncios y Ventas + anuncios muestran su cambio frente al '
      'periodo anterior', (tester) async {
    await _open(tester, _history(),
        shot: _shot(
          previousApple: const Revenue(usd: 400, unconverted: {}),
          previousGoogle: const Revenue(usd: 100, unconverted: {}),
        ));

    // Anuncios: 60 frente a 40, +50 %. Ventas + anuncios: 616,78 frente a
    // 540 (500 de ventas + 40), +14 %.
    final row = find.byType(OverviewAdsRow);
    expect(find.descendant(of: row, matching: change(50, up: true)),
        findsOneWidget);
    expect(find.descendant(of: row, matching: change(14, up: true)),
        findsOneWidget);
  });

  testWidgets(
      'con ventas que bajan, el cambio de las ventas y de la suma '
      'va hacia abajo', (tester) async {
    await _open(tester, _history(),
        shot: _shot(
          previousApple: const Revenue(usd: 500, unconverted: {}),
          previousGoogle: const Revenue(usd: 200, unconverted: {}),
        ));

    // Ventas: 556,78 frente a 700, -20 %. Suma: 616,78 frente a 740, -17 %.
    final row = find.byType(OverviewAdsRow);
    expect(find.descendant(of: row, matching: change(20, up: false)),
        findsOneWidget);
    expect(find.descendant(of: row, matching: change(17, up: false)),
        findsOneWidget);
    expect(
        find.descendant(
            of: row, matching: find.byIcon(Icons.arrow_downward_rounded)),
        findsWidgets);
  });
}
