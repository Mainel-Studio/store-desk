import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Marcadores de ids que solo existen tras un paso anterior (plan §0).
void main() {
  test('los marcadores se reconocen y los ids reales no', () {
    expect(isListingPlaceholder(kNewVersionId), isTrue);
    expect(isListingPlaceholder(newVersionLocId('en-US')), isTrue);
    expect(isListingPlaceholder(kGoogleEditId), isTrue);
    expect(isListingPlaceholder('ver-123'), isFalse);
    expect(isListingPlaceholder('{a'), isFalse);
    expect(newVersionLocId('en-US'), isNot(newVersionLocId('fr-FR')));
  });

  test('una petición con un marcador en la URL o en el cuerpo se detecta', () {
    const url = WriteRequest('PATCH',
        'https://api.appstoreconnect.apple.com/v1/x/{versión nueva/en-US}', {});
    final body =
        WriteRequest('POST', 'https://api.appstoreconnect.apple.com/v1/y', {
      'data': {
        'relationships': {
          'appStoreVersion': {
            'data': {'type': 'appStoreVersions', 'id': kNewVersionId}
          }
        }
      }
    });
    const clean = WriteRequest(
        'POST', 'https://api.appstoreconnect.apple.com/v1/y', {'a': 'b'});
    expect(writeRequestHasPlaceholder(url), isTrue);
    expect(writeRequestHasPlaceholder(body), isTrue);
    expect(writeRequestHasPlaceholder(clean), isFalse);
  });

  test('resolver sustituye los marcadores en URL y en los campos id', () {
    final w = WriteRequest(
        'PATCH',
        'https://androidpublisher.googleapis.com/x/edits/$kGoogleEditId/listings/en-US',
        {
          'data': {
            'id': kNewVersionId,
            'relationships': {
              'v': {
                'data': {'id': kNewVersionId}
              }
            }
          }
        });
    final r = resolveListingPlaceholders(
        w, {kGoogleEditId: 'e1', kNewVersionId: 'v9'});
    expect(r.url, endsWith('/edits/e1/listings/en-US'));
    expect(r.body['data']['id'], 'v9');
    expect(r.body['data']['relationships']['v']['data']['id'], 'v9');
    expect(writeRequestHasPlaceholder(r), isFalse);
  });

  test('resolver sin el valor de un marcador lanza StateError', () {
    final w = WriteRequest('POST', 'https://x/$kNewVersionId', const {});
    expect(() => resolveListingPlaceholders(w, const {}), throwsStateError);
  });

  test('fix ronda 1: un marcador codificado en la URL también se detecta', () {
    final w = WriteRequest(
        'POST',
        'https://x/edits/${Uri.encodeComponent(kGoogleEditId)}:commit',
        const {});
    expect(writeRequestHasPlaceholder(w), isTrue);
  });

  test('fix ronda 1: newVersionLocId rechaza un idioma que no sería marcador',
      () {
    for (final bad in ['', 'a/b', 'a{', 'b}']) {
      expect(() => newVersionLocId(bad), throwsArgumentError, reason: bad);
    }
  });

  test('fix ronda 1: los mapas anidados conservan Map<String, dynamic>', () {
    final w = WriteRequest('POST', 'https://x', {
      'data': <String, dynamic>{'id': kNewVersionId}
    });
    final r = resolveListingPlaceholders(w, {kNewVersionId: 'v'});
    expect(r.body['data'], isA<Map<String, dynamic>>());
  });

  group('fix ronda 1 T006/T007', () {
    test('L33/L38: el texto del usuario con un marcador no se toca', () {
      final w = WriteRequest('PATCH', 'https://x/$kGoogleEditId/l', {
        'fullDescription': 'Ya disponible la {edición} 2027',
        'data': {
          'attributes': {'whatsNew': kNewVersionId, 'id2': kNewVersionId}
        }
      });
      final r = resolveListingPlaceholders(w, {kGoogleEditId: 'e1'});
      expect(r.body['fullDescription'], 'Ya disponible la {edición} 2027');
      expect(r.body['data']['attributes']['whatsNew'], kNewVersionId);
      expect(r.body['data']['attributes']['id2'], kNewVersionId);
      expect(r.url, 'https://x/e1/l');
    });

    test('L33/L38: texto con un marcador no cuenta como marcador pendiente',
        () {
      const w = WriteRequest('PATCH', 'https://x/abc', {
        'data': {
          'id': 'abc',
          'attributes': {'description': 'Ver {versión nueva} ya'}
        }
      });
      expect(writeRequestHasPlaceholder(w), isFalse);
    });

    test(
        'L32/L37: el valor que sustituye a un marcador va codificado en la URL',
        () {
      final w = WriteRequest(
          'POST',
          'https://h/edits/$kGoogleEditId:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW&changesNotSentForReview=true',
          const {});
      final r = resolveListingPlaceholders(w, {
        kGoogleEditId:
            'e1:commit?changesInReviewBehavior=CANCEL_IN_REVIEW_AND_SUBMIT#'
      });
      final u = Uri.parse(r.url);
      expect(
          u.queryParameters['changesInReviewBehavior'], 'ERROR_IF_IN_REVIEW');
      expect(u.fragment, isEmpty);
      expect(u.pathSegments, hasLength(2));
    });

    test('L32/L34: un valor vacío, "." o ".." para un marcador se rechaza', () {
      final w =
          WriteRequest('PATCH', 'https://h/v1/x/$kNewVersionId', const {});
      for (final bad in ['', '.', '..']) {
        expect(() => resolveListingPlaceholders(w, {kNewVersionId: bad}),
            throwsArgumentError,
            reason: bad);
      }
    });

    test('L34/L39: encodeListingSegment', () {
      expect(encodeListingSegment('a/b?c'), 'a%2Fb%3Fc');
      expect(encodeListingSegment('x{y}/../../v1'), isNot(contains('/')));
      for (final bad in ['', '.', '..']) {
        expect(() => encodeListingSegment(bad), throwsArgumentError);
      }
    });
  });

  group('fix ronda 2 T006/T007', () {
    test('L42: un id marcador dentro de una lista se detecta y se resuelve',
        () {
      final w = WriteRequest('PATCH', 'https://x/a', {
        'data': [
          {'type': 't', 'id': kNewVersionId}
        ]
      });
      expect(writeRequestHasPlaceholder(w), isTrue);
      final r = resolveListingPlaceholders(w, {kNewVersionId: 'V9'});
      expect(r.body['data'][0]['id'], 'V9');
      expect(writeRequestHasPlaceholder(r), isFalse);
    });

    test('L43: un campo de texto igual a un marcador no cuenta como pendiente',
        () {
      const w = WriteRequest('PATCH', 'https://x/a', {
        'data': {
          'id': 'a',
          'attributes': {'whatsNew': '{versión nueva}'}
        }
      });
      expect(writeRequestHasPlaceholder(w), isFalse);
    });

    test('L44: un id que solo contiene un marcador no se toca', () {
      const w = WriteRequest('PATCH', 'https://x/a', {
        'data': {'id': 'L{edición}'}
      });
      expect(writeRequestHasPlaceholder(w), isFalse);
      final r = resolveListingPlaceholders(w, {kGoogleEditId: 'e9'});
      expect(r.body['data']['id'], 'L{edición}');
    });
  });

  test('marcadores de la info nueva: se reconocen y no se mezclan', () {
    expect(kNewInfoId, '{info nueva}');
    expect(newInfoLocId('en-US'), '{info nueva/en-US}');
    expect(isListingPlaceholder(kNewInfoId), isTrue);
    expect(isListingPlaceholder(newInfoLocId('en-US')), isTrue);
    expect(newInfoLocId('en-US'), isNot(newVersionLocId('en-US')));
    expect(newInfoLocId('en-US'), isNot(newInfoLocId('fr-FR')));
    for (final bad in ['', 'a/b', 'a{', 'a}', '/']) {
      expect(() => newInfoLocId(bad), throwsArgumentError);
    }
    const url = WriteRequest(
        'PATCH', 'https://x/v1/appInfoLocalizations/{info nueva/en-US}', {});
    expect(writeRequestHasPlaceholder(url), isTrue);
    final body = WriteRequest('POST', 'https://x/v1/y', {
      'data': {
        'relationships': {
          'appInfo': {
            'data': {'type': 'appInfos', 'id': kNewInfoId}
          }
        }
      }
    });
    expect(writeRequestHasPlaceholder(body), isTrue);
    final r = resolveListingPlaceholders(url, {newInfoLocId('en-US'): 'il9'});
    expect(r.url, endsWith('/appInfoLocalizations/il9'));
    final rb = resolveListingPlaceholders(body, {kNewInfoId: 'i9'});
    expect(rb.body['data']['relationships']['appInfo']['data']['id'], 'i9');
    // `{info nueva/xx}` y `{versión nueva/xx}` son valores distintos.
    final both = WriteRequest('PATCH',
        'https://x/${newInfoLocId('xx')}/${newVersionLocId('xx')}', {});
    final rr = resolveListingPlaceholders(
        both, {newInfoLocId('xx'): 'I', newVersionLocId('xx'): 'V'});
    expect(rr.url, 'https://x/I/V');
  });
}
