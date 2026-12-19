// Capturas de la app en iPhone y iPad para el App Store. Como
// capture_test.dart, pero con la plataforma iOS, el tamaño de cada
// dispositivo y su zona segura (barra de estado e indicador de inicio):
//
//   flutter test tool/store_screenshots/mobile_capture_test.dart --update-goldens
//   python3 tool/store_screenshots/compose_mobile.py
//
// Salida: tool/store_screenshots/raw-mobile/<dispositivo>-<idioma>-<aspecto>/.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart' show StoreDeskApp;
import 'package:store_desk/src/features/demo/demo_data.dart';
import 'package:store_desk/src/providers.dart';

/// iPhone 6,9" (1320x2868) e iPad 13" (2064x2752), en puntos y escala.
const _devices = {
  'iphone': (size: Size(440, 956), ratio: 3.0, top: 62.0, bottom: 34.0),
  'ipad': (size: Size(1032, 1376), ratio: 2.0, top: 24.0, bottom: 20.0),
};

final _demoActive = StateProvider<bool>((ref) => false);

void main() {
  for (final device in _devices.entries) {
    for (final locale in const [Locale('en', 'US'), Locale('es', 'ES')]) {
      for (final brightness in Brightness.values) {
        final dir = '${device.key}-${locale.languageCode}-${brightness.name}';
        testWidgets('capturas $dir', (tester) async {
          final d = device.value;
          final phone = device.key == 'iphone';
          debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
          tester.view.physicalSize = d.size * d.ratio;
          tester.view.devicePixelRatio = d.ratio;
          tester.view.padding =
              FakeViewPadding(top: d.top * d.ratio, bottom: d.bottom * d.ratio);
          tester.view.viewPadding = tester.view.padding;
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
            demoControlsProvider.overrideWith(
                (ref) => (active: ref.watch(_demoActive), change: (_) {})),
            demoBannerProvider.overrideWithValue(false),
          ], child: const StoreDeskApp()));
          await _settle(tester);

          Future<void> tap(Finder f) async {
            await tester.ensureVisible(f);
            await tester.pumpAndSettle();
            await tester.tap(f);
            await _settle(tester);
          }

          Future<void> nav(IconData icon) async {
            if (phone) await tap(find.byIcon(Icons.menu).first);
            await tap(find.byIcon(icon).last);
          }

          var n = 0;
          Future<void> shot(String name) async {
            n++;
            final file = 'raw-mobile/$dir/${n.toString().padLeft(2, '0')}'
                '-$name.png';
            await expectLater(
                find.byType(StoreDeskApp), matchesGoldenFile(file));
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
          tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
          ProviderScope.containerOf(tester.element(find.byType(StoreDeskApp)))
              .read(_demoActive.notifier)
              .state = true;
          await nav(Icons.new_releases_outlined);
          await shot('versions');
          await nav(Icons.history);
          await shot('history');
          debugDefaultTargetPlatformOverride = null;
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}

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
