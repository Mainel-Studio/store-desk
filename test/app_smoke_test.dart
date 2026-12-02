import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/design_system/desk_layout.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/providers.dart';

/// Registro local en memoria: sin disco y sin path_provider.
class _MemoryStore extends LocalStore {
  LocalData data = const LocalData();
  int saves = 0;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {
    data = d;
    saves++;
  }
}

/// Sin claves: no toca el llavero.
class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

const _emptyApps = 'Sin apps todavía. Conecta App Store Connect o Google '
    'Play en «Ajustes › Cuentas» y recupera tus apps.';

void main() {
  test('both themes meet AA contrast for core text and actions', () {
    double contrast(Color first, Color second) {
      final values = [first.computeLuminance(), second.computeLuminance()]
        ..sort();
      return (values.last + .05) / (values.first + .05);
    }

    for (final brightness in Brightness.values) {
      final theme = storeTheme(brightness);
      final scheme = theme.colorScheme;
      for (final (foreground, background) in [
        (scheme.onSurface, scheme.surface),
        (scheme.onSurface, theme.scaffoldBackgroundColor),
        (scheme.onSurfaceVariant, scheme.surfaceContainer),
        (scheme.onPrimaryContainer, scheme.primaryContainer),
        (scheme.onPrimary, scheme.primary),
        (scheme.error, scheme.surface),
        (scheme.onSurfaceVariant, theme.extension<DeskSurfaces>()!.sidebar),
        (scheme.onSurface, theme.extension<DeskSurfaces>()!.selection),
        (scheme.primary, theme.scaffoldBackgroundColor),
        (scheme.primary, theme.extension<DeskSurfaces>()!.selection),
      ]) {
        expect(contrast(foreground, background), greaterThanOrEqualTo(4.5),
            reason: '$brightness: $foreground on $background');
      }
    }
  });

  test('appearance decodes legacy settings and survives unrelated updates', () {
    expect(LocalData.fromJson({}).appearance, Appearance.system);
    expect(LocalData.fromJson({'appearance': 'unknown'}).appearance,
        Appearance.system);
    for (final appearance in Appearance.values) {
      final changed = LocalData(appearance: appearance)
          .withSelection('app', 'product')
          .copyWith(useStoreFx: false);
      final restored = LocalData.fromJson(changed.toJson());
      expect(restored.appearance, appearance);
      expect(restored.lastAppId, 'app');
      expect(restored.useStoreFx, isFalse);
    }
  });

  testWidgets('appearance applies immediately and survives app restart',
      (tester) async {
    tester.view.physicalSize = const Size(1024, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final store = _MemoryStore();

    Future<void> start() async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          credentialsProvider.overrideWith(_NoCredentials.new),
        ],
        child: const StoreDeskApp(),
      ));
      await tester.pumpAndSettle();
    }

    ThemeMode mode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

    await start();
    expect(mode(), ThemeMode.system);
    expect(Theme.of(tester.element(find.text(_emptyApps))).brightness,
        Brightness.dark);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
        isFalse);
    await tester.tap(find.byTooltip('Expandir barra lateral'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajustes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('General'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<Appearance>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oscuro').last);
    await tester.pumpAndSettle();
    expect(mode(), ThemeMode.dark);
    expect(store.data.appearance, Appearance.dark);

    await tester.pumpWidget(const SizedBox.shrink());
    await start();
    expect(mode(), ThemeMode.dark);

    final rail = find.byType(NavigationRail);
    await tester.tap(find.byTooltip('Contraer barra lateral'));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationRail>(rail).extended, isFalse);
    await tester.tap(find.byTooltip('Expandir barra lateral'));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationRail>(rail).extended, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arranca sin claves, navega las pantallas y crea una app',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = _MemoryStore();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_NoCredentials.new),
      ],
      child: const StoreDeskApp(),
    ));
    await tester.pumpAndSettle();

    // Sin claves, el icono de Ajustes lleva el aviso.
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    // Sin app abierta, bajo el selector está la lista de apps; Cuentas ya no
    // es una sección de la barra.
    expect(find.text('Apps'), findsWidgets);
    expect(find.text('Precios'), findsNothing);
    expect(find.text('Cuentas'), findsNothing);

    // Cada pestaña muestra su pantalla; las demás quedan fuera de escena
    // (IndexedStack), así que el finder por defecto no las ve. Ajustes abre
    // en Cuentas.
    const general = 'Usar los tipos de cambio de cada tienda';
    const screens = {
      'Historial': 'Historial de cambios',
      'Ajustes': 'App Store Connect',
      'Apps': _emptyApps,
    };
    expect(find.text(_emptyApps), findsOneWidget);
    for (final MapEntry(key: label, value: marker) in screens.entries) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'pantalla $label');
      expect(find.text(marker), findsOneWidget, reason: 'pantalla $label');
      for (final other in screens.values.where((m) => m != marker)) {
        expect(find.text(other), findsNothing,
            reason: '$other no debería verse en $label');
      }
      expect(find.text(general), findsNothing, reason: 'pantalla $label');
      if (label == 'Ajustes') {
        await tester.tap(find.text('General'));
        await tester.pumpAndSettle();
        expect(find.text(general), findsOneWidget);
        expect(find.text('App Store Connect'), findsNothing);
        await tester.tap(find.text('Cuentas'));
        await tester.pumpAndSettle();
        expect(find.text('App Store Connect'), findsOneWidget);
      }
    }

    await tester.tap(find.widgetWithText(OutlinedButton, 'Nueva app'));
    await tester.pumpAndSettle();
    expect(find.text('Nueva app'), findsWidgets);
    await tester.enterText(
        find.descendant(
            of: find.widgetWithText(DeskField, 'Nombre'),
            matching: find.byType(TextField)),
        'Juego de prueba');
    await tester.enterText(
        find.descendant(
            of: find.widgetWithText(DeskField, 'Package de Android'),
            matching: find.byType(TextField)),
        'com.ejemplo.juego');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(store.saves, greaterThan(0));
    expect(store.data.apps, hasLength(1));
    expect(store.data.apps.single.name, 'Juego de prueba');
    expect(store.data.apps.single.googlePackage, 'com.ejemplo.juego');
  });
}
