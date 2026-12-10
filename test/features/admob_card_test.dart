import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/desk_layout.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/accounts/accounts_page.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart';
import 'package:store_desk/src/features/accounts/mcp_server.dart'
    show mcpSupportedProvider;
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Tarjeta de AdMob en Ajustes → Cuentas (spec admob-ciclo2, CA9, CA11, CA6,
// CA13). Todo sustituido: sin llavero, sin navegador y sin red.

const _creds = AdMobCredentials(
    clientId: 'cid',
    clientSecret: 'sec',
    refreshToken: 'rt-secret',
    publisherId: 'pub-42');

class _FakeVault implements AdMobVault {
  _FakeVault([this.stored]);

  AdMobCredentials? stored;

  @override
  Future<void> save(AdMobCredentials c) async => stored = c;

  @override
  Future<void> remove() async => stored = null;
}

/// Las credenciales de la app, con la de AdMob del vaso de prueba.
class _VaultCredentials extends CredentialsNotifier {
  _VaultCredentials(this.vault);

  final _FakeVault vault;

  @override
  Future<Credentials> build() async => Credentials(admob: vault.stored);
}

Future<void> _pump(
  WidgetTester tester, {
  required _FakeVault vault,
  Future<AdMobCredentials> Function()? link,
  Future<Object?> Function(AdMobCredentials)? sync,
  bool onMac = true,
  bool? canSync,
  Future<XFile?> Function(XTypeGroup)? picker,
  Future<String?> Function(String json)? export,
  AdMobLinkSession? session,
  double width = 900,
}) async {
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      credentialsProvider.overrideWith(() => _VaultCredentials(vault)),
      admobOnMacProvider.overrideWithValue(onMac),
      admobCanSyncProvider.overrideWithValue(canSync ?? onMac),
      credentialFilePickerProvider
          .overrideWithValue(picker ?? (group) async => null),
      admobVaultProvider.overrideWithValue(vault),
      admobLastSyncProvider.overrideWith((ref) async => null),
      admobLinkProvider.overrideWithValue(link ?? () async => _creds),
      admobSyncProvider.overrideWithValue(sync ?? (c) async => null),
      if (session != null) admobLinkSessionProvider.overrideWithValue(session),
      if (export != null) admobExportProvider.overrideWithValue(export),
    ],
    child: MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: const Locale('es'),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: AdMobCard()),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'sin cuenta enlazada, «Enlazar AdMob» guarda la credencial y '
      'muestra el id de editor, sin mostrar el token', (tester) async {
    final vault = _FakeVault();
    await _pump(tester, vault: vault);
    expect(find.text('Enlazar AdMob'), findsOneWidget);

    await tester.tap(find.text('Enlazar AdMob'));
    await tester.pumpAndSettle();

    expect(vault.stored?.refreshToken, 'rt-secret');
    expect(find.textContaining('pub-42'), findsOneWidget);
    expect(find.textContaining('rt-secret'), findsNothing);
    expect(find.text('Desenlazar'), findsOneWidget);
  });

  testWidgets(
      'desenlazar pide confirmación y, si se confirma, borra la '
      'credencial; cancelar no cambia nada', (tester) async {
    final vault = _FakeVault(_creds);
    await _pump(tester, vault: vault);

    await tester.tap(find.text('Desenlazar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(vault.stored, isNotNull);

    await tester.tap(find.text('Desenlazar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Desenlazar'));
    await tester.pumpAndSettle();
    expect(vault.stored, isNull);
    expect(find.text('Enlazar AdMob'), findsOneWidget);
  });

  testWidgets(
      'con la credencial revocada, «Actualizar» muestra «Vuelve a '
      'enlazar AdMob» y la cuenta sigue enlazada', (tester) async {
    final vault = _FakeVault(_creds);
    await _pump(tester,
        vault: vault,
        sync: (c) async =>
            ApiException.coded(400, const CoreText(CoreCode.adMobRelink)));

    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Vuelve a enlazar AdMob'), findsOneWidget);
    expect(vault.stored, isNotNull);
  });

  testWidgets(
      'en iOS con la credencial importada, Actualizar y Asociar apps, '
      'sin el aviso de que se trae desde el Mac', (tester) async {
    await _pump(tester, vault: _FakeVault(_creds), onMac: false, canSync: true);
    expect(find.text('Actualizar'), findsOneWidget);
    expect(find.text('Asociar apps'), findsWidgets);
    expect(find.text('Los ingresos de AdMob se traen desde el Mac.'),
        findsNothing);
  });

  testWidgets('en iOS, importar una credencial válida del Mac la guarda',
      (tester) async {
    final vault = _FakeVault();
    final file = XFile.fromData(utf8.encode(jsonEncode(_creds.toJson())),
        path: 'admob.json');
    await _pump(tester,
        vault: vault, onMac: false, picker: (group) async => file);

    await tester.tap(find.text('Importar desde el Mac'));
    await tester.pumpAndSettle();

    expect(vault.stored?.publisherId, 'pub-42');
    expect(vault.stored?.refreshToken, 'rt-secret');
  });

  testWidgets(
      'en iOS, el selector pide el tipo JSON del sistema (sin él, iOS no abre '
      'el selector)', (tester) async {
    XTypeGroup? asked;
    await _pump(tester, vault: _FakeVault(), onMac: false,
        picker: (group) async {
      asked = group;
      return null;
    });

    await tester.tap(find.text('Importar desde el Mac'));
    await tester.pumpAndSettle();

    expect(asked?.uniformTypeIdentifiers, contains('public.json'));
  });

  testWidgets('en iOS, un archivo enorme no se lee: avisa y no guarda',
      (tester) async {
    final vault = _FakeVault();
    final big = jsonEncode({..._creds.toJson(), 'relleno': 'x' * (70 * 1024)});
    final file = XFile.fromData(utf8.encode(big), path: 'admob.json');
    await _pump(tester,
        vault: vault, onMac: false, picker: (group) async => file);

    await tester.tap(find.text('Importar desde el Mac'));
    await tester.pumpAndSettle();

    expect(find.text('No hay credencial de AdMob en el Mac.'), findsOneWidget);
    expect(vault.stored, isNull);
  });

  testWidgets('en iOS, un archivo sin credencial válida avisa y no guarda',
      (tester) async {
    final vault = _FakeVault();
    final file =
        XFile.fromData(utf8.encode('{"clientId":"x"}'), path: 'admob.json');
    await _pump(tester,
        vault: vault, onMac: false, picker: (group) async => file);

    await tester.tap(find.text('Importar desde el Mac'));
    await tester.pumpAndSettle();

    expect(find.text('No hay credencial de AdMob en el Mac.'), findsOneWidget);
    expect(vault.stored, isNull);
  });

  testWidgets('en iOS, un error al leer el archivo se muestra y no guarda',
      (tester) async {
    final vault = _FakeVault();
    await _pump(tester, vault: vault, onMac: false, picker: (group) async {
      throw const FileSystemException('acceso denegado');
    });

    await tester.tap(find.text('Importar desde el Mac'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No se pudo enlazar AdMob'), findsOneWidget);
    expect(vault.stored, isNull);
  });

  for (final (name, reason, text) in [
    ('cancelado', AdMobLinkReason.cancelled, 'Se canceló el enlace en Google.'),
    (
      'caducado',
      AdMobLinkReason.timeout,
      'El enlace caducó sin respuesta de Google.'
    ),
  ]) {
    testWidgets('si el enlace queda $name, se dice y no se guarda nada',
        (tester) async {
      final vault = _FakeVault();
      await _pump(tester,
          vault: vault,
          link: () async => throw AdMobLinkException(reason, text));
      await tester.tap(find.text('Enlazar AdMob'));
      await tester.pumpAndSettle();

      expect(find.textContaining(text), findsOneWidget);
      expect(vault.stored, isNull);
    });
  }

  testWidgets('sin cliente OAuth en la compilación, avisa y no abre nada',
      (tester) async {
    final vault = _FakeVault();
    await _pump(tester,
        vault: vault, link: () async => throw const AdMobNoClientException());
    await tester.tap(find.text('Enlazar AdMob'));
    await tester.pumpAndSettle();

    expect(
        find.text(
            'Esta compilación no trae la configuración del cliente OAuth de AdMob.'),
        findsOneWidget);
    expect(vault.stored, isNull);
  });

  testWidgets('tras enlazar, se trae el histórico con la credencial nueva',
      (tester) async {
    final vault = _FakeVault();
    final synced = <AdMobCredentials>[];
    await _pump(tester, vault: vault, sync: (c) async {
      synced.add(c);
      return null;
    });

    await tester.tap(find.text('Enlazar AdMob'));
    await tester.pumpAndSettle();

    expect(synced.map((c) => c.publisherId), ['pub-42']);
  });

  testWidgets(
      'si traer el histórico falla tras enlazar, se muestra el error '
      'y la cuenta queda enlazada', (tester) async {
    final vault = _FakeVault();
    await _pump(tester, vault: vault, sync: (c) async => Exception('sin red'));

    await tester.tap(find.text('Enlazar AdMob'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No se pudo actualizar AdMob'), findsOneWidget);
    expect(vault.stored, isNotNull);
  });

  testWidgets('mientras se espera a Google, el botón Enlazar está desactivado',
      (tester) async {
    final vault = _FakeVault();
    final waiting = Completer<AdMobCredentials>();
    await _pump(tester, vault: vault, link: () => waiting.future);

    await tester.tap(find.text('Enlazar AdMob'));
    await tester.pump();
    final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Enlazar AdMob'));
    expect(button.onPressed, isNull);

    waiting.complete(_creds);
    await tester.pumpAndSettle();
    expect(vault.stored, isNotNull);
  });

  testWidgets(
      'mientras se espera a Google, Cancelar corta la espera y vuelve a '
      'activar Enlazar', (tester) async {
    final vault = _FakeVault();
    final waiting = Completer<AdMobCredentials>();
    final session = AdMobLinkSession();
    var cancelled = 0;
    await _pump(tester, vault: vault, link: () {
      session.cancel = () async {
        cancelled++;
        waiting.completeError(AdMobLinkException(
            AdMobLinkReason.cancelled, 'Se canceló el enlace.'));
      };
      return waiting.future;
    }, session: session);

    await tester.tap(find.text('Enlazar AdMob'));
    await tester.pump();
    expect(find.text('Esperando a Google…'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();

    expect(cancelled, 1);
    expect(session.cancel, isNull);
    // Cancelar a propósito no muestra ningún aviso de error.
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Esperando a Google…'), findsNothing);
    final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Enlazar AdMob'));
    expect(button.onPressed, isNotNull);
    expect(vault.stored, isNull);
  });

  test('el enlace real deja en la sesión cómo cancelarlo', () async {
    final session = AdMobLinkSession();
    final oauth = AdMobOAuth(
      clientId: 'cid',
      clientSecret: 'sec',
      openBrowser: (u) async {},
      loopback: HttpLoopbackReceiver(),
    );
    final linking = startAdMobLink(oauth, session);
    expect(session.cancel, isNotNull);
    await session.cancel!();
    await expectLater(linking, throwsA(isA<AdMobLinkException>()));
  });

  testWidgets('en una tarjeta estrecha, la espera no desborda', (tester) async {
    final vault = _FakeVault();
    final waiting = Completer<AdMobCredentials>();
    await _pump(tester, vault: vault, link: () => waiting.future, width: 360);
    expect(tester.takeException(), isNull, reason: 'antes de enlazar');
    await tester.tap(find.text('Enlazar AdMob'));
    await tester.pump();
    expect(find.text('Esperando a Google…'), findsOneWidget);
    expect(tester.takeException(), isNull);
    waiting.completeError(
        AdMobLinkException(AdMobLinkReason.cancelled, 'Se canceló el enlace.'));
    await tester.pumpAndSettle();
  });

  testWidgets('la tarjeta recuerda si la última sincronización falló',
      (tester) async {
    final vault = _FakeVault(_creds);
    Object? next = Exception('red');
    await _pump(tester, vault: vault, sync: (c) async => next);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(AdMobCard)));

    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    expect(container.read(admobSyncFailedProvider), isTrue);

    next = null;
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    expect(container.read(admobSyncFailedProvider), isFalse);
  });

  testWidgets('Ajustes → Cuentas muestra la tarjeta de AdMob', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final vault = _FakeVault(_creds);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        credentialsProvider.overrideWith(() => _VaultCredentials(vault)),
        admobVaultProvider.overrideWithValue(vault),
        admobOnMacProvider.overrideWithValue(true),
        admobLastSyncProvider.overrideWith((ref) async => null),
        // Solo las cuentas: la tarjeta del MCP tiene su propio test.
        mcpSupportedProvider.overrideWithValue(false),
      ],
      child: MaterialApp(
        theme: storeTheme(Brightness.light),
        locale: const Locale('es'),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: AccountsPage()),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(AdMobCard), findsOneWidget);
    expect(find.textContaining('pub-42'), findsOneWidget);
    // Mismo formato que las tarjetas de Apple y Google: un grupo con la
    // cabecera de cuenta, y debajo la fila de acciones.
    Finder inAdMob(Type t) =>
        find.descendant(of: find.byType(AdMobCard), matching: find.byType(t));
    expect(inAdMob(DeskGroup), findsOneWidget);
    expect(inAdMob(AccountHeaderRow), findsOneWidget);
    expect(inAdMob(AccountCardActions), findsOneWidget);
    expect(find.byType(AccountHeaderRow), findsNWidgets(3));
  });

  group('Exportar para el iPhone', () {
    testWidgets(
        'exporta, tras confirmar, un fichero que el iPhone puede importar',
        (tester) async {
      final written = <String>[];
      await _pump(tester, vault: _FakeVault(_creds), export: (json) async {
        written.add(json);
        return '/Users/x/Desktop/admob.json';
      });

      await tester.tap(find.text('Exportar'));
      await tester.pumpAndSettle();
      // Primero avisa de lo que lleva el fichero.
      expect(find.text('¿Exportar la credencial de AdMob?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Exportar'));
      await tester.pumpAndSettle();

      expect(written, hasLength(1));
      final back = AdMobCredentials.parse(written.single);
      expect(back.publisherId, _creds.publisherId);
      expect(back.refreshToken, _creds.refreshToken);
      expect(back.clientId, _creds.clientId);
      expect(back.clientSecret, _creds.clientSecret);
      expect(
          find.textContaining('/Users/x/Desktop/admob.json'), findsOneWidget);
    });

    testWidgets('cancelar el aviso no exporta nada', (tester) async {
      var calls = 0;
      await _pump(tester, vault: _FakeVault(_creds), export: (json) async {
        calls++;
        return null;
      });
      await tester.tap(find.text('Exportar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(calls, 0);
    });

    testWidgets('en el iPhone no hay botón de exportar', (tester) async {
      await _pump(tester,
          vault: _FakeVault(_creds), onMac: false, canSync: true);
      expect(find.text('Exportar'), findsNothing);
    });

    testWidgets('sin cuenta enlazada no hay botón de exportar', (tester) async {
      await _pump(tester, vault: _FakeVault());
      expect(find.text('Exportar'), findsNothing);
    });
  });
}
