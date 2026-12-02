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

  test('resolver sustituye los marcadores en URL y cuerpo', () {
    final w = WriteRequest(
        'PATCH',
        'https://androidpublisher.googleapis.com/x/edits/$kGoogleEditId/listings/en-US',
        {
          'ids': [kNewVersionId]
        });
    final r = resolveListingPlaceholders(
        w, {kGoogleEditId: 'e1', kNewVersionId: 'v9'});
    expect(r.url, endsWith('/edits/e1/listings/en-US'));
    expect(r.body['ids'], ['v9']);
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
}
