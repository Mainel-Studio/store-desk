import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/desk_layout.dart';
import 'package:store_desk/src/design_system/store_theme.dart';

// Cabecera de página: en ventana estrecha los botones bajan bajo el título
// en vez de salirse.

Future<void> _pump(WidgetTester tester, double width) async {
  await tester.pumpWidget(MaterialApp(
    theme: storeTheme(Brightness.light),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: DeskPageHeader(
            title: 'Resumen',
            subtitle: 'Actualizado: 3 dic 10:25',
            actions: [
              TextButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.refresh),
                  label: const Text('Actualizar todas')),
              FilledButton(
                  onPressed: () {}, child: const Text('Recuperar apps')),
            ],
          ),
        ),
      ),
    ),
  ));
}

void main() {
  testWidgets('ancho: botones en la línea del título', (tester) async {
    await _pump(tester, 900);
    final title = tester.getTopLeft(find.text('Resumen')).dy;
    final button = tester.getTopLeft(find.text('Actualizar todas')).dy;
    expect(button, lessThan(tester.getBottomLeft(find.text('Resumen')).dy));
    expect(button, greaterThanOrEqualTo(title - 20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('estrecho: botones bajo el título, sin salirse', (tester) async {
    await _pump(tester, 300);
    expect(tester.takeException(), isNull);
    final subtitleBottom =
        tester.getBottomLeft(find.text('Actualizado: 3 dic 10:25')).dy;
    expect(tester.getTopLeft(find.text('Actualizar todas')).dy,
        greaterThan(subtitleBottom));
    // Ningún botón pasa del borde derecho.
    for (final t in ['Actualizar todas', 'Recuperar apps']) {
      expect(tester.getTopRight(find.text(t)).dx, lessThanOrEqualTo(300),
          reason: t);
    }
  });
}
