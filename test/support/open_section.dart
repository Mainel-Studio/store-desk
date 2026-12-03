import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/app.dart';

/// Abre una sección de la app desde la barra lateral. Al elegir una app se
/// abre su Resumen; las pruebas de Precios o Textos pasan por aquí.
Future<void> openSection(WidgetTester tester, String label) async {
  await tester.tap(
      find.descendant(of: find.byType(SideNav), matching: find.text(label)));
  await tester.pumpAndSettle();
}
