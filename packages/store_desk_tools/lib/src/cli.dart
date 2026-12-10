// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:store_desk_core/store_desk_core.dart';

const _usage = '''
Uso: store-desk <comando> [opciones]
  apps list                     Lista las apps vinculadas en Store Desk.
  products list --app ID        Consulta los productos de una app vinculada.
  prices preview --app ID --product CLAVE
                                Simula precios regionales sin enviarlos.
  texts list --app ID [--platform P]
                                Lista los textos de la ficha y su borrador.
  texts preview --app ID [--platform P]
                                Simula el borrador de textos sin enviarlo.
  versions list --app ID [--platform P]
                                Lista las versiones de App Store y Google Play.
  screenshots list --app ID [--platform P]
                                Capturas de App Store y el borrador guardado.
  ads revenue --from AAAA-MM-DD --to AAAA-MM-DD [--app ID]
                                Ingresos de AdMob guardados, por app y día.
  ads sync                      Trae de AdMob los días nuevos y los guarda.
  ads link --ad-app ID [--app ID]
                                Asocia a mano una app de AdMob (sin --app, la
                                desasocia).
  --json                        Emite un resultado JSON.
  --help                        Muestra la ayuda.
''';

final _options = ArgParser()
  ..addFlag('help', abbr: 'h', negatable: false)
  ..addFlag('json', negatable: false);

final _productOptions = ArgParser()..addOption('app', valueHelp: 'ID');

final _previewOptions = ArgParser()
  ..addOption('app', valueHelp: 'ID')
  ..addOption('product', valueHelp: 'CLAVE')
  ..addOption('base-usd', valueHelp: 'IMPORTE')
  ..addOption('intensity', valueHelp: '0–100')
  ..addOption('min-factor', valueHelp: 'FACTOR')
  ..addOption('max-factor', valueHelp: 'FACTOR')
  ..addOption('ending', allowed: ['auto', 'd99', 'r'])
  ..addOption('google-extended-limit', allowed: ['true', 'false'])
  ..addOption('territories', valueHelp: 'ISO2,ISO2');

final _textsOptions = ArgParser()
  ..addOption('app', valueHelp: 'ID')
  ..addOption('platform', valueHelp: 'IOS|MAC_OS|…');

final _texts = ArgParser()
  ..addCommand('list', _textsOptions)
  ..addCommand('preview', _textsOptions);

final _versions = ArgParser()..addCommand('list', _textsOptions);

final _screenshots = ArgParser()..addCommand('list', _textsOptions);

final _adsRevenueOptions = ArgParser()
  ..addOption('app', valueHelp: 'ID')
  ..addOption('from', valueHelp: 'AAAA-MM-DD')
  ..addOption('to', valueHelp: 'AAAA-MM-DD');

final _adsLinkOptions = ArgParser()
  ..addOption('ad-app', valueHelp: 'ID')
  ..addOption('app', valueHelp: 'ID');

final _ads = ArgParser()
  ..addCommand('revenue', _adsRevenueOptions)
  ..addCommand('sync')
  ..addCommand('link', _adsLinkOptions);

/// Un día `AAAA-MM-DD`, en UTC.
DateTime parseDay(String raw, String name) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(raw.trim());
  final d = m == null
      ? null
      : DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  if (d == null || d.month != int.parse(m![2]!) || d.day != int.parse(m[3]!)) {
    throw FormatException('Fecha inválida en --$name (AAAA-MM-DD).');
  }
  return d;
}

final _parser = _options
  ..addCommand('apps').addCommand('list')
  ..addCommand('products').addCommand('list', _productOptions)
  ..addCommand('prices').addCommand('preview', _previewOptions)
  ..addCommand('texts', _texts)
  ..addCommand('versions', _versions)
  ..addCommand('screenshots', _screenshots)
  ..addCommand('ads', _ads);

String _required(ArgResults args, String name) {
  final value = args[name] as String?;
  if (value == null || value.trim().isEmpty) {
    throw FormatException('Indica --$name.');
  }
  return value;
}

num? _number(ArgResults args, String name, num? Function(String) parse) {
  final value = args[name] as String?;
  if (value == null) return null;
  final parsed = parse(value);
  if (parsed == null || !parsed.isFinite) {
    throw FormatException('Valor numérico inválido en --$name.');
  }
  return parsed;
}

PreviewInput _previewInput(ArgResults args) {
  final territories = args['territories'] as String?;
  final extended = args['google-extended-limit'] as String?;
  final intensity = _number(args, 'intensity', int.tryParse);
  final minFactor = _number(args, 'min-factor', double.tryParse);
  final maxFactor = _number(args, 'max-factor', double.tryParse);
  return PreviewInput(
    appId: _required(args, 'app'),
    productKey: _required(args, 'product'),
    baseUsd: _number(args, 'base-usd', double.tryParse)?.toDouble(),
    settings: {
      if (intensity != null) 'intensity': intensity,
      if (minFactor != null) 'minFactor': minFactor,
      if (maxFactor != null) 'maxFactor': maxFactor,
      if (args['ending'] != null) 'ending': args['ending'],
      if (extended != null) 'googleExtendedLimit': extended == 'true',
    },
    territories: switch (territories) {
      null => null,
      '' => [],
      _ => territories.split(',').map((code) => code.trim()).toList(),
    },
  );
}

Future<int> runCli(
  List<String> args,
  DeskQueries queries, {
  required StringSink output,
  required StringSink errors,
}) async {
  final asJson = args.contains('--json');
  try {
    if (args.isEmpty || args.contains('--help') || args.contains('-h')) {
      output.write(_usage);
      if (args.isNotEmpty &&
          (args.first == 'texts' ||
              args.first == 'versions' ||
              args.first == 'screenshots')) {
        output.writeln(_textsOptions.usage);
      } else if (args.contains('preview')) {
        output.writeln(_previewOptions.usage);
      }
      return 0;
    }
    final parsed = _parser.parse(args.where((arg) => arg != '--json'));
    final group = parsed.command;
    final command = group?.command;
    if (command == null ||
        parsed.rest.isNotEmpty ||
        group!.rest.isNotEmpty ||
        command.rest.isNotEmpty) {
      throw const FormatException('Comando inválido. Consulta --help.');
    }
    final result = switch (group.name) {
      'apps' => await queries.listApps(),
      'products' => await queries.listProducts(_required(command, 'app')),
      'prices' => await queries.preview(_previewInput(command)),
      'texts' when command.name == 'list' => await queries.listTexts(
          _required(command, 'app'),
          platform: command['platform'] as String?),
      'ads' when command.name == 'revenue' => await queries.adRevenue(
          appId: command['app'] as String?,
          from: parseDay(_required(command, 'from'), 'from'),
          through: parseDay(_required(command, 'to'), 'to')),
      'ads' when command.name == 'sync' => await queries.adSync(),
      'ads' => await queries.linkAd(
          _required(command, 'ad-app'), command['app'] as String?),
      'texts' => await queries.previewTexts(_required(command, 'app'),
          platform: command['platform'] as String?),
      'versions' => await queries.listVersions(_required(command, 'app'),
          platform: command['platform'] as String?),
      'screenshots' => await queries.listScreenshots(_required(command, 'app'),
          platform: command['platform'] as String?),
      _ => throw const FormatException('Comando inválido. Consulta --help.'),
    };
    _writeResult(result, asJson, output, errors);
    if (result.invalidInput) return 2;
    return switch (result.status) {
      'ok' => 0,
      'partial' => 3,
      _ => 1,
    };
  } on FormatException catch (error) {
    final result = QueryResult('error', issues: [
      QueryIssue(
          'invalid_input',
          error.message.startsWith('Indica --') ||
                  error.message.startsWith('Valor numérico inválido') ||
                  error.message.startsWith('Fecha inválida')
              ? error.message
              : 'Argumentos inválidos. Consulta --help.'),
    ]);
    _writeResult(result, asJson, output, errors);
    return 2;
  } on Object {
    _writeResult(
      QueryResult('error', issues: [
        QueryIssue('internal_error', 'No se pudo completar la consulta.'),
      ]),
      asJson,
      output,
      errors,
    );
    return 1;
  }
}

void _writeResult(
  QueryResult result,
  bool asJson,
  StringSink output,
  StringSink errors,
) {
  final json = result.toJson();
  if (asJson) {
    output.writeln(jsonEncode(json));
    return;
  }
  final data = json['data'];
  final issues = json['issues'] as List?;
  if (data is List) {
    if (data.isEmpty) output.writeln('Sin resultados.');
    for (final item in data) {
      if (item is Map) {
        final id = item['productKey'] ?? item['appId'] ?? '';
        final label = item['name'] ?? item['productId'] ?? '';
        output.writeln('$id  $label');
      }
    }
  } else if (data != null) {
    output.writeln(const JsonEncoder.withIndent('  ').convert(data));
  }
  for (final issue in issues ?? const []) {
    if (issue is Map) {
      final store = issue['store'];
      final prefix = store == null ? '' : '$store: ';
      errors.writeln('$prefix${issue['message']}');
    }
  }
}

Future<void> cliMain(List<String> args) async {
  exitCode =
      await runCli(args, DeskQueries.local(), output: stdout, errors: stderr);
}
