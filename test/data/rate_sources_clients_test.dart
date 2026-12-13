import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Fuentes públicas de Ajustes › PPP: ExchangeRate-API (tipos de cambio) y
// Banco Mundial (índice de nivel de precios). Respuestas grabadas, sin red.

http.Response _body(String body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(body), status,
        headers: {'content-type': 'application/json'});

void main() {
  group('ExchangeRateApiClient', () {
    test('lee los tipos por US\$ y la fecha de la fuente', () async {
      Uri? asked;
      final c = ExchangeRateApiClient(httpClient: MockClient((req) async {
        asked = req.url;
        return _body(fixture('rates/er_api_latest_usd.json'));
      }));
      final d = await c.latestPerUsd();
      expect(asked.toString(), 'https://open.er-api.com/v6/latest/USD');
      expect(d.perUsd['EUR'], 0.851234);
      expect(d.perUsd['USD'], 1.0);
      expect(d.updated,
          DateTime.fromMillisecondsSinceEpoch(1765497751000, isUtc: true));
    });

    test('un error de la fuente es un ApiException con su tipo', () async {
      final c = ExchangeRateApiClient(
          httpClient: MockClient((_) async => _body(
              '{"result":"error","error-type":"unsupported-code"}', 404)));
      expect(
          c.latestPerUsd(),
          throwsA(isA<ApiException>()
              .having((e) => e.status, 'status', 404)
              .having(
                  (e) => e.message, 'message', contains('unsupported-code'))));
    });

    test('demasiadas peticiones (429 sin JSON) también se explica', () async {
      final c = ExchangeRateApiClient(
          httpClient: MockClient((_) async => _body('Too Many Requests', 429)));
      expect(c.latestPerUsd(),
          throwsA(isA<ApiException>().having((e) => e.status, 's', 429)));
    });
  });

  group('WorldBankClient', () {
    test('recorre las páginas y pasa de EE. UU. = 100 a EE. UU. = 1', () async {
      final pages = <String>[];
      final c = WorldBankClient(httpClient: MockClient((req) async {
        expect(req.url.host, 'api.worldbank.org');
        expect(req.url.path, '/v2/country/all/indicator/PA.NUS.GDP.PLI');
        expect(req.url.queryParameters['mrnev'], '1');
        expect(req.url.queryParameters['format'], 'json');
        final p = req.url.queryParameters['page']!;
        pages.add(p);
        return _body(fixture('rates/world_bank_pli_page$p.json'));
      }));
      final d = await c.latestPriceLevels();
      expect(pages, ['1', '2']);
      expect(d.byIso3, {'WLD': 0.7, 'ESP': 0.645, 'USA': 1.0});
      expect(d.years['ESP'], 2025);
      expect(d.byIso3.containsKey('VEN'), isFalse, reason: 'sin valor');
    });

    test('el mensaje de error del Banco (con 200) es un ApiException',
        () async {
      final c = WorldBankClient(
          httpClient: MockClient((_) async =>
              _body('[{"message":[{"id":"175","key":"Invalid format","value":'
                  '"The indicator was not found. It may have been deleted or '
                  'archived."}]}]')));
      expect(
          c.latestPriceLevels(),
          throwsA(isA<ApiException>()
              .having((e) => e.message, 'message', contains('was not found'))));
    });

    test('una respuesta sin índices no se da por buena', () async {
      final c = WorldBankClient(
          httpClient: MockClient(
              (_) async => _body('[{"page":1,"pages":1,"total":0},null]')));
      expect(c.latestPriceLevels(), throwsA(isA<ApiException>()));
    });
  });
}
