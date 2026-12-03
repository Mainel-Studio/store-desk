import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Ajustes › Cuentas: número de vendedor y bucket de informes con «Guardar y
// comprobar», también con el teclado (CA-12).

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

http.Response _json(Object o, [int status = 200]) =>
    http.Response(jsonEncode(o), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  late _MemoryStore store;
  late List<Uri> requests;

  Future<void> open(
    WidgetTester tester, {
    http.Response Function(http.Request)? apple,
    http.Response Function(http.Request)? google,
    LocalData data = const LocalData(),
  }) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store = _MemoryStore(data);
    requests = [];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_NoCredentials.new),
        if (apple != null)
          ascClientProvider.overrideWithValue(AscClient(
              AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
              retryDelay: (_) async {}, httpClient: MockClient((r) async {
            requests.add(r.url);
            return apple(r);
          }))),
        if (google != null)
          playClientProvider.overrideWithValue(PlayClient(
              GoogleCredentials('svc@example.invalid', keys.rsaPem,
                  'https://oauth2.test/token'),
              httpClient: MockClient((r) async {
            if (r.url.host == 'oauth2.test') {
              return _json({'access_token': 'tok', 'expires_in': 3600});
            }
            requests.add(r.url);
            return google(r);
          }))),
      ],
      child: const StoreDeskApp(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Abrir cuentas de las tiendas'));
    await tester.pumpAndSettle();
  }

  /// Tab hasta el campo [key], escribe, Tab al botón y Enter.
  Future<void> typeAndCheck(WidgetTester tester, Key key, String text) async {
    final field = find.byKey(key);
    for (var i = 0; i < 40; i++) {
      final focus = FocusManager.instance.primaryFocus?.context;
      if (focus != null &&
          find
              .descendant(of: field, matching: find.byWidget(focus.widget))
              .evaluate()
              .isNotEmpty) {
        break;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.enterText(field, text);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  const vendor = ValueKey('vendor-number');
  const bucket = ValueKey('reports-bucket');

  testWidgets('vendedor: se guarda y el acceso funciona', (tester) async {
    await open(tester,
        apple: (_) => http.Response.bytes(
            GZipCodec().encode(utf8.encode('Provider\tUnits\n')), 200));
    await typeAndCheck(tester, vendor, ' 85012345 ');
    expect(store.data.appleVendorNumber, '85012345');
    expect(
        find.textContaining('Guardado. El acceso funciona.'), findsOneWidget);
    expect(requests.single.path, '/v1/salesReports');
  });

  testWidgets('vendedor sin informes en 7 días: aviso', (tester) async {
    await open(tester, apple: (_) => http.Response('', 404));
    await typeAndCheck(tester, vendor, '999');
    expect(store.data.appleVendorNumber, '999');
    expect(find.textContaining('no hay informes en los últimos 7 días'),
        findsOneWidget);
    expect(requests, hasLength(7));
  });

  testWidgets('el mensaje de la tienda se ve si falla', (tester) async {
    await open(tester,
        apple: (_) => _json({
              'errors': [
                {'status': '400', 'detail': 'Invalid vendor number'}
              ]
            }, 400));
    await typeAndCheck(tester, vendor, 'x');
    expect(find.textContaining('Invalid vendor number'), findsOneWidget);
  });

  testWidgets('bucket: admite el URI de Play Console y sin permiso avisa',
      (tester) async {
    await open(tester,
        google: (_) => _json({
              'error': {'code': 403, 'message': 'denied'}
            }, 403));
    await typeAndCheck(
        tester, bucket, 'gs://pubsite_prod_rev_42/stats/installs/');
    expect(store.data.googleReportsBucket, 'pubsite_prod_rev_42');
    expect(find.textContaining('no tiene permiso para leer informes'),
        findsOneWidget);
    expect(requests.single.host, 'storage.googleapis.com');
  });

  testWidgets('sin cuenta conectada: se guarda y lo dice', (tester) async {
    await open(tester);
    await typeAndCheck(tester, bucket, 'pubsite_prod_rev_7');
    expect(store.data.googleReportsBucket, 'pubsite_prod_rev_7');
    expect(find.textContaining('Conecta la cuenta para comprobarlo'),
        findsOneWidget);
  });

  testWidgets('vaciar el campo lo borra', (tester) async {
    await open(tester,
        data:
            const LocalData(appleVendorNumber: '85', googleReportsBucket: 'b'));
    expect(find.text('85'), findsOneWidget);
    await typeAndCheck(tester, vendor, '  ');
    expect(store.data.appleVendorNumber, isNull);
    expect(store.data.googleReportsBucket, 'b');
    expect(find.textContaining('Borrado.'), findsOneWidget);
  });
}
