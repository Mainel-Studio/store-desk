import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Puertos de la escritura de capturas: las peticiones de `kShotRequests`
// son, una a una, las de los clientes de las tiendas.

void main() {
  test('App Store: las mismas peticiones que construye AscClient', () {
    const r = kShotRequests;
    expect(
        r.apple
            .reserveImage('lib1', 'a.png', 1234, category: 'CREATIVE_ASSETS')
            .toText(),
        AscClient.reserveImageRequest('lib1', 'a.png', 1234,
                category: 'CREATIVE_ASSETS')
            .toText());
    expect(r.apple.commitImage('as1').toText(),
        AscClient.commitImageRequest('as1').toText());
    expect(
        r.apple
            .createPlacement('loc1', 'g1', 'as1',
                placementType: kAppleScreenshot)
            .toText(),
        AscClient.createPlacementRequest('loc1', 'g1', 'as1',
                placementType: kAppleScreenshot)
            .toText());
    expect(r.apple.deletePlacement('p1').toText(),
        AscClient.deletePlacementRequest('p1').toText());
    expect(r.apple.orderPlacements('loc1', 'g1', ['p1', 'p2']).toText(),
        AscClient.orderPlacementsRequest('loc1', 'g1', ['p1', 'p2']).toText());
  });

  test('App Store: lee las operaciones de subida de la reserva', () {
    final resp = <String, dynamic>{
      'data': {
        'id': 'as1',
        'attributes': {
          'uploadOperations': [
            {
              'method': 'PUT',
              'url': 'https://subida.example/1',
              'offset': 0,
              'length': 10,
              'requestHeaders': [
                {'name': 'Content-Type', 'value': 'image/png'}
              ],
            }
          ],
        },
      },
    };
    final ops = kShotRequests.apple.uploadOperationsOf(resp);
    final want = AscClient.uploadOperationsOf(resp);
    expect(ops, hasLength(1));
    expect(ops.single.method, want.single.method);
    expect(ops.single.url, want.single.url);
    expect(ops.single.offset, want.single.offset);
    expect(ops.single.length, want.single.length);
    expect(ops.single.headers, want.single.headers);
  });

  test('Google Play: las mismas peticiones que construye PlayClient', () {
    const r = kShotRequests;
    const pkg = 'com.ejemplo.app';
    expect(r.google.insertEdit(pkg).toText(),
        PlayClient.insertEditRequest(pkg).toText());
    expect(
        r.google
            .deleteAllShots(pkg, 'e1', 'es-ES', 'phoneScreenshots')
            .toText(),
        PlayClient.deleteAllShotsRequest(pkg, 'e1', 'es-ES', 'phoneScreenshots')
            .toText());
    expect(r.google.validate(pkg, 'e1').toText(),
        PlayClient.validateRequest(pkg, 'e1').toText());
    expect(r.google.commit(pkg, 'e1').toText(),
        PlayClient.commitRequest(pkg, 'e1').toText());
  });
}
