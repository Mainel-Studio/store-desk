import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart' show StoreDeskApp;
import 'package:store_desk/src/features/demo/demo_data.dart';
import 'package:store_desk/src/local_repositories.dart';
import 'package:store_desk/src/providers.dart';

// Modo consulta (spec modo-consulta), con los datos de la demo: ninguna
// sección deja editar, y «Activar edición» lo devuelve todo.

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  for (final (name, platform, size) in [
    ('escritorio', TargetPlatform.macOS, const Size(1440, 1000)),
    ('iPhone', TargetPlatform.iOS, const Size(440, 956)),
  ]) {
    testWidgets('$name: se lee todo y no se edita nada', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final phone = platform == TargetPlatform.iOS;
      await tester.pumpWidget(ProviderScope(overrides: [
        ...demoOverrides(),
        demoControlsProvider.overrideWithValue((active: true, change: (_) {})),
      ], child: const StoreDeskApp()));
      await tester.pumpAndSettle();
      final c =
          ProviderScope.containerOf(tester.element(find.byType(Scaffold)));

      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      Future<void> nav(IconData icon) async {
        if (phone) await tap(find.byIcon(Icons.menu).first);
        await tap(find.byIcon(icon).last);
      }

      // Se activa en Ajustes › General.
      await nav(Icons.settings_outlined);
      await tap(_key('view-only-switch'));
      expect(c.read(viewOnlyProvider), isTrue);

      c.read(selectedAppIdProvider.notifier).value = 'demo-notes';
      await tester.pumpAndSettle();
      await nav(Icons.dashboard_outlined);
      // El Resumen no edita: sin franja.
      expect(_key('view-only-banner'), findsNothing);

      await nav(Icons.sell_outlined);
      expect(_key('view-only-banner'), findsOneWidget);
      await tap(find.byIcon(Icons.autorenew).first);
      await tap(find.text('Demo Notes Plus Yearly').first);
      expect(find.text('Regional prices'), findsOneWidget);
      expect(_key('pricing-settings'), findsNothing);
      expect(_key('pricing-apply'), findsNothing);
      expect(find.byType(Checkbox), findsNothing);

      await nav(Icons.article_outlined);
      expect(_key('listing-locale-title'), findsOneWidget);
      for (final k in [
        'listing-apply',
        'listing-discard',
        'listing-import',
        'add-locale-apple',
        'prepare-version',
        'listing-whatsnew-versions',
      ]) {
        expect(_key(k), findsNothing, reason: k);
      }
      // Solo queda el buscador de idiomas (plegado en el iPhone).
      expect(
          find.descendant(
              of: _key('listing-group-listing-apple'),
              matching: find.byType(TextField)),
          findsNothing);

      await nav(Icons.photo_library_outlined);
      expect(_key('shots-apply'), findsNothing);
      expect(_key('shots-select-all'), findsNothing);
      final open = find.byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('shots-open-'));
      await tap(open.first);
      expect(_key('shots-locale-view'), findsOneWidget);
      expect(_key('shots-library'), findsNothing);
      expect(_key('shots-start'), findsNothing);
      expect(_key('shots-leave'), findsNothing);

      await nav(Icons.new_releases_outlined);
      expect(_key('versions-content'), findsOneWidget);
      expect(_key('versions-prepare'), findsNothing);
      expect(_key('versions-edit-apple-IOS'), findsNothing);
      expect(_key('versions-edit-whatsnew'), findsNothing);

      c.read(selectedAppIdProvider.notifier).value = 'demo-focus';
      await tester.pumpAndSettle();
      await nav(Icons.emoji_events_outlined);
      expect(_key('games-new'), findsNothing);
      expect(_key('games-apply'), findsNothing);
      await tap(find.text('Seven-day streak').first);
      expect(_key('game-editor'), findsOneWidget);
      expect(_key('game-more'), findsNothing);
      final field = find
          .descendant(
              of: _key('game-editor'), matching: find.byType(EditableText))
          .first;
      await tester.tap(field, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isFalse);

      // Y desde la propia franja se vuelve a editar.
      await tap(_key('view-only-edit'));
      expect(c.read(viewOnlyProvider), isFalse);
      expect(_key('view-only-banner'), findsNothing);
      expect(_key('games-apply'), findsOneWidget);
      expect(_key('game-more'), findsOneWidget);
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('activarlo con «Preparar versión» abierto cierra el panel',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(overrides: [
      ...demoOverrides(),
      demoControlsProvider.overrideWithValue((active: true, change: (_) {})),
    ], child: const StoreDeskApp()));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    c.read(selectedAppIdProvider.notifier).value = 'demo-notes';
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.new_releases_outlined).last);
    await tester.pumpAndSettle();
    await tester.tap(_key('versions-prepare'));
    await tester.pumpAndSettle();
    expect(_key('versions-content'), findsNothing);
    await c.read(settingsStoreProvider).setViewOnly(true);
    await tester.pumpAndSettle();
    expect(_key('versions-content'), findsOneWidget);
    // Al volver a editar no reaparece solo.
    await c.read(settingsStoreProvider).setViewOnly(false);
    await tester.pumpAndSettle();
    expect(_key('versions-content'), findsOneWidget);
  });
}
