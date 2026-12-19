import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/desk_review_pieces.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/history/history_page.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Historial (rediseño de pantallas, fase 8): por día, filtros por tipo con
// su número, «Solo con fallos», búsqueda y el resultado con su color. El
// detalle de cada entrada se sigue abriendo igual.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

final _now = DateTime(2026, 12, 10, 20, 0);

HistoryEntry _entry(String name, DateTime date,
        {String? kind,
        int changed = 1,
        int failed = 0,
        Store store = Store.apple,
        List<Map<String, dynamic>> details = const []}) =>
    HistoryEntry(
      date: date,
      appId: 'a',
      productKey: 'p',
      productName: name,
      store: store,
      changed: changed,
      failed: failed,
      details: details,
      kind: kind,
    );

final _history = [
  _entry('Atlas · capturas', DateTime(2026, 12, 10, 18, 2),
      kind: 'screenshots',
      details: [
        {
          'store': 'apple',
          'locale': 'ca',
          'slot': 'IPHONE',
          'before': 6,
          'after': 8,
          'ok': true
        }
      ]),
  _entry('Atlas · capturas', DateTime(2026, 12, 10, 18, 1),
      kind: 'screenshots', changed: 0, failed: 1, store: Store.google),
  _entry('Mosaico · textos', DateTime(2026, 12, 10, 11, 15), kind: 'texts'),
  _entry('Atlas · Pro anual', DateTime(2026, 12, 9, 19, 31),
      changed: 171,
      failed: 2,
      store: Store.google,
      details: [
        {'iso2': 'ES', 'from': 4.99, 'to': 4.49, 'currency': 'EUR', 'ok': true},
        {'iso2': 'JO', 'ok': false, 'error': 'Precio fuera de rango'},
      ]),
  _entry('Mosaico · Oferta de invierno', DateTime(2026, 11, 30, 9, 5),
      details: [
        {'type': 'discount', 'percent': 30, 'ok': true}
      ]),
];

Future<void> _open(WidgetTester tester,
    {Size size = const Size(1280, 1000), bool mobile = false}) async {
  if (mobile) {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider
          .overrideWithValue(_MemoryStore(LocalData(history: _history))),
      overviewClockProvider.overrideWithValue(() => _now),
    ],
    child: MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: const Locale('es'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: deskLocalizationsDelegates,
      home: const Scaffold(body: HistoryPage()),
    ),
  ));
  await tester.pumpAndSettle();
}

Finder _entries() => find.byWidgetPredicate((w) =>
    w.key is ValueKey<String> &&
    (w.key! as ValueKey<String>).value.startsWith('history-entry-'));

String _chip(WidgetTester tester, String key) {
  final w = tester.widget(find.byKey(ValueKey(key)));
  final label = switch (w) {
    ChoiceChip(:final label) => label,
    FilterChip(:final label) => label,
    _ => throw StateError('$w'),
  };
  return (label as Text).data!;
}

void main() {
  testWidgets('por día: Hoy, Ayer y la fecha', (tester) async {
    await _open(tester);
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Ayer'), findsOneWidget);
    expect(find.text('30 nov 2026'), findsOneWidget);
    final today = tester.getTopLeft(find.text('Hoy')).dy;
    final yesterday = tester.getTopLeft(find.text('Ayer')).dy;
    final older = tester.getTopLeft(find.text('30 nov 2026')).dy;
    expect(today, lessThan(yesterday));
    expect(yesterday, lessThan(older));
    expect(_entries(), findsNWidgets(5));
  });

  testWidgets('filtros por tipo con su número', (tester) async {
    await _open(tester);
    expect(_chip(tester, 'history-filter-all'), 'Todo · 5');
    expect(_chip(tester, 'history-filter-prices'), 'Precios · 1');
    expect(_chip(tester, 'history-filter-discounts'), 'Descuentos · 1');
    expect(_chip(tester, 'history-filter-texts'), 'Textos · 1');
    expect(_chip(tester, 'history-filter-screenshots'), 'Capturas · 2');
    // Un tipo sin entradas no sale.
    expect(find.byKey(const ValueKey('history-filter-versions')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('history-filter-screenshots')));
    await tester.pumpAndSettle();
    expect(_entries(), findsNWidgets(2));
    expect(find.text('Ayer'), findsNothing);
  });

  testWidgets('«Solo con fallos» con su número', (tester) async {
    await _open(tester);
    expect(_chip(tester, 'history-only-failed'), 'Solo con fallos · 2');
    await tester.tap(find.byKey(const ValueKey('history-only-failed')));
    await tester.pumpAndSettle();
    expect(_entries(), findsNWidgets(2));
    expect(find.text('Atlas · Pro anual'), findsOneWidget);
  });

  testWidgets('la búsqueda mira la app y el detalle', (tester) async {
    await _open(tester);
    await tester.enterText(
        find.byKey(const ValueKey('history-search')), 'mosaico');
    await tester.pumpAndSettle();
    expect(_entries(), findsNWidgets(2));
    await tester.enterText(
        find.byKey(const ValueKey('history-search')), 'fuera de rango');
    await tester.pumpAndSettle();
    expect(_entries(), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('history-search')), 'nada así');
    await tester.pumpAndSettle();
    expect(_entries(), findsNothing);
    expect(find.text('Ningún envío coincide con el filtro.'), findsOneWidget);
  });

  testWidgets('resultado con su color y el detalle se sigue abriendo',
      (tester) async {
    await _open(tester);
    DeskStatusPill pill(String label) => tester.widget<DeskStatusPill>(
        find.byWidgetPredicate((w) => w is DeskStatusPill && w.label == label));
    expect(pill('Parcial').state, DeskCellState.missing);
    expect(pill('Falló').state, DeskCellState.problem);
    expect(find.text('Aplicado'), findsNWidgets(3));
    expect(find.text('Precio fuera de rango'), findsNothing);
    await tester.tap(find.text('Atlas · Pro anual'));
    await tester.pumpAndSettle();
    expect(find.text('Precio fuera de rango'), findsOneWidget);
  });

  testWidgets('nombre, resultado y hora alineados en todas las filas',
      (tester) async {
    await _open(tester);
    double left(String text) => tester.getTopLeft(find.text(text).first).dx;
    // Tipos de distinto largo («Capturas», «Textos», «Precios»…): el
    // nombre empieza en el mismo sitio.
    final names = [
      'Atlas · capturas',
      'Mosaico · textos',
      'Atlas · Pro anual',
      'Mosaico · Oferta de invierno',
    ].map(left).toSet();
    expect(names, hasLength(1));
    // El resultado también, con o sin fondo.
    final outcomes = {
      for (final e in find.byType(DeskStatusDot).evaluate())
        tester.getTopLeft(find.byWidget(e.widget)).dx
    };
    expect(outcomes, hasLength(1));
    // La hora empieza donde empieza el texto del tipo.
    final kind = tester.getTopLeft(find.text('Textos').last).dx;
    final time = tester
        .getTopLeft(find.textContaining(RegExp(r'^\d{1,2}:\d{2}')).first)
        .dx;
    expect(time, kind);
  });

  testWidgets('a 390 px en iPhone sin desbordes', (tester) async {
    await _open(tester, size: const Size(390, 844), mobile: true);
    expect(find.text('Hoy'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('history-only-failed')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
