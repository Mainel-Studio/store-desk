import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

const _base =
    'https://androidpublisher.googleapis.com/androidpublisher/v3/applications';

const _full = {
  'title': 'Orbit',
  'shortDescription': 'Notes',
  'fullDescription': 'Take notes.',
};

void main() {
  group('PlayClient listing write builders', () {
    test('insertEditRequest: POST edits con cuerpo vacío', () {
      final w = PlayClient.insertEditRequest('com.x');
      expect(w.method, 'POST');
      expect(w.url, '$_base/com.x/edits');
      expect(w.body, isEmpty);
    });

    test('patchListingRequest: PATCH con el marcador intacto', () {
      final w = PlayClient.patchListingRequest(
          'com.x', kGoogleEditId, 'es-ES', {'title': 'Órbita'});
      expect(w.method, 'PATCH');
      expect(w.url, '$_base/com.x/edits/{edición}/listings/es-ES');
      expect(w.body, {'language': 'es-ES', 'title': 'Órbita'});
      expect(writeRequestHasPlaceholder(w), isTrue);
    });

    test('putListingRequest: PUT con los tres campos y el idioma', () {
      final w =
          PlayClient.putListingRequest('com.x', kGoogleEditId, 'fr-FR', _full);
      expect(w.method, 'PUT');
      expect(w.url, '$_base/com.x/edits/{edición}/listings/fr-FR');
      expect(w.body, {..._full, 'language': 'fr-FR'});
    });

    test('validateRequest y commitRequest', () {
      final v = PlayClient.validateRequest('com.x', 'e1');
      expect(v.method, 'POST');
      expect(v.url, '$_base/com.x/edits/e1:validate');
      expect(v.body, isEmpty);
      final c = PlayClient.commitRequest('com.x', 'e1');
      expect(c.method, 'POST');
      expect(c.url,
          '$_base/com.x/edits/e1:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW&changesNotSentForReview=true');
      expect(c.body, isEmpty);
    });

    test('commit lleva ERROR_IF_IN_REVIEW con marcador y con id real', () {
      for (final id in [kGoogleEditId, 'abc', 'a/b?c#d@e']) {
        final c = PlayClient.commitRequest('com.x', id);
        expect(
            Uri.parse(c.url.replaceAll(kGoogleEditId, 'x')).queryParameters, {
          'changesInReviewBehavior': 'ERROR_IF_IN_REVIEW',
          'changesNotSentForReview': 'true',
        });
      }
    });

    test('el marcador se sustituye y queda una URL válida', () {
      for (final w in [
        PlayClient.patchListingRequest(
            'com.x', kGoogleEditId, 'es-ES', {'title': 't'}),
        PlayClient.putListingRequest('com.x', kGoogleEditId, 'es-ES', _full),
        PlayClient.validateRequest('com.x', kGoogleEditId),
        PlayClient.commitRequest('com.x', kGoogleEditId),
      ]) {
        expect(writeRequestHasPlaceholder(w), isTrue);
        final r = resolveListingPlaceholders(w, {kGoogleEditId: 'edit-9'});
        expect(writeRequestHasPlaceholder(r), isFalse);
        final u = Uri.parse(r.url);
        expect(u.host, 'androidpublisher.googleapis.com');
        expect(r.url, startsWith('$_base/com.x/edits/edit-9'));
      }
    });

    test('pkg, idioma e id con / ? # @ se codifican', () {
      const nasty = 'a/b?c#d@e';
      final enc = Uri.encodeComponent(nasty);
      for (final w in [
        PlayClient.insertEditRequest(nasty),
        PlayClient.patchListingRequest(nasty, nasty, nasty, {'title': 't'}),
        PlayClient.putListingRequest(nasty, nasty, nasty, _full),
        PlayClient.validateRequest(nasty, nasty),
        PlayClient.commitRequest(nasty, nasty),
      ]) {
        expect(w.url, startsWith('$_base/$enc/edits'));
        final u = Uri.parse(w.url);
        expect(u.host, 'androidpublisher.googleapis.com');
        expect(u.fragment, isEmpty);
        expect(u.userInfo, isEmpty);
      }
      expect(
          PlayClient.patchListingRequest(nasty, nasty, nasty, {'title': 't'})
              .url,
          '$_base/$enc/edits/$enc/listings/$enc');
    });

    test('atributos inválidos se rechazan', () {
      expect(() => PlayClient.patchListingRequest('com.x', 'e', 'es', {}),
          throwsArgumentError);
      expect(
          () =>
              PlayClient.patchListingRequest('com.x', 'e', 'es', {'name': 'x'}),
          throwsArgumentError);
      expect(
          () => PlayClient.patchListingRequest(
              'com.x', 'e', 'es', {'title': 't', 'video': 'x'}),
          throwsArgumentError);
    });

    test('un PUT incompleto o con campos ajenos se rechaza', () {
      for (final k in _full.keys) {
        final partial = {..._full}..remove(k);
        expect(() => PlayClient.putListingRequest('com.x', 'e', 'fr', partial),
            throwsArgumentError,
            reason: 'sin $k');
      }
      expect(
          () => PlayClient.putListingRequest(
              'com.x', 'e', 'fr', {..._full, 'video': 'x'}),
          throwsArgumentError);
    });

    test('send solo llega a androidpublisher.googleapis.com', () async {
      final keys = await TestKeys.generate();
      final hosts = <String>[];
      final requests = <http.Request>[];
      final mock = MockClient((req) async {
        requests.add(req);
        hosts.add(req.url.host);
        if (req.url.path == '/token') return http.Response(googleToken(), 200);
        return http.Response('{}', 200,
            headers: {'content-type': 'application/json'});
      });
      final c = PlayClient(
          GoogleCredentials(
              'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
          httpClient: mock);
      const nasty = 'a/b?c#d@e';
      final builders = [
        PlayClient.insertEditRequest(nasty),
        PlayClient.patchListingRequest(
            nasty, kGoogleEditId, nasty, {'title': 't'}),
        PlayClient.putListingRequest(nasty, kGoogleEditId, nasty, _full),
        PlayClient.validateRequest(nasty, kGoogleEditId),
        PlayClient.commitRequest(nasty, kGoogleEditId),
      ];
      for (final w in builders) {
        await c.send(w.url.contains(kGoogleEditId)
            ? resolveListingPlaceholders(w, {kGoogleEditId: 'edit-1'})
            : w);
      }
      final api = requests.where((r) => r.url.path != '/token').toList();
      expect(api, hasLength(5));
      expect(api.map((r) => r.url.host).toSet(),
          {'androidpublisher.googleapis.com'});
      expect(api.last.url.queryParameters['changesInReviewBehavior'],
          'ERROR_IF_IN_REVIEW');
      expect(api.last.url.path, endsWith('/edits/edit-1:commit'));
    });
  });

  group('fix ronda 1', () {
    test('L40: un id de edición casi marcador se codifica', () {
      final w = PlayClient.validateRequest('com.x', '{edición}/../../other');
      expect(w.url,
          '$_base/com.x/edits/%7Bedici%C3%B3n%7D%2F..%2F..%2Fother:validate');
    });

    test('L39: idioma, paquete o edición "." / ".." / vacío se rechazan', () {
      for (final bad in ['.', '..', '']) {
        expect(
            () => PlayClient.patchListingRequest(
                'com.x', 'e1', bad, {'title': 't'}),
            throwsArgumentError);
        expect(() => PlayClient.putListingRequest('com.x', 'e1', bad, _full),
            throwsArgumentError);
        expect(() => PlayClient.insertEditRequest(bad), throwsArgumentError);
        expect(
            () =>
                PlayClient.patchListingRequest(bad, 'e1', 'es', {'title': 't'}),
            throwsArgumentError);
        expect(() => PlayClient.putListingRequest(bad, 'e1', 'es', _full),
            throwsArgumentError);
        expect(
            () => PlayClient.validateRequest(bad, 'e1'), throwsArgumentError);
        expect(() => PlayClient.commitRequest(bad, kGoogleEditId),
            throwsArgumentError);
        expect(
            () => PlayClient.commitRequest('com.x', bad), throwsArgumentError);
      }
    });

    test('L37: un id de edición hostil no cambia ERROR_IF_IN_REVIEW', () {
      final r = resolveListingPlaceholders(
          PlayClient.commitRequest('com.x', kGoogleEditId), {
        kGoogleEditId:
            'e1:commit?changesInReviewBehavior=CANCEL_IN_REVIEW_AND_SUBMIT#'
      });
      final u = Uri.parse(r.url);
      expect(u.queryParameters, {
        'changesInReviewBehavior': 'ERROR_IF_IN_REVIEW',
        'changesNotSentForReview': 'true',
      });
      expect(u.fragment, isEmpty);
    });

    test('L38: el texto con un marcador llega tal cual tras resolver', () {
      final w = PlayClient.patchListingRequest('com.x', kGoogleEditId, 'es-ES',
          {'fullDescription': 'Ya disponible la {edición} 2027'});
      final r = resolveListingPlaceholders(w, {kGoogleEditId: 'e9'});
      expect(r.body['fullDescription'], 'Ya disponible la {edición} 2027');
      expect(r.url, '$_base/com.x/edits/e9/listings/es-ES');
    });
  });
}
