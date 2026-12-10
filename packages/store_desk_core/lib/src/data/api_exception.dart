import 'dart:convert';

import '../core/core_text.dart';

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
        return ApiException(status, '$detail');
      }
    } catch (_) {}
    return body.isEmpty
        ? ApiException.coded(status, CoreText(CoreCode.httpError, [status]))
        : ApiException(status, body);
  }

  factory ApiException.fromGoogle(int status, String body) {
    try {
      final j = jsonDecode(body) as Map<String, dynamic>;
      final e = j['error'];
      if (e is Map && e['message'] != null) {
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

  @override
  String toString() => status > 0 ? '($status) $message' : message;
}
