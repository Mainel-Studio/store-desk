// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';
import 'dart:io';

import 'package:store_desk_core/store_desk_core.dart';

import 'cli.dart' show parseDay;

const _versions = ['2025-11-25', '2025-06-18', '2025-03-26'];
const _string = {'type': 'string', 'minLength': 1};
const _number = {'type': 'number'};
const _settingProperties = {
  'intensity': {'type': 'integer', 'minimum': 0, 'maximum': 100},
  'minFactor': _number,
  'maxFactor': _number,
  'ending': {
    'type': 'string',
    'enum': ['auto', 'd99', 'r'],
  },
  'googleExtendedLimit': {'type': 'boolean'},
};
const _settings = {
  'type': 'object',
  'properties': _settingProperties,
  'additionalProperties': false,
};

const _resultSchema = {
  'type': 'object',
  'properties': {
    'status': {
      'enum': ['ok', 'partial', 'error'],
    },
    'data': {},
    'issues': {'type': 'array'},
  },
  'required': ['status'],
};

const _textsSchema = {
  'type': 'object',
  'properties': {
    'appId': _string,
    'platform': _string,
  },
  'required': ['appId'],
  'additionalProperties': false,
};

const _tools = [
  {
    'name': 'list_apps',
    'description': 'Lista las apps vinculadas en el catálogo local.',
    'inputSchema': {'type': 'object', 'additionalProperties': false},
  },
  {
    'name': 'list_products',
    'description': 'Consulta los productos de una app y los fallos por tienda.',
    'inputSchema': {
      'type': 'object',
      'properties': {'appId': _string},
      'required': ['appId'],
      'additionalProperties': false,
    },
  },
  {
    'name': 'preview_prices',
    'description':
        'Simula precios regionales de un producto sin aplicar cambios.',
    'inputSchema': {
      'type': 'object',
      'properties': {
        'appId': _string,
        'productKey': _string,
        'baseUsd': {'type': 'number', 'exclusiveMinimum': 0},
        'settings': _settings,
        'territories': {
          'type': 'array',
          'items': {'type': 'string', 'pattern': r'^[A-Z]{2}$'},
        },
      },
      'required': ['appId', 'productKey'],
      'additionalProperties': false,
    },
  },
  {
    'name': 'list_texts',
    'description': 'Lista los textos de la ficha y su borrador. Los de Google '
        'Play salen de la última lectura de la app de escritorio, con su fecha.',
    'inputSchema': _textsSchema,
  },
  {
    'name': 'preview_texts',
    'description': 'Simula el borrador de textos de una app sin enviar nada. '
        'Los de Google Play salen de la última lectura de la app de '
        'escritorio, con su fecha.',
    'inputSchema': _textsSchema,
  },
  {
    'name': 'list_versions',
    'description': 'Lista las versiones de una app agrupadas por número: '
        'estado, build y despliegue en App Store (en vivo) y lanzamientos '
        'de Google Play (de la última lectura de la app de escritorio, con '
        'su fecha). Solo lee.',
    'inputSchema': _textsSchema,
  },
  {
    'name': 'list_screenshots',
    'description': 'Capturas e imágenes promocionales de una app: las de '
        'la versión de App Store (en vivo; la cabecera y la búsqueda llevan '
        'el prefijo HEADER: y SEARCH:), la biblioteca de imágenes y el borrador guardados en '
        'Store Desk. De Google Play no lee nada. Solo lee.',
    'inputSchema': _textsSchema,
  },
  {
    'name': 'ads_revenue',
    'description': 'Ingresos de AdMob guardados por la app de escritorio, por '
        'app enlazada y por día, en la moneda de AdMob. No pide nada a la red. '
        'Los días recientes son estimados.',
    'inputSchema': {
      'type': 'object',
      'properties': {
        'appId': _string,
        'from': {'type': 'string', 'pattern': r'^\d{4}-\d{2}-\d{2}$'},
        'to': {'type': 'string', 'pattern': r'^\d{4}-\d{2}-\d{2}$'},
      },
      'required': ['from', 'to'],
      'additionalProperties': false,
    },
  },
];

Map<String, Object?> _object(Object? value, Set<String> allowed) {
  if (value is! Map<String, Object?> ||
      value.keys.any((key) => !allowed.contains(key))) {
    throw const FormatException('Argumentos inválidos.');
  }
  return value;
}

String _required(Map<String, Object?> args, String field) {
  final value = args[field];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Indica $field.');
  }
  return value;
}

PreviewInput _previewInput(Object? arguments) {
  final args = _object(
    arguments,
    {'appId', 'productKey', 'baseUsd', 'settings', 'territories'},
  );
  final base = args['baseUsd'];
  if (args.containsKey('baseUsd') &&
      (base is! num || !base.isFinite || base <= 0)) {
    throw const FormatException('baseUsd debe ser un número positivo.');
  }
  final raw = args['territories'];
  final iso2 = RegExp(r'^[A-Z]{2}$');
  if (args.containsKey('territories') &&
      (raw is! List ||
          raw.any((code) => code is! String || !iso2.hasMatch(code)))) {
    throw const FormatException('territories debe contener códigos ISO2.');
  }
  final settings = args.containsKey('settings')
      ? _object(args['settings'], _settingProperties.keys.toSet())
      : null;
  if (settings != null) {
    for (final MapEntry(:key, :value) in settings.entries) {
      final valid = switch (key) {
        'intensity' =>
          value is num && value >= 0 && value <= 100 && value == value.round(),
        'minFactor' || 'maxFactor' => value is num && value.isFinite,
        'ending' => ['auto', 'd99', 'r'].contains(value),
        'googleExtendedLimit' => value is bool,
        _ => false,
      };
      if (!valid) throw FormatException('Valor inválido en settings.$key.');
    }
  }
  return PreviewInput(
    appId: _required(args, 'appId'),
    productKey: _required(args, 'productKey'),
    baseUsd: (base as num?)?.toDouble(),
    settings: settings == null
        ? null
        : {
            ...settings,
            if (settings['intensity'] case final num intensity)
              'intensity': intensity.toInt(),
          },
    territories: (raw as List?)?.cast<String>(),
  );
}

/// Una sesión MCP: recibe un mensaje JSON-RPC y devuelve la respuesta (o null si
/// era una notificación). La usan el MCP aparte (stdio) y el servidor de la app
/// (HTTP), así responden igual.
class McpSession {
  McpSession(this.queries);
  final DeskQueries queries;
  String? _version;
  bool _ready = false;

  bool get _structured => _version != '2025-03-26';

  Map<String, Object?> _error(Object? id, int code, String message) => {
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': code, 'message': message},
      };

  Map<String, Object?> _success(Object? id, Map<String, Object?> result) => {
        'jsonrpc': '2.0',
        'id': id,
        'result': result,
      };

  Future<Object?> handle(String line) async {
    final Object? request;
    try {
      request = jsonDecode(line);
    } on FormatException {
      return _error(null, -32700, 'JSON inválido.');
    }
    if (_version == '2025-03-26' && request is List && request.isNotEmpty) {
      final replies = [
        for (final message in request)
          if (await _handleRequest(message) case final reply?) reply,
      ];
      return replies.isEmpty ? null : replies;
    }
    return _handleRequest(request);
  }

  Future<Map<String, Object?>?> _handleRequest(Object? request) async {
    if (request is! Map<String, Object?> ||
        request['jsonrpc'] != '2.0' ||
        request['method'] is! String) {
      return _error(null, -32600, 'Solicitud inválida.');
    }
    final id = request['id'];
    final method = request['method'];
    final params = request['params'];
    if (!request.containsKey('id')) {
      if (method == 'notifications/initialized' && _version != null) {
        _ready = true;
      }
      return null;
    }
    if (id is! int && id is! String) {
      return _error(null, -32600, 'Identificador de solicitud inválido.');
    }
    if (request.containsKey('params') && params is! Map<String, Object?>) {
      return _error(id, -32602, 'Parámetros inválidos.');
    }

    if (method == 'initialize') {
      if (_version != null) return _error(id, -32600, 'Sesión ya iniciada.');
      if (params is! Map ||
          params['protocolVersion'] is! String ||
          params['capabilities'] is! Map ||
          params['clientInfo'] is! Map ||
          params['clientInfo']['name'] is! String ||
          params['clientInfo']['version'] is! String) {
        return _error(id, -32602, 'Parámetros de inicialización inválidos.');
      }
      final requested = params['protocolVersion'] as String;
      _version = _versions.contains(requested) ? requested : _versions.first;
      return _success(id, {
        'protocolVersion': _version,
        'capabilities': {'tools': <String, Object?>{}},
        'serverInfo': {'name': 'store-desk', 'version': '0.1.0'},
      });
    }
    if (method == 'ping') return _success(id, {});
    if (!_ready) return _error(id, -32000, 'Sesión sin inicializar.');

    if (method == 'tools/list') {
      return _success(id, {
        'tools': [
          for (final tool in _tools)
            {
              ...tool,
              'annotations': {
                'readOnlyHint': true,
                'openWorldHint': true,
              },
              if (_structured) 'outputSchema': _resultSchema,
            },
        ],
      });
    }
    if (method != 'tools/call') {
      return _error(id, -32601, 'Método desconocido.');
    }
    if (params is! Map ||
        !_tools.any((tool) => tool['name'] == params['name'])) {
      return _error(id, -32602, 'Herramienta desconocida o ausente.');
    }
    final arguments = params.containsKey('arguments')
        ? params['arguments']
        : <String, Object?>{};
    try {
      final result = switch (params['name']) {
        'list_apps' => await _listApps(arguments),
        'list_products' => await queries.listProducts(
            _required(_object(arguments, {'appId'}), 'appId'),
          ),
        'ads_revenue' => await _adsRevenue(arguments),
        'list_texts' ||
        'preview_texts' ||
        'list_versions' ||
        'list_screenshots' =>
          await _texts(params['name'] as String, arguments),
        _ => await queries.preview(_previewInput(arguments)),
      };
      return _success(id, _toolResult(result));
    } on FormatException catch (error) {
      return _success(
        id,
        _toolResult(QueryResult('error', issues: [
          QueryIssue('invalid_input', error.message),
        ])),
      );
    } on Object {
      return _success(
        id,
        _toolResult(QueryResult('error', issues: [
          QueryIssue('internal_error', 'No se pudo completar la consulta.'),
        ])),
      );
    }
  }

  Future<QueryResult> _adsRevenue(Object? arguments) {
    final args = _object(arguments, {'appId', 'from', 'to'});
    final appId = args['appId'];
    if (appId != null && (appId is! String || appId.trim().isEmpty)) {
      throw const FormatException('Indica appId.');
    }
    return queries.adRevenue(
      appId: appId as String?,
      from: parseDay(_required(args, 'from'), 'from'),
      through: parseDay(_required(args, 'to'), 'to'),
    );
  }

  Future<QueryResult> _texts(String tool, Object? arguments) {
    final args = _object(arguments, {'appId', 'platform'});
    final appId = _required(args, 'appId');
    final platform = args['platform'];
    // Una plataforma vacía la rechaza el núcleo, igual que en la CLI.
    if (args.containsKey('platform') && platform is! String) {
      throw const FormatException('platform no es válida.');
    }
    return switch (tool) {
      'list_texts' => queries.listTexts(appId, platform: platform as String?),
      'list_versions' =>
        queries.listVersions(appId, platform: platform as String?),
      'list_screenshots' =>
        queries.listScreenshots(appId, platform: platform as String?),
      _ => queries.previewTexts(appId, platform: platform as String?),
    };
  }

  Future<QueryResult> _listApps(Object? arguments) {
    _object(arguments, {});
    return queries.listApps();
  }

  Map<String, Object?> _toolResult(QueryResult result) {
    final data = result.toJson();
    return {
      'content': [
        {'type': 'text', 'text': jsonEncode(data)},
      ],
      if (_structured) 'structuredContent': data,
      'isError': result.status == 'error',
    };
  }
}

Future<void> runMcp(
  Stream<List<int>> input,
  StringSink output,
  DeskQueries queries,
) async {
  final session = McpSession(queries);
  await for (final line
      in input.transform(utf8.decoder).transform(const LineSplitter())) {
    final reply = await session.handle(line);
    if (reply != null) {
      output.writeln(jsonEncode(reply));
      if (output is IOSink) await output.flush();
    }
  }
}

Future<void> mcpMain() async {
  try {
    await runMcp(stdin, stdout, DeskQueries.local());
  } on Object {
    stderr.writeln('No se pudo continuar la sesión MCP.');
    exitCode = 1;
  }
}
