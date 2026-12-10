import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Leer el llavero distinguiendo «no existe» de «no se pudo leer» (spec
// mcp-en-ajustes): solo lo primero permite crear una clave nueva del MCP.

void main() {
  late List<List<String>> calls;
  void answer(int code, [String out = '']) {
    Keychain.runner = (exe, args) async {
      calls.add(args);
      return ProcessResult(0, code, out, '');
    };
  }

  setUp(() => calls = []);
  tearDown(() => Keychain.runner = Process.run);

  test('existe: devuelve el valor', () async {
    answer(0, base64Encode(utf8.encode('secreto')));
    expect(await Keychain.readOrThrow('mcp.key'), 'secreto');
    expect(calls.single, contains('mcp.key'));
  });

  test('no existe (44): null', () async {
    answer(44);
    expect(await Keychain.readOrThrow('mcp.key'), isNull);
  });

  test('bloqueado o denegado: lanza sin el valor; read sigue dando null',
      () async {
    for (final code in [36, 51, 128]) {
      answer(code);
      await expectLater(
          Keychain.readOrThrow('mcp.key'), throwsA(isA<KeychainException>()));
      expect(await Keychain.read('mcp.key'), isNull);
    }
  });

  test('valor ilegible: lanza', () async {
    answer(0, '%%%no-es-base64');
    await expectLater(
        Keychain.readOrThrow('mcp.key'), throwsA(isA<KeychainException>()));
  });
}
