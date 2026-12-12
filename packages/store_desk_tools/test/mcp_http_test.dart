// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';
import 'dart:io';

import 'package:store_desk_core/store_desk_core.dart';
import 'package:store_desk_tools/src/mcp.dart';
import 'package:store_desk_tools/src/mcp_http.dart';
import 'package:test/test.dart';

// El MCP servido por la app (spec mcp-en-ajustes): solo local, con clave, y
// las mismas respuestas que el MCP aparte.

const _key = 'clave-de-prueba';
const _local = LocalData(apps: [LinkedApp(id: 'L1', name: 'Uno')]);

DeskQueries _queries() => DeskQueries(
    planners: kPricePlanners,
    listing: kListingRequests,
    () async => _local,
    (_) => throw UnimplementedError());

const _init = {
  'jsonrpc': '2.0',
  'id': 1,
  'method': 'initialize',
  'params': {
    'protocolVersion': '2025-11-25',
    'capabilities': {},
    'clientInfo': {'name': 'test', 'version': '1'},
  },
};
const _initialized = {'jsonrpc': '2.0', 'method': 'notifications/initialized'};
const _listApps = {
  'jsonrpc': '2.0',
  'id': 2,
  'method': 'tools/call',
  'params': {'name': 'list_apps', 'arguments': {}},
};

class _Reply {
  _Reply(this.status, this.body, this.session);
  final int status;
  final String body;
  final String? session;
  Object? get json => jsonDecode(body);
}

void main() {
  late McpHttpServer server;
  late HttpClient client;

  setUp(() async {
    server = McpHttpServer(queries: _queries, key: _key, port: 0);
    await server.start();
    client = HttpClient();
  });
  tearDown(() async {
    client.close(force: true);
    await server.stop();
  });

  Future<_Reply> send(String method, Object? body,
      {String? key = _key,
      String? session,
      String path = kMcpPath,
      Map<String, String> headers = const {}}) async {
    final req = await client.openUrl(
        method, Uri.parse('http://127.0.0.1:${server.boundPort}$path'));
    if (key != null) req.headers.set('authorization', 'Bearer $key');
    if (session != null) req.headers.set('mcp-session-id', session);
    headers.forEach(req.headers.set);
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close();
    return _Reply(res.statusCode, await res.transform(utf8.decoder).join(),
        res.headers.value('mcp-session-id'));
  }

  Future<String> open() async {
    final r = await send('POST', _init);
    expect(r.status, 200);
    expect(r.session, isNotNull);
    expect((await send('POST', _initialized, session: r.session)).status, 202);
    return r.session!;
  }

  test('con la clave: inicia, lista herramientas y responde a list_apps',
      () async {
    final session = await open();
    final tools = await send(
        'POST', {'jsonrpc': '2.0', 'id': 3, 'method': 'tools/list'},
        session: session);
    expect(((tools.json as Map)['result'] as Map)['tools'], isNotEmpty);
    final r = await send('POST', _listApps, session: session);
    expect(r.status, 200);
    expect(jsonEncode(r.json), contains('L1'));
  });

  test('responde igual que el MCP aparte (stdio) con los mismos datos',
      () async {
    final session = await open();
    final http = (await send('POST', _listApps, session: session)).json;

    final stdio = McpSession(_queries());
    await stdio.handle(jsonEncode(_init));
    await stdio.handle(jsonEncode(_initialized));
    expect(http, await stdio.handle(jsonEncode(_listApps)));

    const list = {'jsonrpc': '2.0', 'id': 4, 'method': 'tools/list'};
    expect((await send('POST', list, session: session)).json,
        await stdio.handle(jsonEncode(list)));
  });

  test('sin clave o con una clave mala: 401 y ningún dato', () async {
    // Incluye una clave del mismo largo que la buena.
    for (final key in [null, 'mala', '${_key}x', '', 'clave-de-pruebb']) {
      final r = await send('POST', _init, key: key);
      expect(r.status, 401, reason: 'clave $key');
      expect(r.body, isEmpty);
      expect(r.session, isNull);
    }
  });

  test('401 dice cómo autenticarse; dos cabeceras Authorization: 401',
      () async {
    final req = await client.openUrl(
        'POST', Uri.parse('http://127.0.0.1:${server.boundPort}$kMcpPath'));
    req.headers.add('authorization', 'Bearer $_key');
    req.headers.add('authorization', 'Bearer $_key');
    req.write(jsonEncode(_init));
    final res = await req.close();
    await res.drain<void>();
    expect(res.statusCode, 401);
    expect(res.headers.value('www-authenticate'), 'Bearer');
  });

  test('un initialize inválido no abre sesión', () async {
    final r = await send('POST', {
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'initialize',
      'params': {},
    });
    expect(r.status, 200);
    expect((r.json as Map)['error'], isNotNull);
    expect(r.session, isNull);
  });

  test('una clave nueva invalida la anterior y sus sesiones', () async {
    final session = await open();
    server.key = 'otra';
    expect((await send('POST', _listApps, session: session)).status, 401);
    final r = await send('POST', _listApps, key: 'otra', session: session);
    expect(r.status, 404, reason: 'la sesión de la clave vieja ya no existe');
    expect((await send('POST', _init, key: 'otra')).status, 200);
  });

  test('Origin o Host que no son de este Mac: 403', () async {
    expect(
        (await send('POST', _init, headers: {'origin': 'https://evil.example'}))
            .status,
        403);
    expect(
        (await send('POST', _init, headers: {'host': 'evil.example'})).status,
        403);
    expect(
        (await send('POST', _init,
                headers: {'origin': 'http://localhost:3000'}))
            .status,
        200);
  });

  test('sin sesión, sesión desconocida, otra ruta y GET', () async {
    expect((await send('POST', _listApps)).status, 400);
    expect((await send('POST', _listApps, session: 'x')).status, 404);
    expect((await send('POST', _init, path: '/otra')).status, 404);
    expect((await send('GET', null)).status, 405);
  });

  test('DELETE cierra la sesión', () async {
    final session = await open();
    expect((await send('DELETE', null, session: session)).status, 200);
    expect((await send('POST', _listApps, session: session)).status, 404);
  });

  test('un cuerpo de más de 1 MiB: 413', () async {
    final r = await send('POST', {'x': 'a' * (1024 * 1024 + 10)});
    expect(r.status, 413);
  });

  test('solo escucha en 127.0.0.1 y, parado, no conecta', () async {
    expect(server.boundAddress, InternetAddress.loopbackIPv4);
    final port = server.boundPort!;
    await server.stop();
    expect(server.running, isFalse);
    await expectLater(Socket.connect(InternetAddress.loopbackIPv4, port),
        throwsA(isA<SocketException>()));
  });

  test('puerto ocupado: start lanza SocketException', () async {
    final other =
        McpHttpServer(queries: _queries, key: _key, port: server.boundPort!);
    await expectLater(other.start(), throwsA(isA<SocketException>()));
  });

  test('la clave nueva es aleatoria y larga', () {
    final a = newMcpKey(), b = newMcpKey();
    expect(a, isNot(b));
    expect(a.length, greaterThanOrEqualTo(43));
    expect(mcpUrl(), 'http://127.0.0.1:37650/mcp');
  });
}
