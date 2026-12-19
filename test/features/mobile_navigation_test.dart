import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart' show LinkedApp;

class _Store extends LocalStore {
  @override
  Future<LocalData> load() async => const LocalData();
}

class _Credentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

class _OneStore extends LocalStore {
  @override
  Future<LocalData> load() async => const LocalData(
        apps: [LinkedApp(id: 'one', name: 'Example App')],
      );
}

void main() {
  for (final (locale, brightness) in [
    (const Locale('es'), Brightness.light),
    (const Locale('en'), Brightness.dark),
  ]) {
    testWidgets('phone renders $locale in $brightness', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.localesTestValue = [locale];
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(ProviderScope(overrides: [
        localStoreProvider.overrideWithValue(_Store()),
        credentialsProvider.overrideWith(_Credentials.new),
      ], child: const StoreDeskApp()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mobile-open-navigation')));
      await tester.pumpAndSettle();
      expect(find.byType(SideNav), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('phone keeps selected app visible when opening history',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(ProviderScope(overrides: [
      localStoreProvider.overrideWithValue(_OneStore()),
      credentialsProvider.overrideWith(_Credentials.new),
      selectedAppIdProvider.overrideWith(() => ValueState('one')),
    ], child: const StoreDeskApp()));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('mobile-open-navigation')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('History')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Example App'), findsWidgets);
    expect(find.text('History'), findsWidgets);
  });

  testWidgets('phone navigation opens and returns to content', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(ProviderScope(overrides: [
      localStoreProvider.overrideWithValue(_Store()),
      credentialsProvider.overrideWith(_Credentials.new),
    ], child: const StoreDeskApp()));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('mobile-open-navigation')), findsOneWidget);
    await tester.tap(find.text('New app'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mobile-open-navigation')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('History')));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing);
    // No top bar: the page header names the section.
    expect(find.text('Change history'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('mobile-open-navigation')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('mobile-open-navigation')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('Settings')));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('mobile-settings-sections')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('mobile-settings-sections')),
        matching: find.text('Accounts')));
    await tester.pumpAndSettle();
    expect(find.text('Issuer ID'), findsWidgets);
    expect(tester.takeException(), isNull);
    final issuer = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Issuer ID');
    await tester.enterText(issuer, 'unsaved-issuer');
    await tester.pump();
    tester.view.physicalSize = const Size(844, 390);
    await tester.pump();
    expect(tester.widget<TextField>(issuer).controller!.text, 'unsaved-issuer');
  });
}
