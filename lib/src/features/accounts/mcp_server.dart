// El servidor MCP de la app (spec mcp-en-ajustes): se enciende desde Ajustes,
// solo en macOS, fuera de la demo. La clave vive en el llavero.

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';
import 'package:store_desk_tools/store_desk_tools.dart';

import '../../credential_writer.dart';
import '../../providers.dart';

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

/// Solo la app del Mac sirve el MCP en este ciclo.
final mcpSupportedProvider = Provider<bool>((ref) => Platform.isMacOS);

/// Lee y guarda la clave (el llavero; sustituible en tests).
final mcpKeyStoreProvider = Provider<
        ({Future<String?> Function() read, Future<void> Function(String) write})>(
    (ref) => (
          read: () => CredentialWriter.read(CredentialWriter.mcpKey),
          write: (key) => CredentialWriter.write(CredentialWriter.mcpKey, key),
        ));

/// Crea el servidor con una clave (sustituible en tests: puerto libre).
final mcpServerFactoryProvider = Provider<McpHttpServer Function(String key)>(
    (ref) => (key) => McpHttpServer(queries: DeskQueries.local, key: key));

final mcpServerProvider =
    NotifierProvider<McpServerController, McpState>(McpServerController.new);

class McpServerController extends Notifier<McpState> {
  McpHttpServer? _server;
  Future<void> _stopping = Future.value();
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
    scheduleMicrotask(() => _start(gen));
    return const McpState(McpStatus.starting);
  }

  void _stop() {
    _generation++;
    final server = _server;
    _server = null;
    if (server != null) {
      final previous = _stopping;
      _stopping = previous.then((_) => server.stop()).catchError((_) {});
    }
  }

  Future<void> _start(int gen) async {
    await _stopping;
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
