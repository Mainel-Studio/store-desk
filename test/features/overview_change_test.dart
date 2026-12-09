import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/overview/overview_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk_core/store_desk_core.dart';

// FTD cambio-frente-periodo-anterior: el indicador bajo cada cifra.

/// El porcentaje en español lleva un espacio que no se parte: «12\u00a0%».
String _nb(String s) => s.replaceAll(' %', '\u00a0%');

StoreOverview _store(Store s, int downloads, double revenue,
        {int? before, double? revenueBefore}) =>
    StoreOverview(
      store: s,
      linked: true,
      published: const Value(true),
      downloads: Value(downloads),
      revenue: Value(Revenue(usd: revenue, unconverted: const {})),
      rating: const Unavailable(UnavailableReason.noRatings),
      dataUntil: DateTime.utc(2026, 12, 8),
      previousDownloads: before,
      previousRevenue: revenueBefore == null
          ? null
          : Revenue(usd: revenueBefore, unconverted: const {}),
    );

Future<void> _pump(WidgetTester tester, AppOverview overview,
    {Map<Store, PortfolioMetrics>? portfolio}) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: const [Locale('es'), Locale('en')],
      theme: storeTheme(Brightness.light),
      home: Scaffold(
        body: OverviewCards(overview: overview, portfolioMetrics: portfolio),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sube en verde, baja en rojo, estable gris y sin texto',
      (tester) async {
    await _pump(
        tester,
        AppOverview(
          appId: 'a',
          refreshedAt: DateTime.utc(2026, 12, 9),
          apple: _store(Store.apple, 112, 50, before: 100, revenueBefore: 50.1),
          google: _store(Store.google, 90, 10, before: 100, revenueBefore: 0),
        ));
    final context = tester.element(find.byType(OverviewCards));
    final theme = Theme.of(context);

    expect(find.text(_nb('+12 %')), findsOneWidget);
    expect(tester.widget<Text>(find.text(_nb('+12 %'))).style?.color,
        DeskStatus.of(context).success);
    expect(find.text(_nb('−10 %')), findsOneWidget);
    expect(tester.widget<Text>(find.text(_nb('−10 %'))).style?.color,
        theme.colorScheme.error);
    // Antes 0 US$: la diferencia, en dinero.
    expect(find.textContaining('+10,00'), findsOneWidget);

    final stable = find.byKey(const ValueKey('change-stable'));
    expect(stable, findsOneWidget);
    expect(
        find.descendant(of: stable, matching: find.byType(Text)), findsNothing);
    expect(
        tester
            .widget<Icon>(
                find.descendant(of: stable, matching: find.byType(Icon)))
            .color,
        theme.colorScheme.onSurfaceVariant);

    final handle = tester.ensureSemantics();
    expect(
        find.bySemanticsLabel(
            RegExp(_nb('Sube 12 % respecto al periodo anterior'))),
        findsOneWidget);
    expect(
        find.bySemanticsLabel(
            RegExp(_nb('Baja 10 % respecto al periodo anterior'))),
        findsOneWidget);
    expect(
        find.bySemanticsLabel(RegExp('Estable respecto al periodo anterior')),
        findsOneWidget);
    handle.dispose();
  });

  testWidgets('sin periodo anterior no hay indicador', (tester) async {
    await _pump(
        tester,
        AppOverview(
          appId: 'a',
          refreshedAt: DateTime.utc(2026, 12, 9),
          apple: _store(Store.apple, 112, 50),
          google: const StoreOverview.notLinked(Store.google),
        ));
    expect(find.byType(ChangeIndicator), findsNothing);
  });

  testWidgets('con periodo elegido compara las cifras del periodo',
      (tester) async {
    await _pump(
      tester,
      AppOverview(
        appId: 'a',
        refreshedAt: DateTime.utc(2026, 12, 9),
        // La foto de 30 días bajaría; el periodo elegido sube.
        apple: _store(Store.apple, 10, 5, before: 100, revenueBefore: 50),
        google: const StoreOverview.notLinked(Store.google),
      ),
      portfolio: {
        Store.apple: const PortfolioMetrics(
          downloads: 300,
          revenue: Revenue(usd: 30, unconverted: {}),
          previous: PortfolioMetrics(
              downloads: 200, revenue: Revenue(usd: 30, unconverted: {})),
        ),
      },
    );
    expect(find.text(_nb('+50 %')), findsOneWidget);
    expect(find.byKey(const ValueKey('change-stable')), findsOneWidget);
    expect(find.byKey(const ValueKey('change-down')), findsNothing);
  });
}
