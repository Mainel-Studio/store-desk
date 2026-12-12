// Enlace de la cuenta de AdMob (spec admob-ciclo2): consentimiento de Google
// en el navegador, con PKCE (S256) y retorno en un puerto libre de
// 127.0.0.1. El resultado es la credencial que guarda el llavero.
//
// Ningún error lleva el código, el token ni el secreto: solo el motivo y un
// texto fijo con el estado HTTP.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'admob_client.dart';

const kAdMobScope = 'https://www.googleapis.com/auth/admob.readonly';
const _authEndpoint = 'https://accounts.google.com/o/oauth2/v2/auth';
const _tokenEndpoint = 'https://oauth2.googleapis.com/token';
const _accountsEndpoint = 'https://admob.googleapis.com/v1/accounts';

enum AdMobLinkReason {
  cancelled,
  timeout,
  stateMismatch,
  noRefreshToken,
  noAccount,
  exchange,
}

class AdMobLinkException implements Exception {
  AdMobLinkException(this.reason, this.message);

  final AdMobLinkReason reason;

  /// Texto fijo, sin valores de la credencial.
  final String message;

  @override
  String toString() => message;
}

/// Recibe la vuelta de Google en un puerto local. Seam para los tests.
abstract interface class LoopbackReceiver {
  /// Abre el puerto y devuelve el número.
  Future<int> bind();

  /// Espera la primera vuelta en `/callback` y devuelve sus consultas.
  Future<Map<String, String>> next(Duration timeout);

  Future<void> close();
}

class HttpLoopbackReceiver implements LoopbackReceiver {
  HttpServer? _server;

  @override
  Future<int> bind() async {
    final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = s;
    return s.port;
  }

  @override
  Future<Map<String, String>> next(Duration timeout) async {
    final s = _server;
    if (s == null) {
      throw AdMobLinkException(
          AdMobLinkReason.cancelled, 'El enlace no está abierto.');
    }
    final HttpRequest req;
    try {
      req = await s.where((r) => r.uri.path == '/callback').first.timeout(
          timeout,
          onTimeout: () => throw AdMobLinkException(AdMobLinkReason.timeout,
              'El enlace caducó sin respuesta de Google.'));
    } on StateError {
      throw AdMobLinkException(
          AdMobLinkReason.cancelled, 'El enlace se cerró antes de terminar.');
    }
    final params = Map<String, String>.of(req.uri.queryParameters);
    // La página dice el error de Google en vez de «Listo» cuando lo hubo.
    final failed = params.containsKey('error');
    req.response
      ..statusCode = 200
      ..headers.contentType = ContentType.html
      ..write('<!doctype html><meta charset="utf-8">'
          '<p>${failed ? 'No se pudo enlazar AdMob: Google devolvió un error. Puedes cerrar esta ventana y volver a intentarlo.' : 'Listo. Ya puedes cerrar esta ventana.'}</p>');
    await req.response.close();
    return params;
  }

  @override
  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
  }
}

class AdMobOAuth {
  AdMobOAuth({
    required this.clientId,
    required this.clientSecret,
    required this.openBrowser,
    LoopbackReceiver? loopback,
    http.Client? httpClient,
    this.timeout = const Duration(minutes: 5),
    Random? random,
  })  : _loopback = loopback ?? HttpLoopbackReceiver(),
        _http = httpClient ?? http.Client(),
        _random = random ?? Random.secure();

  final String clientId;
  final String clientSecret;

  /// Abre la página de consentimiento (el navegador del sistema).
  final Future<void> Function(Uri url) openBrowser;

  /// Cuánto se espera a que Google devuelva la vuelta.
  final Duration timeout;

  final LoopbackReceiver _loopback;
  final http.Client _http;
  final Random _random;

  String _randomUrlToken(int bytes) => base64Url
      .encode(List<int>.generate(bytes, (_) => _random.nextInt(256)))
      .replaceAll('=', '');

  bool _cancelled = false;

  /// Corta el enlace: [link] acaba con [AdMobLinkReason.cancelled], el puerto
  /// se cierra y no se devuelve ninguna credencial, se pulse antes de abrir
  /// el puerto, mientras se espera a Google o durante el canje.
  Future<void> cancel() {
    _cancelled = true;
    return _loopback.close();
  }

  void _stopIfCancelled() {
    if (_cancelled) {
      throw AdMobLinkException(
          AdMobLinkReason.cancelled, 'Se canceló el enlace.');
    }
  }

  /// Hace el enlace completo y devuelve la credencial, con el id de editor de
  /// la primera cuenta. Cierra el puerto de retorno siempre.
  Future<AdMobCredentials> link() async {
    final verifier = _randomUrlToken(32);
    final challenge = base64Url
        .encode(sha256.convert(ascii.encode(verifier)).bytes)
        .replaceAll('=', '');
    final state = _randomUrlToken(16);
    try {
      _stopIfCancelled();
      final port = await _loopback.bind();
      _stopIfCancelled();
      final redirect = 'http://127.0.0.1:$port/callback';
      await openBrowser(Uri.parse(_authEndpoint).replace(queryParameters: {
        'client_id': clientId,
        'redirect_uri': redirect,
        'response_type': 'code',
        'scope': kAdMobScope,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'access_type': 'offline',
        'prompt': 'consent',
        'state': state,
      }));
      final q = await _loopback.next(timeout);
      _stopIfCancelled();
      if (q['error'] != null) {
        throw AdMobLinkException(
            AdMobLinkReason.cancelled, 'Se canceló el enlace en Google.');
      }
      final code = q['code'];
      if (code == null || q['state'] != state) {
        throw AdMobLinkException(AdMobLinkReason.stateMismatch,
            'La respuesta de Google no corresponde a este enlace.');
      }

      final r = await _http.post(Uri.parse(_tokenEndpoint), body: {
        'grant_type': 'authorization_code',
        'code': code,
        'code_verifier': verifier,
        'client_id': clientId,
        'client_secret': clientSecret,
        'redirect_uri': redirect,
      });
      if (r.statusCode >= 400) {
        throw AdMobLinkException(AdMobLinkReason.exchange,
            'Google no aceptó el enlace (HTTP ${r.statusCode}).');
      }
      _stopIfCancelled();
      final tokens = jsonDecode(r.body) as Map<String, dynamic>;
      final refresh = tokens['refresh_token'];
      final access = tokens['access_token'];
      if (refresh is! String || refresh.isEmpty || access is! String) {
        throw AdMobLinkException(AdMobLinkReason.noRefreshToken,
            'Google no devolvió una autorización de larga duración. Vuelve a intentarlo.');
      }

      final a = await _http.get(Uri.parse(_accountsEndpoint),
          headers: {'Authorization': 'Bearer $access'});
      if (a.statusCode >= 400) {
        throw AdMobLinkException(AdMobLinkReason.exchange,
            'AdMob no devolvió la cuenta (HTTP ${a.statusCode}).');
      }
      // accounts.list devuelve la lista en `account` (singular).
      final accounts =
          (jsonDecode(a.body) as Map<String, dynamic>)['account'] as List?;
      final first = accounts == null || accounts.isEmpty
          ? null
          : accounts.first as Map<String, dynamic>;
      final publisher = first?['publisherId'];
      _stopIfCancelled();
      if (publisher is! String || publisher.isEmpty) {
        throw AdMobLinkException(AdMobLinkReason.noAccount,
            'Esta cuenta de Google no tiene una cuenta de AdMob.');
      }
      return AdMobCredentials(
        clientId: clientId,
        clientSecret: clientSecret,
        refreshToken: refresh,
        publisherId: publisher,
      );
    } finally {
      await _loopback.close();
    }
  }
}
