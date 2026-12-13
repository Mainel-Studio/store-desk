import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Las capas de `store_desk_core`: el dominio, los puertos y la capa de
// aplicación no conocen a los adaptadores ni a los clientes de las tiendas
// (`adapters/`, `data/`). La dependencia va siempre hacia dentro. No hay
// excepciones: un archivo de dentro que importe un adaptador hace fallar la
// prueba.

const _inner = ['core', 'domain', 'application', 'ports'];

final _import = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');

/// Archivos de las capas de dentro que importan algo de `data/` o
/// `adapters/`, como rutas relativas a `lib/src`.
Set<String> _offenders(Directory src) {
  final out = <String>{};
  for (final layer in _inner) {
    final dir = Directory('${src.path}/$layer');
    if (!dir.existsSync()) continue;
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final rel = f.path.substring(src.path.length + 1).replaceAll(r'\', '/');
      for (final line in f.readAsLinesSync()) {
        final uri = _import.firstMatch(line)?.group(1);
        if (uri == null || uri.startsWith('dart:')) continue;
        final target =
            uri.startsWith('package:') ? uri : f.parent.uri.resolve(uri).path;
        if (target.contains('/src/data/') ||
            target.contains('/src/adapters/')) {
          out.add(rel);
        }
      }
    }
  }
  return out;
}

void main() {
  final src = Directory('packages/store_desk_core/lib/src');

  test('el dominio no importa adaptadores ni clientes', () {
    expect(src.existsSync(), isTrue, reason: 'se ejecuta desde la raíz');
    expect(_offenders(src), isEmpty,
        reason: 'una capa de dentro no puede importar `data/` ni '
            '`adapters/`: define un puerto en `ports/`');
  });

  test('los ingresos por anuncios dependen del puerto, no de AdMob', () {
    final text = File('${src.path}/domain/ad_revenue.dart').readAsStringSync();
    expect(text, contains("ports/ad_revenue_source.dart"));
    expect(text.toLowerCase(), isNot(contains('admob_client')));
  });

  test('el arranque y el refresco en segundo plano recorren el registro', () {
    // Una conexión nueva aporta su refresco en `kConnectionUis`: ni `app.dart`
    // ni `background_refresh.dart` importan la interfaz de una conexión.
    for (final path in [
      'lib/src/app.dart',
      'lib/src/background_refresh.dart'
    ]) {
      final text = File(path).readAsStringSync();
      expect(text, contains('kConnectionUis'), reason: path);
      expect(text, isNot(contains('admob_card.dart')), reason: path);
    }
  });

  test('las pantallas guardan por su repositorio, no en los datos enteros', () {
    // Solo dos guardados cruzan temas a propósito, para que sean todo o nada:
    // textos + versión tras un envío, y textos + capturas al importar.
    const whole = {
      'versions/release_controller.dart',
      'listing/draft_import_flow.dart',
    };
    final features = Directory('lib/src/features');
    final direct = <String>{
      for (final f in features.listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') &&
            f.readAsStringSync().contains('localDataProvider.notifier'))
          f.path.substring(features.path.length + 1).replaceAll(r'\', '/'),
    };
    expect(direct, whole);
  });
}
