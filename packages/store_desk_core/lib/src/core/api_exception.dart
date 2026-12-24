import 'dart:convert';

import 'core_text.dart';

class ApiException implements Exception, CodedError {
  final int status;

  /// Spanish text, or the store's own message as it came.
  final String message;

  /// Set when [message] is Store Desk's own text (translatable); null when
  /// it is the store's raw message, which stays as is in every language.
  @override
  final CoreText? text;
  ApiException(this.status, this.message, {this.text});

  ApiException.coded(int status, CoreText text)
      : this(status, text.es, text: text);

  factory ApiException.fromApple(int status, String body) {
    try {
      final j = jsonDecode(body) as Map<String, dynamic>;
      final errs = (j['errors'] as List?) ?? const [];
      if (errs.isNotEmpty) {
        final e = errs.first as Map;
        final detail = e['detail'] ?? e['title'] ?? body;
        final why = _associated(e['meta']);
        return ApiException(status, ['$detail', ...why].join(' '));
      }
    } catch (_) {}
    return body.isEmpty
        ? ApiException.coded(status, CoreText(CoreCode.httpError, [status]))
        : ApiException(status, body);
  }

  /// Los errores que Apple cuelga de otro: ahí está el motivo cuando el
  /// principal solo dice «please check associated errors to see why».
  static Set<String> _associated(Object? meta) {
    final all = meta is Map ? meta['associatedErrors'] : null;
    return {
      if (all is Map)
        for (final list in all.values)
          if (list is List)
            for (final e in list)
              if (e is Map && (e['detail'] ?? e['title']) != null)
                '${e['detail'] ?? e['title']}',
    };
  }

  factory ApiException.fromGoogle(int status, String body) {
    try {
      final j = jsonDecode(body) as Map<String, dynamic>;
      final e = j['error'];
      if (e is Map && e['message'] != null) {
        // Cuotas diarias de Google: no se arreglan reintentando (ver
        // retry_policy); se explica cuándo se renuevan.
        if (isGoogleDailySaveQuota(status, body)) {
          return ApiException.coded(
              status, const CoreText(CoreCode.googleDailySaveQuota));
        }
        if (isGoogleDailyQueryQuota(status, body)) {
          return ApiException.coded(
              status, const CoreText(CoreCode.googleDailyQueryQuota));
        }
        // Commit con changesNotSentForReview rechazado: se explica en vez del
        // texto en inglés de Google.
        if ('${e['message']}'.contains('changesNotSentForReview') &&
            '${e['message']}'.contains('must not be set')) {
          return ApiException.coded(
              status, const CoreText(CoreCode.googleAutoReview));
        }
        return ApiException(status, '${e['message']}');
      }
      if (j['error_description'] != null) {
        return ApiException(status, '${j['error_description']}');
      }
    } catch (_) {}
    return body.isEmpty
        ? ApiException.coded(status, CoreText(CoreCode.httpError, [status]))
        : ApiException(status, body);
  }

  /// Error de Partner Center (Microsoft Store services) o de Entra ID al
  /// pedir el token. El servicio devuelve `message` (y a veces un
  /// `innererror` con el detalle); Entra ID, `error_description`.
  factory ApiException.fromMicrosoft(int status, String body) {
    try {
      final j = jsonDecode(body);
      if (j is Map) {
        final inner = j['innererror'];
        if (inner is Map && inner['message'] != null) {
          final data = inner['data'];
          final extra =
              data is List && data.isNotEmpty ? ' ${data.join(' ')}' : '';
          return ApiException(status, '${inner['message']}$extra');
        }
        if (j['message'] != null) {
          return ApiException(status, '${j['message']}');
        }
        if (j['error_description'] != null) {
          // Entra ID añade traza y fecha en líneas aparte: solo la primera.
          return ApiException(
              status, '${j['error_description']}'.split('\n').first.trim());
        }
        final err = j['error'];
        if (err is Map && err['message'] != null) {
          return ApiException(status, '${err['message']}');
        }
      }
    } catch (_) {}
    return body.isEmpty
        ? ApiException.coded(status, CoreText(CoreCode.httpError, [status]))
        : ApiException(status, body);
  }

  @override
  String toString() => status > 0 ? '($status) $message' : message;
}

/// 403 de Google Play: la app ha hecho hoy demasiados commits de ediciones
/// («Daily save quota exceeded», `publishingDailySaveQuotaExceeded`). Es un
/// límite por app; se renueva a medianoche, hora del Pacífico.
bool isGoogleDailySaveQuota(int status, String body) =>
    status == 403 &&
    (body.contains('publishingDailySaveQuotaExceeded') ||
        body.toLowerCase().contains('daily save quota'));

/// 429 de Google por la cuota diaria de consultas del proyecto de Cloud
/// («Queries per day», `dailyLimitExceeded`). Repetir no sirve hasta el día
/// siguiente; los 429 por minuto sí se reintentan.
bool isGoogleDailyQueryQuota(int status, String body) {
  if (status != 429 && status != 403) return false;
  final b = body.toLowerCase();
  return b.contains('dailylimitexceeded') || b.contains('queries per day');
}
