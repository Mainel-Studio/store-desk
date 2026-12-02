import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Claves de usar y tirar, generadas con `openssl` en cada ejecución.
/// No se versiona ninguna clave, ni siquiera de prueba (constitución, principio 13).
class TestKeys {
  TestKeys._(this.ecPem, this.rsaPem);
  final String ecPem; // P-256, para el JWT ES256 de Apple
  final String rsaPem; // RSA 2048, para el JWT RS256 de Google

  static Future<TestKeys> generate() async {
    final dir = await Directory.systemTemp.createTemp('store_desk_keys');
    try {
      Future<String> gen(List<String> args, String name) async {
        final out = '${dir.path}/$name';
        final r = await Process.run('openssl', [...args, '-out', out]);
        if (r.exitCode != 0) {
          throw StateError('openssl falló (${r.exitCode}): ${r.stderr}');
        }
        return File(out).readAsString();
      }

      final ec = await gen([
        'genpkey',
        '-algorithm',
        'EC',
        '-pkeyopt',
        'ec_paramgen_curve:P-256'
      ], 'ec.pem');
      final rsa = await gen(
          ['genpkey', '-algorithm', 'RSA', '-pkeyopt', 'rsa_keygen_bits:2048'],
          'rsa.pem');
      return TestKeys._(ec, rsa);
    } finally {
      await dir.delete(recursive: true);
    }
  }
}

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// Una respuesta fija para una ruta.
class Route {
  Route(this.method, this.path, this.body,
      {this.status = 200, this.query = const {}, this.bodyContains, this.hold});
  final String method;
  final String path;
  final String body;
  final int status;

  /// Parámetros que la petición debe llevar (subconjunto).
  final Map<String, String> query;

  /// Si se da, el cuerpo de la petición debe contener este texto.
  final String? bodyContains;

  /// Si se da, la respuesta espera a que termine (simula una tienda lenta).
  final Future<void>? hold;

  bool matches(http.Request r) =>
      r.method == method &&
      r.url.path == path &&
      (bodyContains == null || r.body.contains(bodyContains!)) &&
      query.entries.every((e) => r.url.queryParameters[e.key] == e.value);
}

/// Servidor falso: responde según [routes] y guarda cada petición recibida.
/// Una petición sin ruta es un fallo del test, no una respuesta vacía.
class FakeStore {
  FakeStore(this.routes);
  final List<Route> routes;
  final List<http.Request> requests = [];

  late final http.Client client = MockClient((req) async {
    requests.add(req);
    for (final r in routes) {
      if (r.matches(req)) {
        if (r.hold != null) await r.hold;
        return http.Response(r.body, r.status,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
    }
    throw StateError('Petición inesperada: ${req.method} ${req.url}');
  });

  List<http.Request> to(String path) =>
      requests.where((r) => r.url.path == path).toList();
}

/// Respuesta del token de Google.
String googleToken() =>
    jsonEncode({'access_token': 'test-token', 'expires_in': 3600});
