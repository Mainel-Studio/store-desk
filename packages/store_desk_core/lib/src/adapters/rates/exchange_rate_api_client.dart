// Tipos de cambio de ExchangeRate-API, acceso abierto: sin clave, se
// actualiza una vez al día y cubre unas 160 monedas (las del BCE no llegan a
// 30 y Google Play cobra en muchas más). Pide atribución visible: la app la
// enseña junto al botón. Doc: https://www.exchangerate-api.com/docs/free

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_exception.dart';
import '../../ports/rate_sources.dart';

class ExchangeRateApiClient implements ExchangeRateSource {
  ExchangeRateApiClient({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;

  static final latestUsd = Uri.parse('https://open.er-api.com/v6/latest/USD');

  @override
  String get name => 'ExchangeRate-API';

  @override
  Future<FxDownload> latestPerUsd() async {
    final r = await _http.get(latestUsd);
    final Object? j;
    try {
      j = jsonDecode(r.body);
    } on FormatException {
      throw ApiException(r.statusCode >= 400 ? r.statusCode : 502,
          'ExchangeRate-API: ${r.body.isEmpty ? 'HTTP ${r.statusCode}' : r.body}');
    }
    if (r.statusCode >= 400 || j is! Map || j['result'] != 'success') {
      final type = j is Map ? j['error-type'] : null;
      throw ApiException(r.statusCode >= 400 ? r.statusCode : 502,
          'ExchangeRate-API: ${type ?? 'HTTP ${r.statusCode}'}');
    }
    if (j['base_code'] != 'USD' || j['rates'] is! Map) {
      throw ApiException(502, 'ExchangeRate-API: respuesta sin tipos en US\$');
    }
    final rates = <String, double>{
      for (final e in (j['rates'] as Map).entries)
        if (e.key is String && e.value is num)
          e.key as String: (e.value as num).toDouble(),
    };
    final unix = j['time_last_update_unix'];
    return (
      perUsd: rates,
      updated: unix is num
          ? DateTime.fromMillisecondsSinceEpoch(unix.toInt() * 1000,
              isUtc: true)
          : DateTime.now().toUtc(),
    );
  }
}
