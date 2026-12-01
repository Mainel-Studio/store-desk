import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/providers.dart';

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
    expect(find.widgetWithText(ListTile, 'Precios'), findsOneWidget);
    expect(_pricingList, findsOneWidget);

    await tester.tap(find.byTooltip('Volver a las apps'));
    await tester.pumpAndSettle();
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
    expect(find.text('Google Play: 1 apps.'), findsOneWidget);
    expect(find.text('Misma app en las dos tiendas'), findsOneWidget);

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
    await tester.tap(find.text('Separar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Separar'));
    await tester.pumpAndSettle();
    expect(store.data.apps, hasLength(2));
    expect(store.data.apps.first.googlePackage, isNull);
    expect(store.data.apps.last.googlePackage, 'com.example.orbit');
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
