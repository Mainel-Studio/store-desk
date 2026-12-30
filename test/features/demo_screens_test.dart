import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart' show SideNav, StoreDeskApp;
import 'package:store_desk/src/features/demo/demo_data.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Modo demo con datos en todas las pantallas, para poder sacar capturas de
// toda la interfaz: cuentas, AdMob, versiones, capturas y borradores, sin
// clientes de tienda y con «Aplicar» desactivado.

void main() {
  testWidgets('la demo llena todas las pantallas y no puede aplicar',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(ProviderScope(overrides: [
      ...demoOverrides(),
      demoControlsProvider.overrideWithValue((active: true, change: (_) {})),
    ], child: const StoreDeskApp()));
    await tester.pumpAndSettle();

    final side = find.byType(SideNav);
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> nav(String label) =>
        tap(find.descendant(of: side, matching: find.text(label)));

    // Resumen de todas las apps: cuatro apps, anuncios y borradores.
    expect(find.text('4 apps'), findsWidgets);
    expect(find.text('Ads'), findsWidgets);
    // El gráfico sale abierto; plegado, lo de debajo cabe en la pantalla.
    expect(find.byKey(const ValueKey('trend-chart')), findsOneWidget);
    await tap(find.byKey(const ValueKey('trend-metric-downloads')));
    expect(find.text('Not applied yet'), findsOneWidget);

    await nav('Apps');
    for (final name in ['Demo Notes', 'Demo Focus', 'Demo Habits']) {
      expect(find.text(name), findsWidgets);
    }
    expect(find.text('Demo Budget'), findsOneWidget);

    await nav('History');
    for (final kind in [
      'Texts · 2',
      'Versions · 2',
      'Screenshots · 1',
      'Games · 1',
      'Pages · 1'
    ]) {
      expect(find.text(kind), findsOneWidget);
    }

    // Cuentas: las tres conectadas, con el aviso de que son simuladas.
    await tap(find.descendant(
        of: side, matching: find.byIcon(Icons.settings_outlined)));
    await tap(find.text('Accounts'));
    expect(find.byKey(const ValueKey('demo-accounts-notice')), findsOneWidget);
    expect(
        find.text('Publisher account: pub-0000000000000000'), findsOneWidget);

    // La ficha de Demo Notes.
    await nav('Overview');
    await tap(find.text('Demo Notes').last);

    await nav('Versions');
    expect(find.text('Account not connected'), findsNothing);
    expect(find.byKey(const ValueKey('versions-item-2.4.0')), findsOneWidget);
    expect(find.byKey(const ValueKey('versions-card-google-beta')),
        findsOneWidget);
    await tap(find.byKey(const ValueKey('versions-edit-apple-IOS')));
    final page = find.byWidget(tester.widget(find
        .ancestor(
            of: find.text('Prepare on the App Store'),
            matching: find.byType(Scrollable))
        .first));
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('release-apply')), 400,
        scrollable: page);
    expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('release-apply')))
            .onPressed,
        isNull);

    await nav('Screenshots & images');
    expect(find.text('Dutch (Netherlands)'), findsOneWidget);
    expect(find.text('0 → 4'), findsOneWidget);
    expect(find.textContaining('Could not read'), findsNothing);
    final apply = find.byKey(const ValueKey('shots-apply'));
    expect(apply, findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(apply).onPressed, isNull);

    await nav('Pages');
    expect(find.text('Students'), findsWidgets);
    expect(find.text('In review'), findsOneWidget);
    await tap(find.byKey(const ValueKey('page-row-demo-page-meetings')));
    expect(find.text('Write the minutes while you talk.'), findsOneWidget);
    expect(
        tester
            .widget<ButtonStyleButton>(
                find.byKey(const ValueKey('pages-apply')))
            .onPressed,
        isNull);

    // Demo Focus es la app con juegos; Demo Notes no enseña la sección.
    expect(
        find.descendant(of: side, matching: find.text('Games')), findsNothing);
    final scope = ProviderScope.containerOf(tester.element(side));
    scope.read(selectedAppIdProvider.notifier).value = 'demo-focus';
    await tester.pumpAndSettle();
    await nav('Games');
    expect(find.text('Seven-day streak'), findsOneWidget);
    expect(find.textContaining('Different in each store'), findsOneWidget);
    expect(
        tester
            .widget<ButtonStyleButton>(
                find.byKey(const ValueKey('games-apply')))
            .onPressed,
        isNull);

    expect(scope.read(ascClientProvider), isNull);
    expect(scope.read(playClientProvider), isNull);
    final data = scope.read(localDataProvider).value!;
    expect(data.screenshots['demo-notes']!.draft.keys.map((s) => s.store),
        containsAll([Store.apple, Store.google]));
    expect(tester.takeException(), isNull);
  });
}
