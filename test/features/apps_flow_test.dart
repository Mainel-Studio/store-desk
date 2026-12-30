import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/open_section.dart';
import 'help_page_test.dart' show helpTopicsOverride;

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

/// Las dos tiendas "conectadas" sin tocar el llavero ni la red: las listas
/// y los productos se sustituyen abajo.
class _Connected extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials(
      apple: AppleCredentials('i', 'k', 'pem'),
      google: GoogleCredentials('svc@x', 'pem', 'https://oauth2.test/token'));
}

const _pulse = LinkedApp(
    id: 'a',
    name: 'Orbit Notes',
    appleAppId: '111',
    bundleId: 'com.example.orbit',
    basePrices: {'apple:iap:iap1': 2.99});

const _coins = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'APPROVED');

Future<_MemoryStore> _open(WidgetTester tester, LocalData data,
    {Future<List<GoogleApp>> Function()? google}) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = _MemoryStore(data);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(store),
      helpTopicsOverride,
      credentialsProvider.overrideWith(_Connected.new),
      productsProvider
          .overrideWith((ref) async => const ProductsResult([_coins])),
      appleAppsProvider.overrideWith((ref) async => const [
            AppleApp('111', 'Orbit Notes', 'com.example.orbit'),
            AppleApp('222', 'Pixel Garden', 'com.example.pixel'),
          ]),
      googleAppsProvider.overrideWith((ref) =>
          google?.call() ??
          Future.value(const [GoogleApp('com.example.orbit', 'Orbit Notes')])),
    ],
    child: const StoreDeskApp(),
  ));
  await tester.pumpAndSettle();
  return store;
}

/// La lista de Precios, con sus grupos colapsados: basta su cabecera.
final _pricingList = find.byKey(const ValueKey('group-iap'));

void main() {
  testWidgets('CA-11: lista → ficha → Precios muestra los productos de la app',
      (tester) async {
    await _open(tester, const LocalData(apps: [_pulse]));
    expect(find.text('Orbit Notes'), findsOneWidget);

    await tester.tap(find.text('Orbit Notes'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Volver a las apps'), findsOneWidget);
    // La opción de la app aparece en la barra lateral, bajo el selector.
    expect(
        find.descendant(
            of: find.byType(SideNav), matching: find.text('Precios')),
        findsOneWidget);
    expect(find.text('Apps'), findsNothing);
    // Se abre el Resumen, primera entrada, por encima de Precios (CA-1 del
    // Resumen).
    expect(_pricingList, findsNothing);
    final nav = find.byType(SideNav);
    expect(tester.widget<SideNav>(nav).items.first.label, 'Resumen');
    expect(tester.widget<SideNav>(nav).selectedIndex, 0);
    await openSection(tester, 'Precios');
    expect(_pricingList, findsOneWidget);

    // Volver deja «Todas las apps» donde estaba: su Resumen.
    await tester.tap(find.byTooltip('Volver a las apps'));
    await tester.pumpAndSettle();
    expect(find.text('Precios'), findsNothing);
    expect(find.text('Actualizar todas'), findsOneWidget);
    await openSection(tester, 'Apps');
    expect(find.text('Recuperar apps'), findsOneWidget);
  });

  testWidgets('el estado de conexión de la barra abre Ajustes › Cuentas',
      (tester) async {
    await _open(tester, const LocalData(apps: [_pulse], lastAppId: 'a'));
    await tester.tap(find.byTooltip('Abrir cuentas de las tiendas'));
    await tester.pumpAndSettle();
    expect(find.text('App Store Connect'), findsOneWidget);
    expect(_pricingList, findsNothing);

    await tester.tap(find.text('Precios'));
    await tester.pumpAndSettle();
    expect(_pricingList, findsOneWidget);
  });

  testWidgets('Ajustes está al pie, bajo la conexión, y fuera de la lista',
      (tester) async {
    await _open(tester, const LocalData(apps: [_pulse], lastAppId: 'a'));
    final rail = find.byType(SideNav);
    final items = tester.widget<SideNav>(rail).items;
    expect(items, hasLength(7),
        reason: 'las seis opciones de la app y el Historial');
    // Textos, Capturas e imágenes y Páginas van juntas bajo «Ficha».
    expect([for (final i in items) i.group],
        [null, null, 'Ficha', 'Ficha', 'Ficha', null, null]);
    expect(find.descendant(of: rail, matching: find.text('Ficha')),
        findsOneWidget);
    final status = tester.getBottomLeft(
        find.descendant(of: rail, matching: find.text('Google Play')));
    final settings = tester.getTopLeft(find.text('Ajustes'));
    expect(settings.dy, greaterThan(status.dy));

    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    // Abre en General, la primera sección.
    expect(find.text('Apariencia'), findsOneWidget);
    expect(find.text('App Store Connect'), findsNothing);
    expect(tester.widget<SideNav>(rail).selectedIndex, isNull);
  });

  testWidgets('el estado de conexión de las tiendas abre Ajustes en Cuentas',
      (tester) async {
    await _open(tester, const LocalData(apps: [_pulse], lastAppId: 'a'));
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('Google Play')));
    await tester.pumpAndSettle();
    expect(find.text('App Store Connect'), findsOneWidget);
    // Y el botón Ajustes (el de la barra, el primero) no la cambia: la
    // sección elegida se conserva.
    await tester.tap(find.text('Ajustes').first);
    await tester.pumpAndSettle();
    expect(find.text('App Store Connect'), findsOneWidget);
  });

  testWidgets('Store Desk › Settings… del menú de macOS abre Ajustes',
      (tester) async {
    await _open(tester, const LocalData(apps: [_pulse], lastAppId: 'a'));
    await openSection(tester, 'Precios');
    expect(_pricingList, findsOneWidget);

    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'store_desk/menu',
        const StandardMethodCodec()
            .encodeMethodCall(const MethodCall('openSettings')),
        (_) {});
    await tester.pumpAndSettle();
    expect(find.text('Apariencia'), findsOneWidget);
    expect(_pricingList, findsNothing);
  });

  testWidgets('Ayuda se abre desde la barra lateral y desde el menú de macOS',
      (tester) async {
    await _open(tester, const LocalData(apps: [_pulse], lastAppId: 'a'));
    final topic = find.byKey(const ValueKey('help-topic-start'));
    expect(topic, findsNothing);

    await tester.tap(find.byKey(const ValueKey('nav-help')));
    await tester.pumpAndSettle();
    expect(topic, findsOneWidget);

    // Vuelve a la app y abre la ayuda con Ayuda › Ayuda de Store Desk (⌘?).
    await openSection(tester, 'Precios');
    expect(topic, findsNothing);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'store_desk/menu',
        const StandardMethodCodec()
            .encodeMethodCall(const MethodCall('openHelp')),
        (_) {});
    await tester.pumpAndSettle();
    expect(topic, findsOneWidget);
  });

  testWidgets(
      'Acerca de es una pantalla propia: se abre desde la barra lateral y '
      'desde Store Desk › About del menú de macOS, con la versión del bundle',
      (tester) async {
    await _open(tester, const LocalData(apps: [_pulse], lastAppId: 'a'));

    await tester.tap(find.byKey(const ValueKey('nav-about')));
    await tester.pumpAndSettle();
    expect(find.text('Cómo contribuir'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);

    Future<void> about() =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            'store_desk/menu',
            const StandardMethodCodec().encodeMethodCall(const MethodCall(
                'openAbout', {'version': '1.0.2', 'build': '7'})),
            (_) {});
    // Del menú, aunque se esté en otra pantalla.
    await tester.tap(find.byKey(const ValueKey('nav-help')));
    await tester.pumpAndSettle();
    await about();
    await tester.pumpAndSettle();
    expect(find.text('Versión 1.0.2 (7)'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    // Pedirlo otra vez no abre una segunda.
    await about();
    await tester.pumpAndSettle();
    expect(find.text('Versión 1.0.2 (7)'), findsOneWidget);
  });

  testWidgets('el selector de la barra lateral abre una app y vuelve a todas',
      (tester) async {
    const tiles = LinkedApp(id: 'b', name: 'Demo Tiles', appleAppId: '222');
    final store = await _open(
        tester, const LocalData(apps: [_pulse, tiles], lastAppId: 'a'));
    expect(find.text('Conectada'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Cambiar de app'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo Tiles').last);
    await tester.pumpAndSettle();
    expect(store.data.lastAppId, 'b');
    expect(find.byTooltip('Volver a las apps'), findsOneWidget);

    await tester.tap(find.byTooltip('Cambiar de app'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todas las apps').last);
    await tester.pumpAndSettle();
    // «Todas las apps» abre su Resumen; la lista queda en Apps.
    expect(find.text('Actualizar todas'), findsOneWidget);
    expect(store.data.lastAppId, isNull);
    await openSection(tester, 'Apps');
    expect(find.text('Recuperar apps'), findsOneWidget);
  });

  testWidgets('CA-15: al abrir vuelve a la app recordada', (tester) async {
    await _open(tester, const LocalData(apps: [_pulse], lastAppId: 'a'));
    expect(find.byTooltip('Volver a las apps'), findsOneWidget);
  });

  testWidgets('CA-12: sin apps y con tiendas, invita a recuperar',
      (tester) async {
    await _open(tester, const LocalData());
    expect(
        find.text('Sin apps todavía. Pulsa «Recuperar apps» para traerlas de '
            'las tiendas.'),
        findsOneWidget);
  });

  testWidgets('CA-1/2/4: recuperar, aceptar la unión y añadir solo lo marcado',
      (tester) async {
    final store = await _open(tester, const LocalData());
    await tester.tap(find.text('Recuperar apps'));
    await tester.pumpAndSettle();

    expect(find.text('App Store: 2 apps.'), findsOneWidget);
    expect(find.text('Google Play: 1 app.'), findsOneWidget);
    expect(find.text('Misma app en varias tiendas'), findsOneWidget);

    await tester.tap(find.widgetWithText(CheckboxListTile, 'Orbit Notes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir (1)'));
    await tester.pumpAndSettle();

    expect(store.data.apps, hasLength(1));
    final a = store.data.apps.single;
    expect((a.appleAppId, a.googlePackage), ('111', 'com.example.orbit'));
    expect(find.text('Pixel Garden'), findsNothing);
  });

  testWidgets('CA-9: Google sin acceso muestra el motivo y lo de Apple',
      (tester) async {
    await _open(tester, const LocalData(),
        google: () async => throw ApiException(403, 'API disabled'));
    await tester.tap(find.text('Recuperar apps'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Google Play: no se pudo recuperar la lista.'),
        findsOneWidget);
    expect(find.textContaining('API disabled'), findsOneWidget);
    expect(find.text('App Store: 2 apps.'), findsOneWidget);
    expect(
        find.widgetWithText(CheckboxListTile, 'Pixel Garden'), findsOneWidget);
    expect(find.text('Añadir paquete a mano'), findsOneWidget);
  });

  testWidgets('CA-8: separar desde la ficha deja dos apps', (tester) async {
    const both = LinkedApp(
        id: 'a',
        name: 'Orbit Notes',
        appleAppId: '111',
        bundleId: 'com.example.orbit',
        googlePackage: 'com.example.orbit');
    final store =
        await _open(tester, const LocalData(apps: [both], lastAppId: 'a'));
    await tester.tap(find.byTooltip('Acciones de la app'));
    await tester.pumpAndSettle();
    expect(find.text('Separar App Store…'), findsOneWidget);
    await tester.tap(find.text('Separar Google Play…'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Separar'));
    await tester.pumpAndSettle();
    expect(store.data.apps, hasLength(2));
    expect(store.data.apps.first.googlePackage, isNull);
    expect(store.data.apps.last.googlePackage, 'com.example.orbit');
  });

  testWidgets(
      'unir funciona entre cualquier tienda, aunque el nombre no '
      'coincida', (tester) async {
    const apple = LinkedApp(
        id: 'a', name: 'Store Desk', appleAppId: '111', bundleId: 'b');
    const ms =
        LinkedApp(id: 'm', name: 'Store Desk: ASO', microsoftStoreId: '9N1');
    final store =
        await _open(tester, const LocalData(apps: [apple, ms], lastAppId: 'a'));
    await tester.tap(find.byTooltip('Acciones de la app'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unir con una app de otra tienda…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Store Desk: ASO'));
    await tester.pumpAndSettle();
    expect(store.data.apps, hasLength(1));
    expect(store.data.apps.single.appleAppId, '111');
    expect(store.data.apps.single.microsoftStoreId, '9N1');
  });

  testWidgets('CA-13: quitar pide confirmación y vuelve a la lista',
      (tester) async {
    final store =
        await _open(tester, const LocalData(apps: [_pulse], lastAppId: 'a'));
    await tester.tap(find.byTooltip('Acciones de la app'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitar de Store Desk'));
    await tester.pumpAndSettle();
    expect(store.data.apps, hasLength(1), reason: 'aún sin confirmar');
    await tester.tap(find.widgetWithText(FilledButton, 'Quitar'));
    await tester.pumpAndSettle();
    expect(store.data.apps, isEmpty);
    expect(find.text('Recuperar apps'), findsOneWidget);
  });

  testWidgets('CA-10: datos guardados antes del cambio salen en la lista',
      (tester) async {
    // JSON tal como lo guardaba la versión anterior (fase 4).
    final legacy = LocalData.fromJson({
      'version': 1,
      'apps': [
        {
          'id': 'a',
          'name': 'Orbit Notes',
          'appleAppId': '111',
          'bundleId': 'com.example.orbit',
          'googlePackage': 'com.example.orbit',
          'settings': {'intensity': 42},
          'basePrices': {'apple:iap:iap1': 2.99, 'google:iap:c:buy': 3.49},
        },
        {'id': 'b', 'name': 'Pixel Garden', 'appleAppId': '222'},
      ],
    });
    final store = await _open(tester, legacy);
    expect(find.text('Orbit Notes'), findsOneWidget);
    expect(find.text('Pixel Garden'), findsOneWidget);
    final a = store.data.apps.first;
    expect(a.settings.intensity, 42);
    expect(a.basePrices, {'apple:iap:iap1': 2.99, 'google:iap:c:buy': 3.49});
  });
}
