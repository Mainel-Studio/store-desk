import 'dart:convert';
import 'dart:io';

import 'core_text.dart';

/// Lee y borra secretos en el llavero de inicio de sesión de macOS usando la
/// herramienta del sistema `security`. Desde el análisis de seguridad del
/// 2026-12-16 la app guarda las claves en el llavero de datos protegidos,
/// que `security` no ve: la CLI y el MCP por stdio solo encuentran claves
/// que la app aún no ha migrado. Los agentes usan el MCP de la app. Se codifican en base64 porque
/// `security -w` devuelve en hexadecimal los valores con saltos de línea.
class Keychain {
  static const _service = 'com.mainelstudio.storedesk';

  /// Ejecuta `security` (sustituible en tests).
  static Future<ProcessResult> Function(String, List<String>) runner =
      Process.run;

  /// `security` devuelve 44 cuando el elemento no existe.
  static const _notFound = 44;

  static Future<String?> read(String account) async {
    try {
      return await readOrThrow(account);
    } on KeychainException {
      return null;
    }
  }

  /// Como [read], pero solo devuelve null si el elemento no existe: un
  /// llavero bloqueado, un acceso denegado o un valor ilegible lanzan
  /// [KeychainException] (sin el valor). Así quien crea un valor nuevo cuando
  /// falta no pisa uno que existe (spec mcp-en-ajustes).
  static Future<String?> readOrThrow(String account) async {
    final r = await runner('/usr/bin/security', [
      'find-generic-password',
      '-a',
      account,
      '-s',
      _service,
      '-w',
    ]);
    if (r.exitCode == _notFound) return null;
    if (r.exitCode != 0) {
      throw KeychainException('security find-generic-password: ${r.exitCode}');
    }
    final out = (r.stdout as String).trim();
    if (out.isEmpty) return null;
    try {
      return utf8.decode(base64Decode(out));
    } on FormatException {
      throw KeychainException('security find-generic-password: unreadable');
    }
  }

  static Future<void> delete(String account) async {
    await runner('/usr/bin/security', [
      'delete-generic-password',
      '-a',
      account,
      '-s',
      _service,
    ]);
  }
}

class KeychainException implements Exception, CodedError {
  final String message;
  @override
  final CoreText? text;
  KeychainException(this.message, {this.text});
  KeychainException.coded(CoreText text) : this(text.es, text: text);
  @override
  String toString() => message;
}
