import 'dart:async';
import 'dart:io' show HttpException, SocketException;

import 'package:http/http.dart' as http;

import '../core/desk_log.dart';
import '../core/api_exception.dart';

final _log = deskLogger('http');

/// Esperas entre reintentos de una petición a las tiendas: 2, 5, 15 y 30 s
/// (menos de un minuto en total). Después se muestra el error.
const kRetryDelays = [
  Duration(seconds: 2),
  Duration(seconds: 5),
  Duration(seconds: 15),
  Duration(seconds: 30),
];

/// Lo más que se espera aunque la tienda pida más con `Retry-After`.
const kMaxRetryAfter = Duration(seconds: 60);

/// True si un estado HTTP merece otro intento.
///
/// - 429 (demasiadas peticiones) y 503 (servicio no disponible): la tienda
///   no atendió la petición, se repite siempre.
/// - 500, 502 y 504: solo si repetir no puede duplicar nada (todo menos
///   POST), porque la tienda pudo haberla atendido.
/// - [commit]: el commit de una edición de Google solo se repite con 429; un
///   5xx deja el resultado en «no se sabe» y se avisa, no se repite.
bool shouldRetryStatus(String method, int status, {bool commit = false}) {
  if (status == 429) return true;
  if (commit) return false;
  if (status == 503) return true;
  if (status == 500 || status == 502 || status == 504) {
    return method.toUpperCase() != 'POST';
  }
  return false;
}

/// True si el fallo es de red (sin respuesta) y la petición se puede repetir
/// sin duplicar nada.
bool shouldRetryNetworkError(String method, Object e, {bool commit = false}) {
  if (commit || method.toUpperCase() == 'POST') return false;
  return e is http.ClientException ||
      e is SocketException ||
      e is HttpException ||
      e is TimeoutException;
}

/// La espera que pide la tienda en `Retry-After` (segundos), con tope.
Duration? retryAfterOf(http.BaseResponse r) {
  final v = r.headers['retry-after'];
  final s = v == null ? null : int.tryParse(v.trim());
  if (s == null || s < 0) return null;
  final d = Duration(seconds: s);
  return d > kMaxRetryAfter ? kMaxRetryAfter : d;
}

/// Hace la petición de [attempt] y la repite, con las esperas de
/// [kRetryDelays], mientras la tienda responda algo pasajero (ver
/// [shouldRetryStatus] y [shouldRetryNetworkError]). [attempt] construye la
/// petición cada vez (una `http.Request` no se puede enviar dos veces).
/// Un 429 por la cuota diaria de Google no se repite: no se renueva hasta el
/// día siguiente y cada intento solo alarga la espera.
/// Devuelve la última respuesta, sea cual sea: el llamante decide el error.
Future<http.Response> sendWithRetry(
  Future<http.Response> Function() attempt, {
  required String method,
  bool commit = false,
  required Future<void> Function(Duration) wait,
  List<Duration> delays = kRetryDelays,
  Uri? uri,
}) async {
  // Solo método, ruta y estado: nunca cabeceras ni cuerpo (llevan el token).
  final target = uri == null ? method : '$method ${logUri(uri)}';
  for (var i = 0;; i++) {
    final watch = Stopwatch()..start();
    final http.Response r;
    try {
      r = await attempt();
    } catch (e) {
      if (i < delays.length &&
          shouldRetryNetworkError(method, e, commit: commit)) {
        _log.warning('$target: fallo de red (${e.runtimeType}), '
            'reintento ${i + 1} en ${delays[i].inSeconds} s');
        await wait(delays[i]);
        continue;
      }
      _log.warning('$target: fallo de red tras ${i + 1} intento(s)', e);
      rethrow;
    }
    final ms = watch.elapsedMilliseconds;
    if (i < delays.length &&
        shouldRetryStatus(method, r.statusCode, commit: commit) &&
        !isGoogleDailyQueryQuota(r.statusCode, r.body)) {
      final pause = retryAfterOf(r) ?? delays[i];
      _log.warning('$target -> ${r.statusCode} ($ms ms), '
          'reintento ${i + 1} en ${pause.inSeconds} s');
      await wait(pause);
      continue;
    }
    final line = '$target -> ${r.statusCode} ($ms ms, '
        '${r.bodyBytes.length} B)';
    if (r.statusCode >= 400) {
      _log.info(line);
    } else {
      _log.fine(line);
    }
    return r;
  }
}
