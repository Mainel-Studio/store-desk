// Traza de depuración de Store Desk (package:logging).
//
// Cada parte pide su logger con [deskLogger] ('sync', 'http', 'reports'…) y
// escribe sin preocuparse de dónde acaba. Sin [configureDeskLogging] no se
// imprime nada: el núcleo nunca escribe por su cuenta (el servidor MCP usa
// stdout para hablar con el cliente).
//
// Nunca se registran claves, tokens ni cabeceras: solo método, ruta, estado,
// tiempos y recuentos. Las URL pasan por [logUri], que tapa los parámetros
// sensibles.

import 'dart:async';

import 'package:logging/logging.dart';

export 'package:logging/logging.dart' show Level, Logger, LogRecord;

/// Raíz de todos los loggers de Store Desk.
const kDeskLogRoot = 'store_desk';

/// El logger de [area] dentro de Store Desk (`store_desk.<area>`).
Logger deskLogger(String area) => Logger('$kDeskLogRoot.$area');

/// Niveles por nombre, en minúsculas, como se escriben en la configuración.
const _levels = {
  'all': Level.ALL,
  'finest': Level.FINEST,
  'finer': Level.FINER,
  'fine': Level.FINE,
  'debug': Level.FINE,
  'config': Level.CONFIG,
  'info': Level.INFO,
  'warning': Level.WARNING,
  'warn': Level.WARNING,
  'severe': Level.SEVERE,
  'error': Level.SEVERE,
  'shout': Level.SHOUT,
  'off': Level.OFF,
};

/// La configuración de [spec]: un nivel general y, si se quiere, niveles por
/// área separados por comas. Ejemplos: `fine`, `info,http=fine`,
/// `warning,sync=finest,reports=fine`. Lo que no se entiende se ignora; sin
/// nivel general vale [fallback].
({Level root, Map<String, Level> areas}) parseDeskLogSpec(String? spec,
    {Level fallback = Level.INFO}) {
  var root = fallback;
  final areas = <String, Level>{};
  for (final part in (spec ?? '').split(',')) {
    final p = part.trim().toLowerCase();
    if (p.isEmpty) continue;
    final eq = p.indexOf('=');
    if (eq < 0) {
      root = _levels[p] ?? root;
      continue;
    }
    final area = p.substring(0, eq).trim();
    final level = _levels[p.substring(eq + 1).trim()];
    if (area.isNotEmpty && level != null) areas[area] = level;
  }
  return (root: root, areas: areas);
}

/// Una línea legible de [r]: hora, nivel, área y mensaje; el error y la
/// pila, si los hay, en las líneas siguientes.
String formatDeskLog(LogRecord r) {
  final t = r.time;
  String two(int v) => v.toString().padLeft(2, '0');
  final time = '${two(t.hour)}:${two(t.minute)}:${two(t.second)}'
      '.${t.millisecond.toString().padLeft(3, '0')}';
  final area = r.loggerName.startsWith('$kDeskLogRoot.')
      ? r.loggerName.substring(kDeskLogRoot.length + 1)
      : r.loggerName;
  final b = StringBuffer('$time ${r.level.name.padRight(7)} [$area] '
      '${r.message}');
  if (r.error != null) b.write('\n  error: ${r.error}');
  if (r.stackTrace != null) b.write('\n${r.stackTrace}');
  return b.toString();
}

StreamSubscription<LogRecord>? _subscription;

/// Activa la traza: los mensajes de Store Desk de nivel [spec] o más van a
/// [sink], una línea (o varias, con error y pila) por mensaje. Llamarla otra
/// vez sustituye la configuración anterior.
void configureDeskLogging(
    {String? spec,
    Level fallback = Level.INFO,
    required void Function(String line) sink}) {
  final config = parseDeskLogSpec(spec, fallback: fallback);
  hierarchicalLoggingEnabled = true;
  final root = Logger(kDeskLogRoot)..level = config.root;
  for (final MapEntry(key: area, value: level) in config.areas.entries) {
    deskLogger(area).level = level;
  }
  _subscription?.cancel();
  _subscription = root.onRecord.listen((r) => sink(formatDeskLog(r)));
}

/// Parámetros de consulta cuyo valor no se escribe nunca en la traza.
final _secretParam = RegExp(
    r'token|key|secret|assertion|signature|password|auth|code',
    caseSensitive: false);

/// [uri] para la traza: host y ruta, y la consulta con los valores
/// sensibles tapados. Sin usuario ni fragmento.
String logUri(Uri uri) {
  final query = uri.queryParametersAll.entries
      .expand((e) => e.value
          .map((v) => '${e.key}=${_secretParam.hasMatch(e.key) ? '***' : v}'))
      .join('&');
  return '${uri.host}${uri.path}${query.isEmpty ? '' : '?$query'}';
}
