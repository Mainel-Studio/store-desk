import 'dart:io' show SocketException;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Reintentos ante respuestas pasajeras de las tiendas (429, 503...): spec
// gestion-de-versiones, fase 5c. Nada llega a una tienda.

void main() {
  group('qué se repite', () {
    test('429 y 503 siempre; 500/502/504 solo si no es POST', () {
      for (final m in ['GET', 'POST', 'PATCH', 'PUT', 'DELETE']) {
        expect(shouldRetryStatus(m, 429), isTrue, reason: m);
        expect(shouldRetryStatus(m, 503), isTrue, reason: m);
        expect(shouldRetryStatus(m, 400), isFalse, reason: m);
        expect(shouldRetryStatus(m, 409), isFalse, reason: m);
      }
      expect(shouldRetryStatus('POST', 500), isFalse);
      expect(shouldRetryStatus('POST', 502), isFalse);
      expect(shouldRetryStatus('PATCH', 502), isTrue);
      expect(shouldRetryStatus('PUT', 504), isTrue);
    });

    test('el commit de Google solo se repite con 429', () {
      expect(shouldRetryStatus('POST', 429, commit: true), isTrue);
      expect(shouldRetryStatus('POST', 503, commit: true), isFalse);
      expect(
          shouldRetryNetworkError('POST', const SocketException('x'),
              commit: true),
          isFalse);
    });

    test('fallos de red: solo si repetir no duplica nada', () {
      expect(
          shouldRetryNetworkError('PUT', const SocketException('x')), isTrue);
      expect(shouldRetryNetworkError('GET', http.ClientException('x')), isTrue);
      expect(
          shouldRetryNetworkError('POST', const SocketException('x')), isFalse);
      expect(shouldRetryNetworkError('GET', StateError('x')), isFalse);
    });
  });

  group('sendWithRetry', () {
    test('espera 2, 5, 15 y 30 s y devuelve la última respuesta', () async {
      final waits = <Duration>[];
      var n = 0;
      final r = await sendWithRetry(() async {
        n++;
        return http.Response('', 503);
      }, method: 'POST', wait: (d) async => waits.add(d));
      expect(r.statusCode, 503);
      expect(n, 5);
      expect(waits, kRetryDelays);
    });

    test('respeta Retry-After, con tope', () async {
      final waits = <Duration>[];
      var n = 0;
      await sendWithRetry(() async {
        n++;
        return n == 1
            ? http.Response('', 429, headers: {'retry-after': '7'})
            : n == 2
                ? http.Response('', 429, headers: {'retry-after': '999'})
                : http.Response('{}', 200);
      }, method: 'GET', wait: (d) async => waits.add(d));
      expect(waits, [const Duration(seconds: 7), kMaxRetryAfter]);
    });
  });

  group('clientes', () {
    late TestKeys keys;
    setUpAll(() async => keys = await TestKeys.generate());

    test('App Store: un 503 al enviar se repite y luego sale bien', () async {
      final waits = <Duration>[];
      var n = 0;
      final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
          httpClient: MockClient((r) async {
            n++;
            return n < 3
                ? http.Response('{"errors":[]}', 503)
                : http.Response('{"data":{"id":"x"}}', 201);
          }),
          retryDelay: (d) async => waits.add(d));
      final j = await asc.send(const WriteRequest(
          'POST', 'https://api.appstoreconnect.apple.com/v1/x', {}));
      expect((j['data'] as Map)['id'], 'x');
      expect(waits, kRetryDelays.take(2));
    });

    test('App Store: la subida de bytes también se repite', () async {
      var n = 0;
      final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
          httpClient: MockClient((r) async {
        n++;
        return http.Response('', n == 1 ? 503 : 200);
      }), retryDelay: (_) async {});
      await asc.uploadParts([
        const UploadOperation(
            method: 'PUT',
            url: 'https://x.apple.com/u',
            offset: 0,
            length: 3,
            headers: {})
      ], [
        1,
        2,
        3
      ]);
      expect(n, 2);
    });

    test('Google: el commit con 503 no se repite', () async {
      var commits = 0;
      final play = PlayClient(
          GoogleCredentials(
              'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
          httpClient: MockClient((r) async {
        if (r.url.host == 'oauth2.test') {
          return http.Response('{"access_token":"t","expires_in":3600}', 200);
        }
        commits++;
        return http.Response('{"error":{"message":"busy"}}', 503);
      }), retryDelay: (_) async {});
      await expectLater(play.send(PlayClient.commitRequest('com.x', 'e1')),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 503)));
      expect(commits, 1);
    });
  });

  group('Google sin enviar a revisión', () {
    test('el commit lleva changesNotSentForReview=true', () {
      final w = PlayClient.commitRequest('com.x', 'e1');
      expect(Uri.parse(w.url).queryParameters, {
        'changesInReviewBehavior': 'ERROR_IF_IN_REVIEW',
        'changesNotSentForReview': 'true',
      });
    });

    test('si Google no lo admite, se explica en vez del texto en inglés', () {
      final e = ApiException.fromGoogle(
          400,
          '{"error":{"message":"Changes are sent for review automatically. '
          'The query parameter changesNotSentForReview must not be set."}}');
      expect(e.text?.code, CoreCode.googleAutoReview);
      expect(e.message, contains('No se ha aplicado nada'));
    });
  });
}
