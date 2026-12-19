import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Cliente de Microsoft Store services: token de Entra ID, apps de la cuenta y
// la API de análisis, sin red (MockClient).

const _creds = MicrosoftCredentials('tenant-1', 'client-1', 's3cret');

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

/// Responde al token y delega el resto en [api].
MockClient _mock(List<http.Request> seen,
        Future<http.Response> Function(http.Request) api) =>
    MockClient((r) async {
      seen.add(r);
      if (r.url.host == 'login.microsoftonline.com') {
        return _json({'access_token': 'tok', 'expires_in': '3599'});
      }
      return api(r);
    });

void main() {
  test('pide el token con client credentials al inquilino y lo reutiliza',
      () async {
    final seen = <http.Request>[];
    final ms = MsClient(_creds,
        httpClient: _mock(seen, (_) async => _json({'value': []})));
    await ms.listApps();
    await ms.listApps();
    final token = seen.where((r) => r.url.host == 'login.microsoftonline.com');
    expect(token, hasLength(1));
    expect(token.single.url.path, '/tenant-1/oauth2/token');
    expect(token.single.bodyFields, {
      'grant_type': 'client_credentials',
      'client_id': 'client-1',
      'client_secret': 's3cret',
      'resource': 'https://manage.devcenter.microsoft.com',
    });
    final api = seen.where((r) => r.url.host != 'login.microsoftonline.com');
    expect(
        api.map((r) => r.headers['Authorization']), everyElement('Bearer tok'));
  });

  test('lista las apps siguiendo @nextLink', () async {
    final seen = <http.Request>[];
    final ms = MsClient(_creds,
        httpClient: _mock(seen, (r) async {
          if (r.url.queryParameters['skip'] == '1') {
            return _json({
              'value': [
                {
                  'id': '9NB',
                  'primaryName': 'Dos',
                  'pendingApplicationSubmission': {'id': '77'}
                }
              ],
            });
          }
          return _json({
            '@nextLink': 'applications?skip=1&top=1',
            'value': [
              {
                'id': '9NA',
                'primaryName': 'Store Desk',
                'packageIdentityName': 'Mainel.StoreDesk',
                'lastPublishedApplicationSubmission': {'id': '1'}
              }
            ],
          });
        }));
    final apps = await ms.listApps();
    expect(apps.map((a) => a.id), ['9NA', '9NB']);
    expect(apps.first.published, isTrue);
    expect(apps.first.packageIdentityName, 'Mainel.StoreDesk');
    expect(apps.last.published, isFalse);
    expect(apps.last.pendingSubmissionId, '77');
  });

  test('adquisiciones: app y complementos por día, sin impuestos', () async {
    final seen = <http.Request>[];
    final ms = MsClient(_creds,
        httpClient: _mock(seen, (r) async {
          final method = r.url.pathSegments.last;
          if (method == 'appacquisitions') {
            return _json({
              'Value': [
                {
                  'date': '2026-12-01',
                  'acquisitionQuantity': 3,
                  'purchasePriceUSDAmount': 0.0
                },
                {
                  'date': '2026-12-02',
                  'acquisitionQuantity': 1,
                  'purchasePriceUSDAmount': 4.8,
                  'purchaseTaxUSDAmount': 0.8
                },
              ],
              'TotalCount': 2,
              'DataFreshnessTimestamp': '2026-12-04T08:42:00',
            });
          }
          return _json({
            'Value': [
              {
                'date': '2026-12-02',
                'acquisitionQuantity': 5,
                'purchasePriceUSDAmount': 2.4,
                'purchaseTaxUSDAmount': 0.4
              },
            ],
            'TotalCount': 1,
          });
        }));
    final f = await ms.acquisitions(
        '9NA', DateTime.utc(2026, 11, 1), DateTime.utc(2026, 12, 4));
    expect(f.days.map((d) => d.day),
        [DateTime.utc(2026, 12, 1), DateTime.utc(2026, 12, 2)]);
    expect(f.days.map((d) => d.downloads), [3, 1],
        reason: 'los complementos no son descargas');
    expect(f.days.last.usd, closeTo(6.0, 1e-9));
    expect(f.lastDay, DateTime.utc(2026, 12, 3));
    final q = seen
        .firstWhere((r) => r.url.pathSegments.last == 'appacquisitions')
        .url
        .queryParameters;
    expect(q['applicationId'], '9NA');
    expect(q['startDate'], '11/1/2026');
    expect(q['endDate'], '12/4/2026');
    expect(q['aggregationLevel'], 'day');
    expect(q['groupby'], 'date');
  });

  test('pagina la analítica con skip hasta TotalCount', () async {
    final seen = <http.Request>[];
    final ms = MsClient(_creds,
        httpClient: _mock(seen, (r) async {
          final skip = int.parse(r.url.queryParameters['skip']!);
          return _json({
            'Value': [
              {'date': '2026-12-0${skip + 1}', 'fiveStars': 1}
            ],
            'TotalCount': 2,
          });
        }));
    final days =
        await ms.ratings('9NA', DateTime.utc(2012), DateTime.utc(2026, 12, 18));
    expect(days, hasLength(2));
    expect(days.first.stars, [0, 0, 0, 0, 1]);
  });

  test('un error de Partner Center llega con su mensaje', () async {
    final ms = MsClient(_creds,
        retryDelay: (_) async {},
        httpClient: _mock(
            [],
            (_) async => _json({
                  'code': 'BadRequest',
                  'message':
                      'The calling client sent a bad request to the service.',
                  'innererror': {
                    'message': 'One or more query parameters has an error.',
                    'data': ['top parameter cannot be more than 10000'],
                  },
                }, 400)));
    expect(
        ms.app('9NA'),
        throwsA(isA<ApiException>()
            .having((e) => e.status, 'status', 400)
            .having((e) => e.message, 'message',
                contains('top parameter cannot be more than 10000'))));
  });

  test('una clave rechazada por Entra ID dice por qué', () async {
    final ms = MsClient(_creds,
        httpClient: MockClient((r) async => _json({
              'error': 'invalid_client',
              'error_description':
                  'AADSTS7000215: Invalid client secret provided.\r\nTrace ID: x',
            }, 401)));
    expect(
        ms.listApps(),
        throwsA(isA<ApiException>().having((e) => e.message, 'message',
            'AADSTS7000215: Invalid client secret provided.')));
  });

  test('el token nunca sale hacia otra URL', () async {
    final ms = MsClient(_creds, httpClient: _mock([], (_) async => _json({})));
    expect(() => ms.call('GET', Uri.parse('https://example.com/v1.0/my/x')),
        throwsArgumentError);
  });

  group('credencial', () {
    test('se lee del JSON guardado y se rechaza incompleta', () {
      final c = MicrosoftCredentials.parse(_creds.toJson());
      expect((c.tenantId, c.clientId, c.clientSecret),
          ('tenant-1', 'client-1', 's3cret'));
      expect(() => MicrosoftCredentials.parse('{"tenantId": "t"}'),
          throwsA(isA<CoreFormatException>()));
      expect(() => MicrosoftCredentials.parse('no json'),
          throwsA(isA<CoreFormatException>()));
    });
  });

  group('valoraciones', () {
    final days = [
      MicrosoftRatingDay(DateTime.utc(2026, 12, 1), const [0, 0, 0, 1, 1]),
      MicrosoftRatingDay(DateTime.utc(2026, 12, 3), const [1, 0, 0, 0, 1]),
    ];
    test('media y número salen de los recuentos por estrella', () {
      final r = microsoftRating(days)!;
      expect(r.count, 4);
      expect(r.average, closeTo((4 + 5 + 1 + 5) / 4, 1e-9));
      expect(microsoftRating(const []), isNull);
    });
    test('la puntuación acumulada de cada día', () {
      final p = microsoftRatingPoints(days);
      expect(p.map((x) => x.rating.count), [2, 4]);
      expect(p.first.rating.average, 4.5);
    });
  });
}
