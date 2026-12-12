import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/desk_locale_list.dart';
import 'package:store_desk/src/design_system/desk_review_pieces.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/l10n.dart';

// Lista de idiomas: cada uno con su nombre y su código (revisión de
// interfaz, U7).

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(
    theme: storeTheme(Brightness.light),
    localizationsDelegates: deskLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('es'),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 240, child: child),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Widget _list() => DeskLocaleList(
      items: const [
        DeskLocaleItem('es-ES', DeskCellState.same),
        DeskLocaleItem('ja', DeskCellState.changed, note: '1 cambio'),
        DeskLocaleItem('xx-YY', DeskCellState.same),
      ],
      selected: 'es-ES',
      onSelected: (_) {},
      searchHint: 'Buscar idioma',
      searchKey: const ValueKey('search'),
      itemKey: (loc) => ValueKey('row-$loc'),
    );

void main() {
  testWidgets('cada idioma con su nombre y su código', (tester) async {
    await _pump(tester, _list());
    expect(find.text('Español (España)'), findsOneWidget);
    expect(find.text('es-ES'), findsOneWidget);
    expect(find.text('Japonés'), findsOneWidget);
    // Un código sin nombre conocido se ve una sola vez.
    expect(find.text('xx-YY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('se busca por nombre o por código', (tester) async {
    await _pump(tester, _list());
    await tester.enterText(find.byKey(const ValueKey('search')), 'japo');
    await tester.pump();
    expect(find.byKey(const ValueKey('row-ja')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-es-ES')), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('search')), 'es-');
    await tester.pump();
    expect(find.byKey(const ValueKey('row-es-ES')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-ja')), findsNothing);
  });
}
