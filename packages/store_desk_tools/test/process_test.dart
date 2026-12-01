// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:store_desk_core/store_desk_core.dart';
import 'package:test/test.dart';

final _package = Directory.current.absolute;
late Directory _sandbox;
late File _catalog;
late String _originalCatalog;

final _fixtures = const LocalData(
  apps: [
    LinkedApp(
      id: 'demo',
      name: 'Demo',
      appleAppId: 'demo',
      googlePackage: 'example.demo',
    ),
    LinkedApp(id: 'failure', name: 'Fallo', appleAppId: 'failure'),
    LinkedApp(
      id: 'pricing',
      name: 'Precios',
      appleAppId: 'pricing',
      googlePackage: 'com.ejemplo.juego',
    ),
  ],
);

Map<String, String> get _environment => {
      'HOME': _sandbox.path,
      'STORE_DESK_TEST_CATALOG': _catalog.path,
    };

String _entry(String path) => '${_package.path}/$path';

Future<ProcessResult> _cli(List<String> args, {bool fixture = true}) {
  final entry = fixture
      ? [_entry('test/fixture_entry.dart'), 'cli']
      : [_entry('bin/store_desk.dart')];
  return Process.run(Platform.resolvedExecutable, [...entry, ...args],
      workingDirectory: _sandbox.path, environment: _environment);
}

Map<String, dynamic> _json(String text) =>
    jsonDecode(text) as Map<String, dynamic>;

class _StdioClient {
  _StdioClient(this.process)
      : messages = StreamIterator(
          process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter()),
        ),
        errors = process.stderr.transform(utf8.decoder).join();

  final Process process;
  final StreamIterator<String> messages;
  final Future<String> errors;
  int _id = 0;

  void send(Object? message) => process.stdin.writeln(jsonEncode(message));

  Future<Map<String, dynamic>> _read() async {
    expect(
        await messages.moveNext().timeout(const Duration(seconds: 10)), isTrue);
    return _json(messages.current);
  }

  Future<Map<String, dynamic>> request(String method,
      [Map<String, Object?>? params]) async {
    final id = ++_id;
    send({
      'jsonrpc': '2.0',
      'id': id,
      'method': method,
      if (params != null) 'params': params,
    });
    final response = await _read();
    expect(response['jsonrpc'], '2.0');
    expect(response['id'], id);
    return response;
  }

  Future<void> initialize(String version) async {
    final response = await request('initialize', {
      'protocolVersion': version,
      'capabilities': <String, Object?>{},
      'clientInfo': {'name': 'store-desk-test', 'version': '1'},
    });
    expect(response['result']['protocolVersion'], version);
    send({'jsonrpc': '2.0', 'method': 'notifications/initialized'});
  }

  Future<Map<String, dynamic>> tool(
    String name, [
    Map<String, Object?> arguments = const {},
  ]) async =>
      (await request('tools/call', {
        'name': name,
        'arguments': arguments,
      }))['result'] as Map<String, dynamic>;

  Future<void> expectParseError() async {
    process.stdin.writeln('{');
    expect((await _read())['error']['code'], -32700);
  }

  Future<void> close() async {
    await process.stdin.close();
    expect(await messages.moveNext().timeout(const Duration(seconds: 10)),
        isFalse);
    expect(await process.exitCode.timeout(const Duration(seconds: 10)), 0);
    expect(await errors, isEmpty);
  }
}

Future<_StdioClient> _mcp({bool fixture = true}) async {
  final process = await Process.start(
    Platform.resolvedExecutable,
    fixture
        ? [_entry('test/fixture_entry.dart'), 'mcp']
        : [_entry('bin/store_desk_mcp.dart')],
    workingDirectory: _sandbox.path,
    environment: _environment,
  );
  addTearDown(process.kill);
  return _StdioClient(process);
}

void main() {
  setUp(() async {
    _sandbox = await Directory.systemTemp.createTemp('store-desk-tools-');
    _catalog = File(
      '${_sandbox.path}/Library/Application Support/com.mainelstudio.store-desk/store_desk.json',
    );
    await _catalog.parent.create(recursive: true);
    _originalCatalog = jsonEncode(_fixtures.toJson());
    await _catalog.writeAsString(_originalCatalog);
    addTearDown(() => _sandbox.delete(recursive: true));
  });
  test('la CLI de producción ofrece ayuda sin ejecutar la GUI', () async {
    final result = await _cli(['--help'], fixture: false);
    expect(result.exitCode, 0);
    expect(result.stdout, contains('prices preview'));
    expect(result.stderr, isEmpty);
  });

  test('CLI de prueba conserva datos parciales y códigos de salida', () async {
    final text = await _cli(['apps', 'list']);
    expect(text.exitCode, 0);
    expect(text.stdout, contains('demo'));

    final partial = await _cli(['products', 'list', '--app', 'demo', '--json']);
    expect(partial.exitCode, 3);
    expect(_json(partial.stdout as String), {
      'status': 'partial',
      'data': [
        {
          'productKey': 'apple:iap:demo',
          'store': 'apple',
          'kind': 'iap',
          'productId': 'demo',
          'name': 'Compra',
          'state': 'READY',
          'editable': true,
        }
      ],
      'issues': [
        {
          'code': 'store_unavailable',
          'message': 'No se pudo consultar Google Play.',
          'store': 'google',
        }
      ],
    });
    expect(partial.stderr, isEmpty);

    final invalid = await _cli(['products', 'list', '--json']);
    expect(invalid.exitCode, 2);
    expect(_json(invalid.stdout as String)['issues'].first['code'],
        'invalid_input');

    final failure = await _cli([
      'prices',
      'preview',
      '--app',
      'failure',
      '--product',
      'apple:iap:demo',
      '--json',
    ]);
    expect(failure.exitCode, 1);
    expect(failure.stdout, isNot(contains('sentinel-sensitive-secret')));
  });

  test('MCP de producción negocia y anuncia sus herramientas en stdio',
      () async {
    final client = await _mcp(fixture: false);
    await client.initialize('2025-11-25');
    final listing = await client.request('tools/list');
    expect(
      (listing['result']['tools'] as List).map((tool) => tool['name']),
      ['list_apps', 'list_products', 'preview_prices'],
    );
    await client.close();
  });

  test('CLI y MCP de producción leen el catálogo del mismo usuario', () async {
    final client = await _mcp(fixture: false);
    await client.initialize('2025-11-25');
    final apps = await _cli(['apps', 'list', '--json'], fixture: false);
    expect(apps.exitCode, 0);
    expect((await client.tool('list_apps'))['structuredContent'],
        _json(apps.stdout as String));
    await _catalog.writeAsString(jsonEncode(const LocalData().toJson()));
    expect(
        (await client.tool('list_apps'))['structuredContent']['data'], isEmpty);
    await client.close();
  }, skip: !Platform.isMacOS);

  test('MCP conserva resultados CLI y los errores de protocolo quedan en JSON',
      () async {
    final client = await _mcp();
    await client.expectParseError();
    await client.initialize('2025-11-25');
    final apps = await _cli(['apps', 'list', '--json']);
    expect((await client.tool('list_apps'))['structuredContent'],
        _json(apps.stdout as String));

    final products = await client.tool('list_products', {'appId': 'demo'});
    expect(products['structuredContent']['status'], 'partial');
    expect(products['isError'], false);

    final preview = await _cli([
      'prices',
      'preview',
      '--app',
      'demo',
      '--product',
      'apple:iap:demo',
      '--base-usd',
      '4.99',
      '--intensity',
      '50',
      '--google-extended-limit',
      'false',
      '--territories=US',
      '--json',
    ]);
    expect(preview.exitCode, 0);
    final result = await client.tool('preview_prices', {
      'appId': 'demo',
      'productKey': 'apple:iap:demo',
      'baseUsd': 4.99,
      'settings': {'intensity': 50, 'googleExtendedLimit': false},
      'territories': ['US'],
    });
    expect(result['structuredContent'], _json(preview.stdout as String));
    final data = result['structuredContent']['data'];
    expect(data['writeCount'], 1);
    expect(
        data['rows'].single['proposed'], {'amount': 4.99, 'currency': 'USD'});
    final noChanges = await client.tool('preview_prices', {
      'appId': 'demo',
      'productKey': 'apple:iap:demo',
      'territories': <String>[],
    });
    expect(noChanges['structuredContent']['data']['writeCount'], 0);
    expect(await _catalog.readAsString(), _originalCatalog);

    final invalid = await client.tool('preview_prices', {
      'appId': 'demo',
      'productKey': 'apple:iap:demo',
      'settings': {'googleExtendedLimit': 'false'},
    });
    expect(invalid['isError'], true);
    expect(
        invalid['structuredContent']['issues'].first['code'], 'invalid_input');

    final failure = await client.tool('preview_prices', {
      'appId': 'failure',
      'productKey': 'apple:iap:demo',
    });
    expect(failure['isError'], true);
    expect(jsonEncode(failure), isNot(contains('sentinel-sensitive-secret')));
    await client.close();
  });

  final cases = {
    'apple:iap:demo': '/v1/inAppPurchasePriceSchedules',
    'apple:subscription:premium': '/v1/subscriptionPrices',
    'google:iap:coins_100:buy': '/onetimeproducts/coins_100',
    'google:iap:coins_legacy': '/inappproducts/coins_legacy',
    'google:subscription:premium:monthly': '/subscriptions/premium',
  };
  for (final MapEntry(:key, :value) in cases.entries) {
    test('CLI y MCP preparan el mismo plan para $key', () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      final cli = await _cli([
        'prices',
        'preview',
        '--app',
        'pricing',
        '--product',
        key,
        '--base-usd',
        '4.99',
        '--territories',
        'US',
        '--json',
      ]);
      final mcp = await client.tool('preview_prices', {
        'appId': 'pricing',
        'productKey': key,
        'baseUsd': 4.99,
        'territories': ['US'],
      });
      expect(cli.exitCode, 0);
      expect(mcp['structuredContent'], _json(cli.stdout as String));
      final data = mcp['structuredContent']['data'];
      expect(data['writeCount'], 1);
      expect(data['writes'].single['url'], contains(value));
      expect(await _catalog.readAsString(), _originalCatalog);
      await client.close();
    });
  }

  test('MCP antiguo recibe contenido textual JSON', () async {
    final client = await _mcp();
    await client.initialize('2025-03-26');
    final result = await client.tool('list_apps');
    expect(result, isNot(contains('structuredContent')));
    final content = result['content'] as List;
    expect(_json(content.single['text'] as String)['status'], 'ok');
    client.send([
      {'jsonrpc': '2.0', 'method': 'ping', 'id': 'one'},
      {'jsonrpc': '2.0', 'method': 'ping', 'id': 'two'},
    ]);
    expect(await client.messages.moveNext(), isTrue);
    expect(jsonDecode(client.messages.current), [
      {'jsonrpc': '2.0', 'id': 'one', 'result': <String, Object?>{}},
      {'jsonrpc': '2.0', 'id': 'two', 'result': <String, Object?>{}},
    ]);
    await client.close();
  });
}
