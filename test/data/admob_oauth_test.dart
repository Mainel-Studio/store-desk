import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
  Duration? waitedFor;

  @override
  Future<int> bind() async => 5555;

  @override
  Future<Map<String, String>> next(Duration timeout) {
    waitedFor = timeout;
    return reply();
  }

  @override
  Future<void> close() async => closed = true;
}

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json'});

/// flutter_test cambia HttpClient por uno que responde 400. Aquí se quita ese
/// cambio mientras dura la prueba, para hablar con el 127.0.0.1 de verdad.
Future<T> _realNetwork<T>(Future<T> Function() body) async {
  final previous = HttpOverrides.current;
  HttpOverrides.global = null;
  try {
    return await body();
  } finally {
    HttpOverrides.global = previous;
  }
}

void main() {
  test('cancelar corta la espera al momento y cierra el puerto', () async {
    final oauth = AdMobOAuth(
      clientId: 'cid',
      clientSecret: 'sec',
      openBrowser: (_) async {},
      loopback: HttpLoopbackReceiver(),
    );
    final linking = oauth.link();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await oauth.cancel();
    await expectLater(
        linking,
        throwsA(isA<AdMobLinkException>()
            .having((e) => e.reason, 'reason', AdMobLinkReason.cancelled)));
  });

  late Uri opened;

  AdMobOAuth flow(LoopbackReceiver loopback, http.Client client,
          {Duration? timeout}) =>
      AdMobOAuth(
        clientId: 'cid.apps.googleusercontent.com',
        clientSecret: 'sec-123',
        openBrowser: (u) async => opened = u,
        loopback: loopback,
        httpClient: client,
        timeout: timeout ?? const Duration(minutes: 5),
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
    expect(q['response_type'], 'code');
    expect(q['prompt'], 'consent');
    expect(q['state'], isNotEmpty);
  });

  test('cancelar antes de abrir el puerto acaba al momento, sin esperar',
      () async {
    final loop = _FakeLoopback(() => Completer<Map<String, String>>().future);
    final oauth = AdMobOAuth(
        clientId: 'cid',
        clientSecret: 'sec',
        openBrowser: (u) async {},
        loopback: loop);
    await oauth.cancel();
    await expectLater(
        oauth.link(),
        throwsA(isA<AdMobLinkException>()
            .having((e) => e.reason, 'reason', AdMobLinkReason.cancelled)));
    expect(loop.waitedFor, isNull);
    expect(loop.closed, isTrue);
  });

  test('cancelar durante el canje no devuelve credencial', () async {
    final loop = _FakeLoopback(() async => {'code': 'c', 'state': 'x'});
    late AdMobOAuth oauth;
    late String sentState;
    oauth = AdMobOAuth(
      clientId: 'cid',
      clientSecret: 'sec',
      openBrowser: (u) async => sentState = u.queryParameters['state']!,
      loopback: _FakeLoopback(() async => {'code': 'c', 'state': sentState}),
      httpClient: MockClient((r) async {
        await oauth.cancel();
        return r.url.path.endsWith('token')
            ? _json({'access_token': 'at', 'refresh_token': 'rt'})
            : _json({
                'account': [
                  {'publisherId': 'pub-1'}
                ]
              });
      }),
    );
    expect(loop.closed, isFalse);
    await expectLater(
        oauth.link(),
        throwsA(isA<AdMobLinkException>()
            .having((e) => e.reason, 'reason', AdMobLinkReason.cancelled)));
  });

  test('cancelar cierra el puerto de retorno', () async {
    final loop = _FakeLoopback(() => Completer<Map<String, String>>().future);
    final oauth = AdMobOAuth(
        clientId: 'cid',
        clientSecret: 'sec',
        openBrowser: (u) async {},
        loopback: loop);
    await oauth.cancel();
    expect(loop.closed, isTrue);
  });

  test('por defecto espera 5 minutos la vuelta de Google', () async {
    final loop = _FakeLoopback(() async => {'error': 'access_denied'});
    await expectLater(
        AdMobOAuth(
          clientId: 'cid',
          clientSecret: 'sec',
          openBrowser: (u) async {},
          loopback: loop,
          httpClient: MockClient((r) async => _json({})),
        ).link(),
        throwsA(isA<AdMobLinkException>()));
    expect(loop.waitedFor, const Duration(minutes: 5));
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
        'account': [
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
    expect(tokenBody['client_id'], 'cid.apps.googleusercontent.com');
    expect(tokenBody['client_secret'], 'sec-123');
    expect(tokenBody['code_verifier']!.length, greaterThanOrEqualTo(43));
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

  test('sin cuentas de AdMob en la respuesta, falla con noAccount', () async {
    final loop = _FakeLoopback(() async => {
          'code': 'c',
          'state': opened.queryParameters['state']!,
        });
    final client = MockClient((r) async => r.url.host == 'oauth2.googleapis.com'
        ? _json({'access_token': 'at', 'refresh_token': 'rt'})
        : _json({'account': []}));
    await expectLater(
        flow(loop, client).link(),
        throwsA(isA<AdMobLinkException>()
            .having((e) => e.reason, 'reason', AdMobLinkReason.noAccount)));
    expect(loop.closed, isTrue);
  });

  test('si la API de cuentas falla, es un error de intercambio sin cuerpo',
      () async {
    final loop = _FakeLoopback(() async => {
          'code': 'c',
          'state': opened.queryParameters['state']!,
        });
    final client = MockClient((r) async => r.url.host == 'oauth2.googleapis.com'
        ? _json({'access_token': 'at', 'refresh_token': 'rt'})
        : http.Response('{"error":"PERMISSION_DENIED","x":"at"}', 403));
    Object? caught;
    try {
      await flow(loop, client).link();
    } catch (e) {
      caught = e;
    }
    expect(caught, isA<AdMobLinkException>());
    expect((caught as AdMobLinkException).reason, AdMobLinkReason.exchange);
    expect(caught.toString(), contains('403'));
    expect(caught.toString(), isNot(contains('PERMISSION_DENIED')));
  });

  test(
      'el retorno real en 127.0.0.1 atiende /callback, ignora otras rutas '
      'y devuelve sus consultas',
      () => _realNetwork(() async {
            final rx = HttpLoopbackReceiver();
            final port = await rx.bind();
            final client = HttpClient();
            addTearDown(() async {
              await rx.close();
              client.close(force: true);
            });
            // Una ruta ajena no debe completar la espera ni recibir la vuelta.
            unawaited(() async {
              try {
                final r = await (await client
                        .getUrl(Uri.parse('http://127.0.0.1:$port/otra')))
                    .close();
                await r.drain<void>();
              } catch (_) {}
            }());
            final waiting = rx.next(const Duration(seconds: 5));
            final req = await client.getUrl(Uri.parse(
                'http://127.0.0.1:$port/callback?code=abc&state=xyz'));
            final res = await req.close();
            final body = await res.transform(utf8.decoder).join();
            expect(res.statusCode, 200);
            expect(body, contains('Listo'));
            expect(await waiting, {'code': 'abc', 'state': 'xyz'});
          }));

  test(
      'la página de retorno dice el error cuando Google lo devuelve',
      () => _realNetwork(() async {
            final rx = HttpLoopbackReceiver();
            final port = await rx.bind();
            final client = HttpClient();
            addTearDown(() async {
              await rx.close();
              client.close(force: true);
            });
            final waiting = rx.next(const Duration(seconds: 5));
            final req = await client.getUrl(Uri.parse(
                'http://127.0.0.1:$port/callback?error=access_denied'));
            final res = await req.close();
            final body = await res.transform(utf8.decoder).join();
            expect(body, contains('No se pudo enlazar AdMob'));
            expect(body, isNot(contains('Listo')));
            expect(await waiting, {'error': 'access_denied'});
          }));

  test('sin vuelta a tiempo, el retorno real lanza timeout', () async {
    final rx = HttpLoopbackReceiver();
    await rx.bind();
    addTearDown(rx.close);
    await expectLater(
        rx.next(const Duration(milliseconds: 50)),
        throwsA(isA<AdMobLinkException>()
            .having((e) => e.reason, 'reason', AdMobLinkReason.timeout)));
  });
}
