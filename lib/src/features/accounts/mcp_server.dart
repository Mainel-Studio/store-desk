// El servidor MCP de la app (spec mcp-en-ajustes): se enciende desde Ajustes,
// solo en escritorio (macOS y Windows), fuera de la demo. La clave vive en el
// almacén de credenciales de cada sistema.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';
import 'package:store_desk_tools/store_desk_tools.dart';

import '../../credential_writer.dart';
import '../../providers.dart';
import 'admob_card.dart' show admobLocalHistoryProvider;

enum McpStatus { off, starting, listening, failed, demo }

enum McpFailure { portBusy, keychain, other }

class McpState {
  const McpState(this.status, {this.key, this.port, this.failure});
  final McpStatus status;

  /// La clave actual; solo cuando atiende o falló después de leerla.
  final String? key;
  final int? port;
  final McpFailure? failure;

  String get url => mcpUrl(port ?? kMcpPort);
}

/// El MCP (y la CLI) solo existen en escritorio: macOS y Windows (Manel,
/// 10 dic 2026).
bool mcpSupportedOn({required bool macOS, required bool windows}) =>
    macOS || windows;

final mcpSupportedProvider = Provider<bool>((ref) =>
    mcpSupportedOn(macOS: Platform.isMacOS, windows: Platform.isWindows));

/// Lee y guarda la clave (el llavero; sustituible en tests).
final mcpKeyStoreProvider = Provider<
        ({Future<String?> Function() read, Future<void> Function(String) write})>(
    (ref) => (
          // Solo «no existe» da null: un fallo al leer no debe crear una
          // clave nueva y dejar fuera a los agentes ya configurados.
          // En Windows, el almacén cifrado ya lanza si no puede leer.
          read: () => Platform.isWindows
              ? CredentialWriter.read(CredentialWriter.mcpKey)
              : Keychain.readOrThrow(CredentialWriter.mcpKey),
          write: (key) => CredentialWriter.write(CredentialWriter.mcpKey, key),
        ));

/// Las consultas del MCP con los datos y las credenciales de la propia app:
/// su catálogo, su histórico de AdMob y su almacén de credenciales.
final mcpQueriesProvider =
    Provider<DeskQueries Function()>((ref) => () => DeskQueries.withSecrets(
          readCatalog: () => ref.read(localStoreProvider).load(),
          readSecret: CredentialWriter.read,
          ads: ref.read(admobLocalHistoryProvider),
        ));

/// Crea el servidor con una clave (sustituible en tests: puerto libre).
final mcpServerFactoryProvider = Provider<McpHttpServer Function(String key)>(
    (ref) => (key) =>
        McpHttpServer(queries: ref.read(mcpQueriesProvider), key: key));

final mcpServerProvider =
    NotifierProvider<McpServerController, McpState>(McpServerController.new);

class McpServerController extends Notifier<McpState> {
  McpHttpServer? _server;

  /// Arranques y paradas van en fila: un arranque viejo termina (y suelta el
  /// puerto) antes de que empiece el siguiente, y dos arranques nunca crean
  /// la clave a la vez.
  Future<void> _queue = Future.value();
  int _generation = 0;

  @override
  McpState build() {
    final supported = ref.watch(mcpSupportedProvider);
    final demo = ref.watch(demoModeProvider);
    final enabled = ref.watch(localDataProvider
        .select((d) => d.valueOrNull?.mcpServerEnabled ?? false));
    ref.onDispose(_stop);
    if (!supported || !enabled) return const McpState(McpStatus.off);
    if (demo) return const McpState(McpStatus.demo);
    final gen = _generation;
    _enqueue(() => _start(gen));
    return const McpState(McpStatus.starting);
  }

  void _enqueue(Future<void> Function() step) {
    _queue = _queue.then((_) => step()).catchError((Object _) {});
  }

  void _stop() {
    _generation++;
    _enqueue(() async {
      final server = _server;
      _server = null;
      await server?.stop();
    });
  }

  Future<void> _start(int gen) async {
    if (gen != _generation) return;
    final String key;
    try {
      key = await _keyOrNew();
    } catch (_) {
      if (gen == _generation) {
        state = const McpState(McpStatus.failed, failure: McpFailure.keychain);
      }
      return;
    }
    if (gen != _generation) return;
    final server = ref.read(mcpServerFactoryProvider)(key);
    try {
      await server.start();
    } on SocketException {
      if (gen == _generation) {
        state =
            McpState(McpStatus.failed, key: key, failure: McpFailure.portBusy);
      }
      return;
    } catch (_) {
      if (gen == _generation) {
        state = McpState(McpStatus.failed, key: key, failure: McpFailure.other);
      }
      return;
    }
    if (gen != _generation) {
      await server.stop();
      return;
    }
    _server = server;
    state = McpState(McpStatus.listening, key: key, port: server.boundPort);
  }

  Future<String> _keyOrNew() async {
    final store = ref.read(mcpKeyStoreProvider);
    final saved = await store.read();
    if (saved != null && saved.isNotEmpty) return saved;
    final fresh = newMcpKey();
    await store.write(fresh);
    return fresh;
  }

  /// Enciende o apaga el servidor y lo recuerda.
  Future<void> setEnabled(bool on) => ref
      .read(localDataProvider.notifier)
      .mutateOrRevert((d) => d.copyWith(mcpServerEnabled: on));

  /// Genera una clave nueva: la anterior deja de valer al momento.
  Future<void> newKey() async {
    final fresh = newMcpKey();
    await ref.read(mcpKeyStoreProvider).write(fresh);
    _server?.key = fresh;
    if (state.key != null) {
      state = McpState(state.status,
          key: fresh, port: state.port, failure: state.failure);
    }
  }

  /// Vuelve a intentar arrancar (tras un fallo).
  void retry() => ref.invalidateSelf();
}
