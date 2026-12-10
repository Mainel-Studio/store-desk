import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/accounts/accounts_page.dart';
import 'package:store_desk/src/features/accounts/mcp_card.dart';
import 'package:store_desk/src/features/accounts/mcp_server.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';

// La tarjeta «Servidor MCP» de Ajustes (spec mcp-en-ajustes, CA1, CA5, CA7,
// CA9, CA11, CA12).

const _key = 'k3y-de-prueba-0123456789';

class _Store extends LocalStore {
  _Store(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _FakeMcp extends McpServerController {
  _FakeMcp(this.initial);
  final McpState initial;
  final calls = <String>[];
  @override
  McpState build() => initial;
  @override
  Future<void> setEnabled(bool on) async => calls.add('enabled:$on');
  @override
  Future<void> newKey() async => calls.add('newKey');
  @override
  void retry() => calls.add('retry');
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

late _FakeMcp _mcp;
final _clipboard = <String>[];

Future<void> _pump(WidgetTester tester, McpState state,
    {bool enabled = true,
    bool demo = false,
    bool supported = true,
    Widget? home}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _clipboard.clear();
  tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      _clipboard.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  _mcp = _FakeMcp(state);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider
          .overrideWithValue(_Store(LocalData(mcpServerEnabled: enabled))),
      mcpServerProvider.overrideWith(() => _mcp),
      mcpSupportedProvider.overrideWithValue(supported),
      demoControlsProvider.overrideWithValue((active: demo, change: (_) {})),
      credentialsProvider.overrideWith(_NoCredentials.new),
    ],
    child: MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: const Locale('es'),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home:
          Scaffold(body: home ?? const SingleChildScrollView(child: McpCard())),
    ),
  ));
  await tester.pumpAndSettle();
}

const _listening = McpState(McpStatus.listening, key: _key, port: 37650);

void main() {
  testWidgets('CA1: apagado, interruptor apagado y sin dirección ni clave',
      (tester) async {
    await _pump(tester, const McpState(McpStatus.off), enabled: false);
    expect(find.text('Servidor MCP'), findsOneWidget);
    expect(find.text('Apagado'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(find.text('Dirección'), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(_mcp.calls, ['enabled:true']);
  });

  testWidgets('encendido: dirección, clave oculta y se puede mostrar',
      (tester) async {
    await _pump(tester, _listening);
    expect(find.text('Encendido'), findsOneWidget);
    expect(find.text('http://127.0.0.1:37650/mcp'), findsOneWidget);
    expect(find.textContaining(_key), findsNothing,
        reason: 'la clave sale oculta, también en los bloques');
    await tester.tap(find.text('Mostrar'));
    await tester.pump();
    expect(find.text(_key), findsOneWidget);
    await tester.tap(find.text('Ocultar'));
    await tester.pump();
    expect(find.textContaining(_key), findsNothing);
  });

  testWidgets('CA12: los bloques copiados llevan la dirección y la clave',
      (tester) async {
    await _pump(tester, _listening);
    final copies = find.text('Copiar');
    for (var i = 0; i < tester.widgetList(copies).length; i++) {
      await tester.ensureVisible(copies.at(i));
      await tester.tap(copies.at(i));
      await tester.pump();
    }
    expect(_clipboard, contains(_key));
    expect(_clipboard, contains('http://127.0.0.1:37650/mcp'));
    expect(
        _clipboard,
        contains('claude mcp add --transport http store-desk '
            'http://127.0.0.1:37650/mcp --header "Authorization: Bearer $_key"'));
    final blocks = _clipboard.where((c) => c.contains('mcpServers')).toList();
    expect(blocks, hasLength(2));
    for (final b in blocks) {
      expect(b, contains('http://127.0.0.1:37650/mcp'));
      expect(b, contains('Bearer $_key'));
    }
  });

  testWidgets('CA5: «Nueva clave» pide confirmación; cancelar no cambia nada',
      (tester) async {
    await _pump(tester, _listening);
    await tester.tap(find.text('Nueva clave'));
    await tester.pumpAndSettle();
    expect(find.text('¿Generar una clave nueva?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(_mcp.calls, isEmpty);

    await tester.tap(find.text('Nueva clave'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Nueva clave'));
    await tester.pumpAndSettle();
    expect(_mcp.calls, ['newKey']);
  });

  testWidgets('CA7: puerto ocupado, lo explica y deja reintentar',
      (tester) async {
    await _pump(
        tester,
        const McpState(McpStatus.failed,
            key: _key, failure: McpFailure.portBusy));
    expect(find.textContaining('puerto 37650'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    expect(_mcp.calls, ['retry']);
  });

  testWidgets('CA9: en la demo, el interruptor no se puede tocar',
      (tester) async {
    await _pump(tester, const McpState(McpStatus.demo), demo: true);
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    expect(find.textContaining('En la demo'), findsOneWidget);
    expect(find.text('Dirección'), findsNothing);
  });

  testWidgets('CA11: Ajustes enseña la tarjeta solo donde hay servidor',
      (tester) async {
    await _pump(tester, const McpState(McpStatus.off),
        enabled: false, home: const AccountsPage());
    expect(find.byType(McpCard), findsOneWidget);
  });

  testWidgets('CA11: en iOS y Windows, Ajustes no enseña la tarjeta',
      (tester) async {
    await _pump(tester, const McpState(McpStatus.off),
        enabled: false, supported: false, home: const AccountsPage());
    expect(find.byType(McpCard), findsNothing);
  });
}
