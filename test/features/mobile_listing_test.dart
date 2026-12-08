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
}
