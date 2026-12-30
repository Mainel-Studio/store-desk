import 'dart:async';
import 'dart:convert';
import 'dart:io' show GZipCodec;
import 'dart:math' show min;

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:http/http.dart' as http;

import '../../core/countries.dart';
import '../../core/discount_engine.dart';
import '../../core/listing_text.dart';
import '../../core/models.dart';
import '../../core/releases.dart';
import '../../core/screenshots.dart';
import '../../core/core_text.dart';
import '../../ports/price_writing.dart';
import '../../ports/catalog_reading.dart';
import '../../ports/store_readers.dart';
import '../../core/desk_log.dart';
import '../../core/api_exception.dart';
import '../../core/view_only.dart';
import '../retry_policy.dart';

final _log = deskLogger('http');

/// Si la ficha pública de App Store dice que la app usa Game Center; null si
/// no está publicada. Es una consulta pública: sin token.
Future<bool?> gameCenterInLookup(String appId, {http.Client? client}) async {
  final uri = Uri.https('itunes.apple.com', '/lookup', {'id': appId});
  final r = await (client?.get(uri) ?? http.get(uri));
  if (r.statusCode != 200) {
    throw ApiException(r.statusCode, 'iTunes lookup: HTTP ${r.statusCode}');
  }
  final body = jsonDecode(r.body);
  final results = body is Map ? body['results'] : null;
  if (results is! List || results.isEmpty) return null;
  final first = results.first;
  return first is Map ? first['isGameCenterEnabled'] == true : null;
}

/// De qué cuelgan las capturas: un idioma de una versión de la app o de una
/// página personalizada. El recurso lleva una «s» más.
const kVersionLocalization = 'appStoreVersionLocalization';
const kPageLocalization = 'appCustomProductPageLocalization';

/// Cliente mínimo de la App Store Connect API (JSON:API).
/// Pensado para crecer: versiones, fichas y capturas irán en otros métodos
/// usando el mismo [_get] / [send].
class AscClient implements AppleCatalogSource, AppleReportsSource, PriceSender {
  AscClient(this.creds,
      {http.Client? httpClient,
      Future<void> Function(Duration)? retryDelay,
      this.viewOnly})
      : _http = httpClient ?? http.Client(),
        _retryDelay = retryDelay ?? Future<void>.delayed;

  final AppleCredentials creds;

  /// Modo consulta: mientras sea cierto, no se envía ningún cambio.
  final ViewOnlyCheck? viewOnly;
  final http.Client _http;

  /// Espera entre reintentos (429, 503...); sustituible en tests.
  final Future<void> Function(Duration) _retryDelay;
  static const _host = 'https://api.appstoreconnect.apple.com';

  String? _token;
  DateTime _tokenExp = DateTime.fromMillisecondsSinceEpoch(0);

  String _bearer() {
    final now = DateTime.now();
    if (_token != null && now.isBefore(_tokenExp)) return _token!;
    final iat = now.millisecondsSinceEpoch ~/ 1000;
    final jwt = JWT(
      {
        'iss': creds.issuerId,
        'iat': iat,
        'exp': iat + 1140,
        'aud': 'appstoreconnect-v1'
      },
      header: {'kid': creds.keyId, 'typ': 'JWT'},
    );
    _token = jwt.sign(ECPrivateKey(creds.privateKeyPem),
        algorithm: JWTAlgorithm.ES256, noIssueAt: true);
    _tokenExp = now.add(const Duration(minutes: 15));
    return _token!;
  }

  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${_bearer()}',
        'Content-Type': 'application/json',
      };

  /// La URL ya analizada, solo si es de App Store Connect: https, el host
  /// exacto, sin usuario y sin otro puerto. Se compara la URL analizada, no
  /// el texto, para que `@otro.host` o `.otro.host` no cuelen.
  static Uri _ascUri(String pathOrUrl) {
    final uri = Uri.tryParse(
        pathOrUrl.startsWith('/') ? '$_host$pathOrUrl' : pathOrUrl);
    final host = Uri.parse(_host);
    if (uri == null ||
        uri.scheme != host.scheme ||
        uri.host != host.host ||
        uri.userInfo.isNotEmpty ||
        uri.port != host.port) {
      throw ArgumentError.value(pathOrUrl, 'url', 'no es de App Store Connect');
    }
    return uri;
  }

  Future<Map<String, dynamic>> _get(String pathOrUrl) async {
    // El token solo viaja a App Store Connect (también en los `links.next`).
    final uri = _ascUri(pathOrUrl);
    final r = await sendWithRetry(() => _http.get(uri, headers: _headers),
        method: 'GET', wait: _retryDelay, uri: uri);
    if (r.statusCode >= 400) {
      throw ApiException.fromApple(r.statusCode, r.body);
    }
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  /// Envía una petición de precio. En un calendario (IAP o precio de la
  /// app) comprueba antes de escribir que no ha cambiado desde [reviewed].
  @override
  Future<void> sendPrice(
    WriteRequest request, {
    required StoreProduct product,
    required ProductPricingData reviewed,
  }) =>
      send(request,
          beforeWrite: product.usesAppleSchedule
              ? () => ensureIapScheduleUnchanged(product, reviewed)
              : null);

  /// Envía una petición de escritura construida con [iapPricesRequest] o
  /// [subscriptionPriceRequest]: exactamente la que muestra Simular.
  Future<Map<String, dynamic>> send(WriteRequest w,
      {Future<void> Function()? beforeWrite}) async {
    ensureCanWrite(viewOnly, w.method);
    // El token solo viaja a App Store Connect.
    final uri = _ascUri(w.url);
    // Reintentos ante 429/503 (y 5xx o red si no es POST): ver retry_policy.
    final r = await sendWithRetry(() async {
      if (beforeWrite != null) await beforeWrite();
      final req = http.Request(w.method, uri)
        ..headers.addAll(_headers)
        ..body = jsonEncode(w.body);
      return http.Response.fromStream(await _http.send(req));
    }, method: w.method, wait: _retryDelay, uri: uri);
    if (r.statusCode >= 400) {
      throw ApiException.fromApple(r.statusCode, r.body);
    }
    return r.body.isEmpty ? {} : jsonDecode(r.body) as Map<String, dynamic>;
  }

  /// Recorre todas las páginas y devuelve `data` y `included` juntos.
  Future<
      ({
        List<Map<String, dynamic>> data,
        List<Map<String, dynamic>> included
      })> _getAll(String path) async {
    final data = <Map<String, dynamic>>[];
    final included = <Map<String, dynamic>>[];
    String? next = path;
    while (next != null) {
      final j = await _get(next);
      data.addAll(
          ((j['data'] as List?) ?? const []).cast<Map<String, dynamic>>());
      included.addAll(
          ((j['included'] as List?) ?? const []).cast<Map<String, dynamic>>());
      next = (j['links'] as Map?)?['next'] as String?;
    }
    return (data: data, included: included);
  }

  /// Lectura para los clientes por tema (Game Center): todas las páginas.
  Future<
      ({
        List<Map<String, dynamic>> data,
        List<Map<String, dynamic>> included
      })> readAll(String path) => _getAll(path);

  /// Una respuesta tal cual, con el mismo control de host que [_get].
  Future<Map<String, dynamic>> readOne(String path) => _get(path);

  /// Igual que [_getAll], pero devuelve null si el recurso no existe (404).
  Future<
      ({
        List<Map<String, dynamic>> data,
        List<Map<String, dynamic>> included
      })?> _getAllOrNull(String path) async {
    try {
      return await _getAll(path);
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  static String? _relId(Map<String, dynamic> item, String rel) =>
      ((item['relationships'] as Map?)?[rel] as Map?)?['data']?['id']
          as String?;

  static Map<String, dynamic> _attrs(Map<String, dynamic> item) =>
      (item['attributes'] as Map?)?.cast<String, dynamic>() ?? const {};

  // ---------------------------------------------------------------- Lectura

  Future<void> ping() async => _get('/v1/apps?limit=1');

  /// Lee los textos de la ficha de App Store (spec textos-de-ficha).
  @override
  Future<AppleListingSnapshot> readListing(String appId,
      {String? platform}) async {
    // Solo mapea datos: qué es editable lo decide core (isEditableState).
    String? stateOf(Map<String, dynamic> at, String primary) =>
        (at[primary] ?? at['appStoreState']) as String?;

    bool isPublished(String? s) =>
        s == 'READY_FOR_DISTRIBUTION' || s == 'READY_FOR_SALE';

    final id = Uri.encodeComponent(appId);
    final infoRes = await _getAll('/v1/apps/$id/appInfos?limit=200');
    AppleInfoRef? editableInfo, publishedInfo, otherInfo;
    for (final i in infoRes.data) {
      final ref = AppleInfoRef(
        id: i['id'] as String,
        state: (_attrs(i)['state'] ?? _attrs(i)['appStoreState']) as String?,
      );
      if (isEditableState(ref.state)) {
        editableInfo ??= ref;
      } else if (isPublished(ref.state)) {
        publishedInfo ??= ref;
      } else {
        otherInfo ??= ref;
      }
    }
    // La publicada manda; si no hay, la primera no editable (en revisión).
    final liveInfo = publishedInfo ?? otherInfo;

    final verRes = await _getAll('/v1/apps/$id/appStoreVersions?limit=200');
    final versions = [
      for (final v in verRes.data)
        AppleVersionRef(
          id: v['id'] as String,
          platform: (_attrs(v)['platform'] as String?) ?? '',
          versionString: (_attrs(v)['versionString'] as String?) ?? '',
          state: stateOf(_attrs(v), 'appVersionState'),
        ),
    ];
    final platforms = <String>[];
    for (final v in versions) {
      if (!platforms.contains(v.platform)) platforms.add(v.platform);
    }
    if (platform != null &&
        platforms.isNotEmpty &&
        !platforms.contains(platform)) {
      throw ArgumentError.value(
          platform, 'platform', 'la app no tiene versiones de esa plataforma');
    }
    final chosen = platform ??
        (platforms.length == 1
            ? platforms.first
            : platforms.contains('IOS')
                ? 'IOS'
                : (platforms.isEmpty ? null : platforms.first));
    AppleVersionRef? editableVersion, publishedVersion, otherVersion;
    for (final v in versions.where((v) => v.platform == chosen)) {
      if (isEditableState(v.state)) {
        editableVersion ??= v;
      } else if (isPublished(v.state)) {
        publishedVersion ??= v;
      } else {
        otherVersion ??= v;
      }
    }
    final liveVersion = publishedVersion ?? otherVersion;

    final infoSource = editableInfo ?? liveInfo;
    final versionSource = editableVersion ?? liveVersion;
    final infoLocs = infoSource == null
        ? const <Map<String, dynamic>>[]
        : (await _getAll(
                '/v1/appInfos/${infoSource.id}/appInfoLocalizations?limit=200'))
            .data;
    final versionLocs = versionSource == null
        ? const <Map<String, dynamic>>[]
        : (await _getAll(
                '/v1/appStoreVersions/${versionSource.id}/appStoreVersionLocalizations?limit=200'))
            .data;

    final values = <String, Map<ListingField, String>>{};
    final infoIds = <String, String>{};
    final versionIds = <String, String>{};
    void collect(
      List<Map<String, dynamic>> locs,
      Map<String, String> ids,
      List<ListingField> fields,
    ) {
      for (final l in locs) {
        final at = _attrs(l);
        final locale = at['locale'] as String?;
        if (locale == null) continue;
        ids[locale] = l['id'] as String;
        final m = values.putIfAbsent(locale, () => {});
        for (final f in fields) {
          final v = at[f.apiKey];
          if (v is String) m[f] = v;
        }
      }
    }

    collect(infoLocs, infoIds, [
      ListingField.appleName,
      ListingField.appleSubtitle,
      ListingField.applePrivacyPolicyUrl,
    ]);
    collect(versionLocs, versionIds, [
      ListingField.appleDescription,
      ListingField.appleKeywords,
      ListingField.applePromotionalText,
      ListingField.appleWhatsNew,
      ListingField.appleSupportUrl,
    ]);

    return AppleListingSnapshot(
      editableInfo: editableInfo,
      liveInfo: liveInfo,
      editableVersion: editableVersion,
      liveVersion: liveVersion,
      platforms: platforms,
      platform: chosen,
      locales: {
        for (final e in values.entries)
          e.key: AppleLocaleTexts(
            values: e.value,
            infoLocId: infoIds[e.key],
            versionLocId: versionIds[e.key],
          ),
      },
    );
  }

  Future<List<AppleApp>> listApps() async {
    final r = await _getAll('/v1/apps?limit=200');
    final apps = r.data.map((a) {
      final at = _attrs(a);
      return AppleApp(a['id'] as String, at['name'] as String? ?? '',
          at['bundleId'] as String? ?? '');
    }).toList();
    apps.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return apps;
  }

  /// URL del icono de la app en App Store, o null si no hay ninguno.
  ///
  /// Primero el icono APP_STORE del último build subido
  /// (`GET /v1/builds/{id}/icons`); si no hay builds, la ficha pública de
  /// iTunes (solo apps publicadas). Solo lee.
  Future<String?> appIconUrl(String appId, {int size = 512}) async =>
      await _buildIconUrl(appId, size) ?? await _lookupArtworkUrl(appId);

  Future<String?> _buildIconUrl(String appId, int size) async {
    final query = Uri(queryParameters: {
      'filter[app]': appId,
      'sort': '-uploadedDate',
      'limit': '1',
      'fields[builds]': 'iconAssetToken',
    }).query;
    final builds = await _get('/v1/builds?$query');
    final build = ((builds['data'] as List?) ?? const []).firstOrNull as Map?;
    if (build == null) return null;
    final icons = await _get('/v1/builds/${build['id']}/icons?limit=50');
    final list = ((icons['data'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(_attrs)
        .toList();
    final appStore = list
        .where((a) => a['iconType'] == 'APP_STORE')
        .followedBy(list)
        .map((a) => a['iconAsset'])
        .whereType<Map>()
        .firstOrNull;
    final asset = appStore ??
        _attrs(build.cast<String, dynamic>())['iconAssetToken'] as Map?;
    return asset == null ? null : imageAssetUrl(asset, size);
  }

  /// Rellena la plantilla de un ImageAsset (`{w}`, `{h}`, `{f}`). Devuelve
  /// null si la plantilla no es https o queda algún hueco sin rellenar.
  static String? imageAssetUrl(Map asset, int size) {
    final template = asset['templateUrl'];
    if (template is! String) return null;
    final width = (asset['width'] as num?)?.toInt() ?? size;
    final height = (asset['height'] as num?)?.toInt() ?? size;
    final side = [size, width, height].reduce((a, b) => a < b ? a : b);
    final url = template
        .replaceAll('{w}', '$side')
        .replaceAll('{h}', '$side')
        .replaceAll('{f}', 'png');
    if (url.contains('{') || !url.startsWith('https://')) return null;
    return url;
  }

  /// Icono de la ficha pública (iTunes Search API, sin credenciales).
  Future<String?> _lookupArtworkUrl(String appId) async {
    final r = await _http
        .get(Uri.https('itunes.apple.com', '/lookup', {'id': appId}));
    if (r.statusCode != 200) return null;
    final results = (jsonDecode(r.body) as Map)['results'];
    if (results is! List || results.isEmpty) return null;
    final first = results.first as Map;
    final url = first['artworkUrl512'] ?? first['artworkUrl100'];
    return url is String && url.startsWith('https://') ? url : null;
  }

  /// SKU de la app (atributo `sku` de `/v1/apps/{id}`).
  @override
  Future<String?> appSku(String appId) async {
    final j = await _get('/v1/apps/$appId');
    final attrs = (j['data'] as Map?)?['attributes'] as Map?;
    return attrs?['sku'] as String?;
  }

  /// Estado de cada versión de la app, en cualquier plataforma:
  /// `appVersionState` o, si falta, el obsoleto `appStoreState`.
  @override
  Future<List<String?>> appVersionStates(String appId) async {
    final r = await _getAll('/v1/apps/$appId/appStoreVersions?limit=200');
    return [
      for (final v in r.data)
        ((v['attributes'] as Map?)?['appVersionState'] ??
            (v['attributes'] as Map?)?['appStoreState']) as String?,
    ];
  }

  /// Todas las versiones de la app en todas las plataformas, con su build y
  /// su despliegue en 7 días (spec gestion-de-versiones, fase 1). Solo lee.
  @override
  Future<List<AppleStoreVersion>> listVersions(String appId) async {
    final id = Uri.encodeComponent(appId);
    final r = await _getAll('/v1/apps/$id/appStoreVersions'
        '?include=build,appStoreVersionPhasedRelease&limit=200');
    final included = <String, Map<String, dynamic>>{
      for (final i in r.included)
        if (i['type'] is String && i['id'] is String)
          '${i['type']}/${i['id']}': i,
    };
    Map<String, dynamic>? related(
        Map<String, dynamic> v, String rel, String type) {
      final relId = _relId(v, rel);
      return relId == null ? null : included['$type/$relId'];
    }

    DateTime? date(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toUtc() : null;

    return [
      for (final v in r.data)
        () {
          final at = _attrs(v);
          final b = related(v, 'build', 'builds');
          final p = related(v, 'appStoreVersionPhasedRelease',
              'appStoreVersionPhasedReleases');
          final bAt = b == null ? null : _attrs(b);
          final pAt = p == null ? null : _attrs(p);
          return AppleStoreVersion(
            id: v['id'] as String,
            platform: (at['platform'] as String?) ?? '',
            versionString: (at['versionString'] as String?) ?? '',
            state: (at['appVersionState'] ?? at['appStoreState']) as String?,
            releaseType: at['releaseType'] as String?,
            earliestReleaseDate: date(at['earliestReleaseDate']),
            createdDate: date(at['createdDate']),
            build: b == null
                ? null
                : AppleBuildRef(
                    id: b['id'] as String,
                    version: '${bAt!['version'] ?? ''}',
                    uploadedDate: date(bAt['uploadedDate']),
                    processingState: bAt['processingState'] as String?,
                  ),
            phasedRelease: p == null || pAt!['phasedReleaseState'] is! String
                ? null
                : ApplePhasedRelease(
                    id: p['id'] as String,
                    state: pAt['phasedReleaseState'] as String,
                    currentDayNumber:
                        (pAt['currentDayNumber'] as num?)?.toInt(),
                    startDate: date(pAt['startDate']),
                  ),
          );
        }(),
    ];
  }

  /// Informe diario de ventas (SALES/SUMMARY) como texto TSV ya descomprimido.
  /// `null` si Apple dice 404 (aún no hay informe de ese día). Cualquier otro
  /// fallo, incluidos 401/403, es [ApiException]. El número de vendedor solo
  /// viaja a App Store Connect y no se registra.
  @override
  Future<String?> salesSummary(String vendorNumber, DateTime day) =>
      portfolioSalesSummary(vendorNumber, day, 'DAILY');

  final _salesInFlight = <(String, int, int, int, String), Future<String?>>{};

  @override
  Future<String?> portfolioSalesSummary(
      String vendorNumber, DateTime day, String frequency) {
    final key = (vendorNumber, day.year, day.month, day.day, frequency);
    // A report covers the entire vendor. Share concurrent readers only;
    // do not keep sales contents or failures in a client-side cache.
    return _salesInFlight.putIfAbsent(
        key,
        () => _fetchSalesSummary(vendorNumber, day, frequency).whenComplete(() {
              _salesInFlight.remove(key);
            }));
  }

  Future<String?> _fetchSalesSummary(
      String vendorNumber, DateTime day, String frequency) async {
    final year = day.year.toString().padLeft(4, '0');
    final month = day.month.toString().padLeft(2, '0');
    var date = '$year-$month-${day.day.toString().padLeft(2, '0')}';
    final alternateDate = switch (frequency) {
      'MONTHLY' => '$year-$month',
      'YEARLY' => year,
      _ => null,
    };
    for (var attempt = 0;; attempt++) {
      final uri = _ascUri(
          Uri.https('api.appstoreconnect.apple.com', '/v1/salesReports', {
        'filter[frequency]': frequency,
        'filter[reportType]': 'SALES',
        'filter[reportSubType]': 'SUMMARY',
        'filter[version]': '1_0',
        'filter[vendorNumber]': vendorNumber,
        'filter[reportDate]': date,
      }).toString());
      final watch = Stopwatch()..start();
      final r = await _http.get(uri, headers: {
        'Authorization': 'Bearer ${_bearer()}',
        'Accept': 'application/a-gzip',
      });
      _log.fine('GET salesReports $frequency $date -> ${r.statusCode} '
          '(${watch.elapsedMilliseconds} ms, ${r.bodyBytes.length} B)');
      if (r.statusCode == 429 && attempt < 3) {
        await _retryDelay(Duration(seconds: 5 * (attempt + 1)));
        continue;
      }
      if (r.statusCode == 404) return null;
      if (r.statusCode < 200 || r.statusCode >= 300) {
        final error = ApiException.fromApple(r.statusCode, r.body);
        // The live endpoint may require abbreviated dates for aggregate
        // reports even though the general endpoint docs give YYYY-MM-DD.
        if (r.statusCode == 400 &&
            alternateDate != null &&
            date != alternateDate &&
            error.message.toLowerCase().contains('date')) {
          date = alternateDate;
          attempt = -1;
          continue;
        }
        throw error;
      }
      final b = r.bodyBytes;
      if (b.isEmpty) return null;
      final gz = b.length > 2 && b[0] == 0x1f && b[1] == 0x8b;
      final String text;
      try {
        text = utf8.decode(gz ? GZipCodec().decode(b) : b);
      } on Object {
        // Un cuerpo ilegible es un fallo de la tienda, no un error suelto.
        throw ApiException(r.statusCode,
            'App Store Connect devolvió un informe de ventas ilegible.');
      }
      // Sin filas no es un informe con 0 ventas: es que no hay informe.
      return text.isEmpty ? null : text;
    }
  }

  /// Valoración pública (iTunes Lookup, sin credenciales). `null` si la
  /// tienda no devuelve la app o no tiene media.
  @override
  Future<({double average, int count})?> lookupRating(String appId,
      {String country = 'us'}) async {
    final r = await _http.get(Uri.https(
        'itunes.apple.com', '/lookup', {'id': appId, 'country': country}));
    if (r.statusCode != 200) {
      throw ApiException(r.statusCode, 'iTunes lookup: HTTP ${r.statusCode}');
    }
    Object? body;
    try {
      body = jsonDecode(r.body);
    } on FormatException {
      body = null;
    }
    if (body is! Map) {
      throw ApiException(r.statusCode, 'iTunes lookup: respuesta ilegible.');
    }
    final results = body['results'];
    if (results is! List || results.isEmpty) return null;
    final first = results.first;
    if (first is! Map) {
      throw ApiException(r.statusCode, 'iTunes lookup: respuesta ilegible.');
    }
    final avg = first['averageUserRating'];
    if (avg is! num) return null;
    final count = first['userRatingCount'];
    return (average: avg.toDouble(), count: count is num ? count.toInt() : 0);
  }

  /// ISO3 -> moneda de la tienda.
  Future<Map<String, String>> territories() async {
    final r = await _getAll('/v1/territories?limit=200');
    return {
      for (final t in r.data)
        t['id'] as String: _attrs(t)['currency'] as String? ?? 'USD'
    };
  }

  @override
  Future<List<StoreProduct>> listIaps(String appId) async {
    final r = await _getAll('/v1/apps/$appId/inAppPurchasesV2?limit=200');
    return r.data.map((p) {
      final at = _attrs(p);
      return StoreProduct(
        store: Store.apple,
        kind: ProductKind.iap,
        id: p['id'] as String,
        productId: at['productId'] as String? ?? '',
        name: at['name'] as String? ?? '',
        state: at['state'] as String? ?? '',
      );
    }).toList();
  }

  @override
  Future<List<StoreProduct>> listSubscriptions(String appId) async {
    final r = await _getAll(
        '/v1/apps/$appId/subscriptionGroups?include=subscriptions&limit=200&limit%5Bsubscriptions%5D=50');
    return r.included.where((i) => i['type'] == 'subscriptions').map((s) {
      final at = _attrs(s);
      return StoreProduct(
        store: Store.apple,
        kind: ProductKind.subscription,
        id: s['id'] as String,
        productId: at['productId'] as String? ?? '',
        name: at['name'] as String? ?? '',
        state: at['state'] as String? ?? '',
        period: at['subscriptionPeriod'] as String?,
      );
    }).toList();
  }

  /// Precio de la app como producto: `PAID`, `FREE` o `NO_PRICE` según el
  /// precio vigente en el territorio base. Sin calendario, `NO_PRICE`.
  @override
  Future<StoreProduct> listAppPrice(AppleApp app, {DateTime? nowUtc}) async {
    StoreProduct product(String state, [String? scheduleId]) => StoreProduct(
          store: Store.apple,
          kind: ProductKind.app,
          id: app.id,
          productId: app.bundleId,
          name: app.name,
          state: state,
          appleScheduleId: scheduleId,
        );
    final Map<String, dynamic> schedule;
    try {
      schedule = await _get('/v1/apps/${app.id}/appPriceSchedule');
    } on ApiException catch (e) {
      if (e.status == 404) return product(StoreProduct.appNoPrice);
      rethrow;
    }
    final scheduleId = (schedule['data'] as Map?)?['id'] as String?;
    if (scheduleId == null || scheduleId.isEmpty) {
      return product(StoreProduct.appNoPrice);
    }
    final probe = product(StoreProduct.appNoPrice, scheduleId);
    final base = await _readBaseTerritory(probe);
    if (base == null || base.isEmpty) return probe;
    final read = await readPrices(probe, const {}, nowUtc: nowUtc);
    final price = read.current[base];
    if (price == null) return probe;
    return product(
        price.amount > 0 ? StoreProduct.appPaid : StoreProduct.appFree,
        scheduleId);
  }

  /// Puntos de precio disponibles por territorio (ISO3). En el precio de la
  /// app, [onProgress] recibe territorios leídos y total (empieza en 0).
  Future<Map<String, List<ApplePricePoint>>> pricePoints(StoreProduct p,
      {ProgressCallback? onProgress}) async {
    if (p.kind == ProductKind.app) {
      return _appPricePoints(p, onProgress: onProgress);
    }
    final path = p.kind == ProductKind.iap
        ? '/v2/inAppPurchases/${p.id}/pricePoints?include=territory&limit=8000'
        : '/v1/subscriptions/${p.id}/pricePoints?include=territory&limit=8000';
    return _groupPoints((await _getAll(path)).data);
  }

  /// Precio de la app: Apple limita la página a 200, así que se lee cada
  /// territorio por separado (varias páginas cada uno). Una cola reparte los
  /// territorios entre [appPointsParallel] lecturas a la vez: ninguna espera
  /// a la más lenta de una tanda.
  Future<Map<String, List<ApplePricePoint>>> _appPricePoints(StoreProduct p,
      {ProgressCallback? onProgress}) async {
    final terr = (await territories()).keys.toList()..sort();
    final data = <Map<String, dynamic>>[];
    var next = 0, done = 0;
    // Un territorio que falla para a los demás: el resultado ya no sirve.
    var failed = false;
    onProgress?.call(0, terr.length);
    Future<void> worker() async {
      while (!failed && next < terr.length) {
        final iso3 = terr[next++];
        try {
          final r = await _getAll(
              '/v1/apps/${p.id}/appPricePoints?filter%5Bterritory%5D=$iso3'
              '&include=territory&limit=200');
          if (failed) return;
          data.addAll(r.data);
          onProgress?.call(++done, terr.length);
        } catch (_) {
          failed = true;
          rethrow;
        }
      }
    }

    await Future.wait(
        List.generate(min(appPointsParallel, terr.length), (_) => worker()));
    return _groupPoints(data);
  }

  /// Lecturas de puntos de la app a la vez. Apple responde 429 si se pasa;
  /// [_get] ya reintenta con espera.
  static const appPointsParallel = 24;

  static Map<String, List<ApplePricePoint>> _groupPoints(
      List<Map<String, dynamic>> data) {
    final out = <String, List<ApplePricePoint>>{};
    for (final pt in data) {
      final terr = _relId(pt, 'territory');
      final price = double.tryParse('${_attrs(pt)['customerPrice']}');
      if (terr == null || price == null) continue;
      (out[terr] ??= []).add(ApplePricePoint(pt['id'] as String, price));
    }
    for (final l in out.values) {
      l.sort((a, b) => a.customerPrice.compareTo(b.customerPrice));
    }
    return out;
  }

  /// Equivalencias de Apple para un punto (mismo nivel en todos los territorios).
  /// Devuelve ISO3 -> precio de cliente.
  Future<Map<String, double>> equalizations(
      StoreProduct p, String pointId) async {
    final path = switch (p.kind) {
      ProductKind.app =>
        '/v3/appPricePoints/$pointId/equalizations?include=territory&limit=200',
      ProductKind.iap =>
        '/v1/inAppPurchasePricePoints/$pointId/equalizations?include=territory&limit=200',
      ProductKind.subscription =>
        '/v1/subscriptionPricePoints/$pointId/equalizations?include=territory&limit=200',
    };
    final r = await _getAll(path);
    final out = <String, double>{};
    for (final pt in r.data) {
      final terr = _relId(pt, 'territory');
      final price = double.tryParse('${_attrs(pt)['customerPrice']}');
      if (terr != null && price != null) out[terr] = price;
    }
    return out;
  }

  /// Precio vigente por territorio (ISO3 -> precio y punto).
  Future<Map<String, CurrentPrice>> currentPrices(
          StoreProduct p, Map<String, String> currencyByIso3) async =>
      (await readPrices(p, currencyByIso3)).current;

  /// Precios vigentes y, en los IAP, el calendario no terminado (manual y
  /// automático), con las mismas dos lecturas: no añade peticiones.
  /// [nowUtc] solo se inyecta en tests.
  Future<
          ({
            Map<String, CurrentPrice> current,
            List<AppleScheduleEntry> schedule,
            List<AppleScheduleEntry> expired
          })>
      readPrices(StoreProduct p, Map<String, String> currencyByIso3,
          {DateTime? nowUtc}) async {
    // El día de Apple cambia a las 00:00 del Pacífico, no en UTC.
    final day =
        DiscountEngine.todayInDiscountZone((nowUtc ?? DateTime.now()).toUtc());
    final todayIso = '${day.year.toString().padLeft(4, '0')}-'
        '${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}';
    final schedulePaths = switch (p.kind) {
      ProductKind.app => [
          '/v1/appPriceSchedules/${p.appleScheduleId ?? p.id}/manualPrices?include=appPricePoint,territory&limit=200',
          '/v1/appPriceSchedules/${p.appleScheduleId ?? p.id}/automaticPrices?include=appPricePoint,territory&limit=200',
        ],
      _ => null,
    };
    final paths = schedulePaths ??
        (p.kind == ProductKind.iap
            ? [
                '/v1/inAppPurchasePriceSchedules/${p.id}/manualPrices?include=inAppPurchasePricePoint,territory&limit=200',
                '/v1/inAppPurchasePriceSchedules/${p.id}/automaticPrices?include=inAppPurchasePricePoint,territory&limit=200',
              ]
            : [
                '/v1/subscriptions/${p.id}/prices?include=subscriptionPricePoint,territory&limit=200'
              ]);
    final pointRel = switch (p.kind) {
      ProductKind.app => 'appPricePoint',
      ProductKind.iap => 'inAppPurchasePricePoint',
      ProductKind.subscription => 'subscriptionPricePoint',
    };
    final scheduled = p.usesAppleSchedule;
    final best =
        <String, (String, CurrentPrice)>{}; // iso3 -> (startDate, precio)
    // Precio manual permanente vigente por territorio (iso3 -> (startDate,
    // punto)). Cuenta aunque un automático gane por fecha: al escribir se
    // reenvía este punto, así el manual nunca se pierde ni se cambia por el
    // automático. Un temporal (con endDate) nunca cuenta: reenviarlo sin
    // fechas lo volvería permanente.
    final manualPoint = <String, (String, String)>{};
    final schedule = <AppleScheduleEntry>[];
    final expired = <AppleScheduleEntry>[];
    final permanent = <String, (String, AppleScheduleEntry)>{};
    for (final (i, path) in paths.indexed) {
      // IAP y app: la primera ruta es manualPrices. Suscripciones: no aplica.
      final manual = scheduled && i == 0;
      final r = await _getAllOrNull(path);
      if (r == null) continue; // sin calendario todavía
      final pointPrice = <String, double>{
        for (final i in r.included)
          if (i['type'] == '${pointRel}s')
            i['id'] as String:
                double.tryParse('${_attrs(i)['customerPrice']}') ?? 0,
      };
      for (final pr in r.data) {
        final at = _attrs(pr);
        final rawStart = at['startDate'] as String?;
        final start = rawStart ?? '0000-00-00';
        final end = at['endDate'] as String?;
        final ended = end != null && end.compareTo(todayIso) <= 0;
        final terr = _relId(pr, 'territory');
        final pointId = _relId(pr, pointRel);
        if (terr == null || pointId == null) continue;
        final future = start.compareTo(todayIso) > 0;
        if (scheduled) {
          final entry = AppleScheduleEntry(
            iso3: terr,
            pointId: pointId,
            // Lo que ya empezó se reenvía sin startDate (como lo informa
            // Apple); solo los inicios futuros conservan su fecha.
            startDate: future || ended ? rawStart : null,
            originalStartDate: rawStart,
            endDate: end,
            manual: manual,
            price: pointPrice[pointId] ?? 0,
          );
          if (ended) {
            if (manual) expired.add(entry);
            continue;
          }
          if (manual && end == null && !future) {
            // Un solo permanente vigente por territorio: el de inicio más
            // reciente, igual que `manualPoint`.
            final prev = permanent[terr];
            if (prev == null || prev.$1.compareTo(start) <= 0) {
              permanent[terr] = (start, entry);
            }
          } else {
            schedule.add(entry);
          }
        }
        if (future || ended) continue;
        if (manual && end == null) {
          final m = manualPoint[terr];
          if (m == null || m.$1.compareTo(start) <= 0) {
            manualPoint[terr] = (start, pointId);
          }
        }
        final prev = best[terr];
        if (prev != null && prev.$1.compareTo(start) > 0) continue;
        best[terr] = (
          start,
          CurrentPrice(pointPrice[pointId] ?? 0, currencyByIso3[terr] ?? 'USD',
              applePointId: pointId)
        );
      }
    }
    schedule.addAll(permanent.values.map((v) => v.$2));
    return (
      current: best.map((k, v) => MapEntry(
          k,
          CurrentPrice(v.$2.amount, v.$2.currency,
              applePointId: v.$2.applePointId,
              appleManualPointId: manualPoint[k]?.$2))),
      schedule: schedule,
      expired: expired,
    );
  }

  Future<String?> _readBaseTerritory(StoreProduct p) async {
    final response = await _get(p.kind == ProductKind.app
        ? '/v1/appPriceSchedules/${p.appleScheduleId ?? p.id}/baseTerritory'
        : '/v1/inAppPurchasePriceSchedules/${p.id}/baseTerritory');
    return (response['data'] as Map?)?['id'] as String?;
  }

  Future<String> baseTerritory(StoreProduct p) async {
    if (!p.usesAppleSchedule) return 'USA';
    final base = await _readBaseTerritory(p);
    if (base == null || base.isEmpty) {
      throw ApiException.coded(
          0, const CoreText(CoreCode.appleNoBaseTerritory));
    }
    return base;
  }

  /// Comprueba la lectura que sirvió para confirmar un reemplazo completo.
  Future<void> ensureIapScheduleUnchanged(
      StoreProduct product, ProductPricingData reviewed) async {
    try {
      final current = await readPrices(product, const {});
      final base = await _readBaseTerritory(product);
      List<String> signature(List<AppleScheduleEntry> entries) => [
            for (final e in entries)
              jsonEncode([
                e.iso3,
                e.pointId,
                e.startDate,
                e.originalStartDate,
                e.endDate,
                e.manual,
                e.price
              ])
          ]..sort();
      final before = signature(reviewed.appleSchedule);
      final after = signature(current.schedule);
      if (base == reviewed.appleBaseTerritory &&
          base != null &&
          base.isNotEmpty &&
          before.length == after.length &&
          Iterable<int>.generate(before.length)
              .every((i) => before[i] == after[i])) {
        return;
      }
    } catch (e) {
      throw ApiException.coded(
          0, CoreText(CoreCode.appleScheduleCheckFailed, [e]));
    }
    throw ApiException.coded(0, const CoreText(CoreCode.appleScheduleChanged));
  }

  // -------------------------------------------------------------- Escritura

  /// IAP: sustituye el calendario completo. [pointsByIso3] debe incluir TODOS
  /// los territorios (los que no cambian llevan su punto actual), y el
  /// territorio base es obligatorio. Solo construye la petición; no la envía.
  /// Las entradas van sin fechas: para conservar precios con fecha usa
  /// [scheduleRequest].
  static WriteRequest iapPricesRequest(
          String iapId, String baseIso3, Map<String, String> pointsByIso3) =>
      scheduleRequest(iapId, baseIso3, [
        for (final e in pointsByIso3.entries)
          AppleScheduleEntry(
              iso3: e.key, pointId: e.value, manual: true, price: 0),
      ]);

  /// IAP: sustituye el calendario completo con las entradas dadas, cada una
  /// con sus fechas (`startDate` y `endDate` pueden ser null). El territorio
  /// base debe tener al menos una entrada. Solo construye la petición.
  static WriteRequest scheduleRequest(
      String iapId, String baseIso3, List<AppleScheduleEntry> entries) {
    if (!entries.any((e) => e.iso3 == baseIso3)) {
      throw ApiException.coded(
          0, CoreText(CoreCode.baseTerritoryMissingPrice, [baseIso3]));
    }
    final refs = <Map<String, dynamic>>[];
    final included = <Map<String, dynamic>>[];
    for (final (i, e) in entries.indexed) {
      final localId = '\${price$i}';
      refs.add({'type': 'inAppPurchasePrices', 'id': localId});
      included.add({
        'type': 'inAppPurchasePrices',
        'id': localId,
        'attributes': {'startDate': e.startDate, 'endDate': e.endDate},
        'relationships': {
          'inAppPurchaseV2': {
            'data': {'type': 'inAppPurchases', 'id': iapId}
          },
          'inAppPurchasePricePoint': {
            'data': {'type': 'inAppPurchasePricePoints', 'id': e.pointId}
          },
        },
      });
    }
    return WriteRequest('POST', '$_host/v1/inAppPurchasePriceSchedules', {
      'data': {
        'type': 'inAppPurchasePriceSchedules',
        'relationships': {
          'inAppPurchase': {
            'data': {'type': 'inAppPurchases', 'id': iapId}
          },
          'baseTerritory': {
            'data': {'type': 'territories', 'id': baseIso3}
          },
          'manualPrices': {'data': refs},
        },
      },
      'included': included,
    });
  }

  /// Precio de la app: sustituye el calendario completo con las entradas
  /// dadas, igual que [scheduleRequest] en los IAP. El territorio sale del
  /// punto de precio, así que las entradas no lo llevan. Solo construye la
  /// petición.
  static WriteRequest appScheduleRequest(
      String appId, String baseIso3, List<AppleScheduleEntry> entries) {
    if (!entries.any((e) => e.iso3 == baseIso3)) {
      throw ApiException.coded(
          0, CoreText(CoreCode.baseTerritoryMissingPrice, [baseIso3]));
    }
    final refs = <Map<String, dynamic>>[];
    final included = <Map<String, dynamic>>[];
    for (final (i, e) in entries.indexed) {
      final localId = '\${price$i}';
      refs.add({'type': 'appPrices', 'id': localId});
      included.add({
        'type': 'appPrices',
        'id': localId,
        'attributes': {'startDate': e.startDate, 'endDate': e.endDate},
        'relationships': {
          'appPricePoint': {
            'data': {'type': 'appPricePoints', 'id': e.pointId}
          },
        },
      });
    }
    return WriteRequest('POST', '$_host/v1/appPriceSchedules', {
      'data': {
        'type': 'appPriceSchedules',
        'relationships': {
          'app': {
            'data': {'type': 'apps', 'id': appId}
          },
          'baseTerritory': {
            'data': {'type': 'territories', 'id': baseIso3}
          },
          'manualPrices': {'data': refs},
        },
      },
      'included': included,
    });
  }

  /// Suscripción: un cambio por territorio. Solo construye la petición.
  static WriteRequest subscriptionPriceRequest(
    String subscriptionId,
    String iso3,
    String pointId, {
    required bool preserveCurrentPrice,
  }) =>
      WriteRequest('POST', '$_host/v1/subscriptionPrices', {
        'data': {
          'type': 'subscriptionPrices',
          'attributes': {
            'startDate': null,
            'preserveCurrentPrice': preserveCurrentPrice
          },
          'relationships': {
            'subscription': {
              'data': {'type': 'subscriptions', 'id': subscriptionId}
            },
            'subscriptionPricePoint': {
              'data': {'type': 'subscriptionPricePoints', 'id': pointId}
            },
            'territory': {
              'data': {'type': 'territories', 'id': iso3}
            },
          },
        },
      });

  // ------------------------------------------------- Escritura de la ficha

  static const _infoAttrs = {'name', 'subtitle', 'privacyPolicyUrl'};
  static const _versionAttrs = {
    'description',
    'keywords',
    'promotionalText',
    'whatsNew',
    'supportUrl',
  };

  static void _checkAttrs(
      Map<String, String> attrs, Set<String> allowed, bool nonEmpty) {
    if (nonEmpty && attrs.isEmpty) {
      throw ArgumentError.value(attrs, 'attrs', 'no puede estar vacío');
    }
    for (final k in attrs.keys) {
      if (!allowed.contains(k)) {
        throw ArgumentError.value(k, 'attrs', 'campo desconocido');
      }
    }
  }

  /// Un id real va codificado en la ruta; un marcador va tal cual para que
  /// Simular lo muestre y se sustituya antes de enviar.
  static String _pathId(String id) =>
      isListingPlaceholder(id) ? id : encodeListingSegment(id);

  /// Crea una versión de la app. [versionString] llega tal cual; el cliente
  /// que llama ya lo ha validado. Solo construye la petición.
  static WriteRequest createVersionRequest(
          String appId, String platform, String versionString) =>
      WriteRequest('POST', '$_host/v1/appStoreVersions', {
        'data': {
          'type': 'appStoreVersions',
          'attributes': {'platform': platform, 'versionString': versionString},
          'relationships': {
            'app': {
              'data': {'type': 'apps', 'id': appId}
            },
          },
        },
      });

  /// Alta de la localización de [locale] en la info de la app.
  static WriteRequest createInfoLocRequest(
      String appInfoId, String locale, Map<String, String> attrs) {
    _checkAttrs(attrs, _infoAttrs, false);
    return WriteRequest('POST', '$_host/v1/appInfoLocalizations', {
      'data': {
        'type': 'appInfoLocalizations',
        'attributes': {'locale': locale, ...attrs},
        'relationships': {
          'appInfo': {
            'data': {'type': 'appInfos', 'id': appInfoId}
          },
        },
      },
    });
  }

  /// Cambia los campos de una localización de info ya existente.
  static WriteRequest patchInfoLocRequest(
      String id, Map<String, String> attrs) {
    _checkAttrs(attrs, _infoAttrs, true);
    return WriteRequest(
        'PATCH', '$_host/v1/appInfoLocalizations/${_pathId(id)}', {
      'data': {
        'type': 'appInfoLocalizations',
        'id': id,
        'attributes': attrs,
      },
    });
  }

  /// Alta de la localización de [locale] en una versión; [versionId] puede
  /// ser [kNewVersionId].
  static WriteRequest createVersionLocRequest(
      String versionId, String locale, Map<String, String> attrs) {
    _checkAttrs(attrs, _versionAttrs, false);
    return WriteRequest('POST', '$_host/v1/appStoreVersionLocalizations', {
      'data': {
        'type': 'appStoreVersionLocalizations',
        'attributes': {'locale': locale, ...attrs},
        'relationships': {
          'appStoreVersion': {
            'data': {'type': 'appStoreVersions', 'id': versionId}
          },
        },
      },
    });
  }

  /// Cambia los campos de una localización de versión; [id] puede ser
  /// [newVersionLocId] (la copia que hace la versión nueva).
  static WriteRequest patchVersionLocRequest(
      String id, Map<String, String> attrs) {
    _checkAttrs(attrs, _versionAttrs, true);
    return WriteRequest(
        'PATCH', '$_host/v1/appStoreVersionLocalizations/${_pathId(id)}', {
      'data': {
        'type': 'appStoreVersionLocalizations',
        'id': id,
        'attributes': attrs,
      },
    });
  }

  // -------------------------------------------- Versiones (fase 2)

  static const _releaseTypes = {'MANUAL', 'AFTER_APPROVAL', 'SCHEDULED'};

  /// Tipo de publicación de una versión ([versionId] puede ser
  /// [kNewVersionId]). Con SCHEDULED hace falta [earliestReleaseDate].
  static WriteRequest releaseTypeRequest(String versionId, String releaseType,
      {DateTime? earliestReleaseDate}) {
    if (!_releaseTypes.contains(releaseType)) {
      throw ArgumentError.value(releaseType, 'releaseType');
    }
    if (releaseType == 'SCHEDULED' && earliestReleaseDate == null) {
      throw ArgumentError.value(null, 'earliestReleaseDate',
          'una publicación programada necesita fecha');
    }
    return WriteRequest(
        'PATCH', '$_host/v1/appStoreVersions/${_pathId(versionId)}', {
      'data': {
        'type': 'appStoreVersions',
        'id': versionId,
        'attributes': {
          'releaseType': releaseType,
          if (releaseType == 'SCHEDULED')
            'earliestReleaseDate': earliestReleaseDate!
                .toUtc()
                .toIso8601String()
                .replaceFirst(RegExp(r'\.\d+Z$'), 'Z'),
        },
      },
    });
  }

  /// Enlaza [buildId] a la versión ([versionId] puede ser [kNewVersionId]).
  static WriteRequest attachBuildRequest(String versionId, String buildId) {
    if (isListingPlaceholder(buildId)) {
      throw ArgumentError.value(buildId, 'buildId');
    }
    return WriteRequest(
        'PATCH',
        '$_host/v1/appStoreVersions/${_pathId(versionId)}/relationships/build',
        {
          'data': {'type': 'builds', 'id': buildId},
        });
  }

  /// Activa el despliegue en 7 días de la versión; empieza al publicarla.
  static WriteRequest enablePhasedReleaseRequest(String versionId) =>
      WriteRequest('POST', '$_host/v1/appStoreVersionPhasedReleases', {
        'data': {
          'type': 'appStoreVersionPhasedReleases',
          'attributes': {'phasedReleaseState': 'INACTIVE'},
          'relationships': {
            'appStoreVersion': {
              'data': {'type': 'appStoreVersions', 'id': versionId}
            },
          },
        },
      });

  /// Quita un despliegue en 7 días que aún no ha empezado.
  static WriteRequest disablePhasedReleaseRequest(String phasedReleaseId) =>
      WriteRequest(
          'DELETE',
          '$_host/v1/appStoreVersionPhasedReleases/'
              '${encodeListingSegment(phasedReleaseId)}',
          const {});

  /// Builds procesadas y sin caducar de ese número y plataforma, la más
  /// reciente primero. Solo lee.
  Future<List<AppleBuildRef>> listBuilds(
      String appId, String versionString, String platform) async {
    final q = {
      'filter[app]': appId,
      'filter[preReleaseVersion.version]': versionString,
      'filter[preReleaseVersion.platform]': platform,
      'filter[processingState]': 'VALID',
      'filter[expired]': 'false',
      'sort': '-uploadedDate',
      'limit': '50',
    };
    final query = q.entries
        .map((e) =>
            '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final r = await _get('/v1/builds?$query');
    return [
      for (final b
          in ((r['data'] as List?) ?? const []).cast<Map<String, dynamic>>())
        AppleBuildRef(
          id: b['id'] as String,
          version: '${_attrs(b)['version'] ?? ''}',
          uploadedDate: _attrs(b)['uploadedDate'] is String
              ? DateTime.tryParse(_attrs(b)['uploadedDate'] as String)?.toUtc()
              : null,
          processingState: _attrs(b)['processingState'] as String?,
        ),
    ];
  }

  // ---------------------------------------- Capturas (fase 5, Asset Library)

  /// Id de la biblioteca de assets de la app (una por app, estable).
  Future<String> assetLibraryId(String appId) async {
    final j = await _get('/v1/apps/${Uri.encodeComponent(appId)}/assetLibrary');
    final id = (j['data'] as Map?)?['id'];
    if (id is! String || id.isEmpty) {
      throw ApiException(0, 'App Store no devolvió la biblioteca de la app.');
    }
    return id;
  }

  /// Grupos de capturas, cabecera y búsqueda de versión (en
  /// `APP_STORE_VERSIONS`) con su límite y sus especificaciones, leídos de
  /// la ref data. Los ids de grupo no son un enum: se leen siempre.
  @override
  Future<List<AppleShotGroup>> readShotGroups() async {
    final j = await _get('/v1/appAssetLibraryRefData');
    final list = (j['data'] as List?) ?? const [];
    if (list.isEmpty) return const [];
    return parseShotGroups(_attrs((list.first as Map).cast<String, dynamic>()));
  }

  /// Interpreta los atributos de `AppAssetLibraryRefDatum`.
  /// [feature] es dónde van: versiones de la app o páginas personalizadas.
  static List<AppleShotGroup> parseShotGroups(Map<String, dynamic> at,
      {String feature = 'APP_STORE_VERSIONS'}) {
    List<Map<String, dynamic>> maps(Object? v) => ((v as List?) ?? const [])
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
    // tipo de colocación → grupo → límite
    final limits = <String, Map<String, int>>{};
    for (final f in maps(at['features'])) {
      if (f['featureId'] != feature) continue;
      for (final p in maps(f['placementPolicies'])) {
        final type = p['placementType'];
        if (!kApplePlacementTypes.contains(type)) continue;
        for (final g in maps(p['groupLimits'])) {
          final max = (g['maxCount'] as num?)?.toInt();
          if (max == null) continue;
          for (final id in (g['groupIds'] as List?) ?? const []) {
            (limits[type as String] ??= {})['$id'] = max;
          }
        }
      }
    }
    final specs = <String, AppleImageSpec>{
      for (final s in maps(at['imageSpecs']))
        if (s['specId'] is String && s['dimensions'] is Map)
          s['specId'] as String: () {
            final d = (s['dimensions'] as Map).cast<String, dynamic>();
            int n(String k) => (d[k] as num?)?.toInt() ?? 0;
            return AppleImageSpec(
              specId: s['specId'] as String,
              minWidth: n('minWidth'),
              maxWidth: n('maxWidth'),
              minHeight: n('minHeight'),
              maxHeight: n('maxHeight'),
              alphaAllowed: s['alphaAllowed'] == true,
              maxFileSize: (s['maxFileSize'] as num?)?.toInt(),
              mimeTypes: [
                for (final m in (s['mimeTypes'] as List?) ?? const []) '$m'
              ],
            );
          }(),
    };
    // tipo de colocación → grupo → especificaciones
    final mappings = <String, Map<String, List<String>>>{};
    for (final t in maps(at['placementTypes'])) {
      final type = t['placementTypeId'];
      if (!kApplePlacementTypes.contains(type)) continue;
      for (final m in maps(t['specMappings'])) {
        final g = m['placementGroupId'];
        if (g is String) {
          (mappings[type as String] ??= {})[g] = [
            for (final x in (m['specs'] as List?) ?? const []) '$x'
          ];
        }
      }
    }
    final groups = maps(at['placementProfileGroups']);
    return [
      for (final type in kApplePlacementTypes)
        for (final g in groups)
          if (g['placementProfileGroupId'] is String &&
              (limits[type] ?? const {})
                  .containsKey(g['placementProfileGroupId']))
            AppleShotGroup(
              id: g['placementProfileGroupId'] as String,
              placementType: type,
              platform: '${g['platform'] ?? ''}',
              displayClass: g['displayClassId'] as String?,
              maxCount: limits[type]![g['placementProfileGroupId']]!,
              specs: [
                for (final id in (mappings[type] ??
                        const {})[g['placementProfileGroupId']] ??
                    const <String>[])
                  if (specs[id] != null) specs[id]!
              ],
            ),
    ];
  }

  /// Capturas colocadas en una localización de versión, en el orden en que
  /// se ven en cada grupo. Solo lee.
  @override
  Future<List<AppleShotPlacement>> readPlacements(String versionLocId,
      {String owner = kVersionLocalization}) async {
    final r = await _getAll('/v1/${owner}s/${Uri.encodeComponent(versionLocId)}'
        '/placements?filter%5BplacementType%5D='
        '${kApplePlacementTypes.join('%2C')}'
        '&sort=placementGroupPosition&include=image&limit=200');
    final images = <String, Map<String, dynamic>>{
      for (final i in r.included)
        if (i['type'] == 'appAssetLibraryImages' && i['id'] is String)
          i['id'] as String: _attrs(i),
    };
    return [
      for (final p in r.data)
        if (kApplePlacementTypes
            .contains(_attrs(p)['placementType'] ?? kAppleScreenshot))
          () {
            final at = _attrs(p);
            final imageId = _relId(p, 'image');
            final img = imageId == null ? null : images[imageId];
            return AppleShotPlacement(
              id: p['id'] as String,
              group: '${at['placementGroup'] ?? ''}',
              imageId: imageId,
              state: at['state'] as String?,
              thumbTemplate:
                  (img?['imageAsset'] as Map?)?['templateUrl'] as String?,
              fileName: img?['fileName'] as String?,
              placementType: '${at['placementType'] ?? kAppleScreenshot}',
            );
          }(),
    ];
  }

  /// Estado de un asset de la biblioteca (para esperar a que se procese).
  Future<AppleLibraryAsset> readLibraryImage(String assetId) async {
    final j =
        await _get('/v1/appAssetLibraryImages/${Uri.encodeComponent(assetId)}');
    final data = (j['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final at = _attrs(data);
    final details = at['stateDetails'];
    return AppleLibraryAsset(
      id: assetId,
      state: '${at['state'] ?? ''}',
      specId: at['specId'] as String?,
      stateDetail: details is List && details.isNotEmpty
          ? '${(details.first as Map?)?['code'] ?? details.first}'
          : null,
    );
  }

  /// Reserva una imagen en la biblioteca: el cuerpo de la respuesta trae su
  /// id y las `uploadOperations`.
  static WriteRequest reserveImageRequest(
          String libraryId, String fileName, int fileSize,
          {String? referenceName,
          String category = 'APP_SCREENSHOTS_AND_PREVIEWS'}) =>
      WriteRequest('POST', '$_host/v1/appAssetLibraryImages', {
        'data': {
          'type': 'appAssetLibraryImages',
          'attributes': {
            'fileName': fileName,
            'fileSize': fileSize,
            'category': category,
            if (referenceName != null) 'referenceName': referenceName,
          },
          'relationships': {
            'assetLibrary': {
              'data': {'type': 'appAssetLibraries', 'id': libraryId}
            },
          },
        },
      });

  /// Confirma la subida (sin checksum).
  static WriteRequest commitImageRequest(String assetId) => WriteRequest(
          'PATCH',
          '$_host/v1/appAssetLibraryImages/${encodeListingSegment(assetId)}', {
        'data': {
          'type': 'appAssetLibraryImages',
          'id': assetId,
          'attributes': {'uploaded': true},
        },
      });

  /// Coloca una imagen como captura de [group] en una localización.
  static WriteRequest createPlacementRequest(
          String versionLocId, String group, String assetId,
          {String placementType = kAppleScreenshot,
          String owner = kVersionLocalization}) =>
      WriteRequest('POST', '$_host/v1/appAssetLibraryPlacements', {
        'data': {
          'type': 'appAssetLibraryPlacements',
          'attributes': {
            'placementType': placementType,
            'placementGroup': group,
          },
          'relationships': {
            'image': {
              'data': {'type': 'appAssetLibraryImages', 'id': assetId}
            },
            owner: {
              'data': {'type': '${owner}s', 'id': versionLocId}
            },
          },
        },
      });

  static WriteRequest deletePlacementRequest(String placementId) =>
      WriteRequest(
          'DELETE',
          '$_host/v1/appAssetLibraryPlacements/'
              '${encodeListingSegment(placementId)}',
          const {});

  /// Orden de las capturas de [group] en una localización.
  static WriteRequest orderPlacementsRequest(
          String versionLocId, String group, List<String> placementIds,
          {String owner = kVersionLocalization}) =>
      WriteRequest(
          'POST', '$_host/v1/appAssetLibraryPlacementOrderingRequests', {
        'data': {
          'type': 'appAssetLibraryPlacementOrderingRequests',
          'attributes': {'placementGroup': group},
          'relationships': {
            'orderedPlacements': {
              'data': [
                for (final id in placementIds)
                  {'type': 'appAssetLibraryPlacements', 'id': id}
              ],
            },
            owner: {
              'data': {'type': '${owner}s', 'id': versionLocId}
            },
          },
        },
      });

  /// Operaciones de subida de la respuesta de una reserva.
  static List<UploadOperation> uploadOperationsOf(Map<String, dynamic> resp) {
    final at =
        _attrs(((resp['data'] as Map?) ?? const {}).cast<String, dynamic>());
    return [
      for (final o
          in ((at['uploadOperations'] as List?) ?? const []).whereType<Map>())
        UploadOperation(
          method: '${o['method'] ?? 'PUT'}',
          url: '${o['url'] ?? ''}',
          offset: (o['offset'] as num?)?.toInt() ?? 0,
          length: (o['length'] as num?)?.toInt() ?? 0,
          headers: {
            for (final h in ((o['requestHeaders'] as List?) ?? const [])
                .whereType<Map>())
              if (h['name'] is String)
                h['name'] as String: '${h['value'] ?? ''}',
          },
        ),
    ];
  }

  /// Sube los bytes a las URL de la reserva. No lleva el token: son URL
  /// firmadas de Apple, y solo se aceptan https de `*.apple.com`.
  Future<void> uploadParts(List<UploadOperation> ops, List<int> bytes) async {
    ensureCanWrite(viewOnly, 'PUT');
    for (final o in ops) {
      final uri = Uri.tryParse(o.url);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.userInfo.isNotEmpty ||
          !(uri.host == 'apple.com' || uri.host.endsWith('.apple.com'))) {
        throw ArgumentError.value(o.url, 'url', 'no es una subida de Apple');
      }
      if (o.offset < 0 || o.length < 0 || o.offset + o.length > bytes.length) {
        throw ArgumentError.value(o.length, 'length', 'fuera del fichero');
      }
      final part = bytes.sublist(o.offset, o.offset + o.length);
      final r = await sendWithRetry(() async {
        final req = http.Request(o.method, uri)
          ..headers.addAll(o.headers)
          ..bodyBytes = part;
        return http.Response.fromStream(await _http.send(req));
      }, method: o.method, wait: _retryDelay, uri: uri);
      if (r.statusCode >= 400) {
        throw ApiException(
            r.statusCode, 'La subida a Apple falló (${r.statusCode}).');
      }
    }
  }

  // ------------------------------------------------------------ Conveniencia

  /// Reúne precios actuales, puntos disponibles y el tipo de cambio de Apple.
  @override
  Future<ProductPricingData> loadPricing(StoreProduct p,
      {ProgressCallback? onProgress}) async {
    final terrCur = await territories();
    final points = await pricePoints(p, onProgress: onProgress);
    final read = await readPrices(p, terrCur);
    final current3 = read.current;
    final base = await baseTerritory(p);

    // Tipo de cambio de Apple: equivalencias del punto de EE. UU. más cercano a 99,99.
    final fx = <String, double>{};
    final us = points['USA'];
    if (us != null && us.isNotEmpty) {
      var ref = us.first;
      for (final pt in us) {
        if ((pt.customerPrice - 99.99).abs() <
            (ref.customerPrice - 99.99).abs()) {
          ref = pt;
        }
      }
      try {
        final eq = await equalizations(p, ref.id);
        eq.forEach((iso3, price) {
          final c = countryByIso3(iso3);
          if (c != null) fx[c.iso2] = price / ref.customerPrice;
        });
        fx['US'] = 1;
      } on ApiException {
        // Sin equivalencias: se usarán los tipos de cambio locales.
      }
    }

    final current = <String, CurrentPrice>{};
    current3.forEach((iso3, cp) {
      final c = countryByIso3(iso3);
      if (c != null) current[c.iso2] = cp;
    });
    final currencies = <String, String>{};
    terrCur.forEach((iso3, cur) {
      final c = countryByIso3(iso3);
      if (c != null) currencies[c.iso2] = cur;
    });
    return ProductPricingData(
      current: current,
      currencies: currencies,
      storeFx: fx,
      applePoints: points,
      appleBaseTerritory: base,
      appleSchedule: read.schedule,
      appleExpiredSchedule: read.expired,
    );
  }

  @override
  void close() => _http.close();
}
