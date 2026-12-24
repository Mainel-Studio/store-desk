import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_exception.dart';
import '../../core/view_only.dart';
import '../../core/listing_text.dart';
import '../../core/models.dart';
import '../../core/microsoft_reports.dart';
import '../../ports/store_readers.dart';
import '../../ports/submission_writing.dart';
import '../retry_policy.dart';

/// Cliente de Microsoft Store services (Partner Center): solo transporte.
/// Pide el token a Entra ID con la credencial de cliente, envía las
/// peticiones y las convierte en datos o en [ApiException].
///
/// Documentación (verificada el 2026-12-18):
/// - Token: https://learn.microsoft.com/windows/uwp/monetize/access-analytics-data-using-windows-store-services
/// - Apps: https://learn.microsoft.com/windows/uwp/monetize/get-all-apps
/// - Análisis: get-app-acquisitions, get-in-app-acquisitions, get-app-ratings
/// - Envíos: https://learn.microsoft.com/windows/uwp/monetize/manage-app-submissions
class MsClient
    implements
        MicrosoftReportsSource,
        MicrosoftListingReader,
        MicrosoftSubmissions {
  MsClient(this.creds,
      {http.Client? httpClient,
      Future<void> Function(Duration)? retryDelay,
      DateTime Function()? clock,
      this.viewOnly})
      : _http = httpClient ?? http.Client(),
        _retryDelay = retryDelay ?? Future<void>.delayed,
        _clock = clock ?? DateTime.now;

  final MicrosoftCredentials creds;

  /// Modo consulta: mientras sea cierto, no se envía ningún cambio.
  final ViewOnlyCheck? viewOnly;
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
    ensureCanWrite(viewOnly, method);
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

  // ------------------------------------------------------------- Envíos

  static String _app(String storeId) =>
      '$base/applications/${encodeListingSegment(storeId)}';

  /// Crea un envío nuevo, copia del último publicado (sin cuerpo).
  static WriteRequest createSubmissionRequest(String storeId) =>
      WriteRequest('POST', '${_app(storeId)}/submissions', const {});

  /// Lee un envío entero. [submissionId] puede ser un marcador.
  static WriteRequest getSubmissionRequest(
          String storeId, String submissionId) =>
      WriteRequest('GET',
          '${_app(storeId)}/submissions/${_segment(submissionId)}', const {});

  /// Sustituye un envío por [submission]. [submissionId] puede ser un
  /// marcador.
  static WriteRequest updateSubmissionRequest(String storeId,
          String submissionId, Map<String, dynamic> submission) =>
      WriteRequest('PUT',
          '${_app(storeId)}/submissions/${_segment(submissionId)}', submission);

  static String _segment(String id) =>
      isListingPlaceholder(id) ? id : encodeListingSegment(id);

  /// Envía una petición construida aquí (o resuelta desde un plan).
  Future<Map<String, dynamic>> send(WriteRequest w) =>
      call(w.method, Uri.parse(w.url),
          body: w.method == 'GET' || w.method == 'DELETE' ? null : w.body);

  @override
  Future<Map<String, dynamic>> readApp(String storeId) =>
      call('GET', Uri.parse(_app(storeId)));

  @override
  Future<Map<String, dynamic>> readSubmission(
          String storeId, String submissionId) =>
      send(getSubmissionRequest(storeId, submissionId));

  @override
  Future<Map<String, dynamic>> createSubmission(String storeId) =>
      send(createSubmissionRequest(storeId));

  @override
  Future<Map<String, dynamic>> updateSubmission(String storeId,
          String submissionId, Map<String, dynamic> submission) =>
      send(updateSubmissionRequest(storeId, submissionId, submission));

  @override
  Future<Map<String, dynamic>> commitSubmission(
          String storeId, String submissionId) =>
      call(
          'POST',
          Uri.parse('${_app(storeId)}/submissions/'
              '${encodeListingSegment(submissionId)}/commit'));

  /// Sube el ZIP a la URL SAS del envío (Azure Blob Storage, «Put Blob»).
  /// Solo a `https://*.blob.core.windows.net`: la URL no lleva el token de
  /// Partner Center, lleva su propia firma.
  @override
  Future<void> uploadZip(String fileUploadUrl, List<int> zip,
      {void Function(int sent, int total)? onProgress}) async {
    ensureCanWrite(viewOnly, 'PUT');
    final uri = Uri.parse(fileUploadUrl);
    if (uri.scheme != 'https' || !uri.host.endsWith('.blob.core.windows.net')) {
      throw ArgumentError.value(
          uri.host, 'fileUploadUrl', 'no es de Azure Blob Storage');
    }
    final req = http.StreamedRequest('PUT', uri)
      ..headers['x-ms-blob-type'] = 'BlockBlob'
      // Desde 2019-12-12 un Put Blob admite hasta 5000 MiB.
      ..headers['x-ms-version'] = '2020-04-08'
      ..headers['Content-Type'] = 'application/zip'
      ..contentLength = zip.length;
    final done = _http.send(req);
    const chunk = 1 << 20;
    for (var i = 0; i < zip.length; i += chunk) {
      final end = i + chunk < zip.length ? i + chunk : zip.length;
      req.sink.add(zip.sublist(i, end));
      onProgress?.call(end, zip.length);
    }
    await req.sink.close();
    final r = await http.Response.fromStream(await done);
    if (r.statusCode >= 400) {
      throw ApiException(
          r.statusCode,
          'Azure Blob Storage rechazó la subida: ${r.reasonPhrase ?? ''} ${_xmlMessage(r.body)}'
              .trim());
    }
  }

  static String _xmlMessage(String body) =>
      RegExp(r'<Message>([^<]*)</Message>').firstMatch(body)?.group(1) ?? '';

  @override
  Future<MicrosoftListingSnapshot> listing(String storeId) async {
    final a = await app(storeId);
    final source = a.pendingSubmissionId ?? a.publishedSubmissionId;
    if (source == null) {
      return MicrosoftListingSnapshot(storeId: storeId);
    }
    final sub = await send(getSubmissionRequest(storeId, source));
    final listings = sub['listings'];
    return MicrosoftListingSnapshot(
      storeId: storeId,
      submissionId: source,
      pendingSubmissionId: a.pendingSubmissionId,
      pendingStatus: a.pendingSubmissionId == null ? null : '${sub['status']}',
      locales: {
        if (listings is Map)
          for (final e in listings.entries)
            '${e.key}': microsoftListingTexts(e.value),
      },
    );
  }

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
