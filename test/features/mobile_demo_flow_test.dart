import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/features/demo/demo_data.dart';
import 'package:store_desk/src/providers.dart';

void main() {
  testWidgets('phone demo navigates to product and simulates', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(ProviderScope(overrides: [
      ...demoOverrides(),
      demoControlsProvider.overrideWithValue((active: true, change: (_) {})),
    ], child: const StoreDeskApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trend-metric-downloads')));
    await tester.pumpAndSettle();
    // El último «Demo Notes» es la cabecera de la app; los de antes son sus
    // borradores pendientes.
    await tester.ensureVisible(find.text('Demo Notes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo Notes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mobile-open-navigation')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('Pricing')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('group-subscription')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo Notes Plus Monthly'));
    await tester.pumpAndSettle();
    final simulate = find.textContaining(RegExp(r'^Simulate \d+ change'));
    await tester.ensureVisible(simulate);
    await tester.pumpAndSettle();
    await tester.tap(simulate);
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing has been sent'), findsOneWidget);
    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mobile-open-navigation')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('Texts')));
    await tester.pumpAndSettle();
    // En el teléfono la lista de idiomas va plegada encima del idioma.
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('listing-locales-group-apple')),
        matching: find.text('Languages')));
    await tester.pumpAndSettle();
    final locale = find.byKey(const ValueKey('locale-header-apple-en-US'));
    // La barra de cambios pendientes tapa el final de la pantalla: se sube
    // el idioma hasta arriba antes de tocarlo.
    await tester.ensureVisible(locale);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.tap(locale);
    await tester.pumpAndSettle();
    final name = find.descendant(
        of: find.byKey(const ValueKey('cell-apple-en-US-appleName')),
        matching: find.byType(TextField));
    await Scrollable.ensureVisible(tester.element(name), alignment: 0.2);
    await tester.pumpAndSettle();
    await tester.enterText(name, 'Changed demo');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('listing-store-google')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('listing-store-apple')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(name).controller!.text, 'Changed demo');
    expect(tester.takeException(), isNull);
  });
}
