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

  group('Google: commit y revisión (Manel, 2026-12-11)', () {
    late TestKeys keys;
    setUpAll(() async => keys = await TestKeys.generate());

    PlayClient playWith(List<String> urls, http.Response Function(int) reply) {
      var n = 0;
      return PlayClient(
          GoogleCredentials(
              'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
          httpClient: MockClient((r) async {
        if (r.url.host == 'oauth2.test') {
          return http.Response('{"access_token":"t","expires_in":3600}', 200);
        }
        urls.add('${r.url}');
        return reply(++n);
      }), retryDelay: (_) async {});
    }

    test('el commit no lleva changesNotSentForReview: se envía a revisión', () {
      final w = PlayClient.commitRequest('com.x', 'e1');
      expect(Uri.parse(w.url).queryParameters,
          {'changesInReviewBehavior': 'ERROR_IF_IN_REVIEW'});
    });

    test('si Google pide changesNotSentForReview=true, se repite con él',
        () async {
      final urls = <String>[];
      final play = playWith(
          urls,
          (n) => n == 1
              ? http.Response(
                  '{"error":{"code":400,"message":"Changes cannot be sent for '
                  'review automatically. Please set the query parameter '
                  'changesNotSentForReview to true."}}',
                  400)
              : http.Response('{"id":"e1"}', 200));
      await play.send(PlayClient.commitRequest('com.x', 'e1'));
      expect(urls, hasLength(2));
      expect(Uri.parse(urls[1]).queryParameters, {
        'changesInReviewBehavior': 'ERROR_IF_IN_REVIEW',
        'changesNotSentForReview': 'true',
      });
    });

    test('otros 400 del commit no se repiten', () async {
      final urls = <String>[];
      final play = playWith(
          urls,
          (_) => http.Response(
              '{"error":{"code":400,"message":"Changes are in review."}}',
              400));
      await expectLater(play.send(PlayClient.commitRequest('com.x', 'e1')),
          throwsA(isA<ApiException>()));
      expect(urls, hasLength(1));
    });

    test('la misma petición fuera de un commit no se repite', () async {
      final urls = <String>[];
      final play = playWith(
          urls,
          (_) => http.Response(
              '{"error":{"code":400,"message":"Please set the query '
              'parameter changesNotSentForReview to true."}}',
              400));
      await expectLater(play.send(PlayClient.validateRequest('com.x', 'e1')),
          throwsA(isA<ApiException>()));
      expect(urls, hasLength(1));
    });

    test('el aviso antiguo de Google sigue traducido', () {
      final e = ApiException.fromGoogle(
          400,
          '{"error":{"message":"Changes are sent for review automatically. '
          'The query parameter changesNotSentForReview must not be set."}}');
      expect(e.text?.code, CoreCode.googleAutoReview);
    });
  });

  group('Google: cuotas diarias (Manel, 2026-12-11)', () {
    const saveQuota = '{"error":{"code":403,"message":"Daily save quota '
        'exceeded.","errors":[{"reason":"publishingDailySaveQuotaExceeded"}]}}';
    const queryQuota = r'{"error":{"code":429,"message":"Quota exceeded '
        r"for quota metric 'Queries' and limit 'Queries per day' of service "
        r"""'androidpublisher.googleapis.com'","errors":[{"reason":"""
        r'"rateLimitExceeded"}]}}';
    const minuteQuota = r'{"error":{"code":429,"message":"Quota exceeded '
        r"""for quota metric 'Queries' and limit 'Queries per minute'"}}""";

    test('el 403 de commits del día se explica', () {
      final e = ApiException.fromGoogle(403, saveQuota);
      expect(e.status, 403);
      expect(e.text?.code, CoreCode.googleDailySaveQuota);
    });

    test('el 429 de consultas del día se explica y no se repite', () async {
      final waits = <Duration>[];
      var n = 0;
      final r = await sendWithRetry(() async {
        n++;
        return http.Response(queryQuota, 429);
      }, method: 'GET', wait: (d) async => waits.add(d));
      expect(n, 1);
      expect(waits, isEmpty);
      expect(ApiException.fromGoogle(r.statusCode, r.body).text?.code,
          CoreCode.googleDailyQueryQuota);
    });

    test('el 429 por minuto se sigue repitiendo', () async {
      var n = 0;
      await sendWithRetry(() async {
        n++;
        return http.Response(minuteQuota, 429);
      }, method: 'GET', wait: (_) async {});
      expect(n, kRetryDelays.length + 1);
      expect(ApiException.fromGoogle(429, minuteQuota).text, isNull);
    });

    test('otros 403 siguen con el mensaje de Google', () {
      final e = ApiException.fromGoogle(
          403,
          '{"error":{"code":403,"message":"The caller does not have '
          'permission"}}');
      expect(e.text, isNull);
      expect(e.message, 'The caller does not have permission');
    });
  });
}
