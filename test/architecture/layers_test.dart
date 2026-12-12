import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Las capas de `store_desk_core`: el dominio, los puertos y la capa de
// aplicación no conocen a los adaptadores ni a los clientes de las tiendas
// (`adapters/`, `data/`). La dependencia va siempre hacia dentro.
//
// Los archivos de [_pending] todavía la incumplen: vienen de antes de la
// revisión de arquitectura. La lista solo puede encoger: un archivo nuevo
// que importe un adaptador hace fallar la prueba, y uno que deja de hacerlo
// tiene que salir de la lista.

const _inner = ['core', 'domain', 'application', 'ports'];

const _pending = {
  'core/core_text.dart',
  'domain/apple_discount_plan.dart',
  'domain/desk_queries.dart',
  'domain/discount_apply.dart',
  'domain/discount_preparation.dart',
  'domain/discount_service.dart',
  'domain/listing_queries.dart',
  'domain/listing_service.dart',
  'domain/metrics_sync.dart',
  'domain/overview_service.dart',
  'domain/portfolio_overview.dart',
  'domain/pricing_service.dart',
  'domain/release_queries.dart',
  'domain/release_service.dart',
  'domain/screenshot_service.dart',
};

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

  test('el dominio no importa adaptadores ni clientes, salvo lo pendiente', () {
    expect(src.existsSync(), isTrue, reason: 'se ejecuta desde la raíz');
    final offenders = _offenders(src);
    expect(offenders.difference(_pending), isEmpty,
        reason: 'una capa de dentro no puede importar `data/` ni '
            '`adapters/`: define un puerto en `ports/`');
    expect(_pending.difference(offenders), isEmpty,
        reason: 'ya no importan adaptadores: quítalos de la lista');
  });

  test('los ingresos por anuncios dependen del puerto, no de AdMob', () {
    final text = File('${src.path}/domain/ad_revenue.dart').readAsStringSync();
    expect(text, contains("ports/ad_revenue_source.dart"));
    expect(text.toLowerCase(), isNot(contains('admob_client')));
  });
}
