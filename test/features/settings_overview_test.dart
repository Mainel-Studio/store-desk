import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Ajustes › Cuentas: número de vendedor y bucket de informes con «Guardar y
// comprobar», también con el teclado (CA-12).

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  bool failSaves = false;
  int saves = 0;
  Completer<void>? gate;
  @override
  Future<LocalData> load() async {
    await gate?.future;
    return data;
  }

  @override
  Future<void> save(LocalData d) async {
    saves++;
    if (failSaves) throw const FileSystemException('disco lleno');
    data = d;
  }
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

class _FailingDelete extends CredentialsNotifier {
  @override
  Future<Credentials> build() async =>
      Credentials(apple: AppleCredentials('issuer', 'key', 'test private key'));

  @override
  Future<void> clearApple() async =>
      throw PlatformException(code: 'keychain_delete_failed');
}

class _PartialAppleCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials(hasAppleStored: true);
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
    CredentialsNotifier Function()? credentials,
  }) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store = _MemoryStore(data);
    requests = [];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(credentials ?? _NoCredentials.new),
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

  testWidgets('credential deletion errors are shown', (tester) async {
    await open(tester, credentials: _FailingDelete.new);
    await tester.tap(find.text('Quitar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-remove-account')));
    await tester.pumpAndSettle();
    expect(find.textContaining('keychain_delete_failed'), findsOneWidget);
  });

  testWidgets('quitar una cuenta pide confirmación y se puede cancelar',
      (tester) async {
    await open(tester, credentials: _FailingDelete.new);
    await tester.tap(find.text('Quitar').first);
    await tester.pumpAndSettle();
    expect(
        find.text('¿Quitar la cuenta de App Store Connect?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    // Cancelar no llega a borrar: no hay error del llavero.
    expect(find.textContaining('keychain_delete_failed'), findsNothing);
  });

  testWidgets('partially stored Apple credentials can be removed',
      (tester) async {
    await open(tester, credentials: _PartialAppleCredentials.new);
    expect(find.text('Quitar'), findsOneWidget);
  });

  bool focusIn(Finder f) {
    final focus = FocusManager.instance.primaryFocus?.context;
    return focus != null &&
        find
            .descendant(of: f, matching: find.byWidget(focus.widget))
            .evaluate()
            .isNotEmpty;
  }

  /// Llega a [field] solo con Tab (falla si no se puede).
  Future<void> tabTo(WidgetTester tester, Finder field) async {
    for (var i = 0; i < 60 && !focusIn(field); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(focusIn(field), isTrue, reason: 'no se alcanza con Tab');
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  /// Tab hasta el campo [key], escribe, Tab al botón y Enter (o Enter en
  /// el propio campo).
  Future<void> typeAndCheck(WidgetTester tester, Key key, String text,
      {bool enterInField = false}) async {
    final field = find.byKey(key);
    await tabTo(tester, field);
    tester.testTextInput.enterText(text);
    await tester.pump();
    if (enterInField) {
      await tester.testTextInput.receiveAction(TextInputAction.done);
    } else {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final row = find.ancestor(of: field, matching: find.byType(Row)).first;
      expect(
          focusIn(
              find.descendant(of: row, matching: find.byType(OutlinedButton))),
          isTrue,
          reason: 'Tab desde el campo no lleva al botón');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    }
    await settle(tester);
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
    await typeAndCheck(tester, vendor, '123');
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

  // Ronda 2 de T008.
  testWidgets('Enter dentro del campo también guarda y comprueba',
      (tester) async {
    await open(tester,
        apple: (_) => http.Response.bytes(
            GZipCodec().encode(utf8.encode('Provider\tUnits\n')), 200));
    await typeAndCheck(tester, vendor, '85', enterInField: true);
    expect(store.data.appleVendorNumber, '85');
    expect(requests, hasLength(1));
  });

  testWidgets('un bucket mal escrito no se guarda ni se envía', (tester) async {
    await open(tester, google: (_) => _json({'items': []}));
    await typeAndCheck(tester, bucket,
        'https://console.cloud.google.com/storage/browser/pubsite_prod_1');
    expect(store.data.googleReportsBucket, isNull);
    expect(store.saves, 0);
    expect(requests, isEmpty);
    expect(
        find.textContaining('No se guarda: el ID del bucket'), findsOneWidget);
  });

  testWidgets('un vendedor con letras no se guarda', (tester) async {
    await open(tester, apple: (_) => http.Response('', 404));
    await typeAndCheck(tester, vendor, '85A');
    expect(store.data.appleVendorNumber, isNull);
    expect(requests, isEmpty);
    expect(find.textContaining('solo cifras'), findsOneWidget);
  });

  testWidgets('GS:// en mayúsculas y un espacio invisible se limpian',
      (tester) async {
    await open(tester);
    await typeAndCheck(tester, bucket, 'GS://pubsite_prod_rev_9​');
    expect(store.data.googleReportsBucket, 'pubsite_prod_rev_9');
  });

  testWidgets('si no se puede guardar, se dice y no se comprueba',
      (tester) async {
    await open(tester, apple: (_) => http.Response('', 404));
    store.failSaves = true;
    await typeAndCheck(tester, vendor, '85');
    expect(find.textContaining('No se pudo guardar'), findsOneWidget);
    expect(requests, isEmpty);
    final container =
        ProviderScope.containerOf(tester.element(find.byKey(vendor)));
    expect(container.read(localDataProvider).value!.appleVendorNumber, isNull);
  });

  // Ronda 2 de T008: los datos que llegan tarde rellenan el campo vacío.
  Future<void> reloadLate(WidgetTester tester, LocalData later,
      Future<void> Function() meanwhile) async {
    store.data = later;
    store.gate = Completer<void>();
    ProviderScope.containerOf(tester.element(find.byKey(vendor)))
        .invalidate(localDataProvider);
    await tester.pump();
    await meanwhile();
    store.gate!.complete();
    await settle(tester);
  }

  testWidgets('los datos que llegan tarde rellenan el campo', (tester) async {
    await open(tester);
    expect(find.text('85'), findsNothing);
    await reloadLate(
        tester, const LocalData(appleVendorNumber: '85'), () async {});
    expect(find.text('85'), findsOneWidget);
  });

  testWidgets('tocar el campo sin escribir no impide rellenarlo',
      (tester) async {
    await open(tester);
    await reloadLate(tester, const LocalData(appleVendorNumber: '85'),
        () async {
      await tester.tap(find.byKey(vendor));
      await tester.pump();
    });
    expect(find.text('85'), findsOneWidget);
  });

  testWidgets('lo ya escrito no se pisa con los datos que llegan tarde',
      (tester) async {
    await open(tester);
    await reloadLate(tester, const LocalData(appleVendorNumber: '85'),
        () async {
      await tester.enterText(find.byKey(vendor), '12');
      await tester.pump();
    });
    expect(find.text('12'), findsOneWidget);
    expect(find.text('85'), findsNothing);
  });
}
