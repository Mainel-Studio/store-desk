import 'dart:convert';
import 'dart:io' show File, FileSystemException, RandomAccessFile;

import 'package:crypto/crypto.dart' show sha256;

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:http/http.dart' as http;

import '../../core/listing_text.dart';
import '../../core/models.dart';
import '../../core/releases.dart';
import '../../core/screenshots.dart';
import '../../core/core_text.dart';
import '../../core/google_offers.dart';
import '../../ports/price_writing.dart';
import '../../ports/catalog_reading.dart';
import '../../ports/store_readers.dart';
import '../../core/api_exception.dart';
import '../../core/view_only.dart';
import '../retry_policy.dart';

/// Cliente mínimo de la Google Play Android Publisher API v3.
/// Más adelante: ediciones (fichas, imágenes, pistas) con el mismo [_req].
///
/// Rutas de pago único según la doc oficial: `oneTimeProducts` en `list` y
/// `get`, `onetimeproducts` en `patch`.
class PlayClient
    implements
        GoogleReleaseReader,
        GoogleListingReader,
        GoogleReportsSource,
        GoogleCatalogSource,
        PriceSender {
  PlayClient(this.creds,
      {http.Client? httpClient,
      Future<void> Function(Duration)? retryDelay,
      this.viewOnly})
      : _http = httpClient ?? http.Client(),
        _retryDelay = retryDelay ?? Future<void>.delayed;

  /// Espera entre reintentos (429, 503...); sustituible en tests.
  final Future<void> Function(Duration) _retryDelay;

  final GoogleCredentials creds;

  /// Modo consulta: mientras sea cierto, no se envía ningún cambio. Leer sí
  /// abre y borra ediciones, que no cambian nada en la tienda.
  final ViewOnlyCheck? viewOnly;
  final http.Client _http;
  static const _base =
      'https://androidpublisher.googleapis.com/androidpublisher/v3/applications';
  static const _scope = 'https://www.googleapis.com/auth/androidpublisher';

  /// Servicio de informes: el único que lista las apps de la cuenta.
  static const _reportingBase =
      'https://playdeveloperreporting.googleapis.com/v1beta1';
  static const _reportingScope =
      'https://www.googleapis.com/auth/playdeveloperreporting';

  /// Google Analytics, con la misma cuenta de servicio y solo de lectura:
  /// de ahí sale la estimación de descargas (spec estimacion-firebase).
  static const _analyticsHosts = {
    'analyticsadmin.googleapis.com',
    'analyticsdata.googleapis.com',
  };
  static const _analyticsScope =
      'https://www.googleapis.com/auth/analytics.readonly';

  /// Un token por permiso: si el servicio de informes no está activado,
  /// el token de publicación sigue funcionando igual.
  final Map<String, ({String token, DateTime exp})> _tokens = {};

  /// Lee el JSON de la cuenta de servicio.
  static GoogleCredentials parseServiceAccount(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    final email = j['client_email'] as String?;
    final key = j['private_key'] as String?;
    if (email == null || key == null) {
      throw CoreFormatException(const CoreText(CoreCode.notServiceAccount));
    }
    return GoogleCredentials(email, key,
        j['token_uri'] as String? ?? 'https://oauth2.googleapis.com/token');
  }

  Future<String> _bearer([String scope = _scope]) async {
    final now = DateTime.now();
    final cached = _tokens[scope];
    if (cached != null && now.isBefore(cached.exp)) return cached.token;
    final iat = now.millisecondsSinceEpoch ~/ 1000;
    final assertion = JWT(
      {
        'iss': creds.clientEmail,
        'scope': scope,
        'aud': creds.tokenUri,
        'iat': iat,
        'exp': iat + 3600
      },
    ).sign(RSAPrivateKey(creds.privateKeyPem),
        algorithm: JWTAlgorithm.RS256, noIssueAt: true);
    final r = await _http.post(Uri.parse(creds.tokenUri), body: {
      'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      'assertion': assertion,
    });
    if (r.statusCode >= 400) {
      throw ApiException.fromGoogle(r.statusCode, r.body);
    }
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final token = j['access_token'] as String;
    final secs = (j['expires_in'] as num?)?.toInt() ?? 3600;
    _tokens[scope] =
        (token: token, exp: now.add(Duration(seconds: secs - 120)));
    return token;
  }

  Future<Map<String, dynamic>> _req(String method, String path,
          {Map<String, dynamic>? body}) =>
      _call(method, Uri.parse('$_base$path'), body);

  /// Envía una petición de precio tal cual.
  @override
  Future<void> sendPrice(
    WriteRequest request, {
    required StoreProduct product,
    required ProductPricingData reviewed,
  }) =>
      send(request);

  /// Envía una petición de escritura construida con [pricesRequest]:
  /// exactamente la que muestra Simular.
  Future<Map<String, dynamic>> send(WriteRequest w,
      {Future<void> Function()? beforeWrite}) async {
    ensureCanWrite(viewOnly, w.method);
    // El token solo viaja a la API de Google Play.
    if (!w.url.startsWith('$_base/')) {
      throw ArgumentError.value(w.url, 'url', 'no es de Google Play');
    }
    final uri = Uri.parse(w.url);
    try {
      return await _call(w.method, uri, w.body, beforeWrite: beforeWrite);
    } catch (e) {
      // Commit que Google no puede enviar a revisión (por ejemplo, tras un
      // rechazo): se repite dejando los cambios pendientes en Play Console.
      // Un error así no invalida la edición.
      if (!uri.path.endsWith(':commit') ||
          uri.queryParameters.containsKey('changesNotSentForReview') ||
          !needsNotSentForReview(e)) {
        rethrow;
      }
      final retry = commitNotSentRequest(w);
      return _call(retry.method, Uri.parse(retry.url), retry.body,
          beforeWrite: beforeWrite);
    }
  }

  /// API de configuración de Play Games: logros y leaderboards.
  static const gamesBase =
      'https://gamesconfiguration.googleapis.com/games/v1configuration';

  /// Una llamada a la API de Play Games. El token es el mismo de siempre
  /// (`androidpublisher`) y solo viaja a [gamesBase].
  Future<Map<String, dynamic>> gamesCall(
      String method, String url, Map<String, dynamic>? body) async {
    ensureCanWrite(viewOnly, method);
    final uri = Uri.tryParse(url);
    if (uri == null || !url.startsWith('$gamesBase/')) {
      throw ArgumentError.value(url, 'url', 'no es de Play Games');
    }
    return _call(method, uri, body);
  }

  Future<Map<String, dynamic>> _call(
      String method, Uri uri, Map<String, dynamic>? body,
      {String scope = _scope, Future<void> Function()? beforeWrite}) async {
    final r =
        await _raw(method, uri, body, scope: scope, beforeWrite: beforeWrite);
    return r.body.isEmpty ? {} : jsonDecode(r.body) as Map<String, dynamic>;
  }

  /// Envía la petición y devuelve la respuesta tal cual (bytes sin tocar).
  /// Todo estado >= 400 es una [ApiException] con el mensaje de Google.
  Future<http.Response> _raw(String method, Uri uri, Map<String, dynamic>? body,
      {String scope = _scope, Future<void> Function()? beforeWrite}) async {
    // Reintentos ante 429/503 (y 5xx o red si no es POST); el commit de una
    // edición solo con 429: ver retry_policy.
    final r = await sendWithRetry(() async {
      if (beforeWrite != null) await beforeWrite();
      final req = http.Request(method, uri)
        ..headers['Authorization'] = 'Bearer ${await _bearer(scope)}'
        ..headers['Content-Type'] = 'application/json';
      if (body != null) req.body = jsonEncode(body);
      return http.Response.fromStream(await _http.send(req));
    },
        method: method,
        commit: uri.path.endsWith(':commit'),
        wait: _retryDelay,
        uri: uri);
    if (r.statusCode >= 400) {
      throw ApiException.fromGoogle(r.statusCode, r.body);
    }
    return r;
  }

  /// Petición a Google Analytics. Su token solo puede leer y solo viaja a
  /// los dos servicios de Analytics.
  Future<Map<String, dynamic>> analyticsCall(
      String method, Uri uri, Map<String, dynamic>? body) {
    if (uri.scheme != 'https' || !_analyticsHosts.contains(uri.host)) {
      throw ArgumentError.value('$uri', 'uri', 'no es de Google Analytics');
    }
    return _call(method, uri, body, scope: _analyticsScope);
  }

  // ------------------------------------------------------------- Utilidades

  static double moneyToDouble(Map m) {
    final units = int.tryParse('${m['units'] ?? 0}') ?? 0;
    final nanos = (m['nanos'] as num?)?.toInt() ?? 0;
    return units + nanos / 1e9;
  }

  static Map<String, dynamic> money(double v, String currency) {
    final mills = (v * 1000).round();
    return {
      'currencyCode': currency,
      'units': '${mills ~/ 1000}',
      'nanos': (mills % 1000) * 1000000
    };
  }

  static String _title(Map<String, dynamic> p) {
    final l = p['listings'];
    if (l is List && l.isNotEmpty) return '${(l.first as Map)['title'] ?? ''}';
    if (l is Map && l.isNotEmpty) {
      final def = p['defaultLanguage'];
      final m = (def != null && l[def] is Map)
          ? l[def] as Map
          : l.values.first as Map;
      return '${m['title'] ?? ''}';
    }
    return '';
  }

  // ---------------------------------------------------------------- Lectura

  /// Comprueba que la clave sirve para obtener un token.
  Future<void> authenticate() async => _bearer();

  /// Apps a las que tiene acceso la cuenta de servicio, de todas las
  /// páginas, ordenadas por nombre. Solo lee.
  Future<List<GoogleApp>> listApps() async {
    final apps = <GoogleApp>[];
    final seen = <String>{};
    String? page;
    do {
      final uri = Uri.parse('$_reportingBase/apps:search').replace(
          queryParameters: {
            'pageSize': '1000',
            if (page != null) 'pageToken': page
          });
      final j = await _call('GET', uri, null, scope: _reportingScope);
      for (final a in ((j['apps'] as List?) ?? const []).cast<Map>()) {
        final pkg = a['packageName'] as String?;
        if (pkg == null || pkg.isEmpty) continue;
        apps.add(GoogleApp(pkg, a['displayName'] as String? ?? ''));
      }
      page = j['nextPageToken'] as String?;
      if (page != null && !seen.add(page)) {
        throw ApiException.coded(
            0, const CoreText(CoreCode.googleRepeatedAppsPage));
      }
    } while (page != null && page.isNotEmpty);
    String sortKey(GoogleApp a) =>
        (a.displayName.isEmpty ? a.packageName : a.displayName).toLowerCase();
    apps.sort((a, b) => sortKey(a).compareTo(sortKey(b)));
    return apps;
  }

  /// URL del icono de la ficha de Google Play, o null si no hay ninguno.
  ///
  /// Abre una edición temporal, lee el idioma por defecto y el icono de esa
  /// ficha, y descarta la edición siempre: nunca se confirma nada.
  Future<String?> appIconUrl(String pkg) async {
    final edit = await _req('POST', '/$pkg/edits', body: const {});
    final editId = edit['id'] as String?;
    if (editId == null) return null;
    try {
      final details = await _req('GET', '/$pkg/edits/$editId/details');
      final lang = details['defaultLanguage'] as String?;
      if (lang == null || lang.isEmpty) return null;
      final images =
          await _req('GET', '/$pkg/edits/$editId/listings/$lang/icon');
      final url = ((images['images'] as List?) ?? const [])
          .whereType<Map>()
          .map((i) => i['url'])
          .whereType<String>()
          .firstOrNull;
      return url != null && url.startsWith('https://') ? url : null;
    } finally {
      try {
        await _req('DELETE', '/$pkg/edits/$editId');
      } catch (_) {
        // Una edición sin confirmar caduca sola; no tapa el resultado.
      }
    }
  }

  /// Lee los textos de la ficha en todos los idiomas.
  ///
  /// Abre una edición, lee `listings` y `details`, y la borra siempre: nunca
  /// se escribe ni se confirma nada y no queda ninguna edición abierta.
  @override
  Future<GoogleListingSnapshot> readListings(String packageName) async {
    final pkg = Uri.encodeComponent(packageName);
    final edit = await _req('POST', '/$pkg/edits', body: const {});
    final editId = edit['id'];
    if (editId is! String || editId.isEmpty) {
      throw ApiException(0, 'Google no devolvió el id de la edición.');
    }
    final editPath = '/$pkg/edits/${Uri.encodeComponent(editId)}';
    GoogleListingSnapshot? snapshot;
    Object? readError;
    StackTrace? readStack;
    try {
      final listings = await _req('GET', '$editPath/listings');
      final details = await _req('GET', '$editPath/details');
      final locales = <String, Map<ListingField, String>>{};
      for (final l
          in ((listings['listings'] as List?) ?? const []).whereType<Map>()) {
        final lang = l['language'];
        if (lang is! String || lang.isEmpty) continue;
        final values = <ListingField, String>{};
        void put(ListingField f, Object? v) {
          if (v is String) values[f] = v;
        }

        put(ListingField.googleTitle, l['title']);
        put(ListingField.googleShortDescription, l['shortDescription']);
        put(ListingField.googleFullDescription, l['fullDescription']);
        locales[lang] = values;
      }
      snapshot = GoogleListingSnapshot(
          defaultLanguage: details['defaultLanguage'] as String?,
          locales: locales);
    } catch (e, st) {
      readError = e;
      readStack = st;
    } finally {
      try {
        await _req('DELETE', editPath);
      } catch (_) {
        // El error de la lectura, si lo hubo, es el que importa.
        if (readError == null) rethrow;
      }
    }
    if (readError != null) Error.throwWithStackTrace(readError, readStack!);
    return snapshot!;
  }

  /// Estado de cada release de la pista `production`; vacía si no hay pista
  /// o no tiene releases. Abre una edición temporal y la borra SIEMPRE
  /// (también si la lectura falla): nunca se confirma nada.
  @override
  Future<List<String>> productionReleaseStatuses(String packageName) async {
    final pkg = Uri.encodeComponent(packageName);
    final edit = await _req('POST', '/$pkg/edits', body: const {});
    final editId = edit['id'];
    if (editId is! String || editId.isEmpty) {
      throw ApiException(0, 'Google no devolvió el id de la edición.');
    }
    final editPath = '/$pkg/edits/${Uri.encodeComponent(editId)}';
    List<String>? statuses;
    Object? readError;
    StackTrace? readStack;
    try {
      try {
        final track = await _req('GET', '$editPath/tracks/production');
        statuses = [
          for (final r
              in ((track['releases'] as List?) ?? const []).whereType<Map>())
            if (r['status'] is String) r['status'] as String
        ];
      } on ApiException catch (e) {
        if (e.status != 404) rethrow;
        statuses = const [];
      }
    } catch (e, st) {
      readError = e;
      readStack = st;
    } finally {
      try {
        await _req('DELETE', editPath);
      } catch (_) {
        // El error de la lectura, si lo hubo, es el que importa.
        if (readError == null) rethrow;
      }
    }
    if (readError != null) Error.throwWithStackTrace(readError, readStack!);
    return statuses!;
  }

  /// Lanzamientos de todas las pistas (spec gestion-de-versiones, fase 1).
  /// Abre una edición temporal, lee `tracks` y la borra SIEMPRE (también si
  /// la lectura falla): nunca se confirma nada.
  @override
  Future<GoogleTracksSnapshot> readTracks(String packageName) async {
    final pkg = Uri.encodeComponent(packageName);
    final edit = await _req('POST', '/$pkg/edits', body: const {});
    final editId = edit['id'];
    if (editId is! String || editId.isEmpty) {
      throw ApiException(0, 'Google no devolvió el id de la edición.');
    }
    final editPath = '/$pkg/edits/${Uri.encodeComponent(editId)}';
    GoogleTracksSnapshot? snapshot;
    Object? readError;
    StackTrace? readStack;
    try {
      final j = await _req('GET', '$editPath/tracks');
      final releases = <GoogleTrackRelease>[];
      final names = <String>[];
      for (final t in ((j['tracks'] as List?) ?? const []).whereType<Map>()) {
        final track = t['track'];
        if (track is! String || track.isEmpty) continue;
        names.add(track);
        releases.addAll(trackReleasesFromJson(track, t));
      }
      // Los AAB subidos solo ayudan a elegir versionCodes al preparar una
      // versión (fase 2): si no se pueden leer, las pistas siguen valiendo.
      var bundles = const <String>[];
      try {
        final b = await _req('GET', '$editPath/bundles');
        bundles = [
          for (final x
              in ((b['bundles'] as List?) ?? const []).whereType<Map>())
            if (x['versionCode'] != null) '${x['versionCode']}'
        ];
      } on ApiException {
        bundles = const [];
      }
      snapshot = GoogleTracksSnapshot(releases,
          bundleVersionCodes: bundles, trackNames: names);
    } catch (e, st) {
      readError = e;
      readStack = st;
    } finally {
      try {
        await _req('DELETE', editPath);
      } catch (_) {
        // El error de la lectura, si lo hubo, es el que importa.
        if (readError == null) rethrow;
      }
    }
    if (readError != null) Error.throwWithStackTrace(readError, readStack!);
    return snapshot!;
  }

  /// Lanzamientos de una pista tal como los da Google (`Track`), con el JSON
  /// original de cada uno en `raw`.
  static List<GoogleTrackRelease> trackReleasesFromJson(
      String track, Map<dynamic, dynamic> t) {
    final out = <GoogleTrackRelease>[];
    for (final r in ((t['releases'] as List?) ?? const []).whereType<Map>()) {
      final status = r['status'];
      if (status is! String) continue;
      out.add(GoogleTrackRelease(
        track: track,
        name: r['name'] as String?,
        versionCodes: [
          for (final c in (r['versionCodes'] as List?) ?? const []) '$c'
        ],
        status: status,
        userFraction: (r['userFraction'] as num?)?.toDouble(),
        releaseNotes: {
          for (final n
              in ((r['releaseNotes'] as List?) ?? const []).whereType<Map>())
            if (n['language'] is String && n['text'] is String)
              n['language'] as String: n['text'] as String,
        },
        raw: r.cast<String, Object?>(),
      ));
    }
    return out;
  }

  /// Lee una pista dentro de una edición ya abierta (al aplicar, para
  /// comprobar que nadie la ha cambiado desde la simulación).
  Future<List<GoogleTrackRelease>> readTrackInEdit(
      String packageName, String editId, String track) async {
    final j = await _req(
        'GET',
        '/${Uri.encodeComponent(packageName)}/edits/'
            '${Uri.encodeComponent(editId)}/tracks/${Uri.encodeComponent(track)}');
    return trackReleasesFromJson(track, j);
  }

  /// Borra una edición sin confirmarla.
  Future<void> deleteEdit(String packageName, String editId) => _req('DELETE',
      '/${Uri.encodeComponent(packageName)}/edits/${Uri.encodeComponent(editId)}');

  // ---------------------------------------------- Capturas (fase 5)

  static GoogleShot _shot(Map m) => GoogleShot(
      id: '${m['id']}',
      url: m['url'] as String?,
      sha256: m['sha256'] as String?);

  String _imagesPath(String pkg, String editId, String lang, String type) =>
      '/${Uri.encodeComponent(pkg)}/edits/${Uri.encodeComponent(editId)}'
      '/listings/${Uri.encodeComponent(lang)}/${Uri.encodeComponent(type)}';

  /// Capturas de la ficha: todos los tipos de [languages]. Abre una edición
  /// temporal y la borra SIEMPRE: nunca se confirma nada.
  Future<GoogleShotsSnapshot> readShots(
          String packageName, List<String> languages) =>
      readShotSlots(packageName, [
        for (final lang in languages)
          for (final type in kGoogleImageTypes) (lang, type)
      ]);

  /// Capturas de las ranuras [slots] (idioma, tipo), una consulta por ranura,
  /// en una sola edición temporal que se borra SIEMPRE. Sin ranuras no se
  /// abre ninguna edición. Las ranuras que no se piden no aparecen en el
  /// resultado (cuentan como «sin leer», no como vacías).
  Future<GoogleShotsSnapshot> readShotSlots(
      String packageName, List<(String, String)> slots) async {
    if (slots.isEmpty) return GoogleShotsSnapshot(const {});
    final pkg = Uri.encodeComponent(packageName);
    final edit = await _req('POST', '/$pkg/edits', body: const {});
    final editId = edit['id'];
    if (editId is! String || editId.isEmpty) {
      throw ApiException(0, 'Google no devolvió el id de la edición.');
    }
    final out = <(String, String), List<GoogleShot>>{};
    Object? readError;
    StackTrace? readStack;
    try {
      for (final (lang, type) in slots) {
        if (out.containsKey((lang, type))) continue;
        out[(lang, type)] =
            await listShotsInEdit(packageName, editId, lang, type);
      }
    } catch (e, st) {
      readError = e;
      readStack = st;
    } finally {
      try {
        await _req('DELETE', '/$pkg/edits/${Uri.encodeComponent(editId)}');
      } catch (_) {
        if (readError == null) rethrow;
      }
    }
    if (readError != null) Error.throwWithStackTrace(readError, readStack!);
    return GoogleShotsSnapshot(out);
  }

  /// Capturas de un idioma y tipo dentro de una edición abierta, en orden.
  Future<List<GoogleShot>> listShotsInEdit(
      String packageName, String editId, String lang, String type) async {
    final j = await _req('GET', _imagesPath(packageName, editId, lang, type));
    return [
      for (final i in ((j['images'] as List?) ?? const []).whereType<Map>())
        _shot(i)
    ];
  }

  /// Borra todas las capturas de un idioma y tipo en la edición.
  static WriteRequest deleteAllShotsRequest(
          String pkg, String editId, String lang, String type) =>
      WriteRequest(
          'DELETE',
          '${_editUrl(pkg, editId)}/listings/${encodeListingSegment(lang)}'
              '/${encodeListingSegment(type)}',
          const {});

  static const _uploadBase =
      'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications';

  /// Sube una captura al final de su tipo (el orden es el de subida).
  Future<GoogleShot> uploadShot(String packageName, String editId, String lang,
      String type, List<int> bytes, String mimeType) async {
    ensureCanWrite(viewOnly, 'POST');
    if (!kGoogleImageTypes.contains(type)) {
      throw ArgumentError.value(type, 'type');
    }
    final uri =
        Uri.parse('$_uploadBase${_imagesPath(packageName, editId, lang, type)}'
            '?uploadType=media');
    final r = await sendWithRetry(() async {
      final req = http.Request('POST', uri)
        ..headers['Authorization'] = 'Bearer ${await _bearer()}'
        ..headers['Content-Type'] = mimeType
        ..bodyBytes = bytes;
      return http.Response.fromStream(await _http.send(req));
    }, method: 'POST', wait: _retryDelay, uri: uri);
    if (r.statusCode >= 400) {
      throw ApiException.fromGoogle(r.statusCode, r.body);
    }
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return _shot((j['image'] as Map?) ?? const {});
  }

  // ------------------------------------------------- App bundles (.aab)

  /// Trozo de cada envío al subir un .aab: múltiplo de 256 KiB, como pide
  /// la subida reanudable de Google.
  static const kBundleChunk = 8 * 1024 * 1024;

  static String _bundlesUploadUrl(String pkg, String editId) =>
      '$_uploadBase/${encodeListingSegment(pkg)}/edits/'
      '${_editSegment(editId)}/bundles?uploadType=resumable';

  /// La subida de [file] tal como se enseña en Simular: describe el archivo,
  /// no lleva sus bytes. La envía [uploadBundle].
  /// https://developers.google.com/android-publisher/api-ref/rest/v3/edits.bundles/upload
  static WriteRequest uploadBundleRequest(
          String pkg, String editId, GoogleBundleFile file) =>
      WriteRequest('POST', _bundlesUploadUrl(pkg, editId), {
        'file': file.fileName,
        'bytes': file.size,
        'sha256': file.sha256,
        'versionCode': file.versionCode,
      });

  /// Sube el .aab de [file] a la edición [editId] por trozos (subida
  /// reanudable: un corte de red sigue donde se quedó) y devuelve el
  /// versionCode que Google le reconoce. Antes comprueba que el archivo es
  /// el mismo que se eligió (tamaño y SHA-256). [onBytes] avisa del avance.
  Future<String> uploadBundle(
      String packageName, String editId, GoogleBundleFile file,
      {void Function(int sent, int total)? onBytes}) async {
    ensureCanWrite(viewOnly, 'POST');
    final f = File(file.path);
    final int size;
    final String? digest;
    try {
      // Con el sandbox de macOS, el permiso de leer un archivo elegido dura
      // lo que dura la app abierta.
      size = await f.length();
      digest = size == file.size
          ? (await sha256.bind(f.openRead()).first).toString()
          : null;
    } on FileSystemException {
      throw ApiException.coded(
          0, CoreText(CoreCode.googleBundleMissing, [file.path]));
    }
    if (digest != file.sha256) {
      throw ApiException.coded(
          0, CoreText(CoreCode.googleBundleChanged, [file.fileName]));
    }
    final start = Uri.parse(_bundlesUploadUrl(packageName, editId));
    final session = await sendWithRetry(() async {
      final req = http.Request('POST', start)
        ..headers['Authorization'] = 'Bearer ${await _bearer()}'
        ..headers['X-Upload-Content-Type'] = 'application/octet-stream'
        ..headers['X-Upload-Content-Length'] = '$size';
      return http.Response.fromStream(await _http.send(req));
    }, method: 'POST', wait: _retryDelay, uri: start);
    if (session.statusCode >= 400) {
      throw ApiException.fromGoogle(session.statusCode, session.body);
    }
    final location = session.headers['location'];
    final target = location == null ? null : Uri.tryParse(location);
    if (target == null || target.host != start.host) {
      throw ApiException(0, 'Google no devolvió dónde subir el .aab.');
    }

    final raf = await f.open();
    try {
      var offset = 0;
      onBytes?.call(0, size);
      while (true) {
        var retrying = false;
        final r = await sendWithRetry(() async {
          if (retrying) {
            // Tras un fallo, se pregunta a Google cuánto recibió.
            final q = await _putUpload(target, 'bytes */$size', const []);
            if (q.statusCode == 200 || q.statusCode == 201) return q;
            if (q.statusCode != 308) return q;
            offset = _uploadedUpTo(q);
          }
          retrying = true;
          final bytes = await _readChunk(raf, offset, size);
          final end = offset + bytes.length - 1;
          return _putUpload(target, 'bytes $offset-$end/$size', bytes);
        }, method: 'PUT', wait: _retryDelay, uri: target);
        if (r.statusCode == 308) {
          offset = _uploadedUpTo(r);
          onBytes?.call(offset, size);
          continue;
        }
        if (r.statusCode >= 400) {
          throw ApiException.fromGoogle(r.statusCode, r.body);
        }
        onBytes?.call(size, size);
        final j = jsonDecode(r.body);
        final code = j is Map ? j['versionCode'] : null;
        if (code == null) {
          throw ApiException(0, 'Google no devolvió el versionCode del .aab.');
        }
        return '$code';
      }
    } finally {
      await raf.close();
    }
  }

  Future<http.Response> _putUpload(
      Uri target, String range, List<int> bytes) async {
    final req = http.Request('PUT', target)
      ..headers['Authorization'] = 'Bearer ${await _bearer()}'
      ..headers['Content-Range'] = range
      ..headers['Content-Type'] = 'application/octet-stream'
      ..bodyBytes = bytes;
    return http.Response.fromStream(await _http.send(req));
  }

  /// Primer byte que Google aún no tiene, según la cabecera `Range` de un
  /// 308 («bytes=0-1234»). Sin cabecera, no tiene ninguno.
  static int _uploadedUpTo(http.Response r) {
    final m = RegExp(r'bytes=0-(\d+)').firstMatch(r.headers['range'] ?? '');
    return m == null ? 0 : int.parse(m.group(1)!) + 1;
  }

  static Future<List<int>> _readChunk(
      RandomAccessFile raf, int offset, int size) async {
    await raf.setPosition(offset);
    final n = (size - offset).clamp(0, kBundleChunk);
    return raf.read(n);
  }

  // ---------------------------------------------------- Informes (storage)

  static const _storageHost = 'storage.googleapis.com';
  static const _storageScope =
      'https://www.googleapis.com/auth/devstorage.read_only';
  static final _bucketPattern = RegExp(r'^pubsite_prod_[A-Za-z0-9_]+$');

  static void _checkBucket(String bucket) {
    if (!_bucketPattern.hasMatch(bucket)) {
      throw ApiException(0,
          'El bucket de informes no es válido: debe ser pubsite_prod_ seguido de letras, números o guiones bajos.');
    }
  }

  /// El token de storage solo viaja a storage.googleapis.com.
  Future<http.Response> _storageGet(Uri uri) {
    if (uri.scheme != 'https' || uri.host != _storageHost) {
      throw ArgumentError.value(uri, 'uri', 'no es de Google Cloud Storage');
    }
    return _raw('GET', uri, null, scope: _storageScope);
  }

  /// Nombres de los objetos del bucket de informes de Play Console que
  /// empiezan por [prefix], de todas las páginas. Solo lee.
  @override
  Future<List<String>> listReports(String bucket, String prefix) async {
    _checkBucket(bucket);
    final names = <String>[];
    final seen = <String>{};
    String? page;
    do {
      final uri = Uri.parse('https://$_storageHost/storage/v1/b/$bucket/o')
          .replace(queryParameters: {
        'prefix': prefix,
        if (page != null) 'pageToken': page
      });
      final r = await _storageGet(uri);
      final j = r.body.isEmpty
          ? const <String, dynamic>{}
          : jsonDecode(r.body) as Map<String, dynamic>;
      for (final o in ((j['items'] as List?) ?? const []).whereType<Map>()) {
        final name = o['name'];
        if (name is String && name.isNotEmpty) names.add(name);
      }
      page = j['nextPageToken'] as String?;
      if (page != null && page.isNotEmpty && !seen.add(page)) {
        throw ApiException(0, 'Google repitió la página de informes.');
      }
    } while (page != null && page.isNotEmpty);
    return names;
  }

  /// Bytes del informe [object], tal como están en el bucket (sin decodificar).
  @override
  Future<List<int>> downloadReport(String bucket, String object) async {
    _checkBucket(bucket);
    // Vacío, «.» y «..» no son informes: apuntarían a otra ruta del bucket.
    if (object.isEmpty || object == '.' || object == '..') {
      throw ApiException(0, 'El nombre del informe no es válido.');
    }
    final uri = Uri.parse(
        'https://$_storageHost/storage/v1/b/$bucket/o/${Uri.encodeComponent(object)}?alt=media');
    return (await _storageGet(uri)).bodyBytes;
  }

  /// Comprueba que la cuenta tiene acceso a la app.
  Future<void> ping(String pkg) async =>
      _req('GET', '/$pkg/subscriptions?pageSize=1');

  @override
  Future<List<StoreProduct>> listOneTime(String pkg) async {
    try {
      final out = <StoreProduct>[];
      String? token;
      do {
        final j = await _req('GET',
            '/$pkg/oneTimeProducts?pageSize=1000${token == null ? '' : '&pageToken=${Uri.encodeQueryComponent(token)}'}');
        for (final p in ((j['oneTimeProducts'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()) {
          for (final o in ((p['purchaseOptions'] as List?) ?? const [])
              .cast<Map<String, dynamic>>()) {
            out.add(StoreProduct(
              store: Store.google,
              kind: ProductKind.iap,
              id: p['productId'] as String,
              productId: p['productId'] as String,
              name: _title(p),
              state: '${o['state'] ?? ''}',
              googleSubId: o['purchaseOptionId'] as String?,
              googleSource: 'onetime',
            ));
          }
        }
        token = j['nextPageToken'] as String?;
      } while (token != null && token.isNotEmpty);
      return out;
    } on ApiException catch (e) {
      // Solo «no disponible para esta app»; 401, 429 y 5xx se muestran.
      if (e.status != 403 && e.status != 404) rethrow;
      try {
        return await _listLegacy(pkg);
      } on ApiException catch (legacy) {
        // El error que importa es el del API nuevo; el antiguo suele decir
        // solo «migra al API nuevo» y taparía la causa real.
        throw ApiException.coded(
            e.status, CoreText(CoreCode.googleLegacyApiFailed, [e, legacy]));
      }
    }
  }

  Future<List<StoreProduct>> _listLegacy(String pkg) async {
    final out = <StoreProduct>[];
    String? token;
    do {
      final j = await _req('GET',
          '/$pkg/inappproducts?maxResults=1000${token == null ? '' : '&token=${Uri.encodeQueryComponent(token)}'}');
      for (final p in ((j['inappproduct'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()) {
        if (p['purchaseType'] == 'subscription') continue;
        out.add(StoreProduct(
          store: Store.google,
          kind: ProductKind.iap,
          id: p['sku'] as String,
          productId: p['sku'] as String,
          name: _title(p),
          state: '${p['status'] ?? ''}',
          googleSource: 'legacy',
        ));
      }
      token = (j['tokenPagination'] as Map?)?['nextPageToken'] as String?;
    } while (token != null && token.isNotEmpty);
    return out;
  }

  @override
  Future<List<StoreProduct>> listSubscriptions(String pkg) async {
    final out = <StoreProduct>[];
    String? token;
    do {
      final j = await _req('GET',
          '/$pkg/subscriptions?pageSize=1000${token == null ? '' : '&pageToken=${Uri.encodeQueryComponent(token)}'}');
      for (final s in ((j['subscriptions'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()) {
        for (final b in ((s['basePlans'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()) {
          final period = (b['autoRenewingBasePlanType']
                  as Map?)?['billingPeriodDuration'] ??
              (b['prepaidBasePlanType'] as Map?)?['billingPeriodDuration'];
          out.add(StoreProduct(
            store: Store.google,
            kind: ProductKind.subscription,
            id: s['productId'] as String,
            productId: s['productId'] as String,
            name: _title(s),
            state: '${b['state'] ?? ''}',
            googleSubId: b['basePlanId'] as String?,
            period: period as String?,
          ));
        }
      }
      token = j['nextPageToken'] as String?;
    } while (token != null && token.isNotEmpty);
    return out;
  }

  Future<Map<String, dynamic>> getRaw(String pkg, StoreProduct p) async {
    if (p.kind == ProductKind.subscription) {
      return _req('GET', '/$pkg/subscriptions/${Uri.encodeComponent(p.id)}');
    }
    if (p.googleSource == 'legacy') {
      return _req('GET', '/$pkg/inappproducts/${Uri.encodeComponent(p.id)}');
    }
    return _req('GET', '/$pkg/oneTimeProducts/${Uri.encodeComponent(p.id)}');
  }

  /// Precios actuales (ISO2 -> precio) leídos del objeto del producto.
  static Map<String, CurrentPrice> currentFromRaw(
      StoreProduct p, Map<String, dynamic> raw) {
    final out = <String, CurrentPrice>{};
    if (p.googleSource == 'legacy' && p.kind == ProductKind.iap) {
      final prices = (raw['prices'] as Map?) ?? const {};
      prices.forEach((region, v) {
        final m = v as Map;
        final micros = int.tryParse('${m['priceMicros']}') ?? 0;
        out[region as String] = CurrentPrice(micros / 1e6, '${m['currency']}');
      });
      return out;
    }
    for (final c in _regionalConfigs(p, raw)) {
      final price = c['price'] as Map?;
      if (price == null) continue;
      out[c['regionCode'] as String] =
          CurrentPrice(moneyToDouble(price), '${price['currencyCode']}');
    }
    return out;
  }

  static List<Map<String, dynamic>> _regionalConfigs(
      StoreProduct p, Map<String, dynamic> raw) {
    if (p.kind == ProductKind.subscription) {
      for (final b in ((raw['basePlans'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()) {
        if (b['basePlanId'] == p.googleSubId) {
          return ((b['regionalConfigs'] as List?) ?? const [])
              .cast<Map<String, dynamic>>();
        }
      }
      return const [];
    }
    for (final o in ((raw['purchaseOptions'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()) {
      if (o['purchaseOptionId'] == p.googleSubId) {
        return ((o['regionalPricingAndAvailabilityConfigs'] as List?) ??
                const [])
            .cast<Map<String, dynamic>>();
      }
    }
    return const [];
  }

  /// Conversión de Google desde un precio en USD: ISO2 -> (moneda, precio), y
  /// la versión de regiones que Google usó (`regionVersion.version`).
  Future<({Map<String, (String, double)> prices, String? regionsVersion})>
      convertFromUsd(String pkg, double usd) async {
    final j = await _req('POST', '/$pkg/pricing:convertRegionPrices',
        body: {'price': money(usd, 'USD')});
    final out = <String, (String, double)>{};
    final conv = (j['convertedRegionPrices'] as Map?) ?? const {};
    conv.forEach((region, v) {
      final price = (v as Map)['price'] as Map?;
      if (price != null) {
        out[region as String] =
            ('${price['currencyCode']}', moneyToDouble(price));
      }
    });
    final rv = (j['regionVersion'] as Map?)?['version'] as String?;
    return (prices: out, regionsVersion: rv == null || rv.isEmpty ? null : rv);
  }

  @override
  Future<ProductPricingData> loadPricing(String pkg, StoreProduct p) async {
    final raw = await getRaw(pkg, p);
    final current = currentFromRaw(p, raw);
    final fx = <String, double>{};
    final currencies = <String, String>{};
    String? regionsVersion;
    try {
      final conv = await convertFromUsd(pkg, 100);
      regionsVersion = conv.regionsVersion;
      conv.prices.forEach((iso2, v) {
        currencies[iso2] = v.$1;
        fx[iso2] = v.$2 / 100;
      });
    } on ApiException {
      // Sin conversión: se usarán los tipos de cambio locales.
    }
    current.forEach((iso2, cp) => currencies[iso2] = cp.currency);
    return ProductPricingData(
        current: current,
        currencies: currencies,
        storeFx: fx,
        googleRaw: raw,
        googleRegionsVersion: regionsVersion);
  }

  // -------------------------------------------------------------- Escritura

  /// Construye el PATCH con los nuevos precios (ISO2 -> importe en la moneda
  /// de la región). Solo modifica regiones que el producto ya tiene
  /// configuradas; [applied] dice cuáles. Si ninguna lo está, no hay petición.
  static ({WriteRequest? request, List<String> applied}) pricesRequest({
    required String pkg,
    required StoreProduct p,
    required Map<String, dynamic> raw,
    required Map<String, double> prices,
    required String regionsVersion,
  }) {
    final body =
        jsonDecode(jsonEncode(raw)) as Map<String, dynamic>; // copia profunda
    final applied = <String>[];
    final id = Uri.encodeComponent(p.id);

    if (p.googleSource == 'legacy' && p.kind == ProductKind.iap) {
      final map = ((body['prices'] as Map?) ?? {}).cast<String, dynamic>();
      prices.forEach((region, v) {
        final m = map[region];
        if (m is Map) {
          m['priceMicros'] = '${(v * 1e6).round()}';
          applied.add(region);
        }
      });
      body['prices'] = map;
      if (applied.isEmpty) return (request: null, applied: applied);
      return (
        request: WriteRequest(
            'PATCH',
            '$_base/$pkg/inappproducts/$id?autoConvertMissingPrices=false',
            body),
        applied: applied
      );
    }

    for (final c in _regionalConfigs(p, body)) {
      final region = c['regionCode'] as String;
      final v = prices[region];
      final price = c['price'] as Map?;
      if (v == null || price == null) continue;
      c['price'] = money(v, '${price['currencyCode']}');
      applied.add(region);
    }
    if (applied.isEmpty) return (request: null, applied: applied);
    final rv = Uri.encodeQueryComponent(regionsVersion);
    final url = p.kind == ProductKind.subscription
        ? '$_base/$pkg/subscriptions/$id?updateMask=basePlans&regionsVersion.version=$rv'
        : '$_base/$pkg/onetimeproducts/$id?updateMask=purchaseOptions&regionsVersion.version=$rv';
    return (request: WriteRequest('PATCH', url, body), applied: applied);
  }

  // ------------------------------------------------- Escritura de fichas

  static final _googleListingKeys = {
    for (final f in ListingField.forStore(Store.google)) f.apiKey
  };

  /// Id de edición en una URL: el marcador va tal cual (Simular lo muestra y
  /// se sustituye al aplicar); un id real se codifica.
  static String _editSegment(String editId) =>
      editId == kGoogleEditId ? editId : encodeListingSegment(editId);

  static String _editUrl(String pkg, String editId) =>
      '$_base/${encodeListingSegment(pkg)}/edits/${_editSegment(editId)}';

  static void _checkListingAttrs(Map<String, String> attrs) {
    final bad = attrs.keys.where((k) => !_googleListingKeys.contains(k));
    if (bad.isNotEmpty) {
      throw ArgumentError.value(
          attrs, 'attrs', 'campos que no son de la ficha de Google: $bad');
    }
  }

  /// Abre una edición.
  static WriteRequest insertEditRequest(String pkg) =>
      WriteRequest('POST', '$_base/${encodeListingSegment(pkg)}/edits', {});

  /// Cambia solo los campos de [attrs] de un idioma que ya existe.
  static WriteRequest patchListingRequest(
      String pkg, String editId, String language, Map<String, String> attrs) {
    if (attrs.isEmpty) {
      throw ArgumentError.value(attrs, 'attrs', 'no hay nada que cambiar');
    }
    _checkListingAttrs(attrs);
    return WriteRequest(
        'PATCH',
        '${_editUrl(pkg, editId)}/listings/${encodeListingSegment(language)}',
        {...attrs, 'language': language});
  }

  /// Crea un idioma nuevo: Google exige los tres textos.
  static WriteRequest putListingRequest(String pkg, String editId,
      String language, Map<String, String> fullListing) {
    _checkListingAttrs(fullListing);
    final missing = _googleListingKeys.where((k) => fullListing[k] == null);
    if (missing.isNotEmpty) {
      throw ArgumentError.value(
          fullListing, 'fullListing', 'faltan campos: $missing');
    }
    return WriteRequest(
        'PUT',
        '${_editUrl(pkg, editId)}/listings/${encodeListingSegment(language)}',
        {...fullListing, 'language': language});
  }

  static WriteRequest validateRequest(String pkg, String editId) =>
      WriteRequest('POST', '${_editUrl(pkg, editId)}:validate', {});

  /// Confirma la edición. Google envía los cambios a revisión; con la
  /// publicación gestionada activada no se publican hasta que se pulsa
  /// «Publicar» en Play Console. Nunca pisa cambios que ya están en revisión.
  /// (Manel, 2026-12-11: Google no deja guardarlos sin enviar en sus apps.)
  /// https://developers.google.com/android-publisher/api-ref/rest/v3/edits/commit
  static WriteRequest commitRequest(String pkg, String editId) => WriteRequest(
      'POST',
      '${_editUrl(pkg, editId)}:commit'
          '?changesInReviewBehavior=ERROR_IF_IN_REVIEW',
      {});

  /// El mismo commit con `changesNotSentForReview=true`: solo para cuando
  /// Google no deja enviar a revisión (por ejemplo, tras un rechazo). Los
  /// cambios quedan pendientes de enviar desde Play Console.
  static WriteRequest commitNotSentRequest(WriteRequest commit) => WriteRequest(
      commit.method, '${commit.url}&changesNotSentForReview=true', commit.body);

  /// Google pide `changesNotSentForReview=true` para esta edición.
  static bool needsNotSentForReview(Object e) =>
      e is ApiException &&
      e.status == 400 &&
      e.message.contains('changesNotSentForReview') &&
      e.message.contains('to true');

  // ------------------------------------------- Escritura de lanzamientos

  /// Sustituye los lanzamientos de [track] por [releases] (JSON de Google).
  /// En una escritura, `releases` son «los cambios deseados»: quien llame
  /// debe incluir los que no quiere tocar tal como se leyeron.
  static WriteRequest updateTrackRequest(String pkg, String editId,
      String track, List<Map<String, Object?>> releases) {
    if (track.isEmpty) throw ArgumentError.value(track, 'track');
    return WriteRequest(
        'PUT',
        '${_editUrl(pkg, editId)}/tracks/${encodeListingSegment(track)}',
        {'track': track, 'releases': releases});
  }

  // --------------------------------------------------------------- Ofertas

  /// Ofertas con `discountedOffer` de una opción de compra. Los productos
  /// legacy y las suscripciones no tienen este API: devuelve [] sin llamar.
  @override
  Future<List<GoogleOffer>> listOffers(String pkg, StoreProduct p) async {
    if (p.googleSource == 'legacy' || p.kind == ProductKind.subscription) {
      return const [];
    }
    final path = '/$pkg/oneTimeProducts/${Uri.encodeComponent(p.id)}'
        '/purchaseOptions/${Uri.encodeComponent(p.googleSubId ?? '-')}/offers';
    final out = <GoogleOffer>[];
    String? token;
    final seenTokens = <String>{};
    do {
      final j = await _req('GET',
          '$path?pageSize=1000${token == null ? '' : '&pageToken=${Uri.encodeQueryComponent(token)}'}');
      for (final o in _list(j, 'oneTimeProductOffers')) {
        final m = _map(o, 'oneTimeProductOffers[]');
        final d = m['discountedOffer'];
        final dm = d == null ? null : _map(d, 'discountedOffer');
        final rel = <String, double>{};
        final abs = <String>{};
        for (final c in dm == null
            ? const []
            : _list(m, 'regionalPricingAndAvailabilityConfigs')) {
          final cm = _map(c, 'regionalPricingAndAvailabilityConfigs[]');
          final region = _str(cm, 'regionCode', required: true)!;
          final r = cm['relativeDiscount'];
          if (r != null && r is! num) _bad('relativeDiscount');
          if (r is num) rel[region] = r.toDouble();
          if (cm['absoluteDiscount'] != null) abs.add(region);
        }
        out.add(GoogleOffer(
          productId: _str(m, 'productId') ?? p.id,
          purchaseOptionId: _str(m, 'purchaseOptionId') ?? p.googleSubId ?? '',
          offerId: _str(m, 'offerId', required: true)!,
          state: _str(m, 'state') ?? '',
          isDiscount: dm != null,
          startTime: dm == null ? null : _str(dm, 'startTime'),
          endTime: dm == null ? null : _str(dm, 'endTime'),
          relativeByRegion: rel,
          absoluteRegions: abs,
        ));
      }
      token = _str(j, 'nextPageToken');
      if (token != null && token.isNotEmpty && !seenTokens.add(token)) {
        _badText(const CoreText(CoreCode.googleOffersRepeatedToken));
      }
    } while (token != null && token.isNotEmpty);
    return out;
  }

  // Lectura estricta de la respuesta: un campo con otro tipo es un error
  // visible (ApiException), nunca un TypeError ni un descarte silencioso.
  static Never _bad(String field) =>
      _badText(CoreText(CoreCode.googleOffersUnexpected, [field]));

  static Never _badText(CoreText text) => throw ApiException.coded(0, text);

  static Map<String, dynamic> _map(Object? v, String field) =>
      v is Map<String, dynamic> ? v : _bad(field);

  static List<Object?> _list(Map<String, dynamic> m, String field) {
    final v = m[field];
    if (v == null) return const [];
    return v is List ? v.cast<Object?>() : _bad(field);
  }

  static String? _str(Map<String, dynamic> m, String field,
      {bool required = false}) {
    final v = m[field];
    if (v == null) {
      return required
          ? _badText(CoreText(CoreCode.googleOffersMissingField, [field]))
          : null;
    }
    if (v is! String || (required && v.isEmpty)) _bad(field);
    return v;
  }

  static final _offerIdRe = RegExp(r'^[a-z0-9][a-z0-9-]{0,62}$');
  static final _storeDeskIdRe =
      RegExp(r'^sd-(\d{8})-([1-9]|[1-9]\d)(-([2-9]|[1-9]\d))?$');
  static final _timeRe = RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$');

  static void _checkOfferId(String offerId) {
    if (!_offerIdRe.hasMatch(offerId)) {
      throw ArgumentError.value(offerId, 'offerId',
          'solo minúsculas, dígitos y guiones; empieza por letra o dígito; máx. 63');
    }
  }

  /// Store Desk solo crea y activa ofertas con sus propios ids.
  static void _checkOwnOfferId(String offerId) {
    _checkOfferId(offerId);
    final m = _storeDeskIdRe.firstMatch(offerId);
    if (m == null || !_realDate(m.group(1)!)) {
      throw ArgumentError.value(
          offerId, 'offerId', 'no es un id de Store Desk (sd-aaaammdd-pct)');
    }
  }

  static bool _realDate(String yyyymmdd) {
    final y = int.parse(yyyymmdd.substring(0, 4));
    final mo = int.parse(yyyymmdd.substring(4, 6));
    final d = int.parse(yyyymmdd.substring(6, 8));
    final t = DateTime.utc(y, mo, d);
    return t.year == y && t.month == mo && t.day == d;
  }

  static bool _realInstant(String t) {
    try {
      final d = DateTime.parse(t);
      return d.isUtc && d.toIso8601String().replaceFirst('.000Z', 'Z') == t;
    } on FormatException {
      return false;
    }
  }

  static String _offersPath(String pkg, String productId, String optionId) =>
      '$_base/$pkg/oneTimeProducts/${Uri.encodeComponent(productId)}'
      '/purchaseOptions/${Uri.encodeComponent(optionId)}/offers';

  /// Crea o actualiza una oferta (`batchUpdate` con `allowMissing`). Una oferta
  /// nueva queda en DRAFT: hay que enviar después [activateRequest].
  static WriteRequest offerUpsertRequest({
    required String pkg,
    required String productId,
    required String purchaseOptionId,
    required String offerId,
    required String startTime,
    required String endTime,
    required List<GoogleOfferRegion> regions,
    required String regionsVersion,
    required Iterable<String> existingIds,
  }) {
    _checkOwnOfferId(offerId);
    if (existingIds.contains(offerId)) {
      throw ArgumentError.value(offerId, 'offerId',
          'ya existe: Store Desk solo crea, no sobrescribe');
    }
    for (final (name, t) in [('startTime', startTime), ('endTime', endTime)]) {
      if (!_timeRe.hasMatch(t) || !_realInstant(t)) {
        throw ArgumentError.value(t, name, 'formato aaaa-mm-ddThh:mm:ssZ');
      }
    }
    // Mismo formato y zona: la comparación de texto es la cronológica.
    if (endTime.compareTo(startTime) <= 0) {
      throw ArgumentError.value(
          endTime, 'endTime', 'debe ser posterior al inicio');
    }
    if (regions.isEmpty) {
      throw ArgumentError.value(regions, 'regions', 'no puede estar vacío');
    }
    final seen = <String>{};
    final configs = <Map<String, dynamic>>[];
    for (final r in regions) {
      if (!seen.add(r.regionCode)) {
        throw ArgumentError.value(r.regionCode, 'regions', 'región duplicada');
      }
      final rel = r.relativeDiscount;
      final abs = r.absoluteDiscount;
      if ((rel == null) == (abs == null)) {
        throw ArgumentError.value(r.regionCode, 'regions',
            'exactamente un descuento: relativo o absoluto');
      }
      final cfg = <String, dynamic>{
        'regionCode': r.regionCode,
        'availability': 'AVAILABLE',
      };
      if (rel != null) {
        if (!(rel > 0 && rel < 1)) {
          throw ArgumentError.value(
              rel, 'relativeDiscount', 'debe estar en (0, 1)');
        }
        cfg['relativeDiscount'] = rel;
      } else {
        final cur = r.currency;
        if (!abs!.isFinite ||
            abs <= 0 ||
            abs >= 1e9 ||
            (abs * 1000).round() == 0 ||
            cur == null ||
            cur.isEmpty) {
          throw ArgumentError.value(
              abs, 'absoluteDiscount', 'debe ser mayor que 0 y llevar moneda');
        }
        cfg['absoluteDiscount'] = money(abs, cur);
      }
      configs.add(cfg);
    }
    return WriteRequest('POST',
        '${_offersPath(pkg, productId, purchaseOptionId)}:batchUpdate', {
      'requests': [
        {
          'oneTimeProductOffer': {
            'packageName': pkg,
            'productId': productId,
            'purchaseOptionId': purchaseOptionId,
            'offerId': offerId,
            'discountedOffer': {'startTime': startTime, 'endTime': endTime},
            'regionalPricingAndAvailabilityConfigs': configs,
          },
          'updateMask': 'discountedOffer,regionalPricingAndAvailabilityConfigs',
          'regionsVersion': {'version': regionsVersion},
          'allowMissing': true,
        }
      ]
    });
  }

  static WriteRequest _offerAction(String action, String pkg, String productId,
      String purchaseOptionId, String offerId) {
    // Retirar acepta cualquier id válido (adopta ofertas de la consola).
    action == 'activate' ? _checkOwnOfferId(offerId) : _checkOfferId(offerId);
    return WriteRequest(
        'POST',
        '${_offersPath(pkg, productId, purchaseOptionId)}/${Uri.encodeComponent(offerId)}:$action',
        const {});
  }

  static WriteRequest activateRequest({
    required String pkg,
    required String productId,
    required String purchaseOptionId,
    required String offerId,
  }) =>
      _offerAction('activate', pkg, productId, purchaseOptionId, offerId);

  static WriteRequest deactivateRequest({
    required String pkg,
    required String productId,
    required String purchaseOptionId,
    required String offerId,
  }) =>
      _offerAction('deactivate', pkg, productId, purchaseOptionId, offerId);

  /// `sd-aaaammdd-pct`; si ya existe, `-2`, `-3`... hasta `-99`. Nunca
  /// reutiliza un id de [existingIds].
  static String discountOfferId(DateTime startDayUtcDate, int percent,
      {required Iterable<String> existingIds}) {
    if (percent < 1 || percent > 99) {
      throw ArgumentError.value(percent, 'percent', 'debe estar entre 1 y 99');
    }
    String two(int n) => n.toString().padLeft(2, '0');
    final d = startDayUtcDate;
    final base =
        'sd-${d.year.toString().padLeft(4, '0')}${two(d.month)}${two(d.day)}-$percent';
    final taken = existingIds.toSet();
    if (!taken.contains(base)) return base;
    for (var n = 2; n <= 99; n++) {
      if (!taken.contains('$base-$n')) return '$base-$n';
    }
    throw ArgumentError.value(base, 'existingIds', 'sin sufijos libres');
  }

  @override
  void close() => _http.close();
}
