import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart';

// El fichero exportado lleva la credencial de AdMob: solo lo puede leer su
// dueño (FTD admob-exportar, revisión de seguridad).

void main() {
  test('el fichero exportado queda solo para su dueño (600)', () async {
    final dir = await Directory.systemTemp.createTemp('admob-export');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/admob.json';
    // Uno anterior con permisos abiertos: también se cierra.
    await File(path).writeAsString('viejo');
    await Process.run('chmod', ['644', path]);

    await writePrivateFile(path, '{"a":1}');

    expect(await File(path).readAsString(), '{"a":1}');
    final mode = (await File(path).stat()).mode & 0x1ff;
    expect(mode.toRadixString(8), '600');
  }, skip: Platform.isWindows ? 'permisos POSIX' : false);
}
