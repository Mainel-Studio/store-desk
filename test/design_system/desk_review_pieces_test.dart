import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/desk_review_pieces.dart';
import 'package:store_desk/src/design_system/desk_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk_core/store_desk_core.dart' show Store, VersionScope;

// Piezas comunes del rediseño (fase 0): etiqueta de alcance, filtros con
// contador, estado de casilla, barra de pendientes y grupo plegable.

Future<void> _pump(WidgetTester tester, Widget child,
    {double width = 900}) async {
  await tester.pumpWidget(MaterialApp(
    theme: storeTheme(Brightness.light),
    localizationsDelegates: deskLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('es'),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('etiqueta de alcance: versión y toda la ficha', (tester) async {
    await _pump(
        tester,
        const Wrap(children: [
          DeskScopeTag(scope: VersionScope.version, version: '2.4.0'),
          DeskScopeTag(scope: VersionScope.app),
          DeskScopeTag(scope: VersionScope.version),
        ]));
    expect(find.text('Versión 2.4.0'), findsOneWidget);
    expect(find.text('Toda la ficha'), findsOneWidget);
    expect(find.text('De la versión'), findsOneWidget);
  });

  testWidgets('filtros: etiqueta y número, uno elegido a la vez',
      (tester) async {
    String? picked;
    await _pump(
        tester,
        DeskFilterChips<String>(
          selected: 'all',
          onSelected: (v) => picked = v,
          options: const [
            DeskFilterOption('all', 'Todos', 31),
            DeskFilterOption('ch', 'Con cambios', 4),
          ],
        ));
    expect(find.text('Todos · 31'), findsOneWidget);
    final chip = tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Todos · 31'));
    expect(chip.selected, isTrue);
    await tester.tap(find.text('Con cambios · 4'));
    expect(picked, 'ch');
  });

  testWidgets('estado de casilla: texto y color según el estado',
      (tester) async {
    await _pump(
        tester,
        const Wrap(children: [
          DeskStatusPill(state: DeskCellState.same, label: '6'),
          DeskStatusPill(state: DeskCellState.changed, label: '6 → 8'),
          DeskStatusPill(state: DeskCellState.missing, label: 'Falta'),
          DeskStatusPill(state: DeskCellState.problem, label: 'Problema'),
          DeskStatusPill(state: DeskCellState.absent, label: '—'),
          DeskStatusDot(state: DeskCellState.problem),
        ]));
    final theme = storeTheme(Brightness.light);
    Color? color(String t) => tester.widget<Text>(find.text(t)).style?.color;
    expect(color('6 → 8'), theme.colorScheme.primary);
    expect(color('Problema'), theme.colorScheme.error);
    expect(color('Falta'), theme.extension<DeskStatus>()!.warning);
    expect(color('—'), theme.colorScheme.onSurfaceVariant);
    expect(find.byType(DeskStatusDot), findsOneWidget);
  });

  testWidgets('barra de pendientes: resumen y botones; null los desactiva',
      (tester) async {
    var applied = 0;
    await _pump(
        tester,
        DeskPendingBar(
          summary: '4 idiomas · 7 grupos',
          emptyText: 'Nada',
          onDiscard: null,
          onSimulate: () {},
          onApply: () => applied++,
          applyKey: const ValueKey('apply'),
        ));
    expect(find.textContaining('Pendiente de aplicar:'), findsOneWidget);
    expect(find.textContaining('4 idiomas · 7 grupos'), findsOneWidget);
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Descartar'))
            .onPressed,
        isNull);
    await tester.tap(find.byKey(const ValueKey('apply')));
    expect(applied, 1);

    // Sin nada pendiente: solo el texto vacío.
    await _pump(
        tester,
        const DeskPendingBar(
            summary: null,
            emptyText: 'Nada',
            onDiscard: null,
            onSimulate: null,
            onApply: null));
    expect(find.text('Nada'), findsOneWidget);
    expect(find.textContaining('Pendiente de aplicar:'), findsNothing);
  });

  testWidgets('barra de pendientes por tienda: cada una con su nombre',
      (tester) async {
    await _pump(
        tester,
        DeskPendingBar(
          summary: '3 idiomas',
          byStore: const {
            Store.apple: '2 idiomas, 3 campos',
            Store.google: '1 idioma, 1 campo',
          },
          emptyText: 'Nada',
          onDiscard: () {},
          onSimulate: () {},
          onApply: () {},
        ),
        width: 420);
    expect(tester.takeException(), isNull);
    expect(find.text('Pendiente de aplicar:'), findsOneWidget);
    String of(Store s) => tester
        .widget<Text>(find.byKey(ValueKey('pending-bar-store-${s.name}')))
        .textSpan!
        .toPlainText();
    expect(of(Store.apple), contains('App Store: 2 idiomas, 3 campos'));
    expect(of(Store.google), contains('Google Play: 1 idioma, 1 campo'));
    // El resumen de una sola línea no se repite.
    expect(find.textContaining('3 idiomas'), findsNothing);
    // Cada tienda con su icono.
    expect(
        find.byIcon(StoreIdentity.of(
                tester.element(find.byType(DeskPendingBar)), Store.apple)
            .icon),
        findsOneWidget);
  });

  testWidgets(
      'barra de pendientes sin borrador: sin Descartar y con sus textos',
      (tester) async {
    await _pump(
        tester,
        DeskPendingBar(
          summary: '2 territorios',
          emptyText: '',
          onDiscard: null,
          showDiscard: false,
          onSimulate: () {},
          onApply: () {},
          simulateLabel: 'Simular 2 cambios',
          applyLabel: 'Aplicar 2 cambios',
        ));
    expect(find.text('Descartar'), findsNothing);
    expect(find.text('Simular 2 cambios'), findsOneWidget);
    expect(find.text('Aplicar 2 cambios'), findsOneWidget);
  });

  testWidgets('estado de casilla con otro estilo de letra conserva su color',
      (tester) async {
    await _pump(
        tester,
        const DeskStatusPill(
            state: DeskCellState.changed,
            label: '4,49 EUR',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)));
    final style = tester.widget<Text>(find.text('4,49 EUR')).style!;
    expect(style.fontSize, 14);
    expect(style.fontWeight, FontWeight.w700);
    expect(style.color, storeTheme(Brightness.light).colorScheme.primary);
  });

  testWidgets('barra de pendientes estrecha: botones debajo, sin salirse',
      (tester) async {
    await _pump(
        tester,
        DeskPendingBar(
          summary: '4 idiomas · 7 grupos de capturas · 19 imágenes',
          emptyText: '',
          onDiscard: () {},
          onSimulate: () {},
          onApply: () {},
        ),
        width: 320);
    expect(tester.takeException(), isNull);
    for (final t in ['Descartar', 'Simular', 'Aplicar']) {
      expect(tester.getTopRight(find.text(t)).dx, lessThanOrEqualTo(320),
          reason: t);
    }
  });

  testWidgets('grupo plegable: se abre y se cierra con el título',
      (tester) async {
    await _pump(
        tester,
        const DeskCollapsibleGroup(
          title: 'iPhone 6,9"',
          trailing: [Text('6 → 8')],
          child: Text('cuerpo'),
        ));
    expect(find.text('cuerpo'), findsNothing);
    expect(find.text('6 → 8'), findsOneWidget);
    await tester.tap(find.text('iPhone 6,9"'));
    await tester.pumpAndSettle();
    expect(find.text('cuerpo'), findsOneWidget);
    await tester.tap(find.text('iPhone 6,9"'));
    await tester.pumpAndSettle();
    expect(find.text('cuerpo'), findsNothing);

    await _pump(
        tester,
        const DeskCollapsibleGroup(
            key: ValueKey('otro'),
            title: 'Abierto',
            initiallyExpanded: true,
            child: Text('dentro')));
    expect(find.text('dentro'), findsOneWidget);
  });
}
