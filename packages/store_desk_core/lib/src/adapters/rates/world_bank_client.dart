// Índices de nivel de precios del Banco Mundial (Indicadores del Desarrollo
// Mundial), sin clave y con licencia CC BY 4.0. Indicador PA.NUS.GDP.PLI:
// «Price level index (GDP)», la PPP del PIB respecto al tipo de cambio de
// mercado con EE. UU. = 100. Sustituye a PA.NUS.PPPC.RF (EE. UU. = 1), que
// el Banco pasó a sus archivos y la API ya no sirve.
// Doc: https://data.worldbank.org/indicator/PA.NUS.GDP.PLI

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_exception.dart';
import '../../ports/rate_sources.dart';

class WorldBankClient implements PriceLevelSource {
  WorldBankClient({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;

  static const indicator = 'PA.NUS.GDP.PLI';

  /// Página [page] del dato más reciente no vacío de cada país (`mrnev=1`).
  static Uri pageUri(int page) =>
      Uri.https('api.worldbank.org', '/v2/country/all/indicator/$indicator', {
        'format': 'json',
        'mrnev': '1',
        'per_page': '500',
        'page': '$page',
      });

  @override
  String get name => 'Banco Mundial';

  @override
  Future<PriceLevelDownload> latestPriceLevels() async {
    final byIso3 = <String, double>{};
    final years = <String, int>{};
    var page = 1;
    var pages = 1;
    do {
      final r = await _http.get(pageUri(page));
      final Object? j;
      try {
        j = jsonDecode(r.body);
      } on FormatException {
        throw ApiException(r.statusCode >= 400 ? r.statusCode : 502,
            'Banco Mundial: ${r.body.isEmpty ? 'HTTP ${r.statusCode}' : r.body}');
      }
      // Los errores llegan como [{"message": [{"id", "key", "value"}]}],
      // a veces con estado 200.
      if (j is List && j.isNotEmpty && j.first is Map) {
        final msg = (j.first as Map)['message'];
        if (msg is List && msg.isNotEmpty && msg.first is Map) {
          final m = msg.first as Map;
          throw ApiException(r.statusCode >= 400 ? r.statusCode : 502,
              'Banco Mundial: ${m['value'] ?? m['key'] ?? 'error'}');
        }
      }
      if (r.statusCode >= 400 || j is! List || j.length < 2) {
        throw ApiException(r.statusCode >= 400 ? r.statusCode : 502,
            'Banco Mundial: respuesta inesperada (HTTP ${r.statusCode})');
      }
      final head = j[0];
      if (head is Map && head['pages'] is num) {
        pages = (head['pages'] as num).toInt();
      }
      for (final row in (j[1] as List?) ?? const []) {
        if (row is! Map) continue;
        final iso3 = row['countryiso3code'];
        final value = row['value'];
        final year = int.tryParse('${row['date']}');
        if (iso3 is! String || iso3.length != 3 || value is! num) continue;
        // Si llegan varios años de un país, manda el más reciente.
        final seen = years[iso3];
        if (seen != null && year != null && year <= seen) continue;
        byIso3[iso3] = value.toDouble() / 100;
        if (year != null) years[iso3] = year;
      }
      page++;
    } while (page <= pages && page <= 20);
    if (byIso3.isEmpty) {
      throw ApiException(502, 'Banco Mundial: la respuesta no trae índices');
    }
    return (byIso3: byIso3, years: years);
  }
}
