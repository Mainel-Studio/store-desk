import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Puertos de la escritura de versiones: las peticiones de `kReleaseRequests`
// son, una a una, las de los clientes de las tiendas.

void main() {
  test('App Store: las mismas peticiones que construye AscClient', () {
    const r = kReleaseRequests;
    final date = DateTime.utc(2027, 1, 10, 9);
    expect(
        r.apple
            .releaseType('v1', 'SCHEDULED', earliestReleaseDate: date)
            .toText(),
        AscClient.releaseTypeRequest('v1', 'SCHEDULED',
                earliestReleaseDate: date)
            .toText());
    expect(r.apple.releaseType('v1', 'MANUAL').toText(),
        AscClient.releaseTypeRequest('v1', 'MANUAL').toText());
    expect(r.apple.attachBuild('v1', 'b1').toText(),
        AscClient.attachBuildRequest('v1', 'b1').toText());
    expect(r.apple.enablePhasedRelease('v1').toText(),
        AscClient.enablePhasedReleaseRequest('v1').toText());
    expect(r.apple.disablePhasedRelease('ph1').toText(),
        AscClient.disablePhasedReleaseRequest('ph1').toText());
  });

  test('Google Play: las mismas peticiones que construye PlayClient', () {
    const r = kReleaseRequests;
    const pkg = 'com.ejemplo.app';
    const releases = [
      {
        'name': '43 (2.3.0)',
        'status': 'draft',
        'versionCodes': ['43']
      }
    ];
    expect(r.google.insertEdit(pkg).toText(),
        PlayClient.insertEditRequest(pkg).toText());
    expect(
        r.google.updateTrack(pkg, 'e1', 'production', releases).toText(),
        PlayClient.updateTrackRequest(pkg, 'e1', 'production', releases)
            .toText());
    expect(r.google.commit(pkg, 'e1').toText(),
        PlayClient.commitRequest(pkg, 'e1').toText());
  });

  test('las de textos de una versión son las de Textos', () {
    expect(kReleaseRequests.listing, same(kListingRequests));
  });
}
