import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Cliente de AdMob (spec ingresos-admob): token de usuario, apps e informe
// por app y día. Respuestas grabadas, sin red.

const _creds = AdMobCredentials(
    clientId: 'cid',
    clientSecret: 'sec',
    refreshToken: 'rt',
    publisherId: 'pub-1');

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json'});

void main() {
  test('pide un token con el refresh token y lo reutiliza', () async {
    var tokens = 0;
    final client = AdMobClient(_creds, httpClient: MockClient((req) async {
      if (req.url.host == 'oauth2.googleapis.com') {
        tokens++;
        expect(req.bodyFields['grant_type'], 'refresh_token');
        expect(req.bodyFields['refresh_token'], 'rt');
        return _json({'access_token': 'at', 'expires_in': 3600});
      }
      expect(req.headers['Authorization'], 'Bearer at');
      return _json({'apps': []});
    }));
    await client.listApps();
    await client.listApps();
    expect(tokens, 1);
  });

  test('listApps: id de tienda, plataforma y nombre, de todas las páginas',
      () async {
    final client = AdMobClient(_creds, httpClient: MockClient((req) async {
      if (req.url.host == 'oauth2.googleapis.com') {
        return _json({'access_token': 'at'});
      }
      expect(req.url.path, '/v1/accounts/pub-1/apps');
      if (req.url.queryParameters['pageToken'] == null) {
        return _json({
          'apps': [
            {
              'appId': 'ca-app-pub-1~1',
              'platform': 'ANDROID',
              'linkedAppInfo': {'appStoreId': 'com.x', 'displayName': 'X'},
            }
          ],
          'nextPageToken': 'p2',
        });
      }
      return _json({
        'apps': [
          {
            'appId': 'ca-app-pub-1~2',
            'platform': 'IOS',
            'manualAppInfo': {'displayName': 'Manual'},
          }
        ],
      });
    }));
    final apps = await client.listApps();
    expect(apps.keys, ['ca-app-pub-1~1', 'ca-app-pub-1~2']);
    expect(apps['ca-app-pub-1~1']!.storeId, 'com.x');
    expect(apps['ca-app-pub-1~1']!.platform, AdPlatform.android);
    expect(apps['ca-app-pub-1~1']!.name, 'X');
    expect(apps['ca-app-pub-1~2']!.storeId, isNull);
    expect(apps['ca-app-pub-1~2']!.name, 'Manual');
  });

  test('networkReport: ganancias por app y día, micros a unidades', () async {
    Map<String, dynamic>? sent;
    final client = AdMobClient(_creds, httpClient: MockClient((req) async {
      if (req.url.host == 'oauth2.googleapis.com') {
        return _json({'access_token': 'at'});
      }
      expect(req.url.path, '/v1/accounts/pub-1/networkReport:generate');
      sent = jsonDecode(req.body) as Map<String, dynamic>;
      return _json([
        {
          'header': {
            'localizationSettings': {'currencyCode': 'EUR'}
          }
        },
        {
          'row': {
            'dimensionValues': {
              'DATE': {'value': '20261201'},
              'APP': {'value': 'ca-app-pub-1~1', 'displayLabel': 'X'},
            },
            'metricValues': {
              'ESTIMATED_EARNINGS': {'microsValue': '1500000'}
            },
          }
        },
        {
          'row': {
            'dimensionValues': {
              'DATE': {'value': '20261202'},
              'APP': {'value': 'ca-app-pub-1~1'},
            },
            'metricValues': {
              'ESTIMATED_EARNINGS': {'microsValue': '250000'}
            },
          }
        },
        {
          'footer': {'matchingRowCount': '2'}
        },
      ]);
    }));
    final rows = await client.networkReport(
        DateTime.utc(2026, 12, 1), DateTime.utc(2026, 12, 2));
    final spec = sent!['reportSpec'] as Map;
    expect(spec['dimensions'], ['DATE', 'APP']);
    expect(spec['metrics'], ['ESTIMATED_EARNINGS']);
    expect(spec['dateRange'], {
      'startDate': {'year': 2026, 'month': 12, 'day': 1},
      'endDate': {'year': 2026, 'month': 12, 'day': 2},
    });
    expect(rows, hasLength(2));
    expect(rows.first.appId, 'ca-app-pub-1~1');
    expect(rows.first.day, DateTime.utc(2026, 12, 1));
    expect(rows.first.currency, 'EUR');
    expect(rows.first.amount, 1.5);
    expect(rows.last.amount, 0.25);
  });

  test('refresh token revocado: error que pide volver a enlazar', () async {
    final client = AdMobClient(_creds,
        httpClient: MockClient((req) async => _json(
            {'error': 'invalid_grant', 'error_description': 'revoked'}, 400)));
    expect(
      client.listApps(),
      throwsA(isA<ApiException>()
          .having((e) => e.text?.code, 'code', CoreCode.adMobRelink)),
    );
  });

  test('parseCredentials rechaza un JSON sin refresh token', () {
    expect(
        () => AdMobCredentials.parse(jsonEncode(
            {'clientId': 'a', 'clientSecret': 'b', 'publisherId': 'p'})),
        throwsFormatException);
    final c = AdMobCredentials.parse(jsonEncode(_creds.toJson()));
    expect(c.refreshToken, 'rt');
    expect(c.publisherId, 'pub-1');
  });

  test('moneda USD y plataforma iOS tal como vienen', () async {
    final client = AdMobClient(_creds, httpClient: MockClient((req) async {
      if (req.url.host == 'oauth2.googleapis.com') {
        return _json({'access_token': 'at'});
      }
      if (req.url.path.endsWith('/apps')) {
        return _json({
          'apps': [
            {
              'appId': 'i',
              'platform': 'IOS',
              'linkedAppInfo': {'appStoreId': '123', 'displayName': 'I'}
            }
          ]
        });
      }
      return _json([
        {
          'header': {
            'localizationSettings': {'currencyCode': 'USD'}
          }
        },
        {
          'row': {
            'dimensionValues': {
              'DATE': {'value': '20261201'},
              'APP': {'value': 'i'},
            },
            'metricValues': {
              'ESTIMATED_EARNINGS': {'microsValue': '1000000'}
            },
          }
        },
      ]);
    }));
    expect((await client.listApps())['i']!.platform, AdPlatform.ios);
    final rows = await client.networkReport(
        DateTime.utc(2026, 12, 1), DateTime.utc(2026, 12, 1));
    expect(rows.single.currency, 'USD');
  });

  test('un nextPageToken repetido no deja la lista en bucle', () async {
    var pages = 0;
    final client = AdMobClient(_creds, httpClient: MockClient((req) async {
      if (req.url.host == 'oauth2.googleapis.com') {
        return _json({'access_token': 'at'});
      }
      pages++;
      return _json({
        'apps': [
          {'appId': 'a$pages', 'platform': 'ANDROID'}
        ],
        'nextPageToken': 'same',
      });
    }));
    final apps = await client.listApps();
    expect(pages, 2);
    expect(apps.keys, ['a1', 'a2']);
  });

  group('LocalAdHistory', () {
    test('guarda y lee; otra cuenta o un fichero dañado no se leen (CA3)',
        () async {
      final store = MemoryReportCacheStore();
      var pub = 'pub-1';
      final local = LocalAdHistory(store, () async => pub);
      expect(await local.read(), isNull);
      await local
          .write(const AdHistory(publisherId: 'pub-1', links: {'a': 'L1'}));
      expect((await local.read())!.links, {'a': 'L1'});
      pub = 'pub-2';
      expect(await local.read(), isNull);
      pub = 'pub-1';
      await store.write(admobReportSpace('pub-1'), 'ad-history', '{roto');
      expect(await local.read(), isNull);
    });

    test('sin cuenta enlazada no hay histórico', () async {
      final local = LocalAdHistory(MemoryReportCacheStore(), () async => null);
      expect(await local.read(), isNull);
    });
  });
}
