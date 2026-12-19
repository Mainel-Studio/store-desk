// Capturas de la app de escritorio para las tiendas (Mac App Store y
// Microsoft Store). Pinta la interfaz con los datos del modo demo, sin el
// aviso de demo, y guarda cada pantalla como PNG en
// tool/store_screenshots/raw/<idioma>-<aspecto>/<nn>-<pantalla>.png.
//
//   flutter test tool/store_screenshots/capture_test.dart --update-goldens
//   python3 tool/store_screenshots/compose.py
//
// compose.py pone cada captura en una ventana de macOS o de Windows, delante
// de un fondo de escritorio, al tamaño que pide cada tienda.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/app.dart' show SideNav, StoreDeskApp;
import 'package:store_desk/src/features/demo/demo_data.dart';
import 'package:store_desk/src/providers.dart';

const _logical = Size(1280, 800);
const _ratio = 2.5;

final _demoActive = StateProvider<bool>((ref) => false);

void main() {
  for (final locale in const [Locale('en', 'US'), Locale('es', 'ES')]) {
    for (final brightness in Brightness.values) {
      final dir = '${locale.languageCode}-${brightness.name}';
      testWidgets('capturas $dir', (tester) async {
        tester.view.physicalSize = _logical * _ratio;
        tester.view.devicePixelRatio = _ratio;
        tester.platformDispatcher.localesTestValue = [locale];
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await tester.runAsync(() async {
          for (final entry in {
            'Inter': 'assets/fonts/Inter.ttf',
            'JetBrains Mono': 'assets/fonts/JetBrainsMono.ttf',
            'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
          }.entries) {
            final loader = FontLoader(entry.key)
              ..addFont(rootBundle.load(entry.value));
            await loader.load();
          }
        });

        await tester.pumpWidget(ProviderScope(overrides: [
          ...demoOverrides(),
          // Datos de la demo, pero sin la franja «Modo demo».
          // La demo desactiva «Aplicar»; en las capturas se ve activo salvo
          // en Versiones, que sin demo diría «Cuenta no conectada».
          demoControlsProvider.overrideWith(
              (ref) => (active: ref.watch(_demoActive), change: (_) {})),
          demoBannerProvider.overrideWithValue(false),
        ], child: const StoreDeskApp()));
        await _settle(tester);

        final side = find.byType(SideNav);
        Future<void> tap(Finder f) async {
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          await tester.tap(f);
          await _settle(tester);
        }

        Future<void> nav(IconData icon) =>
            tap(find.descendant(of: side, matching: find.byIcon(icon)).first);

        var n = 0;
        Future<void> shot(String name) async {
          n++;
          final file = 'raw/$dir/${n.toString().padLeft(2, '0')}-$name.png';
          await expectLater(find.byType(StoreDeskApp), matchesGoldenFile(file));
        }

        await shot('all-apps');
        await tap(find.text('Demo Notes').last);
        await shot('app-overview');
        await nav(Icons.sell_outlined);
        await tap(find.byIcon(Icons.autorenew).first);
        await tap(find.text('Demo Notes Plus Yearly').first);
        await shot('pricing');
        await nav(Icons.article_outlined);
        await shot('texts');
        await nav(Icons.photo_library_outlined);
        await shot('screenshots');
        // Sin ensureVisible: desplazaría la página y cortaría las pestañas.
        await tester.tap(find.text('en-US').first);
        await _settle(tester);
        await shot('screenshots-detail');
        ProviderScope.containerOf(tester.element(side))
            .read(_demoActive.notifier)
            .state = true;
        await nav(Icons.new_releases_outlined);
        await shot('versions');
        await nav(Icons.history);
        await shot('history');
        expect(tester.takeException(), isNull);
      });
    }
  }
}

/// Deja terminar animaciones y cargas de imágenes de disco (miniaturas de
/// capturas e iconos), que en los tests solo avanzan con tiempo real.
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  for (var i = 0; i < 3; i++) {
    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    await tester.runAsync(() async {
      for (final image in images) {
        final element = find.byWidget(image).evaluate().firstOrNull;
        if (element == null) continue;
        await precacheImage(image.image, element)
            .timeout(const Duration(milliseconds: 800), onTimeout: () {});
      }
    });
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
  }
}
