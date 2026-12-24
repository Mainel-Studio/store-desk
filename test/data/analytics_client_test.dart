import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Google Analytics (spec estimacion-firebase): propiedades, apps y primeras
// aperturas. Sin red.

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, Object> _row(String date, String stream, String event, int n) => {
      'dimensionValues': [
        for (final v in [date, stream, event]) {'value': v},
      ],
      'metricValues': [
        {'value': '$n'},
      ],
    };

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  final scopes = <String>[];
  PlayClient play(http.Response Function(http.Request) answer) {
    scopes.clear();
    return PlayClient(
        GoogleCredentials(
            'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
        httpClient: MockClient((r) async {
      if (r.url.host == 'oauth2.test') {
        final claims = r.bodyFields['assertion']!.split('.')[1];
        scopes.add((jsonDecode(
                utf8.decode(base64Url.decode(base64Url.normalize(claims))))
            as Map)['scope'] as String);
        return _json({'access_token': 'tok', 'expires_in': 3600});
      }
      return answer(r);
    }));
  }

  test('propiedades de todas las páginas, sin las que repiten datos', () async {
    final client = AnalyticsClient(play((r) {
      expect(r.url.host, 'analyticsadmin.googleapis.com');
      expect(r.url.path, '/v1beta/accountSummaries');
      final second = r.url.queryParameters['pageToken'] == 'p2';
      return _json({
        'accountSummaries': [
          {
            'propertySummaries': [
              {
                'property': second ? 'properties/2' : 'properties/1',
                'propertyType': 'PROPERTY_TYPE_ORDINARY'
              },
              {
                'property': 'properties/9',
                'propertyType': 'PROPERTY_TYPE_ROLLUP'
              },
            ]
          },
          // Una cuenta sin propiedades visibles.
          <String, Object>{},
        ],
        if (!second) 'nextPageToken': 'p2',
      });
    }));
    expect(await client.properties(), ['properties/1', 'properties/2']);
    expect(scopes, ['https://www.googleapis.com/auth/analytics.readonly']);
  });

  test('CA7: las apps de Android y de iOS de una propiedad, sin las webs',
      () async {
    final client = AnalyticsClient(play((r) {
      expect(r.url.path, '/v1beta/properties/1/dataStreams');
      return _json({
        'dataStreams': [
          {
            'name': 'properties/1/dataStreams/77',
            'type': 'ANDROID_APP_DATA_STREAM',
            'androidAppStreamData': {'packageName': 'com.a'}
          },
          {
            'name': 'properties/1/dataStreams/78',
            'type': 'IOS_APP_DATA_STREAM',
            'iosAppStreamData': {'bundleId': 'com.a'}
          },
          {
            'name': 'properties/1/dataStreams/79',
            'type': 'WEB_DATA_STREAM',
            'webStreamData': {'measurementId': 'G-1'}
          },
        ]
      });
    }));
    final apps = await client.apps('properties/1');
    expect([
      for (final a in apps) (a.streamId, a.app)
    ], [
      ('77', (Store.google, 'com.a')),
      ('78', (Store.apple, 'com.a')),
    ]);
  });

  test('primeras aperturas: 0 en un día procesado, nada en uno sin procesar',
      () async {
    final client = AnalyticsClient(play((r) {
      expect('${r.url}',
          'https://analyticsdata.googleapis.com/v1beta/properties/1:runReport');
      expect(r.method, 'POST');
      final body = jsonDecode(r.body) as Map;
      expect(body['dateRanges'], [
        {'startDate': '42daysAgo', 'endDate': 'yesterday'}
      ]);
      return _json({
        'rowCount': 4,
        'rows': [
          _row('20261219', '77', 'first_open', 5),
          _row('20261219', '77', 'session_start', 90),
          // El 20 no la abrió nadie; el 21, nadie por primera vez.
          _row('20261221', '77', 'session_start', 80),
          _row('20261218', '78', 'first_open', 2),
        ]
      });
    }));
    expect(await client.firstOpens('properties/1', {'77', '78'}, 42), {
      '77': {
        DateTime.utc(2026, 12, 19): 5,
        DateTime.utc(2026, 12, 20): 0,
        DateTime.utc(2026, 12, 21): 0,
      },
      '78': {DateTime.utc(2026, 12, 18): 2},
    });
  });

  test('un informe cortado y un error de Google son ApiException', () async {
    final cut = AnalyticsClient(play((_) => _json({
          'rowCount': 2,
          'rows': [_row('20261219', '77', 'first_open', 5)]
        })));
    await expectLater(cut.firstOpens('properties/1', {'77'}, 42),
        throwsA(isA<ApiException>()));
    final off = AnalyticsClient(play((_) => _json({
          'error': {'code': 403, 'message': 'API has not been used'}
        }, 403)));
    await expectLater(
        off.properties(),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', 'API has not been used')));
  });

  test('CA4: el token de Analytics no viaja a otro sitio', () {
    final client = play((_) => fail('no debe salir'));
    for (final url in [
      'https://example.com/v1beta/x',
      'http://analyticsdata.googleapis.com/v1beta/x',
      'https://androidpublisher.googleapis.com/x',
    ]) {
      expect(() => client.analyticsCall('GET', Uri.parse(url), null),
          throwsArgumentError);
    }
  });
}
