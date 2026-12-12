import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/desk_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk_core/store_desk_core.dart' show Store;

// Identidad de tienda y selector único (revisión de interfaz, fase 1).

Future<void> _pump(WidgetTester tester, Widget child,
    {Brightness brightness = Brightness.light, double width = 900}) async {
  await tester.pumpWidget(MaterialApp(
    theme: storeTheme(brightness),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Color _fill(WidgetTester tester, String key) => tester
    .widget<Material>(find
        .ancestor(
            of: find.byKey(ValueKey(key)), matching: find.byType(Material))
        .first)
    .color!;

void main() {
  testWidgets('cada tienda tiene su color y su icono, en claro y en oscuro',
      (tester) async {
    for (final b in Brightness.values) {
      late StoreIdentity apple, google;
      await _pump(tester, Builder(builder: (context) {
        apple = StoreIdentity.of(context, Store.apple);
        google = StoreIdentity.of(context, Store.google);
        return const SizedBox();
      }), brightness: b);
      expect(apple.name, 'App Store');
      expect(google.name, 'Google Play');
      expect(apple.color, isNot(google.color));
      expect(apple.icon, isNot(google.icon));
    }
  });

  testWidgets('selector: la elegida va con el color de su tienda',
      (tester) async {
    Store? picked;
    late StoreIdentity apple;
    await _pump(tester, Builder(builder: (context) {
      apple = StoreIdentity.of(context, Store.apple);
      return DeskStoreSelector(
        selected: Store.apple,
        onSelected: (s) => picked = s,
        options: const [
          DeskStoreOption(Store.apple, note: 'al día', key: ValueKey('a')),
          DeskStoreOption(Store.google,
              note: '2 pendientes', key: ValueKey('g')),
        ],
      );
    }));
    expect(find.text('App Store · al día'), findsOneWidget);
    expect(find.text('Google Play · 2 pendientes'), findsOneWidget);
    expect(_fill(tester, 'a'), apple.color);
    expect(_fill(tester, 'g'), Colors.transparent);

    // Tocar la elegida no hace nada; tocar la otra la elige.
    await tester.tap(find.byKey(const ValueKey('a')));
    expect(picked, isNull);
    await tester.tap(find.byKey(const ValueKey('g')));
    expect(picked, Store.google);
  });

  testWidgets('selector: se elige con el teclado', (tester) async {
    Store? picked;
    await _pump(
        tester,
        DeskStoreSelector(
          selected: Store.apple,
          onSelected: (s) => picked = s,
          options: const [
            DeskStoreOption(Store.apple),
            DeskStoreOption(Store.google),
          ],
        ));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(picked, Store.google);
  });

  testWidgets('selector estrecho: las tiendas pasan a otra línea sin desbordar',
      (tester) async {
    await _pump(
        tester,
        DeskStoreSelector(
          selected: Store.google,
          onSelected: (_) {},
          options: const [
            DeskStoreOption(Store.apple, note: '12 pendientes'),
            DeskStoreOption(Store.google, note: '12 pendientes'),
          ],
        ),
        width: 220);
    expect(tester.takeException(), isNull);
  });

  testWidgets('etiqueta de tienda: icono, nombre y lo que siga',
      (tester) async {
    await _pump(tester, const DeskStoreLabel(Store.apple, suffix: 'iOS'));
    expect(find.text('App Store · iOS'), findsOneWidget);
    expect(find.byIcon(Icons.apple), findsOneWidget);
  });
}
