import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/desk_resizable_field.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/l10n.dart';

// Campo de texto largo con tirador: crece solo hasta que se arrastra; al
// arrastrar toma la altura elegida y con doble clic vuelve a la automática.

void main() {
  Future<void> pump(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        theme: storeTheme(Brightness.light),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: DeskResizableField(
              builder: (context, height) => TextField(
                minLines: height == null ? 1 : null,
                maxLines: height == null ? 6 : null,
                expands: height != null,
              ),
            ),
          ),
        ),
      ));

  testWidgets('arrastrar el tirador cambia la altura del campo',
      (tester) async {
    await pump(tester);
    final field = find.byType(TextField);
    final handle = find.byKey(const ValueKey('field-resize-handle'));
    final auto = tester.getSize(field).height;

    await tester.drag(handle, const Offset(0, 200));
    await tester.pumpAndSettle();
    final tall = tester.getSize(field).height;
    expect(tall, greaterThan(auto + 150));
    expect(tester.widget<TextField>(field).expands, isTrue);

    // Lo escrito se conserva al cambiar la altura.
    await tester.enterText(field, 'Texto largo');
    await tester.drag(handle, const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(tester.getSize(field).height, lessThan(tall));
    expect(find.text('Texto largo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no baja del mínimo y doble clic vuelve a la altura automática',
      (tester) async {
    await pump(tester);
    final field = find.byType(TextField);
    final handle = find.byKey(const ValueKey('field-resize-handle'));
    final auto = tester.getSize(field).height;

    await tester.drag(handle, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(tester.getSize(field).height, 56);

    await tester.tap(handle);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(tester.getSize(field).height, auto);
    expect(tester.widget<TextField>(field).expands, isFalse);
  });
}
