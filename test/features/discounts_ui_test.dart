import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart' hide Route;
import 'package:store_desk/src/core/core_text.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/features/pricing/discount_dialog.dart';
import 'package:store_desk/src/features/pricing/discount_panel.dart';
import 'package:store_desk/src/features/pricing/pricing_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';

import '../support/fake_store.dart';

// T012 (CA-1, CA-2, CA-2b, CA-6, CA-7, CA-8, CA-9): panel y diálogo de
// descuentos, sin red.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data, {this.failSave = false});
  LocalData data;

  /// Simula un disco que no deja guardar (después de leer).
  final bool failSave;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {
    if (failSave) throw StateError('disco lleno');
    data = d;
  }
}

// Hoy en el Pacífico: 2026-12-05.
final _now = DateTime.utc(2026, 12, 5, 12);
final _today = DateTime(2026, 12, 5);
final _tomorrow = DateTime(2026, 12, 6);

const _pkg = 'com.example.puzzlegame';
const _gBase = '/androidpublisher/v3/applications/$_pkg';

const _gProduct = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'demo_supporter_pack',
    productId: 'demo_supporter_pack',
    name: 'Supporter',
    state: 'ACTIVE',
    googleSubId: 'legacy-base',
    googleSource: 'onetime');

const _gRent = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: 'rent',
    googleSource: 'onetime');

const _aProduct = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'APPROVED');

/// Same product in Google through the legacy API: no discounts there.
const _gLegacyTwin = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: 'legacy-base',
    googleSource: 'legacy');

const _gTwin = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: 'buy',
    googleSource: 'onetime');

const _app = LinkedApp(
    id: 'a1',
    name: 'Juego',
    appleAppId: '111',
    googlePackage: _pkg,
    basePrices: {'apple:iap:iap1': 2.99});

AppleScheduleEntry _entry(String iso3, String point, String? s, String? e) =>
    AppleScheduleEntry(
        iso3: iso3,
        pointId: point,
        startDate: s,
        endDate: e,
        manual: true,
        price: 0);

ProductPricingData _appleData([List<AppleScheduleEntry>? schedule]) {
  final sch = schedule ??
      [
        _entry('USA', 'p-usa-1.99', null, null),
        _entry('ESP', 'p-esp-4.99', null, null),
      ];
  return ProductPricingData(
    current: const {
      'US': CurrentPrice(1.99, 'USD',
          applePointId: 'p-usa-1.99', appleManualPointId: 'p-usa-1.99'),
      'ES': CurrentPrice(4.99, 'EUR',
          applePointId: 'p-esp-4.99', appleManualPointId: 'p-esp-4.99'),
    },
    currencies: const {'US': 'USD', 'ES': 'EUR'},
    storeFx: const {},
    appleBaseTerritory: 'USA',
    appleSchedule: sch,
    applePoints: const {
      'USA': [
        ApplePricePoint('p-usa-1.39', 1.39),
        ApplePricePoint('p-usa-1.99', 1.99),
        ApplePricePoint('p-usa-2.99', 2.99),
      ],
      'ESP': [
        ApplePricePoint('p-esp-3.49', 3.49),
        ApplePricePoint('p-esp-4.99', 4.99),
      ],
    },
  );
}

const _googleData = ProductPricingData(
  current: {'US': CurrentPrice(9.99, 'USD'), 'CA': CurrentPrice(12.5, 'CAD')},
  currencies: {},
  storeFx: {},
  googleRegionsVersion: '2025/03',
);

class _FakeAsc extends AscClient {
  _FakeAsc(super.creds,
      {super.httpClient, required this.data, this.scheduleChanged = false});
  final bool scheduleChanged;

  @override
  Future<void> ensureIapScheduleUnchanged(
      StoreProduct product, ProductPricingData reviewed) async {
    if (scheduleChanged) {
      // The real client's coded error, so it translates like in the app.
      throw ApiException.coded(
          0, const CoreText(CoreCode.appleScheduleChanged));
    }
  }

  final ProductPricingData data;
  @override
  Future<ProductPricingData> loadPricing(StoreProduct p,
          {ProgressCallback? onProgress}) async =>
      data;
}

class _FakePlay extends PlayClient {
  _FakePlay(super.creds, {super.httpClient});
  List<GoogleOffer> offers = const [];
  @override
  Future<ProductPricingData> loadPricing(String pkg, StoreProduct p) async =>
      _googleData;
  @override
  Future<List<GoogleOffer>> listOffers(String pkg, StoreProduct p) async =>
      offers;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void _bigView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

bool _enabled(WidgetTester tester, String label) {
  final b = find.ancestor(
      of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());
  return tester.widget<ButtonStyleButton>(b.first).onPressed != null;
}

/// Servidor falso por host: Apple, Google y el token de Google.
class _Net {
  _Net(
      {this.appleStatus = 200,
      this.appleBody = '{}',
      this.googleActivationStatus = 200});
  final int googleActivationStatus;
  final int appleStatus;
  final String appleBody;
  final List<http.Request> requests = [];
  late final http.Client client = MockClient((req) async {
    requests.add(req);
    if (req.url.host == 'oauth2.test') {
      return http.Response(googleToken(), 200);
    }
    if (req.url.host.contains('appstoreconnect')) {
      return http.Response(appleBody, appleStatus);
    }
    if (req.url.path.endsWith(':activate')) {
      return http.Response('{}', googleActivationStatus);
    }
    return http.Response('{}', 200);
  });
  List<http.Request> get writes => requests
      .where((r) => r.method != 'GET' && r.url.host != 'oauth2.test')
      .toList();
}

late TestKeys _keys;

AppleCredentials get _aCreds => AppleCredentials('iss', 'kid', _keys.ecPem);
GoogleCredentials get _gCreds => GoogleCredentials(
    'svc@example.invalid', _keys.rsaPem, 'https://oauth2.test/token');

class _Host extends ConsumerWidget {
  const _Host(this.current, {this.start, this.end});
  final DiscountTarget current;
  final DateTime? start;
  final DateTime? end;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
        child: ElevatedButton(
          onPressed: () => showNewDiscountDialog(context,
              app: _app,
              current: current,
              initialStart: start,
              initialEnd: end),
          child: const Text('abrir'),
        ),
      );
}

Future<_MemoryStore> _pump(
  WidgetTester tester,
  Widget child, {
  LocalData data = const LocalData(apps: [_app]),
  AscClient? asc,
  PlayClient? play,
  List<StoreProduct> products = const [],
  _MemoryStore? memory,
  DateTime Function()? clock,
  Locale locale = const Locale('es'),
}) async {
  _bigView(tester);
  final store = memory ?? _MemoryStore(data);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(store),
      discountClockProvider.overrideWithValue(clock ?? () => _now),
      ascClientProvider.overrideWithValue(asc),
      playClientProvider.overrideWithValue(play),
      productsProvider.overrideWith((ref) async => ProductsResult(products)),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: deskLocalizationsDelegates,
      home: Scaffold(body: child),
    ),
  ));
  await _settle(tester);
  return store;
}

void main() {
  setUpAll(() async => _keys = await TestKeys.generate());

  group('Panel', () {
    Future<(_MemoryStore, FakeStore)> panel(WidgetTester tester,
        {int offersStatus = 200,
        String? offersBody,
        _MemoryStore? memory}) async {
      final fake = FakeStore([
        Route('POST', '/token', googleToken()),
        Route(
            'GET',
            '$_gBase/oneTimeProducts/demo_supporter_pack/purchaseOptions/legacy-base/offers',
            offersBody ?? fixture('google/offers_list.json'),
            status: offersStatus),
        Route(
            'POST',
            '$_gBase/oneTimeProducts/demo_supporter_pack/purchaseOptions/legacy-base/offers/discount-50:deactivate',
            '{}'),
      ]);
      final play = PlayClient(_gCreds, httpClient: fake.client);
      final s = await _pump(
        tester,
        DiscountPanel(
            app: _app,
            product: _gProduct,
            data: _googleData,
            onChanged: () async {}),
        play: play,
        memory: memory,
      );
      return (s, fake);
    }

    testWidgets(
        'lista la oferta ACTIVE de Google y deshabilita Nuevo descuento con el motivo',
        (tester) async {
      await panel(tester);
      expect(find.text('Activo'), findsOneWidget);
      expect(find.text('−50 %'), findsOneWidget);
      expect(find.text('Borrador'), findsOneWidget); // la oferta «test»
      expect(find.textContaining('creado en la consola'), findsNWidgets(2));
      expect(find.textContaining('hora del Pacífico'), findsWidgets);
      expect(find.text('Retirar'), findsNWidgets(2));
      expect(_enabled(tester, 'Nuevo descuento'), isFalse);
      expect(find.textContaining('Ya hay un descuento programado o activo'),
          findsOneWidget);
    });

    testWidgets(
        'un error al leer las ofertas se ve con el mensaje de la tienda',
        (tester) async {
      await panel(tester,
          offersStatus: 401, offersBody: fixture('google/unauthorized.json'));
      expect(
          find.textContaining(
              'Request had invalid authentication credentials.'),
          findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(_enabled(tester, 'Nuevo descuento'), isFalse);
    });

    testWidgets('Retirar pide confirmación y cancelar no envía nada',
        (tester) async {
      final (_, fake) = await panel(tester);
      await tester.tap(find.text('Retirar').first);
      await _settle(tester);
      expect(
          find.text('¿Retirar el descuento en Google Play?'), findsOneWidget);
      expect(find.textContaining('Se desactiva la oferta discount-50'),
          findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await _settle(tester);
      expect(
          fake.requests
              .where((r) => r.method != 'GET' && r.url.path != '/token'),
          isEmpty);

      await tester.tap(find.text('Retirar').first);
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Retirar'));
      await _settle(tester);
      expect(
          fake.requests
              .where((r) => r.url.path.endsWith('discount-50:deactivate')),
          hasLength(1));
      expect(find.textContaining('Google Play: hecho'), findsOneWidget);
    });

    testWidgets(
        'si no se puede guardar el historial, Retirar enseña igualmente el resultado y el aviso',
        (tester) async {
      final (_, fake) = await panel(tester,
          memory: _MemoryStore(const LocalData(apps: [_app]), failSave: true));
      await tester.tap(find.text('Retirar').first);
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Retirar'));
      await _settle(tester);
      expect(
          fake.requests
              .where((r) => r.url.path.endsWith('discount-50:deactivate')),
          hasLength(1));
      expect(find.text('Resultado de retirar'), findsOneWidget);
      expect(find.textContaining('Google Play: hecho'), findsOneWidget);
      expect(
          find.textContaining(
              'No se pudo guardar el historial: Bad state: disco lleno'),
          findsOneWidget);
      await tester.tap(find.text('Cerrar'));
      await _settle(tester);
      expect(find.text('Resultado de retirar'), findsNothing);
      expect(find.text('Descuentos'), findsOneWidget);
    });

    testWidgets('Retirar en Apple se cancela si el calendario cambió',
        (tester) async {
      final record = AppleDiscountRecord(
        iapId: 'iap1',
        startDate: '2026-12-10',
        endDate: '2026-12-16',
        percent: 30,
        discountedPointByIso3: const {'USA': 'p-usa-1.39'},
        normalPointByIso3: const {'USA': 'p-usa-1.99'},
        createdAt: DateTime.utc(2026, 12, 1),
      );
      final pricing = _appleData([
        _entry('USA', 'p-usa-1.99', null, record.startDate),
        _entry('USA', 'p-usa-1.39', record.startDate, record.endDate),
        _entry('USA', 'p-usa-1.99', record.endDate, null),
        _entry('ESP', 'p-esp-4.99', null, null),
      ]);
      final net = _Net();
      final s = await _pump(
        tester,
        DiscountPanel(
          app: _app,
          product: _aProduct,
          data: pricing,
          onChanged: () async {},
        ),
        asc: _FakeAsc(_aCreds,
            httpClient: net.client, data: pricing, scheduleChanged: true),
        data: LocalData(apps: const [_app], appleDiscounts: [record]),
      );
      await tester.tap(find.text('Retirar'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Retirar'));
      await _settle(tester);
      expect(net.writes, isEmpty);
      expect(
          find.textContaining('El calendario de Apple cambió'), findsOneWidget);
      expect(s.data.appleDiscounts, [record]);
    });

    testWidgets(
        'un registro de Apple sin respaldo se puede olvidar tras confirmar',
        (tester) async {
      final record = AppleDiscountRecord(
          iapId: 'iap1',
          startDate: '2026-12-10',
          endDate: '2026-12-16',
          percent: 30,
          discountedPointByIso3: const {'USA': 'p-usa-1.39'},
          normalPointByIso3: const {'USA': 'p-usa-1.99'},
          createdAt: DateTime.utc(2026, 12, 1));
      final s = await _pump(
        tester,
        DiscountPanel(
            app: _app,
            product: _aProduct,
            data: _appleData(),
            onChanged: () async {}),
        data: LocalData(apps: const [_app], appleDiscounts: [record]),
      );
      expect(find.text('Terminado'), findsOneWidget);
      expect(find.text('Olvidar'), findsOneWidget);
      await tester.tap(find.text('Olvidar'));
      await _settle(tester);
      expect(s.data.appleDiscounts, hasLength(1)); // aún no
      await tester.tap(find.widgetWithText(FilledButton, 'Olvidar'));
      await _settle(tester);
      expect(s.data.appleDiscounts, isEmpty);
      expect(find.text('Olvidar'), findsNothing);
    });
  });

  group('Diálogo Nuevo descuento (Apple)', () {
    Future<(_MemoryStore, _Net)> open(WidgetTester tester,
        {DateTime? start,
        DateTime? end,
        int status = 200,
        String body = '{}',
        bool scheduleChanged = false,
        _MemoryStore? memory,
        DateTime Function()? clock,
        List<StoreProduct> products = const [_aProduct]}) async {
      final net = _Net(appleStatus: status, appleBody: body);
      final asc = _FakeAsc(_aCreds,
          httpClient: net.client,
          data: _appleData(),
          scheduleChanged: scheduleChanged);
      final s = await _pump(
        tester,
        _Host(
            DiscountTarget(
                product: _aProduct, data: _appleData(), existing: const []),
            start: start,
            end: end),
        asc: asc,
        products: products,
        memory: memory,
        clock: clock,
      );
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      return (s, net);
    }

    testWidgets('empezar hoy da el aviso de App Store y bloquea los botones',
        (tester) async {
      await open(tester, start: _today, end: DateTime(2026, 12, 12));
      expect(
          find.text(
              'En App Store el descuento empieza como pronto mañana (hora del Pacífico).'),
          findsOneWidget);
      expect(_enabled(tester, 'Simular'), isFalse);
      expect(_enabled(tester, 'Aplicar en 1 tienda'), isFalse);
    });

    testWidgets('fin anterior al inicio se explica y mañana habilita Simular',
        (tester) async {
      await open(tester, start: _tomorrow, end: _today);
      expect(find.textContaining('El último día no puede ser anterior'),
          findsOneWidget);
      expect(_enabled(tester, 'Simular'), isFalse);
    });

    testWidgets('con mañana se habilitan los botones y se ve la tabla previa',
        (tester) async {
      await open(tester, start: _tomorrow, end: DateTime(2026, 12, 12));
      expect(_enabled(tester, 'Simular'), isTrue);
      expect(_enabled(tester, 'Aplicar en 1 tienda'), isTrue);
      expect(find.text('España'), findsOneWidget);
      expect(find.textContaining('−30'), findsWidgets);
      expect(find.textContaining('hora del Pacífico'), findsWidgets);
    });

    testWidgets('Simular muestra la petición, se puede copiar y no envía nada',
        (tester) async {
      final (_, net) =
          await open(tester, start: _tomorrow, end: DateTime(2026, 12, 12));
      await tester.tap(find.text('Simular'));
      await _settle(tester);
      expect(find.textContaining('Simulación: 1 petición en 1 tienda'),
          findsOneWidget);
      expect(
          find.textContaining(
              'POST https://api.appstoreconnect.apple.com/v1/inAppPurchasePriceSchedules'),
          findsOneWidget);
      expect(find.text('Copiar'), findsOneWidget);
      expect(net.writes, isEmpty);
    });

    testWidgets('Aplicar exige confirmación; cancelar no envía; confirmar sí',
        (tester) async {
      final (s, net) =
          await open(tester, start: _tomorrow, end: DateTime(2026, 12, 12));
      await tester.tap(find.text('Aplicar en 1 tienda'));
      await _settle(tester);
      expect(find.text('¿Aplicar el descuento en 1 tienda?'), findsOneWidget);
      expect(find.textContaining('App Store: 2 países'), findsOneWidget);
      expect(find.textContaining('06/12/2026 al 12/12/2026'), findsOneWidget);
      expect(net.writes, isEmpty);

      await tester.tap(find.text('Cancelar').last);
      await _settle(tester);
      expect(net.writes, isEmpty);

      await tester.tap(find.text('Aplicar en 1 tienda'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
      await _settle(tester);
      expect(net.writes, hasLength(1));
      expect(find.textContaining('App Store: hecho'), findsOneWidget);
      expect(s.data.history, hasLength(1));
      expect(s.data.appleDiscounts, hasLength(1));
    });

    testWidgets('un calendario de Apple modificado bloquea la creación',
        (tester) async {
      final (s, net) = await open(tester,
          start: _tomorrow, end: DateTime(2026, 12, 12), scheduleChanged: true);
      await tester.tap(find.text('Aplicar en 1 tienda'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
      await _settle(tester);
      expect(net.writes, isEmpty);
      expect(
          find.textContaining('El calendario de Apple cambió'), findsOneWidget);
      expect(s.data.appleDiscounts, isEmpty);
    });

    testWidgets('si la tienda falla se ve su mensaje y no se guarda registro',
        (tester) async {
      final (s, net) = await open(tester,
          start: _tomorrow,
          end: DateTime(2026, 12, 12),
          status: 422,
          body: jsonEncode({
            'errors': [
              {'detail': 'El punto de precio no es válido'}
            ]
          }));
      await tester.tap(find.text('Aplicar en 1 tienda'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
      await _settle(tester);
      expect(net.writes, hasLength(1));
      expect(find.textContaining('El punto de precio no es válido'),
          findsOneWidget);
      expect(find.textContaining('App Store: error'), findsOneWidget);
      expect(s.data.appleDiscounts, isEmpty);
      expect(s.data.history.single.failed, 1);
    });

    testWidgets(
        'si no se puede guardar el historial ni el registro, Aplicar enseña el resultado, los avisos y se puede cerrar',
        (tester) async {
      final (_, net) = await open(tester,
          start: _tomorrow,
          end: DateTime(2026, 12, 12),
          memory: _MemoryStore(const LocalData(apps: [_app]), failSave: true));
      await tester.tap(find.text('Aplicar en 1 tienda'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
      await _settle(tester);
      expect(net.writes, hasLength(1));
      expect(find.text('Resultado del descuento'), findsOneWidget);
      expect(find.textContaining('App Store: hecho'), findsOneWidget);
      expect(
          find.textContaining('Aviso sobre el registro local'), findsOneWidget);
      expect(
          find.textContaining(
              'No se pudo guardar el historial: Bad state: disco lleno'),
          findsOneWidget);
      await tester.tap(find.text('Cerrar'));
      await _settle(tester);
      expect(find.text('Resultado del descuento'), findsNothing);
      expect(find.text('Aplicar en 1 tienda'), findsNothing);
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets(
        'por defecto empieza mañana y acaba a los 7 días aunque haya cambio de hora local',
        (tester) async {
      // Hoy en el Pacífico: 2026-10-25, día en que España cambia de hora.
      await open(tester, clock: () => DateTime.utc(2026, 10, 25, 12));
      expect(find.text('26/10/2026'), findsOneWidget);
      expect(find.text('02/11/2026'), findsOneWidget);
    });

    testWidgets(
        'si pasa la medianoche del Pacífico antes de Aplicar no se envía nada y se ve el aviso',
        (tester) async {
      var clock = _now;
      final (_, net) = await open(tester,
          start: _tomorrow, end: DateTime(2026, 12, 12), clock: () => clock);
      clock = DateTime.utc(2026, 12, 6, 12); // ya es «mañana» en el Pacífico
      await tester.tap(find.text('Aplicar en 1 tienda'));
      await _settle(tester);
      expect(find.text('¿Aplicar el descuento en 1 tienda?'), findsNothing);
      expect(net.writes, isEmpty);
      expect(
          find.text(
              'En App Store el descuento empieza como pronto mañana (hora del Pacífico).'),
          findsOneWidget);
      expect(find.text('Simular'), findsOneWidget);
      expect(_enabled(tester, 'Cancelar'), isTrue);
    });

    testWidgets(
        'si pasa la medianoche del Pacífico durante la confirmación no se envía nada',
        (tester) async {
      var clock = _now;
      final (_, net) = await open(tester,
          start: _tomorrow, end: DateTime(2026, 12, 12), clock: () => clock);
      await tester.tap(find.text('Aplicar en 1 tienda'));
      await _settle(tester);
      expect(find.text('¿Aplicar el descuento en 1 tienda?'), findsOneWidget);
      clock = DateTime.utc(2026, 12, 6, 12);
      await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
      await _settle(tester);
      expect(net.writes, isEmpty);
      expect(
          find.text(
              'En App Store el descuento empieza como pronto mañana (hora del Pacífico).'),
          findsOneWidget);
      expect(find.text('Resultado del descuento'), findsNothing);
      expect(_enabled(tester, 'Cancelar'), isTrue);
    });

    testWidgets(
        'con varias opciones de compra en Google se elige cuál recibe el descuento',
        (tester) async {
      final net = _Net();
      final asc = _FakeAsc(_aCreds, httpClient: net.client, data: _appleData());
      final play = _FakePlay(_gCreds, httpClient: net.client);
      await _pump(
        tester,
        _Host(
            DiscountTarget(
                product: _aProduct, data: _appleData(), existing: const []),
            start: _tomorrow,
            end: DateTime(2026, 12, 12)),
        asc: asc,
        play: play,
        products: const [_aProduct, _gTwin, _gRent],
      );
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      await tester.tap(find.byType(Checkbox).last); // Google Play
      await tester.pump();
      expect(find.text('Opción de compra'), findsOneWidget);

      Future<void> simulate() async {
        await tester.tap(find.text('Simular'));
        await _settle(tester);
      }

      await simulate();
      expect(find.textContaining('/purchaseOptions/buy/'), findsWidgets);
      expect(find.textContaining('/purchaseOptions/rent/'), findsNothing);
      await tester.tap(find.text('Cerrar'));
      await _settle(tester);

      await tester.tap(find.byKey(const ValueKey('purchase-option')));
      await _settle(tester);
      await tester.tap(find.text('rent').last);
      await _settle(tester);
      await simulate();
      expect(find.textContaining('/purchaseOptions/rent/'), findsWidgets);
      expect(find.textContaining('/purchaseOptions/buy/'), findsNothing);
      await tester.tap(find.text('Cerrar'));
      await _settle(tester);

      expect(find.textContaining('opción de compra rent'), findsWidgets);
      await tester.tap(find.text('Aplicar en 2 tiendas'));
      await _settle(tester);
      expect(find.textContaining('Google Play: 2 países'), findsOneWidget);
      expect(find.textContaining('opción de compra rent'), findsWidgets);
      expect(net.writes, isEmpty);
    });

    testWidgets(
        'con la misma app en Google se ofrecen las dos tiendas y cada una informa por separado',
        (tester) async {
      final net = _Net(
          appleStatus: 422,
          appleBody: jsonEncode({
            'errors': [
              {'detail': 'Apple rechaza el calendario'}
            ]
          }));
      final asc = _FakeAsc(_aCreds, httpClient: net.client, data: _appleData());
      final play = _FakePlay(_gCreds, httpClient: net.client);
      final s = await _pump(
        tester,
        _Host(
            DiscountTarget(
                product: _aProduct, data: _appleData(), existing: const []),
            start: _tomorrow,
            end: DateTime(2026, 12, 12)),
        asc: asc,
        play: play,
        products: const [_aProduct, _gTwin],
      );
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      expect(find.text('Google Play'), findsWidgets);
      expect(_enabled(tester, 'Aplicar en 1 tienda'), isTrue);
      // Marcar Google Play.
      await tester.tap(find.byType(Checkbox).last);
      await tester.pump();
      expect(_enabled(tester, 'Aplicar en 2 tiendas'), isTrue);

      await tester.tap(find.text('Simular'));
      await _settle(tester);
      expect(find.textContaining('— App Store —'), findsOneWidget);
      expect(find.textContaining('— Google Play —'), findsOneWidget);
      expect(net.writes, isEmpty);
      await tester.tap(find.text('Cerrar'));
      await _settle(tester);

      await tester.tap(find.text('Aplicar en 2 tiendas'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
      await _settle(tester);
      expect(find.textContaining('App Store: error'), findsOneWidget);
      expect(
          find.textContaining('Apple rechaza el calendario'), findsOneWidget);
      expect(find.textContaining('Google Play: hecho'), findsOneWidget);
      expect(s.data.history, hasLength(2));
      expect(s.data.appleDiscounts, isEmpty);
    });
  });

  for (final collision in [true, false]) {
    testWidgets(
        collision
            ? 'un ID reservado durante la confirmación bloquea la creación'
            : 'un fallo de activación descarta el plan de Google',
        (tester) async {
      final net = _Net(googleActivationStatus: 409);
      final play = _FakePlay(_gCreds, httpClient: net.client);
      await _pump(
        tester,
        _Host(
          const DiscountTarget(product: _gProduct, data: _googleData),
          start: _tomorrow,
          end: DateTime(2026, 12, 12),
        ),
        play: play,
      );
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      await tester.tap(find.text('Aplicar en 1 tienda'));
      await _settle(tester);
      if (collision) {
        play.offers = const [
          GoogleOffer(
            productId: 'demo_supporter_pack',
            purchaseOptionId: 'legacy-base',
            offerId: 'sd-20261206-30',
            state: 'ACTIVE',
            isDiscount: false,
          ),
        ];
      }
      await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
      await _settle(tester);
      expect(net.writes, hasLength(collision ? 0 : 2));
      expect(
        find.textContaining(collision
            ? 'Las ofertas de Google Play cambiaron'
            : 'La oferta se creó pero no se activó'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cerrar'));
      await _settle(tester);
      expect(find.text('Aplicar en 1 tienda'), findsNothing);
      expect(find.text('abrir'), findsOneWidget);
    });
  }

  testWidgets('se puede abrir el panel de descuentos en una ficha estrecha',
      (tester) async {
    final net = _Net();
    final play = _FakePlay(_gCreds, httpClient: net.client);
    await _pump(
      tester,
      const Center(
        child: SizedBox(
          width: 217,
          height: 535,
          child: ProductPricing(app: _app, product: _gProduct),
        ),
      ),
      play: play,
    );
    final create = find.text('Nuevo descuento');
    await tester.ensureVisible(create);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(create);
    await _settle(tester);
    expect(find.text('Simular'), findsOneWidget);
    expect(net.writes, isEmpty);
  });

  testWidgets(
      'CA-7: la confirmación de Aplicar precios normales dice qué precios con fecha se conservan',
      (tester) async {
    final net = _Net();
    final asc = _FakeAsc(_aCreds,
        httpClient: net.client,
        data: _appleData([
          _entry('USA', 'p-usa-1.99', null, null),
          _entry('ESP', 'p-esp-3.49', '2026-12-10', '2026-12-16'),
          _entry('ESP', 'p-esp-4.99', null, '2026-12-10'),
        ]));
    await _pump(tester, const ProductPricing(app: _app, product: _aProduct),
        asc: asc);
    await tester.tap(find.byWidgetPredicate((w) =>
        w is Text &&
        (w.data ?? '').startsWith('Aplicar ') &&
        (w.data ?? '').endsWith(' cambios')));
    await _settle(tester);
    expect(find.textContaining('Se conservan los precios con fecha'),
        findsOneWidget);
    expect(find.textContaining('ESP'), findsWidgets);
    expect(net.writes, isEmpty);
  });

  // Spec i18n-core-messages, CA-2: messages from the core in English.
  group('English', () {
    const en = Locale('en');
    final record = AppleDiscountRecord(
      iapId: 'iap1',
      startDate: '2026-12-10',
      endDate: '2026-12-16',
      percent: 30,
      discountedPointByIso3: const {'USA': 'p-usa-1.39'},
      normalPointByIso3: const {'USA': 'p-usa-1.99'},
      createdAt: DateTime.utc(2026, 12, 1),
    );

    testWidgets('a discount changed outside Store Desk says why in English',
        (tester) async {
      // The store no longer has the discounted entries: the record is stale.
      final pricing = _appleData();
      await _pump(
        tester,
        DiscountPanel(
            app: _app,
            product: _aProduct,
            data: pricing,
            onChanged: () async {}),
        asc: _FakeAsc(_aCreds, httpClient: _Net().client, data: pricing),
        data: LocalData(apps: const [_app], appleDiscounts: [record]),
        locale: en,
      );
      expect(
          find.textContaining('No longer in App Store Connect'), findsWidgets);
      expect(find.textContaining('Ya no está'), findsNothing);
    });

    testWidgets('a failed removal reports the core error in English',
        (tester) async {
      final pricing = _appleData([
        _entry('USA', 'p-usa-1.99', null, record.startDate),
        _entry('USA', 'p-usa-1.39', record.startDate, record.endDate),
        _entry('USA', 'p-usa-1.99', record.endDate, null),
        _entry('ESP', 'p-esp-4.99', null, null),
      ]);
      final net = _Net();
      await _pump(
        tester,
        DiscountPanel(
            app: _app,
            product: _aProduct,
            data: pricing,
            onChanged: () async {}),
        asc: _FakeAsc(_aCreds,
            httpClient: net.client, data: pricing, scheduleChanged: true),
        data: LocalData(apps: const [_app], appleDiscounts: [record]),
        locale: en,
      );
      await tester.tap(find.text('Remove'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await _settle(tester);
      expect(net.writes, isEmpty);
      expect(find.textContaining('The Apple schedule changed'), findsOneWidget);
      expect(find.textContaining('El calendario de Apple'), findsNothing);
    });

    testWidgets('an unreadable offers list is explained in English',
        (tester) async {
      final fake = FakeStore([
        Route('POST', '/token', googleToken()),
        Route(
            'GET',
            '$_gBase/oneTimeProducts/demo_supporter_pack/purchaseOptions/legacy-base/offers',
            '{"oneTimeProductOffers":"not a list"}'),
      ]);
      await _pump(
        tester,
        DiscountPanel(
            app: _app,
            product: _gProduct,
            data: _googleData,
            onChanged: () async {}),
        play: PlayClient(_gCreds, httpClient: fake.client),
        locale: en,
      );
      expect(
          find.textContaining(
              'Unexpected Google Play response while reading offers: '
              'oneTimeProductOffers'),
          findsOneWidget);
      expect(find.textContaining('Respuesta inesperada'), findsNothing);
    });

    testWidgets('a store without discount support says why in English',
        (tester) async {
      final net = _Net();
      await _pump(
        tester,
        _Host(
            DiscountTarget(
                product: _aProduct, data: _appleData(), existing: const []),
            start: _tomorrow,
            end: DateTime(2026, 12, 12)),
        asc: _FakeAsc(_aCreds, httpClient: net.client, data: _appleData()),
        play: _FakePlay(_gCreds, httpClient: net.client),
        products: const [_aProduct, _gLegacyTwin],
        locale: en,
      );
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      expect(find.textContaining("Product from Google's legacy API"),
          findsOneWidget);
      expect(find.textContaining('API antigua'), findsNothing);
    });
  });
}
