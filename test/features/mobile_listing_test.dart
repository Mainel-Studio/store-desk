import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/demo/demo_data.dart';
import 'package:store_desk/src/features/listing/listing_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk_core/store_desk_core.dart';

void main() {
  testWidgets('phone can switch listing stores without overflow',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const app = LinkedApp(
        id: 'demo-notes',
        name: 'Demo Notes',
        appleAppId: '111',
        googlePackage: 'com.example.demonotes');
    await tester.pumpWidget(ProviderScope(
        overrides: demoOverrides(),
        child: MaterialApp(
          theme: storeTheme(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: deskLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ListingPage(app: app)),
        )));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mobile-listing-stores')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('listing-store-google')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'iPhone de 390 px: una columna, idiomas arriba y la barra de lo '
      'pendiente abajo', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const app = LinkedApp(
        id: 'demo-notes',
        name: 'Demo Notes',
        appleAppId: '111',
        googlePackage: 'com.example.demonotes');
    await tester.pumpWidget(ProviderScope(
        overrides: demoOverrides(),
        child: MaterialApp(
          theme: storeTheme(Brightness.light),
          locale: const Locale('es'),
          localizationsDelegates: deskLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ListingPage(app: app)),
        )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final group = find.byKey(const ValueKey('listing-locales-group-apple'));
    final title = find.byKey(const ValueKey('listing-locale-title'));
    expect(group, findsOneWidget);
    expect(tester.getTopLeft(group).dy, lessThan(tester.getTopLeft(title).dy));
    expect(tester.getTopLeft(group).dx, tester.getTopLeft(title).dx,
        reason: 'una sola columna');
    expect(find.byKey(const ValueKey('listing-simulate')), findsOneWidget);

    // Abrir la lista y elegir otro idioma.
    await tester
        .tap(find.descendant(of: group, matching: find.text('Idiomas')));
    await tester.pumpAndSettle();
    final rows = find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('locale-header-apple-'));
    expect(rows, findsWidgets);
    final last = rows.last;
    final loc = (tester.widget(last).key! as ValueKey<String>)
        .value
        .substring('locale-header-apple-'.length);
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(title).data, loc);
    expect(tester.takeException(), isNull);
  });
}
