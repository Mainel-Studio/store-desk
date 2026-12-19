import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/features/demo/demo_data.dart';
import 'package:store_desk/src/features/pricing/pricing_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

void main() {
  testWidgets('phone selects product and returns to its list', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const app =
        LinkedApp(id: 'demo-notes', name: 'Demo Notes', appleAppId: '111');
    await tester.pumpWidget(ProviderScope(
        overrides: [
          ...demoOverrides(),
          selectedAppIdProvider.overrideWith(() => ValueState('demo-notes')),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: deskLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: PricingPage(app: app)),
        )));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mobile-product-list')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('group-subscription')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo Notes Plus Monthly'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mobile-product-back')), findsOneWidget);
    final editor = find
        .descendant(
            of: find.byType(ProductPricing), matching: find.byType(TextField))
        .first;
    await tester.enterText(editor, '4.25');
    await tester.pump();
    tester.view.physicalSize = const Size(844, 390);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final rotated = find
        .descendant(
            of: find.byType(ProductPricing), matching: find.byType(TextField))
        .first;
    expect(tester.widget<TextField>(rotated).controller!.text, '4.25');
    tester.view.physicalSize = const Size(320, 844);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('mobile-product-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mobile-product-list')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
