import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Peticiones de escritura de la ficha de App Store (spec textos-de-ficha,
// CA-7, CA-14, CA-15, CA-16). Solo se construyen; no se envían.

const _host = 'https://api.appstoreconnect.apple.com';

Map<String, dynamic> _rel(String type, String id) => {
      'data': {'type': type, 'id': id}
    };

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  group('cuerpos', () {
    test('crear versión', () {
      final w = AscClient.createVersionRequest('111', 'IOS', '2.0');
      expect(w.method, 'POST');
      expect(w.url, '$_host/v1/appStoreVersions');
      expect(w.body, {
        'data': {
          'type': 'appStoreVersions',
          'attributes': {'platform': 'IOS', 'versionString': '2.0'},
          'relationships': {'app': _rel('apps', '111')},
        }
      });
    });

    test('alta de localización de info', () {
      final w = AscClient.createInfoLocRequest(
          'info1', 'es-ES', {'name': 'Hola', 'subtitle': 'Sub'});
      expect(w.method, 'POST');
      expect(w.url, '$_host/v1/appInfoLocalizations');
      expect(w.body, {
        'data': {
          'type': 'appInfoLocalizations',
          'attributes': {'locale': 'es-ES', 'name': 'Hola', 'subtitle': 'Sub'},
          'relationships': {'appInfo': _rel('appInfos', 'info1')},
        }
      });
    });

    test('PATCH de localización de info', () {
      final w = AscClient.patchInfoLocRequest('loc1', {'name': 'Nuevo'});
      expect(w.method, 'PATCH');
      expect(w.url, '$_host/v1/appInfoLocalizations/loc1');
      expect(w.body, {
        'data': {
          'type': 'appInfoLocalizations',
          'id': 'loc1',
          'attributes': {'name': 'Nuevo'},
        }
      });
    });

    test('alta de localización de versión', () {
      final w = AscClient.createVersionLocRequest(
          'v1', 'en-US', {'description': 'D', 'keywords': 'a,b'});
      expect(w.method, 'POST');
      expect(w.url, '$_host/v1/appStoreVersionLocalizations');
      expect(w.body, {
        'data': {
          'type': 'appStoreVersionLocalizations',
          'attributes': {
            'locale': 'en-US',
            'description': 'D',
            'keywords': 'a,b'
          },
          'relationships': {'appStoreVersion': _rel('appStoreVersions', 'v1')},
        }
      });
    });

    test('PATCH de localización de versión', () {
      final w = AscClient.patchVersionLocRequest(
          'vl1', {'whatsNew': 'W', 'promotionalText': 'P'});
      expect(w.method, 'PATCH');
      expect(w.url, '$_host/v1/appStoreVersionLocalizations/vl1');
      expect(w.body, {
        'data': {
          'type': 'appStoreVersionLocalizations',
          'id': 'vl1',
          'attributes': {'whatsNew': 'W', 'promotionalText': 'P'},
        }
      });
    });
  });

  group('marcadores', () {
    test('versión nueva: verbatim en el cuerpo y detectado', () {
      final w = AscClient.createVersionLocRequest(
          kNewVersionId, 'en-US', {'description': 'D'});
      expect(
          (w.body['data'] as Map)['relationships']['appStoreVersion']['data']
              ['id'],
          kNewVersionId);
      expect(writeRequestHasPlaceholder(w), isTrue);
      final r = resolveListingPlaceholders(w, {kNewVersionId: 'V9'});
      expect(writeRequestHasPlaceholder(r), isFalse);
      expect(
          (r.body['data'] as Map)['relationships']['appStoreVersion']['data']
              ['id'],
          'V9');
      expect(r.url, '$_host/v1/appStoreVersionLocalizations');
    });

    test('id de localización nueva: verbatim en URL y cuerpo', () {
      final id = newVersionLocId('es-ES');
      final w = AscClient.patchVersionLocRequest(id, {'whatsNew': 'W'});
      expect(w.url, '$_host/v1/appStoreVersionLocalizations/$id');
      expect((w.body['data'] as Map)['id'], id);
      expect(writeRequestHasPlaceholder(w), isTrue);
      final r = resolveListingPlaceholders(w, {id: 'L77'});
      expect(r.url, '$_host/v1/appStoreVersionLocalizations/L77');
      expect((r.body['data'] as Map)['id'], 'L77');
      expect(Uri.parse(r.url).host, 'api.appstoreconnect.apple.com');
    });

    test('una petición sin marcador no lo lleva', () {
      expect(
          writeRequestHasPlaceholder(
              AscClient.patchVersionLocRequest('vl1', {'whatsNew': 'W'})),
          isFalse);
    });
  });

  group('ids reales', () {
    test('con / o @ se codifican y el host no cambia', () {
      for (final bad in ['a/b', 'x@evil.com', '../x', 'a?b#c']) {
        for (final w in [
          AscClient.patchInfoLocRequest(bad, {'name': 'N'}),
          AscClient.patchVersionLocRequest(bad, {'whatsNew': 'W'}),
        ]) {
          final u = Uri.parse(w.url);
          expect(u.host, 'api.appstoreconnect.apple.com', reason: bad);
          expect(u.userInfo, isEmpty);
          expect(u.hasQuery, isFalse);
          expect(u.fragment, isEmpty);
          expect(w.url.endsWith(Uri.encodeComponent(bad)), isTrue);
          expect(u.pathSegments.length, 3);
          expect((w.body['data'] as Map)['id'], bad);
        }
      }
    });
  });

  group('validación', () {
    test('clave desconocida o de otro ámbito se rechaza', () {
      expect(() => AscClient.createInfoLocRequest('i', 'es', {'foo': 'x'}),
          throwsArgumentError);
      expect(
          () => AscClient.createInfoLocRequest('i', 'es', {'description': 'x'}),
          throwsArgumentError);
      expect(() => AscClient.patchInfoLocRequest('i', {'keywords': 'x'}),
          throwsArgumentError);
      expect(() => AscClient.createVersionLocRequest('v', 'es', {'name': 'x'}),
          throwsArgumentError);
      expect(() => AscClient.patchVersionLocRequest('v', {'title': 'x'}),
          throwsArgumentError);
      expect(() => AscClient.patchVersionLocRequest('v', {'locale': 'x'}),
          throwsArgumentError);
    });

    test('PATCH vacío se rechaza', () {
      expect(() => AscClient.patchInfoLocRequest('i', {}), throwsArgumentError);
      expect(
          () => AscClient.patchVersionLocRequest('v', {}), throwsArgumentError);
    });
  });

  group('send', () {
    test('toda petición resuelta llega solo al host de ASC', () async {
      final seen = <Uri>[];
      final mock = MockClient((req) async {
        seen.add(req.url);
        return http.Response('{}', 200);
      });
      final c = AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: mock);
      final newLoc = newVersionLocId('es-ES');
      final reqs = [
        AscClient.createVersionRequest('111', 'IOS', '2.0'),
        AscClient.createInfoLocRequest('i1', 'es-ES', {'name': 'N'}),
        AscClient.patchInfoLocRequest('a/b@c', {'name': 'N'}),
        AscClient.createVersionLocRequest(
            kNewVersionId, 'es-ES', {'description': 'D'}),
        AscClient.patchVersionLocRequest(newLoc, {'whatsNew': 'W'}),
        AscClient.patchVersionLocRequest('x@evil.com', {'whatsNew': 'W'}),
      ];
      for (final w in reqs) {
        await c.send(resolveListingPlaceholders(
            w, {kNewVersionId: 'V9', newLoc: 'L77'}));
      }
      expect(seen, hasLength(reqs.length));
      for (final u in seen) {
        expect(u.scheme, 'https');
        expect(u.host, 'api.appstoreconnect.apple.com');
      }
      expect(seen.map((u) => u.path),
          contains('/v1/appStoreVersionLocalizations/L77'));
      for (final u in seen) {
        expect(u.userInfo, isEmpty);
        expect(u.pathSegments.first, 'v1', reason: '$u');
        expect(u.pathSegments.length, inInclusiveRange(2, 3), reason: '$u');
      }
    });
  });

  group('fix ronda 1', () {
    test('L35: un id casi marcador se codifica en un solo segmento', () {
      const near = 'x{y}/../../v1/apps';
      for (final w in [
        AscClient.patchInfoLocRequest(near, {'name': 'N'}),
        AscClient.patchVersionLocRequest(near, {'whatsNew': 'W'}),
        AscClient.patchVersionLocRequest(
            '{versión nueva/es}/../../apps', {'whatsNew': 'W'}),
      ]) {
        expect(Uri.parse(w.url).pathSegments, hasLength(3), reason: w.url);
        expect(w.url, isNot(contains('/../')), reason: w.url);
        expect(w.url, endsWith('%2Fapps'), reason: w.url);
      }
    });

    test('L34: un id "." o ".." se rechaza', () {
      for (final bad in ['.', '..', '']) {
        expect(() => AscClient.patchInfoLocRequest(bad, {'name': 'N'}),
            throwsArgumentError);
        expect(() => AscClient.patchVersionLocRequest(bad, {'whatsNew': 'W'}),
            throwsArgumentError);
      }
    });

    test('L33: el texto con un marcador llega tal cual tras resolver', () {
      final w = AscClient.patchVersionLocRequest(newVersionLocId('es-ES'),
          {'whatsNew': 'Novedades de la {versión nueva}'});
      final r = resolveListingPlaceholders(w, {newVersionLocId('es-ES'): 'L1'});
      expect(r.url, '$_host/v1/appStoreVersionLocalizations/L1');
      expect(r.body['data']['id'], 'L1');
      expect(r.body['data']['attributes']['whatsNew'],
          'Novedades de la {versión nueva}');
    });
  });
}
