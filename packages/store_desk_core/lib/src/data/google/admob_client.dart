// Cliente de la API de AdMob (spec ingresos-admob). Solo lee: las apps de la
// cuenta y las ganancias estimadas por app y día.
//
// AdMob no admite cuentas de servicio: la credencial es la de un usuario
// (cliente OAuth + refresh token), que se guarda en el llavero.

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/ad_history.dart';
import '../../core/core_text.dart';
import '../api_exception.dart';

class AdMobCredentials {
  const AdMobCredentials({
    required this.clientId,
    required this.clientSecret,
    required this.refreshToken,
    required this.publisherId,
  });

  final String clientId;
  final String clientSecret;
  final String refreshToken;

  /// `pub-…`, la cuenta de AdMob.
  final String publisherId;

  Map<String, String> toJson() => {
        'clientId': clientId,
        'clientSecret': clientSecret,
        'refreshToken': refreshToken,
        'publisherId': publisherId,
      };

  /// Lee la credencial guardada. Lanza [FormatException] si falta algo.
  static AdMobCredentials parse(String json) {
    final j = jsonDecode(json);
    String field(String name) {
      final v = j is Map ? j[name] : null;
      if (v is! String || v.isEmpty) {
        throw FormatException('AdMob credential: missing $name');
      }
      return v;
    }

    return AdMobCredentials(
      clientId: field('clientId'),
      clientSecret: field('clientSecret'),
      refreshToken: field('refreshToken'),
      publisherId: field('publisherId'),
    );
  }
}

/// Una fila del informe: lo que ganó una app un día, en una moneda.
typedef AdEarningRow = ({
  String appId,
  String? appName,
  DateTime day,
  String currency,
  double amount,
});

/// Lo que el refresco necesita de AdMob (lo implementa [AdMobClient]).
abstract interface class AdMobSource {
  Future<Map<String, AdApp>> listApps();
  Future<List<AdEarningRow>> networkReport(DateTime from, DateTime through);
}

class AdMobClient implements AdMobSource {
  AdMobClient(this.creds, {http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final AdMobCredentials creds;
  final http.Client _http;

  static const _base = 'https://admob.googleapis.com/v1';
  static const _tokenUri = 'https://oauth2.googleapis.com/token';

  ({String token, DateTime exp})? _token;

  Future<String> _bearer() async {
    final now = DateTime.now();
    final cached = _token;
    if (cached != null && now.isBefore(cached.exp)) return cached.token;
    final r = await _http.post(Uri.parse(_tokenUri), body: {
      'grant_type': 'refresh_token',
      'client_id': creds.clientId,
      'client_secret': creds.clientSecret,
      'refresh_token': creds.refreshToken,
    });
    if (r.statusCode >= 400) {
      if (r.body.contains('invalid_grant')) {
        throw ApiException.coded(
            r.statusCode, const CoreText(CoreCode.adMobRelink));
      }
      throw ApiException.fromGoogle(r.statusCode, r.body);
    }
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final secs = (j['expires_in'] as num?)?.toInt() ?? 3600;
    final token = j['access_token'] as String;
    _token = (token: token, exp: now.add(Duration(seconds: secs - 120)));
    return token;
  }

  Future<String> _send(String method, Uri uri, [Object? body]) async {
    for (var attempt = 0;; attempt++) {
      final req = http.Request(method, uri)
        ..headers['Authorization'] = 'Bearer ${await _bearer()}'
        ..headers['Content-Type'] = 'application/json';
      if (body != null) req.body = jsonEncode(body);
      final r = await http.Response.fromStream(await _http.send(req));
      if (r.statusCode == 429 && attempt < 3) {
        await Future.delayed(Duration(seconds: 5 * (attempt + 1)));
        continue;
      }
      if (r.statusCode >= 400) {
        throw ApiException.fromGoogle(r.statusCode, r.body);
      }
      return r.body;
    }
  }

  /// Comprueba que la credencial sirve para obtener un token.
  Future<void> authenticate() async => _bearer();

  /// Las apps de la cuenta, de todas las páginas, por id de AdMob. Sin
  /// ganancias: solo nombre, plataforma e id de tienda.
  @override
  Future<Map<String, AdApp>> listApps() async {
    final out = <String, AdApp>{};
    String? page;
    final seen = <String>{};
    do {
      final uri = Uri.parse('$_base/accounts/${creds.publisherId}/apps')
          .replace(queryParameters: {
        'pageSize': '100',
        if (page != null) 'pageToken': page,
      });
      final j = jsonDecode(await _send('GET', uri)) as Map<String, dynamic>;
      for (final raw in (j['apps'] as List?) ?? const []) {
        final a = raw as Map;
        final linked = a['linkedAppInfo'] as Map?;
        final manual = a['manualAppInfo'] as Map?;
        out[a['appId'] as String] = AdApp(
          name: '${linked?['displayName'] ?? manual?['displayName'] ?? ''}',
          platform: switch (a['platform']) {
            'ANDROID' => AdPlatform.android,
            'IOS' => AdPlatform.ios,
            _ => AdPlatform.other,
          },
          storeId: linked?['appStoreId'] as String?,
        );
      }
      page = j['nextPageToken'] as String?;
      if (page != null && !seen.add(page)) break;
    } while (page != null && page.isNotEmpty);
    return out;
  }

  /// Ganancias estimadas por app y día de [from] a [through], ambos
  /// incluidos, en la moneda de la cuenta.
  @override
  Future<List<AdEarningRow>> networkReport(
      DateTime from, DateTime through) async {
    Map<String, int> date(DateTime d) =>
        {'year': d.year, 'month': d.month, 'day': d.day};
    final body = await _send(
      'POST',
      Uri.parse('$_base/accounts/${creds.publisherId}/networkReport:generate'),
      {
        'reportSpec': {
          'dateRange': {'startDate': date(from), 'endDate': date(through)},
          'dimensions': ['DATE', 'APP'],
          'metrics': ['ESTIMATED_EARNINGS'],
        },
      },
    );
    final parts = jsonDecode(body);
    var currency = '';
    final out = <AdEarningRow>[];
    for (final part in parts is List ? parts : [parts]) {
      if (part is! Map) continue;
      final header = part['header'];
      if (header is Map) {
        currency =
            '${(header['localizationSettings'] as Map?)?['currencyCode'] ?? ''}';
      }
      final row = part['row'];
      if (row is! Map) continue;
      final dims = row['dimensionValues'] as Map;
      final raw = '${(dims['DATE'] as Map)['value']}';
      final app = dims['APP'] as Map;
      final micros = int.tryParse(
              '${((row['metricValues'] as Map)['ESTIMATED_EARNINGS'] as Map?)?['microsValue'] ?? 0}') ??
          0;
      out.add((
        appId: app['value'] as String,
        appName: app['displayLabel'] as String?,
        day: DateTime.utc(int.parse(raw.substring(0, 4)),
            int.parse(raw.substring(4, 6)), int.parse(raw.substring(6, 8))),
        currency: currency,
        amount: micros / 1e6,
      ));
    }
    return out;
  }
}
