import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_exception.dart';
import '../../core/microsoft_reports.dart';
import '../../ports/store_readers.dart';
import '../retry_policy.dart';

/// Cliente de Microsoft Store services (Partner Center): solo transporte.
/// Pide el token a Entra ID con la credencial de cliente, envía las
/// peticiones y las convierte en datos o en [ApiException].
///
/// Documentación (verificada el 2026-12-18):
/// - Token: https://learn.microsoft.com/windows/uwp/monetize/access-analytics-data-using-windows-store-services
/// - Apps: https://learn.microsoft.com/windows/uwp/monetize/get-all-apps
/// - Análisis: get-app-acquisitions, get-in-app-acquisitions, get-app-ratings
class MsClient implements MicrosoftReportsSource {
  MsClient(this.creds,
      {http.Client? httpClient,
      Future<void> Function(Duration)? retryDelay,
      DateTime Function()? clock})
      : _http = httpClient ?? http.Client(),
        _retryDelay = retryDelay ?? Future<void>.delayed,
        _clock = clock ?? DateTime.now;

  final MicrosoftCredentials creds;
  final http.Client _http;
  final Future<void> Function(Duration) _retryDelay;
  final DateTime Function() _clock;

  /// Raíz de la API. Toda petición con el token va solo aquí.
  static const base = 'https://manage.devcenter.microsoft.com/v1.0/my';
  static const _resource = 'https://manage.devcenter.microsoft.com';

  /// Filas por página de la API de análisis (su máximo).
  static const _analyticsPage = 10000;

  ({String token, DateTime exp})? _token;

  void close() => _http.close();

  Future<String> _bearer() async {
    final now = _clock();
    final cached = _token;
    if (cached != null && now.isBefore(cached.exp)) return cached.token;
    final uri = Uri.parse('https://login.microsoftonline.com/'
        '${Uri.encodeComponent(creds.tenantId)}/oauth2/token');
    final r = await _http.post(uri, body: {
      'grant_type': 'client_credentials',
      'client_id': creds.clientId,
      'client_secret': creds.clientSecret,
      'resource': _resource,
    });
    if (r.statusCode >= 400) {
      throw ApiException.fromMicrosoft(r.statusCode, r.body);
    }
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final token = j['access_token'] as String;
    // Entra ID manda `expires_in` como texto.
    final secs = int.tryParse('${j['expires_in'] ?? ''}') ?? 3600;
    _token = (token: token, exp: now.add(Duration(seconds: secs - 120)));
    return token;
  }

  /// Envía la petición y devuelve el JSON. Todo estado >= 400 es una
  /// [ApiException] con el mensaje de Microsoft.
  Future<Map<String, dynamic>> call(String method, Uri uri,
      {Map<String, dynamic>? body}) async {
    if (!uri.toString().startsWith('$base/')) {
      throw ArgumentError.value('$uri', 'uri', 'no es de Partner Center');
    }
    final r = await sendWithRetry(() async {
      final req = http.Request(method, uri)
        ..headers['Authorization'] = 'Bearer ${await _bearer()}'
        ..headers['Content-Type'] = 'application/json';
      if (body != null) req.body = jsonEncode(body);
      return http.Response.fromStream(await _http.send(req));
    }, method: method, wait: _retryDelay, uri: uri);
    if (r.statusCode >= 400) {
      throw ApiException.fromMicrosoft(r.statusCode, r.body);
    }
    if (r.body.trim().isEmpty) return {};
    final decoded = jsonDecode(utf8.decode(r.bodyBytes));
    return decoded is Map<String, dynamic> ? decoded : {'value': decoded};
  }

  Future<Map<String, dynamic>> get(String path, [Map<String, String>? query]) =>
      call('GET', Uri.parse('$base/$path').replace(queryParameters: query));

  // ---------------------------------------------------------------- Apps

  /// Todas las apps de la cuenta, página a página (`@nextLink`).
  Future<List<MicrosoftApp>> listApps() async {
    final out = <MicrosoftApp>[];
    final seen = <String>{};
    String? next = 'applications?top=100';
    while (next != null) {
      if (!seen.add(next)) break;
      final j = await call('GET', Uri.parse('$base/$next'));
      for (final a in (j['value'] as List?) ?? const []) {
        out.add(MicrosoftApp.fromJson((a as Map).cast<String, dynamic>()));
      }
      final link = j['@nextLink'];
      next = link is String && link.isNotEmpty ? link : null;
    }
    return out;
  }

  @override
  Future<MicrosoftApp> app(String storeId) async => MicrosoftApp.fromJson(
      await get('applications/${Uri.encodeComponent(storeId)}'));

  // ------------------------------------------------------------ Análisis

  static String _date(DateTime d) => '${d.month}/${d.day}/${d.year}';

  /// Todas las filas de un método de análisis agrupadas por día, con la
  /// frescura de los datos.
  Future<({List<Map<String, dynamic>> rows, DateTime? freshness})> _daily(
      String method, String storeId, DateTime from, DateTime through) async {
    final rows = <Map<String, dynamic>>[];
    DateTime? freshness;
    var skip = 0;
    while (true) {
      final j = await get('analytics/$method', {
        'applicationId': storeId,
        'startDate': _date(from),
        'endDate': _date(through),
        'aggregationLevel': 'day',
        'groupby': 'date',
        'top': '$_analyticsPage',
        'skip': '$skip',
      });
      final page = [
        for (final r in (j['Value'] as List?) ?? const [])
          (r as Map).cast<String, dynamic>()
      ];
      rows.addAll(page);
      final f = j['DataFreshnessTimestamp'];
      if (f is String) freshness ??= DateTime.tryParse(f);
      final total = (j['TotalCount'] as num?)?.toInt();
      skip += page.length;
      if (page.isEmpty || (total != null && skip >= total)) break;
      if (total == null && j['@nextLink'] == null) break;
    }
    return (rows: rows, freshness: freshness);
  }

  @override
  Future<MicrosoftFigures> acquisitions(
      String storeId, DateTime from, DateTime through) async {
    final app = await _daily('appacquisitions', storeId, from, through);
    final addons = await _daily('inappacquisitions', storeId, from, through);
    return MicrosoftFigures(
      mergeMicrosoftDays(
        microsoftDaysFrom(app.rows, countDownloads: true),
        microsoftDaysFrom(addons.rows, countDownloads: false),
      ),
      freshness: app.freshness ?? addons.freshness,
    );
  }

  @override
  Future<List<MicrosoftRatingDay>> ratings(
          String storeId, DateTime from, DateTime through) async =>
      microsoftRatingDaysFrom(
          (await _daily('ratings', storeId, from, through)).rows);
}
