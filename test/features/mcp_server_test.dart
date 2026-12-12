import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/credential_writer.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart'
    show admobLocalHistoryProvider;
import 'package:store_desk/src/features/accounts/mcp_server.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';
import 'package:store_desk_tools/store_desk_tools.dart';

// El servidor MCP de la app (spec mcp-en-ajustes, CA2–CA7, CA9, CA10).

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _Keys {
  String? saved;
  int writes = 0;
}

const _init = {
  'jsonrpc': '2.0',
  'id': 1,
  'method': 'initialize',
  'params': {
    'protocolVersion': '2025-11-25',
    'capabilities': {},
    'clientInfo': {'name': 't', 'version': '1'},
  },
};

/// Código HTTP de un `initialize` con [key], o null si no hay servidor.
/// Va por un socket a mano: en los tests de Flutter, HttpClient es falso.
Future<int?> _knock(int port, String key) async {
  final Socket socket;
  try {
    socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  } on SocketException {
    return null;
  }
  final body = utf8.encode(jsonEncode(_init));
  socket.add(utf8.encode('POST $kMcpPath HTTP/1.1\r\n'
      'Host: 127.0.0.1:$port\r\n'
      'Authorization: Bearer $key\r\n'
      'Content-Type: application/json\r\n'
      'Content-Length: ${body.length}\r\n'
      'Connection: close\r\n\r\n'));
  socket.add(body);
  await socket.flush();
  final reply = await utf8.decoder.bind(socket).join();
  socket.destroy();
  final m = RegExp(r'^HTTP/1\.1 (\d{3})').firstMatch(reply);
  return m == null ? null : int.parse(m.group(1)!);
}

void main() {
  late _MemoryStore store;
  late _Keys keys;
  late int port;

  ProviderContainer container(
      {bool enabled = false,
      bool demo = false,
      bool supported = true,
      bool lockedKeychain = false,
      Future<void>? keyGate}) {
    store.data = store.data.copyWith(mcpServerEnabled: enabled);
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      mcpSupportedProvider.overrideWithValue(supported),
      demoControlsProvider.overrideWithValue((active: demo, change: (_) {})),
      mcpKeyStoreProvider.overrideWithValue((
        read: () async =>
            lockedKeychain ? throw KeychainException('bloqueado') : keys.saved,
        write: (k) async {
          keys.saved = k;
          keys.writes++;
        },
      )),
      mcpServerFactoryProvider.overrideWithValue((key) => McpHttpServer(
          queries: () => DeskQueries(
              planners: kPricePlanners,
              listing: kListingRequests,
              () async => const LocalData(),
              (_) => throw UnimplementedError()),
          key: key,
          port: port)),
    ]);
    addTearDown(c.dispose);
    c.listen(mcpServerProvider, (_, __) {});
    return c;
  }

  Future<McpState> settled(ProviderContainer c) async {
    await c.read(localDataProvider.future);
    for (var i = 0; i < 200; i++) {
      final s = c.read(mcpServerProvider);
      if (s.status != McpStatus.starting) return s;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return c.read(mcpServerProvider);
  }

  setUp(() async {
    store = _MemoryStore(const LocalData());
    keys = _Keys();
    // Un puerto libre para este test.
    final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    port = probe.port;
    await probe.close();
  });

  test('por defecto está apagado y no atiende', () async {
    final c = container();
    expect((await settled(c)).status, McpStatus.off);
    expect(await _knock(port, 'x'), isNull);
    expect(keys.saved, isNull, reason: 'apagado no crea clave');
  });

  test('al encender: atiende con la clave nueva, guardada en el llavero',
      () async {
    final c = container();
    await settled(c);
    await c.read(mcpServerProvider.notifier).setEnabled(true);
    final s = await settled(c);
    expect(s.status, McpStatus.listening);
    expect(s.key, keys.saved);
    expect(store.data.mcpServerEnabled, isTrue);
    expect(await _knock(port, s.key!), 200);
    expect(await _knock(port, 'mala'), 401);
  });

  test('al apagar deja de atender', () async {
    final c = container(enabled: true);
    final key = (await settled(c)).key!;
    expect(await _knock(port, key), 200);
    await c.read(mcpServerProvider.notifier).setEnabled(false);
    expect((await settled(c)).status, McpStatus.off);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(await _knock(port, key), isNull);
  });

  test('al reabrir la app encendido, vuelve a atender con la misma clave',
      () async {
    keys.saved = 'guardada';
    final c = container(enabled: true);
    final s = await settled(c);
    expect(s.status, McpStatus.listening);
    expect(s.key, 'guardada');
    expect(keys.writes, 0);
    expect(await _knock(port, 'guardada'), 200);
  });

  test('clave nueva: la anterior se rechaza y la nueva vale', () async {
    final c = container(enabled: true);
    final old = (await settled(c)).key!;
    await c.read(mcpServerProvider.notifier).newKey();
    final fresh = c.read(mcpServerProvider).key!;
    expect(fresh, isNot(old));
    expect(keys.saved, fresh);
    expect(await _knock(port, old), 401);
    expect(await _knock(port, fresh), 200);
  });

  test('puerto ocupado: falla con el motivo y sigue encendido', () async {
    final busy = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
    addTearDown(busy.close);
    final c = container(enabled: true);
    final s = await settled(c);
    expect(s.status, McpStatus.failed);
    expect(s.failure, McpFailure.portBusy);
    expect(store.data.mcpServerEnabled, isTrue);
  });

  test('sin llavero: falla con ese motivo y no atiende', () async {
    final c = container(enabled: true, lockedKeychain: true);
    final s = await settled(c);
    expect(s.status, McpStatus.failed);
    expect(s.failure, McpFailure.keychain);
    expect(await _knock(port, 'x'), isNull);
  });

  test('en la demo no atiende aunque esté encendido', () async {
    final c = container(enabled: true, demo: true);
    expect((await settled(c)).status, McpStatus.demo);
    expect(await _knock(port, 'x'), isNull);
  });

  test('fuera de macOS no atiende', () async {
    final c = container(enabled: true, supported: false);
    expect((await settled(c)).status, McpStatus.off);
    expect(await _knock(port, 'x'), isNull);
  });

  test('la clave no se guarda en los datos locales', () async {
    final c = container(enabled: true);
    final key = (await settled(c)).key!;
    expect(jsonEncode(store.data.toJson()), isNot(contains(key)));
  });

  test('encender y apagar rápido: no queda nada escuchando', () async {
    final gate = Completer<void>();
    final c = container(enabled: true, keyGate: gate.future);
    await c.read(localDataProvider.future);
    expect(c.read(mcpServerProvider).status, McpStatus.starting);
    await c.read(mcpServerProvider.notifier).setEnabled(false);
    gate.complete();
    expect((await settled(c)).status, McpStatus.off);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(c.read(mcpServerProvider).status, McpStatus.off);
    expect(await _knock(port, keys.saved ?? 'x'), isNull);
  });

  test('apagar y volver a encender rápido: atiende, sin «puerto ocupado»',
      () async {
    final gate = Completer<void>();
    final c = container(enabled: true, keyGate: gate.future);
    await c.read(localDataProvider.future);
    await c.read(mcpServerProvider.notifier).setEnabled(false);
    await c.read(mcpServerProvider.notifier).setEnabled(true);
    gate.complete();
    final s = await settled(c);
    expect(s.status, McpStatus.listening);
    expect(await _knock(port, s.key!), 200);
    expect(keys.writes, 1, reason: 'una sola clave aunque arranque dos veces');
  });

  test('solo en escritorio: macOS y Windows sí; iOS y el resto, no', () {
    expect(mcpSupportedOn(macOS: true, windows: false), isTrue);
    expect(mcpSupportedOn(macOS: false, windows: true), isTrue);
    expect(mcpSupportedOn(macOS: false, windows: false), isFalse);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(
        c.read(mcpSupportedProvider), Platform.isMacOS || Platform.isWindows);
  });

  test('las consultas usan el catálogo y las credenciales de la app', () async {
    store.data = const LocalData(apps: [LinkedApp(id: 'L9', name: 'Nueve')]);
    final asked = <String>[];
    CredentialWriter.readOverride = (account) async {
      asked.add(account);
      return null;
    };
    addTearDown(() => CredentialWriter.readOverride = null);
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      admobLocalHistoryProvider.overrideWithValue(
          LocalAdHistory(MemoryReportCacheStore(), () async => null)),
    ]);
    addTearDown(c.dispose);
    final q = c.read(mcpQueriesProvider)();
    expect(jsonEncode((await q.listApps()).toJson()), contains('L9'));
    expect((await q.adSync()).issues.single.code, 'admob_not_linked');
    expect(asked, contains('admob.credentials'));
  });
}
