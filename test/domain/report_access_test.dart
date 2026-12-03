import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';
import 'package:store_desk_core/src/data/api_exception.dart';
import 'package:store_desk_core/src/data/apple/asc_client.dart';
import 'package:store_desk_core/src/data/google/play_client.dart';

import '../support/fake_store.dart';

// «Guardar y comprobar» de Ajustes › Cuentas (CA-12, plan §3).

http.Response _json(Object o, [int status = 200]) =>
    http.Response(jsonEncode(o), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  final now = DateTime(2026, 12, 3, 10);

  AscClient asc(http.Response Function(String day) sales, List<String> asked) =>
      AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          retryDelay: (_) async {}, httpClient: MockClient((r) async {
        final day = r.url.queryParameters['filter[reportDate]']!;
        asked.add(day);
        return sales(day);
      }));

  PlayClient play(http.Response Function(http.Request) h) => PlayClient(
          GoogleCredentials(
              'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
          httpClient: MockClient((r) async {
        if (r.url.host == 'oauth2.test') {
          return _json({'access_token': 'tok', 'expires_in': 3600});
        }
        return h(r);
      }));

  group('Apple', () {
    test('correcto en cuanto un día de los 7 anteriores tiene informe',
        () async {
      final asked = <String>[];
      final c = asc(
          (day) => day == '2026-11-30'
              ? http.Response.bytes(
                  GZipCodec().encode(utf8.encode('Provider\tUnits\n')), 200)
              : http.Response('', 404),
          asked);
      expect(await checkAppleSalesAccess(c, '85', now), ReportAccess.ok);
      expect(asked, ['2026-12-02', '2026-12-01', '2026-11-30']);
    });

    // Prueba manual 2026-12-03: Apple responde 500 (no 404) por el
    // informe de ayer mientras no lo ha publicado.
    test('un 500 en un día reciente no impide ver el anterior', () async {
      final asked = <String>[];
      final c = asc(
          (day) => switch (day) {
                '2026-12-02' => _json({
                    'errors': [
                      {'status': '500', 'detail': 'unexpected'}
                    ]
                  }, 500),
                _ => http.Response.bytes(
                    GZipCodec().encode(utf8.encode('Provider\tUnits\n')), 200),
              },
          asked);
      expect(await checkAppleSalesAccess(c, '85', now), ReportAccess.ok);
      expect(asked, ['2026-12-02', '2026-12-01']);
    });

    test('500 en los 7 días: llega el error de la tienda', () async {
      final c = asc(
          (_) => _json({
                'errors': [
                  {'status': '500', 'detail': 'unexpected'}
                ]
              }, 500),
          []);
      await expectLater(checkAppleSalesAccess(c, '85', now),
          throwsA(isA<ApiException>().having((e) => e.status, 's', 500)));
    });

    test('7 días sin informe: aviso, no se da por bueno', () async {
      final asked = <String>[];
      final c = asc((_) => http.Response('', 404), asked);
      expect(await checkAppleSalesAccess(c, '85', now),
          ReportAccess.noRecentReports);
      expect(asked, hasLength(7));
      expect(asked.last, '2026-11-26');
    });

    test('403: sin permiso', () async {
      final c = asc(
          (_) => _json({
                'errors': [
                  {'status': '403', 'detail': 'no sales role'}
                ]
              }, 403),
          []);
      expect(
          await checkAppleSalesAccess(c, '85', now), ReportAccess.noPermission);
    });

    test('otro error llega con el mensaje de la tienda', () async {
      final c = asc(
          (_) => _json({
                'errors': [
                  {'status': '400', 'detail': 'Invalid vendor number'}
                ]
              }, 400),
          []);
      await expectLater(checkAppleSalesAccess(c, 'x', now),
          throwsA(isA<ApiException>().having((e) => e.status, 's', 400)));
    });
  });

  group('Google', () {
    const bucket = 'pubsite_prod_rev_123';

    test('correcto si se pueden listar los informes', () async {
      final paths = <String>[];
      final c = play((r) {
        paths.add('${r.method} ${r.url.path}?${r.url.query}');
        return _json({'items': []});
      });
      expect(await checkGoogleReportsAccess(c, bucket), ReportAccess.ok);
      expect(paths.single, startsWith('GET /storage/v1/b/$bucket/o?'));
      expect(paths.single, contains('prefix=stats%2Finstalls%2F'));
    });

    test('403: sin permiso', () async {
      final c = play((_) => _json({
            'error': {'code': 403, 'message': 'denied'}
          }, 403));
      expect(
          await checkGoogleReportsAccess(c, bucket), ReportAccess.noPermission);
    });

    test('404: error con el mensaje de la tienda', () async {
      final c = play((_) => _json({
            'error': {
              'code': 404,
              'message': 'The specified bucket does not exist.'
            }
          }, 404));
      await expectLater(checkGoogleReportsAccess(c, bucket),
          throwsA(isA<ApiException>().having((e) => e.status, 's', 404)));
    });
  });

  test('normalizeReportsBucket admite el URI que copia Play Console', () {
    expect(normalizeReportsBucket('  gs://pubsite_prod_rev_1/stats/x  '),
        'pubsite_prod_rev_1');
    expect(normalizeReportsBucket('pubsite_prod_rev_1'), 'pubsite_prod_rev_1');
    expect(normalizeReportsBucket('pubsite_prod_rev_1/'), 'pubsite_prod_rev_1');
    expect(normalizeReportsBucket('   '), isNull);
    expect(normalizeReportsBucket('gs://'), isNull);
  });

  // Ronda 2 de T008: marcas de dirección y guion suave pegados de la web.
  test('se quitan los caracteres invisibles al pegar', () {
    for (final c in [
      '\u00AD',
      '\u200B',
      '\u200E',
      '\u200F',
      '\u202A',
      '\u202E',
      '\u2060',
      '\u2066',
      '\u2069',
      '\u061C',
      '\u180E',
      '\uFEFF',
    ]) {
      expect(normalizeReportsBucket('${c}pubsite_prod_rev_1$c'),
          'pubsite_prod_rev_1',
          reason: 'U+${c.codeUnitAt(0).toRadixString(16)}');
      expect(normalizeVendorNumber('8${c}5'), '85');
    }
  });

  test('validación local de vendedor y bucket', () {
    expect(isValidVendorNumber('85012345'), isTrue);
    expect(isValidVendorNumber('85A'), isFalse);
    expect(isValidReportsBucket('pubsite_prod_rev_01234'), isTrue);
    expect(isValidReportsBucket('https:'), isFalse);
    expect(isValidReportsBucket('pubsite_prod_'), isFalse);
    expect(normalizeVendorNumber(' 85​ '), '85');
    expect(normalizeReportsBucket('GS://pubsite_prod_1/x'), 'pubsite_prod_1');
  });
}
