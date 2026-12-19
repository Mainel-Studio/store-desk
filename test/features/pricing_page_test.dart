import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/desk_review_pieces.dart';
import 'package:store_desk/src/features/pricing/pricing_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Precios (rediseño de pantallas, fase 7): ajustes en una franja, filtros
// con su número, precio propuesto con la píldora de cambio, barra de lo
// pendiente con Simular y Aplicar, y el precio base y los cambios de cada
// producto en la lista. Nada de esto cambia el cálculo ni lo que se envía.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

const _lifetime = StoreProduct(
  store: Store.google,
  kind: ProductKind.iap,
  id: 'lifetime',
  productId: 'pro.lifetime',
  name: 'Pro de por vida',
  state: 'active',
  googleSource: 'legacy',
);

const _coins = StoreProduct(
  store: Store.google,
  kind: ProductKind.iap,
  id: 'coins',
  productId: 'coins_100',
  name: '100 monedas',
  state: 'active',
  googleSource: 'legacy',
);

final _app = LinkedApp(
    id: 'a',
    name: 'Atlas',
    googlePackage: 'com.atlas',
    basePrices: {_lifetime.key: 4.99});

/// Lectura falsa: EE. UU. ya está en el precio base (no cambia), España
/// cambia, Jordania no tiene cambio de la tienda (va con el de respaldo) y
/// Perú usa una moneda sin tipo de cambio.
class _Reader extends PricingReader {
  const _Reader();

  @override
  bool canRead(Store store) => true;

  @override
  Future<ProductPricingData> loadPricing(LinkedApp app, StoreProduct product,
      {ProgressCallback? onProgress}) async {
    const markets = [
      ('US', 'USD', 4.99, 1.0),
      ('ES', 'EUR', 9.99, 0.92),
      ('JO', 'JOD', 0.70, null),
      ('PE', 'XTS', 10.0, null),
    ];
    return ProductPricingData(
      current: {
        for (final (iso2, currency, amount, _) in markets)
          iso2: CurrentPrice(amount, currency),
      },
      currencies: {for (final (iso2, code, _, _) in markets) iso2: code},
      storeFx: {
        for (final (iso2, _, _, fx) in markets)
          if (fx != null) iso2: fx,
      },
      googleRaw: {
        'sku': product.id,
        'prices': {
          for (final (iso2, code, amount, _) in markets)
            iso2: {
              'currency': code,
              'priceMicros': (amount * 1000000).round().toString(),
            },
        },
      },
    );
  }
}

late _MemoryStore _local;

Future<void> _open(WidgetTester tester,
    {Size size = const Size(1400, 1000), bool mobile = false}) async {
  if (mobile) {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _local = _MemoryStore(LocalData(apps: [_app]));
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_local),
      ascClientProvider.overrideWithValue(null),
      playClientProvider.overrideWithValue(null),
      pricingReaderProvider.overrideWith((ref, store) => const _Reader()),
      productsProvider.overrideWith(
          (ref) async => const ProductsResult([_lifetime, _coins])),
      selectedAppIdProvider.overrideWith(() => ValueState('a')),
      selectedProductKeyProvider.overrideWith(() => ValueState(_lifetime.key)),
    ],
    child: MaterialApp(
      locale: const Locale('es'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: deskLocalizationsDelegates,
      home: Scaffold(body: PricingPage(app: _app)),
    ),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Filas de la tabla que se ven: una casilla por fila.
int _rows(WidgetTester tester) => find
    .descendant(
        of: find.byType(ProductPricing), matching: find.byType(Checkbox))
    .evaluate()
    .length;

String _chip(WidgetTester tester, String key) {
  final chip = tester.widget<ChoiceChip>(find.byKey(ValueKey(key)));
  return (chip.label as Text).data!;
}

bool _enabled(WidgetTester tester, String key) =>
    tester.widget<ButtonStyleButton>(find.byKey(ValueKey(key))).enabled;

void main() {
  testWidgets('filtros con su número; empieza en «Con cambios»',
      (tester) async {
    await _open(tester);
    expect(find.text('Solo cambios'), findsNothing);
    expect(_chip(tester, 'pricing-filter-all'), 'Todos · 4');
    expect(_chip(tester, 'pricing-filter-changes'), 'Con cambios · 2');
    expect(_chip(tester, 'pricing-filter-no-rate'), 'Sin tipo de cambio · 1');
    expect(
        _chip(tester, 'pricing-filter-fallback'), 'Con cambio de respaldo · 1');
    expect(
        tester
            .widget<ChoiceChip>(
                find.byKey(const ValueKey('pricing-filter-changes')))
            .selected,
        isTrue);
    expect(_rows(tester), 2);

    await tester.tap(find.byKey(const ValueKey('pricing-filter-all')));
    await tester.pumpAndSettle();
    expect(_rows(tester), 4);
    await tester.tap(find.byKey(const ValueKey('pricing-filter-no-rate')));
    await tester.pumpAndSettle();
    expect(_rows(tester), 1);
    expect(find.text('Perú'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pricing-filter-fallback')));
    await tester.pumpAndSettle();
    expect(_rows(tester), 1);
    expect(find.text('Jordania'), findsOneWidget);
    // La búsqueda sigue mirando país y moneda.
    await tester.tap(find.byKey(const ValueKey('pricing-filter-all')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Buscar país o moneda'), 'eur');
    await tester.pumpAndSettle();
    expect(_rows(tester), 1);
    expect(find.text('España'), findsOneWidget);
  });

  testWidgets('el precio propuesto que cambia va en la píldora de cambio',
      (tester) async {
    await _open(tester);
    final pills = tester
        .widgetList<DeskStatusPill>(find.descendant(
            of: find.byType(ProductPricing),
            matching: find.byType(DeskStatusPill)))
        .toList();
    expect(pills, hasLength(2));
    expect(pills.every((p) => p.state == DeskCellState.changed), isTrue);
    // Lo que se lee sigue diciendo que es un precio nuevo.
    expect(
        find.bySemanticsLabel(RegExp(r'^Precio modificado')), findsNWidgets(2));
  });

  testWidgets('los ajustes van juntos en una franja encima de la tabla',
      (tester) async {
    await _open(tester);
    final strip = find.byKey(const ValueKey('pricing-settings'));
    expect(strip, findsOneWidget);
    for (final label in [
      'Precio base',
      'Ajuste por poder adquisitivo',
      'PPP',
      'Factor mín.',
      'Factor máx.',
    ]) {
      expect(find.descendant(of: strip, matching: find.textContaining(label)),
          findsWidgets,
          reason: label);
    }
    expect(find.descendant(of: strip, matching: find.byType(Slider)),
        findsOneWidget);
    // El precio base es el primer campo: lo usan las pruebas del teléfono.
    final base = find
        .descendant(
            of: find.byType(ProductPricing), matching: find.byType(TextField))
        .first;
    expect(tester.widget<TextField>(base).controller!.text, '4.99');
    expect(find.descendant(of: strip, matching: base), findsOneWidget);
  });

  testWidgets('barra de lo pendiente con Simular y Aplicar de siempre',
      (tester) async {
    await _open(tester);
    final bar = find.byType(DeskPendingBar);
    expect(bar, findsOneWidget);
    expect(
        find.descendant(
            of: bar,
            matching: find.textContaining(
                'Google Play: 2 territorios de Pro de por vida',
                findRichText: true)),
        findsOneWidget);
    // Precios no guarda borrador: no hay nada que descartar.
    expect(find.descendant(of: bar, matching: find.text('Descartar')),
        findsNothing);
    expect(_enabled(tester, 'pricing-simulate'), isTrue);
    expect(_enabled(tester, 'pricing-apply'), isTrue);
    // Desmarcar todos deja la barra sin nada que aplicar.
    await tester.tap(find.text('Ninguno'));
    await tester.pumpAndSettle();
    expect(_enabled(tester, 'pricing-simulate'), isFalse);
    expect(_enabled(tester, 'pricing-apply'), isFalse);
    expect(find.descendant(of: bar, matching: find.textContaining('Ningún')),
        findsOneWidget);
    await tester.tap(find.text('Todos').last);
    await tester.pumpAndSettle();
    expect(_enabled(tester, 'pricing-apply'), isTrue);

    await tester.tap(find.byKey(const ValueKey('pricing-simulate')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('Simulación'), findsWidgets);
  });

  testWidgets('Aplicar: confirmar, registro del envío e historial',
      (tester) async {
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('pricing-apply')));
    await tester.pumpAndSettle();
    // La confirmación dice qué cambia; todavía no se apunta nada.
    expect(find.textContaining('España:'), findsOneWidget);
    expect(_local.data.history, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Aplicar').last);
    // El avance sin cifras se anima sin fin: se avanza a mano.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    // Sin cuenta de Google no se envía nada: el fallo sale en el registro,
    // el intento queda en el historial y el diálogo se puede cerrar.
    expect(find.text('Aplicando cambios'), findsOneWidget);
    expect(_local.data.history, hasLength(1));
    final entry = _local.data.history.single;
    expect(entry.productKey, _lifetime.key);
    expect(entry.store, Store.google);
    expect(entry.changed, 0);
    expect(entry.failed, 2);
    final close = find.widgetWithText(TextButton, 'Cerrar');
    expect(tester.widget<TextButton>(close).onPressed, isNotNull);
    await tester.tap(close);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Aplicando cambios'), findsNothing);
  });

  testWidgets('Aplicar sin confirmar no envía ni apunta nada', (tester) async {
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('pricing-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Aplicando cambios'), findsNothing);
    expect(_local.data.history, isEmpty);
  });

  testWidgets('la lista dice el precio base y los cambios del producto abierto',
      (tester) async {
    await _open(tester);
    final tile = find.byKey(ValueKey('product-${_lifetime.key}'));
    expect(find.descendant(of: tile, matching: find.textContaining('4,99')),
        findsOneWidget);
    final changes =
        find.descendant(of: tile, matching: find.byType(DeskStatusPill));
    expect(changes, findsOneWidget);
    expect(tester.widget<DeskStatusPill>(changes).label, '2 cambios');
    // Sin abrir ni precio base guardado no se dice nada que no se sepa.
    final other = find.byKey(ValueKey('product-${_coins.key}'));
    expect(find.descendant(of: other, matching: find.byType(DeskStatusPill)),
        findsNothing);
  });

  testWidgets('a 390 px en iPhone: franja, filtros y barra sin desbordes',
      (tester) async {
    await _open(tester, size: const Size(390, 844), mobile: true);
    await tester.tap(find.byKey(ValueKey('product-${_lifetime.key}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pricing-settings')), findsOneWidget);
    expect(find.byType(DeskPendingBar), findsOneWidget);
    expect(_enabled(tester, 'pricing-apply'), isTrue);
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('pricing-filter-all')), 200,
        scrollable: find
            .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable))
            .first);
    await tester.tap(find.byKey(const ValueKey('pricing-filter-all')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
