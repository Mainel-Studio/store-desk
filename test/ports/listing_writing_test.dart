import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Puertos de la escritura de textos: las peticiones de `kListingRequests`
// son, una a una, las de los clientes de las tiendas.

void main() {
  test('App Store: las mismas peticiones que construye AscClient', () {
    const r = kListingRequests;
    const attrs = {'description': 'Hola'};
    expect(r.apple.createVersion('app1', 'IOS', '2.0').toText(),
        AscClient.createVersionRequest('app1', 'IOS', '2.0').toText());
    expect(
        r.apple
            .createInfoLoc('info1', 'es-ES', const {'name': 'Orbit'}).toText(),
        AscClient.createInfoLocRequest(
            'info1', 'es-ES', const {'name': 'Orbit'}).toText());
    expect(
        r.apple.patchInfoLoc('loc1', const {'subtitle': 'Notas'}).toText(),
        AscClient.patchInfoLocRequest('loc1', const {'subtitle': 'Notas'})
            .toText());
    expect(r.apple.createVersionLoc('v1', 'es-ES', attrs).toText(),
        AscClient.createVersionLocRequest('v1', 'es-ES', attrs).toText());
    expect(r.apple.patchVersionLoc('loc2', attrs).toText(),
        AscClient.patchVersionLocRequest('loc2', attrs).toText());
  });

  test('Google Play: las mismas peticiones que construye PlayClient', () {
    const r = kListingRequests;
    const pkg = 'com.ejemplo.app';
    const full = {
      'title': 'Orbit',
      'shortDescription': 'Notas',
      'fullDescription': 'Descripción',
    };
    expect(r.google.insertEdit(pkg).toText(),
        PlayClient.insertEditRequest(pkg).toText());
    expect(
        r.google.patchListing(
            pkg, 'e1', 'es-ES', const {'title': 'Orbit'}).toText(),
        PlayClient.patchListingRequest(
            pkg, 'e1', 'es-ES', const {'title': 'Orbit'}).toText());
    expect(r.google.putListing(pkg, 'e1', 'es-ES', full).toText(),
        PlayClient.putListingRequest(pkg, 'e1', 'es-ES', full).toText());
    expect(r.google.validate(pkg, 'e1').toText(),
        PlayClient.validateRequest(pkg, 'e1').toText());
    expect(r.google.commit(pkg, 'e1').toText(),
        PlayClient.commitRequest(pkg, 'e1').toText());
  });
}
