import 'dart:convert';

class ApiException implements Exception {
  final int status;
  final String message;
  ApiException(this.status, this.message);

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
    return ApiException(status, body.isEmpty ? 'Error HTTP $status' : body);
  }

  factory ApiException.fromGoogle(int status, String body) {
    try {
      final j = jsonDecode(body) as Map<String, dynamic>;
      final e = j['error'];
      if (e is Map && e['message'] != null) {
        return ApiException(status, '${e['message']}');
      }
      if (j['error_description'] != null) {
        return ApiException(status, '${j['error_description']}');
      }
    } catch (_) {}
    return ApiException(status, body.isEmpty ? 'Error HTTP $status' : body);
  }

  @override
  String toString() => status > 0 ? '($status) $message' : message;
}
