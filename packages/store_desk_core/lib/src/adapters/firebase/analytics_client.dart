// Google Analytics, que es donde Firebase guarda sus eventos (spec
// estimacion-firebase). Solo lee.
//
// - Propiedades y apps: Admin API v1beta, `accountSummaries` y `dataStreams`.
//   https://developers.google.com/analytics/devguides/config/admin/v1/rest
// - Eventos por día: Data API v1beta, `runReport`.
//   https://developers.google.com/analytics/devguides/reporting/data/v1

import '../../core/api_exception.dart';
import '../../core/install_estimate.dart';
import '../../core/models.dart';
import '../../data/google/play_client.dart';
import '../../ports/first_opens_source.dart';

class AnalyticsClient implements FirstOpensSource {
  AnalyticsClient(this._play);

  /// La cuenta de servicio es la misma de Google Play.
  final PlayClient _play;

  static const _admin = 'analyticsadmin.googleapis.com';
  static const _data = 'analyticsdata.googleapis.com';
  static const _rows = 100000;

  /// Se pide junto a `first_open` para saber qué días ya están procesados: un
  /// día con sesiones y sin primeras aperturas es un 0 de verdad.
  static const _opened = 'first_open', _alive = 'session_start';

  Future<List<Map>> _pages(String path, String field) async {
    final out = <Map>[];
    final seen = <String>{};
    String? page;
    do {
      final j = await _play.analyticsCall(
          'GET',
          Uri.https(_admin, '/v1beta/$path',
              {'pageSize': '200', if (page != null) 'pageToken': page}),
          null);
      out.addAll(((j[field] as List?) ?? const []).whereType<Map>());
      final next = j['nextPageToken'];
      page = next is String && next.isNotEmpty ? next : null;
      if (page != null && !seen.add(page)) {
        throw ApiException(0, 'Google Analytics repitió una página.');
      }
    } while (page != null);
    return out;
  }

  @override
  Future<List<String>> properties() async => [
        for (final account
            in await _pages('accountSummaries', 'accountSummaries'))
          for (final p in ((account['propertySummaries'] as List?) ?? const [])
              .whereType<Map>())
            // Una subpropiedad o una propiedad de resumen repite los datos de
            // otra.
            if (p['propertyType'] == 'PROPERTY_TYPE_ORDINARY')
              '${p['property']}',
      ];

  @override
  Future<List<AnalyticsApp>> apps(String property) async => [
        for (final s in await _pages('$property/dataStreams', 'dataStreams'))
          if (switch (s) {
            {'androidAppStreamData': {'packageName': final String id}} => (
                Store.google,
                id
              ),
            {'iosAppStreamData': {'bundleId': final String id}} => (
                Store.apple,
                id
              ),
            // Una web.
            _ => null,
          }
              case final app?)
            AnalyticsApp(
                property: property,
                streamId: '${s['name']}'.split('/').last,
                app: app),
      ];

  @override
  Future<Map<String, Map<DateTime, int>>> firstOpens(
      String property, Set<String> streamIds, int days) async {
    Map<String, Object?> oneOf(String field, Iterable<String> values) => {
          'filter': {
            'fieldName': field,
            'inListFilter': {'values': values.toList(), 'caseSensitive': true},
          },
        };
    final j = await _play.analyticsCall(
        'POST', Uri.https(_data, '/v1beta/$property:runReport'), {
      'dimensions': [
        for (final name in const ['date', 'streamId', 'eventName'])
          {'name': name},
      ],
      'metrics': [
        {'name': 'eventCount'},
      ],
      // Fechas relativas: valen en la zona horaria de la propiedad.
      'dateRanges': [
        {'startDate': '${days}daysAgo', 'endDate': 'yesterday'},
      ],
      'dimensionFilter': {
        'andGroup': {
          'expressions': [
            oneOf('eventName', const [_opened, _alive]),
            oneOf('streamId', streamIds),
          ],
        },
      },
      'limit': '$_rows',
    });
    final rows = ((j['rows'] as List?) ?? const []).whereType<Map>().toList();
    if (((j['rowCount'] as num?)?.toInt() ?? 0) > rows.length) {
      throw ApiException(0, 'Google Analytics devolvió un informe incompleto.');
    }
    final out = <String, Map<DateTime, int>>{};
    for (final row in rows) {
      String cell(String list, int i) =>
          '${((row[list] as List)[i] as Map)['value']}';
      final date = cell('dimensionValues', 0);
      final day = DateTime.utc(int.parse(date.substring(0, 4)),
          int.parse(date.substring(4, 6)), int.parse(date.substring(6)));
      final count = cell('dimensionValues', 2) == _opened
          ? int.parse(cell('metricValues', 0))
          : 0;
      (out[cell('dimensionValues', 1)] ??= {})
          .update(day, (n) => n + count, ifAbsent: () => count);
    }
    // Un día en el que nadie abrió la app no tiene filas.
    for (final counts in out.values) {
      final last = counts.keys.reduce((a, b) => a.isAfter(b) ? a : b);
      for (var d = counts.keys.reduce((a, b) => a.isBefore(b) ? a : b);
          d.isBefore(last);
          d = DateTime.utc(d.year, d.month, d.day + 1)) {
        counts.putIfAbsent(d, () => 0);
      }
    }
    return out;
  }
}
