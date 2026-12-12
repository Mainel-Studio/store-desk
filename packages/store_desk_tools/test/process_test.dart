// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:store_desk_core/store_desk_core.dart';
import 'package:test/test.dart';

import 'texts_fixture.dart';
import 'versions_fixture.dart';
import 'screenshots_fixture.dart';

final _package = Directory.current.absolute;
late Directory _sandbox;

/// Los tres programas que arrancan las pruebas, compilados a kernel una sola
/// vez en `setUpAll`. Arrancar `dart programa.dart` compila todo el paquete en
/// cada proceso (unos 4 s); con el `.dill` ya hecho arranca en una fracción.
late Directory _snapshots;
final _programs = {
  'fixture': 'test/fixture_entry.dart',
  'cli': 'bin/store_desk.dart',
  'mcp': 'bin/store_desk_mcp.dart',
};
late File _catalog;
late String _originalCatalog;

final _fixtures = LocalData(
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
    ...textsLocal.apps,
    ...versionsApps,
    shotsApp,
  ],
  screenshots: shotsLocal,
  listingDrafts: textsLocal.listingDrafts,
  googleListingCache: textsLocal.googleListingCache,
  googleTracksCache: versionsTracksCache,
);

Map<String, String> get _environment => {
      'HOME': _sandbox.path,
      'STORE_DESK_TEST_CATALOG': _catalog.path,
      'STORE_DESK_TEST_FIXTURES': '${_package.path}/../../test/fixtures',
    };

String _entry(String program) => '${_snapshots.path}/$program.dill';

Future<void> _compilePrograms() async {
  _snapshots = await Directory.systemTemp.createTemp('store-desk-snapshots-');
  await Future.wait(_programs.entries.map((program) async {
    final result = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      '--output',
      _entry(program.key),
      '${_package.path}/${program.value}',
    ]);
    if (result.exitCode != 0) {
      throw StateError('No compila ${program.value}:\n'
          '${result.stdout}\n${result.stderr}');
    }
  }));
}

Future<ProcessResult> _cli(List<String> args, {bool fixture = true}) {
  final entry = fixture ? [_entry('fixture'), 'cli'] : [_entry('cli')];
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
    fixture ? [_entry('fixture'), 'mcp'] : [_entry('mcp')],
    workingDirectory: _sandbox.path,
    environment: _environment,
  );
  addTearDown(process.kill);
  return _StdioClient(process);
}

void main() {
  setUpAll(_compilePrograms);
  tearDownAll(() => _snapshots.delete(recursive: true));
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
      [
        'list_apps',
        'list_products',
        'preview_prices',
        'list_texts',
        'preview_texts',
        'list_versions',
        'list_screenshots',
        'ads_revenue',
      ],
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

  group('textos de la ficha', () {
    File opened() => File('${_sandbox.path}/opened.log');
    String openedLog() =>
        opened().existsSync() ? opened().readAsStringSync() : '';

    /// El JSON que sale de la función compartida con la app de escritorio
    /// (`previewListingPlan`), con las lecturas que sirve el entorno.
    Map<String, Object?> expectedPreview(LinkedApp app, {bool cache = true}) {
      final preview = previewListingPlan(
        requests: kListingRequests,
        app,
        apple: app.appleAppId == null ? null : textsAppleFor(app.id),
        google: cache ? _fixtures.googleListingCache[app.id]?.snapshot : null,
        draft: _fixtures.listingDrafts[app.id] ?? ListingDraft(),
      );
      return {
        'steps': [
          for (final s in preview.plan.steps)
            {
              'store': s.store.name,
              'kind': s.kind.name,
              'method': s.request.method,
              'url': s.request.url,
              'body': s.request.body,
              'changes': [
                for (final c in s.changes)
                  {
                    'key': c.key.toKeyString(),
                    'before': c.before,
                    'after': c.after,
                  },
              ],
            },
        ],
        'skipped': [
          for (final k in preview.skipped)
            {'key': k.key.toKeyString(), 'reason': k.reason},
        ],
        'conflicts': [
          for (final c in preview.plan.conflicts)
            {
              'key': c.key.toKeyString(),
              'base': c.base,
              'current': c.current,
              'mine': c.mine,
            },
        ],
      };
    }

    void expectNoGoogleClient() {
      expect(openedLog(), isNot(contains('google')));
    }

    test('preview devuelve el de la función compartida y no envía nada',
        () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      final cli = await _cli(['texts', 'preview', '--app', 'texts', '--json']);
      expect(cli.exitCode, 0);
      final data = _json(cli.stdout as String)['data'] as Map<String, dynamic>;
      final expected = expectedPreview(textsApp);
      expect((expected['steps'] as List), isNotEmpty);
      expect((expected['skipped'] as List), isNotEmpty);
      expect(data['steps'], expected['steps']);
      expect(data['skipped'], expected['skipped']);
      expect(data['conflicts'], expected['conflicts']);
      expect(data['google'], {
        'read': true,
        'readAt': textsGoogleReadAt.toIso8601String(),
      });
      final mcp = await client.tool('preview_texts', {'appId': 'texts'});
      expect(mcp['structuredContent'], _json(cli.stdout as String));
      expect(mcp['isError'], false);
      expect(await _catalog.readAsString(), _originalCatalog);
      expectNoGoogleClient();
      await client.close();
    });

    // CA-12: la simulación de CLI y MCP es la de la app, no el plan en bruto.
    for (final c in [
      ('conflict', textsConflictApp, 'Apple cambió el nombre en la consola'),
      ('already', textsAlreadyApp, 'la caché de Google ya iguala al borrador'),
      ('missing', textsMissingApp, 'un obligatorio vacío sin tocar'),
    ]) {
      test('preview de ${c.$3} es la simulación compartida', () async {
        final expected = expectedPreview(c.$2);
        final cli = await _cli(['texts', 'preview', '--app', c.$1, '--json']);
        expect(cli.exitCode, 0);
        final data =
            _json(cli.stdout as String)['data'] as Map<String, dynamic>;
        expect(data['steps'], expected['steps']);
        expect(data['skipped'], expected['skipped']);
        expect(data['conflicts'], expected['conflicts']);
        final client = await _mcp();
        await client.initialize('2025-11-25');
        final mcp = await client.tool('preview_texts', {'appId': c.$1});
        expect(mcp['structuredContent'], _json(cli.stdout as String));
        await client.close();
        switch (c.$1) {
          case 'conflict':
            expect(data['steps'], isEmpty);
            expect(data['conflicts'], hasLength(1));
            expect(data['conflicts'][0]['current'], 'Renombrada en consola');
          case 'already':
            expect(data['steps'], isEmpty);
            expect(data['skipped'], isEmpty);
            expect(data['conflicts'], isEmpty);
          case 'missing':
            expect(data['steps'], isEmpty);
            expect(
              (data['skipped'] as List).map((s) => s['reason']),
              everyElement(startsWith('missingRequired')),
            );
            expect(data['skipped'], isNotEmpty);
        }
      });
    }

    test('sin lectura de Google lo dice y simula con lo que hay', () async {
      final cli =
          await _cli(['texts', 'preview', '--app', 'nocache', '--json']);
      expect(cli.exitCode, 0);
      final data = _json(cli.stdout as String)['data'] as Map<String, dynamic>;
      expect(data['google'], {'read': false, 'readAt': null});
      final expected = expectedPreview(textsNoCacheApp, cache: false);
      expect(data['steps'], expected['steps']);
      expect(data['skipped'], expected['skipped']);
      expect(await _catalog.readAsString(), _originalCatalog);
      expectNoGoogleClient();
    });

    test('sin borrador el plan queda vacío', () async {
      final cli =
          await _cli(['texts', 'preview', '--app', 'textsclean', '--json']);
      expect(cli.exitCode, 0);
      final data = _json(cli.stdout as String)['data'] as Map<String, dynamic>;
      expect(data['steps'], isEmpty);
      expect(data['skipped'], isEmpty);
      expect(data, isNot(contains('google')));
    });

    test('list muestra valor actual y borrador, y la fecha de Google',
        () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      final cli = await _cli(['texts', 'list', '--app', 'texts', '--json']);
      expect(cli.exitCode, 0);
      final data = _json(cli.stdout as String)['data'] as Map<String, dynamic>;
      expect(data['appId'], 'texts');
      final apple = data['apple'] as Map<String, dynamic>;
      expect(apple['platform'], 'IOS');
      expect(apple['locales']['en-US']['appleName'],
          {'current': 'Demo', 'draft': 'Demo Pro'});
      expect(apple['locales']['en-US']['appleSubtitle'], {'current': 'Sub'});
      final google = data['google'] as Map<String, dynamic>;
      expect(google['read'], true);
      expect(google['readAt'], textsGoogleReadAt.toIso8601String());
      expect(google['locales']['en-US']['googleTitle'],
          {'current': 'Demo', 'draft': 'Demo Play'});
      expect(google['locales']['en-US']['googleFullDescription'],
          {'current': 'Larga'});
      final mcp = await client.tool('list_texts', {'appId': 'texts'});
      expect(mcp['structuredContent'], _json(cli.stdout as String));
      expect(await _catalog.readAsString(), _originalCatalog);
      expectNoGoogleClient();
      await client.close();
    });

    test(
        'list sin lectura de Google marca «sin lectura» y conserva el borrador',
        () async {
      final cli = await _cli(['texts', 'list', '--app', 'nocache', '--json']);
      expect(cli.exitCode, 0);
      final google = _json(cli.stdout as String)['data']['google'];
      expect(google['read'], false);
      expect(google['readAt'], isNull);
      expect(google['locales']['en-US']['googleTitle'], {'draft': 'Demo Play'});
      expectNoGoogleClient();
    });

    test('una app solo de Google no abre ningún cliente ni lee App Store',
        () async {
      final cli =
          await _cli(['texts', 'list', '--app', 'googleonly', '--json']);
      expect(cli.exitCode, 0);
      final data = _json(cli.stdout as String)['data'] as Map<String, dynamic>;
      expect(data, isNot(contains('apple')));
      expect(data['google']['read'], true);
      expect(openedLog(), isNot(contains('readAppleListing')));
      expectNoGoogleClient();
    });

    test('el error de lectura de App Store se informa tal cual', () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      for (final command in ['list', 'preview']) {
        final cli =
            await _cli(['texts', command, '--app', 'textsfail', '--json']);
        expect(cli.exitCode, 1);
        final result = _json(cli.stdout as String);
        expect(result['status'], 'error');
        expect(result['data'], isNull);
        final issue = result['issues'].single as Map<String, dynamic>;
        expect(issue['code'], 'store_unavailable');
        expect(issue['store'], 'apple');
        expect(issue['message'], contains('403'));
        expect(cli.stdout, isNot(contains('sentinel-sensitive-secret')));
        final mcp =
            await client.tool('${command}_texts', {'appId': 'textsfail'});
        expect(mcp['isError'], true);
        expect(mcp['structuredContent'], result);
      }
      expectNoGoogleClient();
      await client.close();
    });

    test('un ArgumentError o RangeError de la lectura es fallo de tienda',
        () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      for (final command in ['list', 'preview']) {
        for (final extra in [
          <String>[],
          ['--platform', 'IOS'],
        ]) {
          final cli = await _cli(
              ['texts', command, '--app', 'textsargerr', ...extra, '--json']);
          expect(cli.exitCode, 1, reason: '$command $extra');
          final result = _json(cli.stdout as String);
          final issue = result['issues'].single as Map<String, dynamic>;
          expect(issue['code'], 'store_unavailable');
          expect(issue['store'], 'apple');
          expect(cli.stdout, isNot(contains('sentinel-sensitive-secret')));
          final mcp = await client.tool('${command}_texts', {
            'appId': 'textsargerr',
            if (extra.isNotEmpty) 'platform': 'IOS',
          });
          expect(mcp['isError'], true);
          expect(mcp['structuredContent'], result);
        }
      }
      await client.close();
    });

    test('la plataforma se pasa a la lectura de App Store', () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      await _cli(['texts', 'list', '--app', 'texts', '--platform', 'IOS']);
      await client.tool('preview_texts', {'appId': 'texts', 'platform': 'IOS'});
      final lines = openedLog()
          .split('\n')
          .where((l) => l.startsWith('readAppleListing'));
      expect(lines, [
        'readAppleListing texts platform=IOS',
        'readAppleListing texts platform=IOS'
      ]);
      await client.close();
    });

    test('una plataforma que la app no tiene o vacía es entrada inválida',
        () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      for (final command in ['list', 'preview']) {
        for (final platform in ['TV_OS', '', '  ']) {
          final cli = await _cli([
            'texts',
            command,
            '--app',
            'twoplat',
            '--platform',
            platform,
            '--json'
          ]);
          expect(cli.exitCode, 2, reason: '$command "$platform"');
          final result = _json(cli.stdout as String);
          expect(result['issues'].first['code'], 'invalid_input');
          final mcp = await client.tool(
              '${command}_texts', {'appId': 'twoplat', 'platform': platform});
          expect(mcp['isError'], true);
          expect(mcp['structuredContent'], result);
        }
      }
      await client.close();
    });

    test('list enseña el borrador de la plataforma del plan, no el primero',
        () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      Future<Map<String, dynamic>> apple(List<String> extra) async {
        final cli = await _cli(
            ['texts', 'list', '--app', 'twoplat', ...extra, '--json']);
        expect(cli.exitCode, 0);
        return _json(cli.stdout as String)['data']['apple']
            as Map<String, dynamic>;
      }

      var read = await apple([]);
      expect(read['platform'], 'IOS');
      expect(read['readPlatform'], 'IOS');
      expect(read['locales']['en-US']['appleName'],
          {'current': 'Demo', 'draft': 'Nombre iOS'});
      read = await apple(['--platform', 'MAC_OS']);
      expect(read['platform'], 'MAC_OS');
      expect(read['locales']['en-US']['appleName'],
          {'current': 'Demo', 'draft': 'Nombre Mac'});
      // Con versión pendiente de MAC_OS el plan actúa sobre MAC_OS aunque la
      // lectura sea IOS; el borrador sin plataforma también se enseña.
      final pending =
          await _cli(['texts', 'list', '--app', 'pending', '--json']);
      expect(pending.exitCode, 0);
      final pendingApple = _json(pending.stdout as String)['data']['apple'];
      expect(pendingApple['platform'], 'MAC_OS');
      expect(pendingApple['readPlatform'], 'IOS');
      final texts = _json(pending.stdout as String)['data']['apple']['locales']
          ['en-US'] as Map<String, dynamic>;
      expect(texts['appleName'], {'current': 'Demo', 'draft': 'Nombre Mac'});
      expect(texts['appleSubtitle'], {'current': 'Sub', 'draft': 'Sub nuevo'});
      final mcp = await client
          .tool('list_texts', {'appId': 'twoplat', 'platform': 'MAC_OS'});
      expect(
          mcp['structuredContent']['data']['apple']['locales']['en-US']
              ['appleName'],
          {'current': 'Demo', 'draft': 'Nombre Mac'});
      await client.close();
    });

    test('--help de texts preview enseña las opciones de textos', () async {
      for (final command in ['list', 'preview']) {
        final cli = await _cli(['texts', command, '--help']);
        expect(cli.exitCode, 0);
        final out = cli.stdout as String;
        expect(out, contains('--platform'));
        expect(out, contains('IOS|MAC_OS'));
        expect(out, isNot(contains('--territories')));
        expect(out, isNot(contains('--base-usd')));
      }
      for (final args in [
        ['prices', 'preview', '--help'],
        ['prices', 'preview', '--app', 'texts', '--help'],
      ]) {
        final prices = await _cli(args);
        expect(prices.stdout as String, contains('--territories'),
            reason: '$args');
      }
    });

    test('entrada inválida: app desconocida, sin --app, MCP con extras',
        () async {
      final unknown = await _cli(['texts', 'list', '--app', 'nope', '--json']);
      expect(unknown.exitCode, 2);
      expect(_json(unknown.stdout as String)['issues'].first['code'],
          'invalid_input');
      final missing = await _cli(['texts', 'preview', '--json']);
      expect(missing.exitCode, 2);
      final sub = await _cli(['texts', '--json']);
      expect(sub.exitCode, 2);
      final client = await _mcp();
      await client.initialize('2025-11-25');
      final extra =
          await client.tool('list_texts', {'appId': 'texts', 'write': true});
      expect(extra['isError'], true);
      expect(
          extra['structuredContent']['issues'].first['code'], 'invalid_input');
      final none = await client.tool('preview_texts', {'appId': 'nope'});
      expect(none['isError'], true);
      expect(openedLog(), isNot(contains('readAppleListing')));
      await client.close();
    });
  });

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
  group('versiones', () {
    File opened() => File('${_sandbox.path}/opened.log');
    String openedLog() =>
        opened().existsSync() ? opened().readAsStringSync() : '';

    test('CLI y MCP devuelven lo mismo, sin tocar Google', () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      final cli =
          await _cli(['versions', 'list', '--app', 'versions', '--json']);
      expect(cli.exitCode, 0);
      final json = _json(cli.stdout as String);
      expect(json['status'], 'ok');
      final data = json['data'] as Map<String, dynamic>;
      expect(data['apple'], {
        'platforms': ['IOS', 'MAC_OS']
      });
      expect(data['google'], {
        'read': true,
        'readAt': versionsGoogleReadAt.toIso8601String(),
      });
      final versions = data['versions'] as List;
      expect(versions.map((v) => v['version']), ['2.3.0', '2.2.0']);
      final latest = versions[0] as Map<String, dynamic>;
      expect((latest['apple'] as List).single['status'], 'draft');
      expect((latest['google'] as List).single['track'], 'internal');
      final live = versions[1] as Map<String, dynamic>;
      expect(
          (live['apple'] as List).map((v) => v['platform']), ['IOS', 'MAC_OS']);
      expect((live['apple'] as List).first['rolloutPercent'], 10);
      final rolling = (live['google'] as List).single as Map<String, dynamic>;
      expect(rolling['statusKind'], 'releasing');
      expect(rolling['rolloutPercent'], 20);
      expect(rolling['releaseNotes'], {'es-ES': 'Correcciones.'});

      final mcp = await client.tool('list_versions', {'appId': 'versions'});
      expect(mcp['structuredContent'], json);
      expect(await _catalog.readAsString(), _originalCatalog);
      expect(openedLog(), isNot(contains('google')));
      await client.close();
    });

    test('con --platform solo salen las de esa plataforma', () async {
      final cli = await _cli([
        'versions',
        'list',
        '--app',
        'versions',
        '--platform',
        'MAC_OS',
        '--json'
      ]);
      expect(cli.exitCode, 0);
      final versions = _json(cli.stdout as String)['data']['versions'] as List;
      final live = versions.firstWhere((v) => v['version'] == '2.2.0');
      expect((live['apple'] as List).single['platform'], 'MAC_OS');
      final latest = versions.firstWhere((v) => v['version'] == '2.3.0');
      expect(latest['apple'], isEmpty,
          reason: 'la 2.3.0 de iOS no es de esa plataforma');

      final bad = await _cli(
          ['versions', 'list', '--app', 'versions', '--platform', 'TV_OS']);
      expect(bad.exitCode, 2);
    });

    test('sin lectura de Google lo dice y no consulta a Google', () async {
      final cli = await _cli(
          ['versions', 'list', '--app', 'versionsnocache', '--json']);
      expect(cli.exitCode, 0);
      final data = _json(cli.stdout as String)['data'];
      expect(data['google'], {'read': false, 'readAt': null});
      expect(openedLog(), isNot(contains('google')));
    });

    test('si App Store falla, Google se sigue viendo y no se filtra el error',
        () async {
      final cli =
          await _cli(['versions', 'list', '--app', 'versionsfail', '--json']);
      expect(cli.exitCode, 3);
      final json = _json(cli.stdout as String);
      expect(json['status'], 'partial');
      expect((json['issues'] as List).single['code'], 'store_unavailable');
      expect(json['data'], isNot(contains('apple')));
      expect((json['data']['versions'] as List).single['version'], '1.0');
      expect(cli.stdout, isNot(contains('sentinel-sensitive-secret')));
    });
  });

  group('capturas', () {
    File opened() => File('${_sandbox.path}/opened.log');
    String openedLog() =>
        opened().existsSync() ? opened().readAsStringSync() : '';

    test('CLI y MCP devuelven lo mismo y no tocan Google', () async {
      final client = await _mcp();
      await client.initialize('2025-11-25');
      final cli =
          await _cli(['screenshots', 'list', '--app', 'shots', '--json']);
      expect(cli.exitCode, 0, reason: '${cli.stdout}${cli.stderr}');
      final json = _json(cli.stdout as String);
      expect(json['status'], 'ok');
      final data = json['data'] as Map<String, dynamic>;
      expect(data['apple'], {
        'version': '2.3.0',
        'platform': 'IOS',
        'editable': true,
        'slots': [
          {
            'locale': 'es-ES',
            'slot': 'IPHONE_TEST',
            'maxCount': 10,
            'screenshots': ['vieja.png'],
          },
          {
            'locale': 'es-ES',
            'slot': 'HEADER:IPHONE_TEST',
            'maxCount': 1,
            'screenshots': ['cabecera.png'],
          },
        ],
      });
      expect(data['google'], {'read': false});
      expect((data['library'] as List).single['fileName'], 'nueva.png');
      expect(data['draft'], [
        {
          'store': 'google',
          'locale': 'es-ES',
          'slot': 'phoneScreenshots',
          'images': ['nueva.png'],
        },
      ]);

      final mcp = await client.tool('list_screenshots', {'appId': 'shots'});
      expect(mcp['structuredContent'], json);
      expect(await _catalog.readAsString(), _originalCatalog);
      expect(openedLog(), contains('readAppleShots shots'));
      expect(openedLog(), isNot(contains('google')));
      await client.close();
    });

    test('una app que no existe es un error de entrada', () async {
      final cli = await _cli(['screenshots', 'list', '--app', 'nada']);
      expect(cli.exitCode, 2);
    });
  });
}
