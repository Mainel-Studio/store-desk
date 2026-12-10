import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Enlace de AdMob (spec admob-ciclo2): consentimiento en el navegador con
// PKCE y retorno en 127.0.0.1. Todo con seams: sin red, sin navegador real.

class _FakeLoopback implements LoopbackReceiver {
  _FakeLoopback(this.reply);

  /// Lo que devuelve la espera: las consultas del retorno, o un error.
  final Future<Map<String, String>> Function() reply;
  bool closed = false;

  @override
  Future<int> bind() async => 5555;

  @override
  Future<Map<String, String>> next(Duration timeout) => reply();

  @override
  Future<void> close() async => closed = true;
}

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json'});

void main() {
  late Uri opened;

  AdMobOAuth flow(LoopbackReceiver loopback, http.Client client) => AdMobOAuth(
        clientId: 'cid.apps.googleusercontent.com',
        clientSecret: 'sec-123',
        openBrowser: (u) async => opened = u,
        loopback: loopback,
        httpClient: client,
      );

  test(
      'abre el consentimiento con PKCE S256, alcance de solo lectura y '
      'retorno en 127.0.0.1', () async {
    final loop = _FakeLoopback(() async => {'error': 'access_denied'});
    await expectLater(flow(loop, MockClient((r) async => _json({}))).link(),
        throwsA(isA<AdMobLinkException>()));
    expect(opened.host, 'accounts.google.com');
    expect(opened.path, '/o/oauth2/v2/auth');
    final q = opened.queryParameters;
    expect(q['client_id'], 'cid.apps.googleusercontent.com');
    expect(q['scope'], 'https://www.googleapis.com/auth/admob.readonly');
    expect(q['redirect_uri'], 'http://127.0.0.1:5555/callback');
    expect(q['code_challenge_method'], 'S256');
    expect(q['code_challenge'], isNotEmpty);
    expect(q['access_type'], 'offline');
    expect(q['state'], isNotEmpty);
  });

  test(
      'cambia el código con el verificador PKCE y devuelve la credencial '
      'con el id de editor', () async {
    late Map<String, String> tokenBody;
    final loop = _FakeLoopback(() async => {
          'code': 'auth-code',
          'state': opened.queryParameters['state']!,
        });
    final client = MockClient((r) async {
      if (r.url.host == 'oauth2.googleapis.com') {
        tokenBody = Uri.splitQueryString(r.body);
        return _json({'access_token': 'at', 'refresh_token': 'rt-9'});
      }
      expect(r.headers['Authorization'], 'Bearer at');
      return _json({
        'accounts': [
          {'name': 'accounts/pub-7', 'publisherId': 'pub-7'}
        ]
      });
    });
    final creds = await flow(loop, client).link();
    expect(tokenBody['grant_type'], 'authorization_code');
    expect(tokenBody['code'], 'auth-code');
    expect(tokenBody['redirect_uri'], 'http://127.0.0.1:5555/callback');
    final challenge = base64Url
        .encode(sha256.convert(utf8.encode(tokenBody['code_verifier']!)).bytes)
        .replaceAll('=', '');
    expect(challenge, opened.queryParameters['code_challenge']);
    expect(creds.refreshToken, 'rt-9');
    expect(creds.publisherId, 'pub-7');
    expect(creds.clientId, 'cid.apps.googleusercontent.com');
    expect(loop.closed, isTrue);
  });

  test('rechaza un retorno con otro estado y no pide token', () async {
    var tokenCalls = 0;
    final loop = _FakeLoopback(() async => {'code': 'c', 'state': 'forged'});
    final client = MockClient((r) async {
      tokenCalls++;
      return _json({});
    });
    await expectLater(
        flow(loop, client).link(),
        throwsA(isA<AdMobLinkException>()
            .having((e) => e.reason, 'reason', AdMobLinkReason.stateMismatch)));
    expect(tokenCalls, 0);
    expect(loop.closed, isTrue);
  });

  test('si el usuario cancela en Google, es cancelado y no se guarda nada',
      () async {
    final loop = _FakeLoopback(() async => {'error': 'access_denied'});
    await expectLater(
        flow(loop, MockClient((r) async => _json({}))).link(),
        throwsA(isA<AdMobLinkException>()
            .having((e) => e.reason, 'reason', AdMobLinkReason.cancelled)));
  });

  test('espera caducada: el enlace se cancela y el retorno se cierra',
      () async {
    final loop = _FakeLoopback(() async =>
        throw AdMobLinkException(AdMobLinkReason.timeout, 'timeout'));
    await expectLater(
        flow(loop, MockClient((r) async => _json({}))).link(),
        throwsA(isA<AdMobLinkException>()
            .having((e) => e.reason, 'reason', AdMobLinkReason.timeout)));
    expect(loop.closed, isTrue);
  });

  test('sin refresh token en la respuesta, falla con noRefreshToken', () async {
    final loop = _FakeLoopback(() async => {
          'code': 'c',
          'state': opened.queryParameters['state']!,
        });
    final client = MockClient((r) async => _json({'access_token': 'at'}));
    await expectLater(
        flow(loop, client).link(),
        throwsA(isA<AdMobLinkException>().having(
            (e) => e.reason, 'reason', AdMobLinkReason.noRefreshToken)));
  });

  test('un error del intercambio no muestra el código ni el secreto', () async {
    final loop = _FakeLoopback(() async => {
          'code': 'SECRET-CODE',
          'state': opened.queryParameters['state']!,
        });
    final client = MockClient((r) async => http.Response(
        '{"error":"invalid_client","client_secret":"sec-123"}', 401));
    Object? caught;
    try {
      await flow(loop, client).link();
    } catch (e) {
      caught = e;
    }
    expect(caught, isNotNull);
    final text = caught.toString();
    expect(text, isNot(contains('SECRET-CODE')));
    expect(text, isNot(contains('sec-123')));
    expect(loop.closed, isTrue);
  });
}
