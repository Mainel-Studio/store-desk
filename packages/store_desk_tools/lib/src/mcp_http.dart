// SPDX-License-Identifier: GPL-3.0-only
//
// El MCP servido por la app del Mac (spec mcp-en-ajustes): transporte
// «Streamable HTTP» del protocolo, solo con respuestas JSON (sin SSE).
// https://modelcontextprotocol.io/specification/2025-11-25/basic/transports
//
// Solo escucha en este Mac, exige la clave en `Authorization: Bearer …` y
// rechaza `Host` y `Origin` que no sean locales (protección contra DNS
// rebinding, que el protocolo exige). Nunca escribe la clave en ningún sitio.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:store_desk_core/store_desk_core.dart';

import 'mcp.dart';

/// Puerto fijo del MCP de la app: la configuración del agente no cambia.
const kMcpPort = 37650;

/// Ruta del MCP en el servidor.
const kMcpPath = '/mcp';

/// La dirección que se copia en el agente.
String mcpUrl([int port = kMcpPort]) => 'http://127.0.0.1:$port$kMcpPath';

/// Una clave nueva: 32 bytes aleatorios en base64url, sin relleno.
String newMcpKey([Random? random]) {
  final r = random ?? Random.secure();
  final bytes = List<int>.generate(32, (_) => r.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

const _maxBody = 1024 * 1024;
const _maxSessions = 64;
const _localHosts = {'127.0.0.1', 'localhost', '::1', '[::1]'};

class McpHttpServer {
  McpHttpServer({
    required this.queries,
    required String key,
    this.port = kMcpPort,
  }) : _key = utf8.encode('Bearer $key');

  /// Las consultas de cada sesión nueva.
  final DeskQueries Function() queries;

  /// El puerto pedido (0 en los tests: uno libre cualquiera).
  final int port;

  List<int> _key;
  HttpServer? _server;
  final _sessions = <String, McpSession>{};

  /// El puerto en el que escucha, o null si está parado.
  int? get boundPort => _server?.port;

  /// La dirección en la que escucha (siempre la de este equipo).
  InternetAddress? get boundAddress => _server?.address;

  bool get running => _server != null;

  /// Cambia la clave: la anterior deja de valer al momento, y las sesiones
  /// abiertas con ella se cierran.
  set key(String key) {
    _key = utf8.encode('Bearer $key');
    _sessions.clear();
  }

  /// Empieza a escuchar. Lanza [SocketException] si el puerto está ocupado.
  Future<void> start() async {
    if (_server != null) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    server.autoCompress = false;
    _server = server;
    server.listen((request) {
      _handle(request).catchError((Object _) async {
        try {
          request.response.statusCode = HttpStatus.internalServerError;
          await request.response.close();
        } catch (_) {}
      });
    });
  }

  /// Deja de escuchar y cierra las conexiones abiertas.
  Future<void> stop() async {
    final server = _server;
    _server = null;
    _sessions.clear();
    await server?.close(force: true);
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    if (!_isLocal(request)) {
      return _reply(response, HttpStatus.forbidden);
    }
    if (!_authorized(request)) {
      response.headers.set(HttpHeaders.wwwAuthenticateHeader, 'Bearer');
      return _reply(response, HttpStatus.unauthorized);
    }
    if (request.uri.path != kMcpPath) {
      return _reply(response, HttpStatus.notFound);
    }
    switch (request.method) {
      case 'POST':
        return _post(request);
      case 'DELETE':
        final id = request.headers.value('mcp-session-id');
        final known = id != null && _sessions.remove(id) != null;
        return _reply(response, known ? HttpStatus.ok : HttpStatus.notFound);
      default:
        response.headers.set(HttpHeaders.allowHeader, 'POST, DELETE');
        return _reply(response, HttpStatus.methodNotAllowed);
    }
  }

  Future<void> _post(HttpRequest request) async {
    final response = request.response;
    final body = await _readBody(request);
    if (body == null) {
      return _reply(response, HttpStatus.requestEntityTooLarge);
    }
    final String text;
    try {
      text = utf8.decode(body);
    } on FormatException {
      return _reply(response, HttpStatus.badRequest);
    }

    Object? message;
    try {
      message = jsonDecode(text);
    } on FormatException {
      message = null;
    }
    final isInitialize = message is Map && message['method'] == 'initialize';

    final McpSession session;
    String? newId;
    if (isInitialize) {
      session = McpSession(queries());
      newId = _newSessionId();
    } else {
      final id = request.headers.value('mcp-session-id');
      if (id == null) return _reply(response, HttpStatus.badRequest);
      final known = _sessions[id];
      if (known == null) return _reply(response, HttpStatus.notFound);
      session = known;
    }

    final reply = await session.handle(text);
    if (newId != null && reply is Map && reply.containsKey('result')) {
      if (_sessions.length >= _maxSessions) {
        _sessions.remove(_sessions.keys.first);
      }
      _sessions[newId] = session;
      response.headers.set('Mcp-Session-Id', newId);
    }
    if (reply == null) return _reply(response, HttpStatus.accepted);
    response.statusCode = HttpStatus.ok;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(reply));
    await response.close();
  }

  /// El cuerpo, o null si pasa de 1 MiB. Lo que sobra se lee y se descarta
  /// sin guardarlo, para poder responder 413 (la clave ya se comprobó).
  Future<List<int>?> _readBody(HttpRequest request) async {
    final bytes = <int>[];
    var tooLarge = request.contentLength > _maxBody;
    await for (final chunk in request) {
      if (tooLarge) continue;
      bytes.addAll(chunk);
      if (bytes.length > _maxBody) {
        tooLarge = true;
        bytes.clear();
      }
    }
    return tooLarge ? null : bytes;
  }

  bool _isLocal(HttpRequest request) {
    final host = request.headers.host;
    if (host == null || !_localHosts.contains(host)) return false;
    final origin = request.headers.value('origin');
    if (origin == null) return true;
    final uri = Uri.tryParse(origin);
    return uri != null && _localHosts.contains(uri.host);
  }

  /// Compara la cabecera con la clave en tiempo constante.
  bool _authorized(HttpRequest request) {
    final values = request.headers[HttpHeaders.authorizationHeader];
    if (values == null || values.length != 1) return false;
    final got = utf8.encode(values.single);
    var diff = got.length ^ _key.length;
    for (var i = 0; i < _key.length; i++) {
      diff |= _key[i] ^ (i < got.length ? got[i] : 0);
    }
    return diff == 0;
  }

  String _newSessionId() {
    final r = Random.secure();
    return List.generate(
        16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _reply(HttpResponse response, int status) async {
    response.statusCode = status;
    await response.close();
  }
}
