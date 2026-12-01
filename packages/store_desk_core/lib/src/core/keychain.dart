import 'dart:convert';
import 'dart:io';

import 'core_text.dart';

/// Lee y borra secretos en el llavero de inicio de sesión de macOS usando la
/// herramienta del sistema `security`. Se codifican en base64 porque
/// `security -w` devuelve en hexadecimal los valores con saltos de línea.
class Keychain {
  static const _service = 'com.mainelstudio.storedesk';

  static Future<String?> read(String account) async {
    final r = await Process.run('/usr/bin/security', [
      'find-generic-password',
      '-a',
      account,
      '-s',
      _service,
      '-w',
    ]);
    if (r.exitCode != 0) return null;
    final out = (r.stdout as String).trim();
    if (out.isEmpty) return null;
    try {
      return utf8.decode(base64Decode(out));
    } on FormatException {
      return null;
    }
  }

  static Future<void> delete(String account) async {
    await Process.run('/usr/bin/security', [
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
