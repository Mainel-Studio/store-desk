import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

const _template = 'https://is1-ssl.mzstatic.com/image/thumb/a/{w}x{h}bb.{f}';

String _builds(List<Map<String, dynamic>> data) => jsonEncode({'data': data});

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  AscClient asc(FakeStore s) =>
      AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: s.client);
  PlayClient play(FakeStore s) => PlayClient(
      GoogleCredentials('svc@proyecto.iam.gserviceaccount.com', keys.rsaPem,
          'https://oauth2.test/token'),
      httpClient: s.client);

  group('AscClient.appIconUrl', () {
    test('usa el icono APP_STORE del último build', () async {
      final s = FakeStore([
        Route(
            'GET',
            '/v1/builds',
            _builds([
              {'type': 'builds', 'id': 'b1', 'attributes': {}}
            ]),
            query: {
              'filter[app]': '111',
              'sort': '-uploadedDate',
              'limit': '1',
            }),
        Route(
            'GET',
            '/v1/builds/b1/icons',
            jsonEncode({
              'data': [
                {
                  'type': 'buildIcons',
                  'id': 'i1',
                  'attributes': {
                    'iconType': 'MESSAGES_APP_STORE',
                    'iconAsset': {
                      'templateUrl': 'https://x.test/messages.{f}',
                      'width': 1024,
                      'height': 1024
                    }
                  }
                },
                {
                  'type': 'buildIcons',
                  'id': 'i2',
                  'attributes': {
                    'iconType': 'APP_STORE',
                    'iconAsset': {
                      'templateUrl': _template,
                      'width': 1024,
                      'height': 1024
                    }
                  }
                },
              ]
            })),
      ]);
      expect(await asc(s).appIconUrl('111'),
          'https://is1-ssl.mzstatic.com/image/thumb/a/512x512bb.png');
      expect(
          s.requests.where((r) => r.url.host == 'itunes.apple.com'), isEmpty);
    });

    test('sin builds usa la ficha pública y no envía el token', () async {
      final s = FakeStore([
        Route('GET', '/v1/builds', _builds([])),
        Route(
            'GET',
            '/lookup',
            jsonEncode({
              'resultCount': 1,
              'results': [
                {
                  'artworkUrl100': 'https://is1-ssl.mzstatic.com/100.jpg',
                  'artworkUrl512': 'https://is1-ssl.mzstatic.com/512.jpg'
                }
              ]
            }),
            query: {'id': '111'}),
      ]);
      expect(await asc(s).appIconUrl('111'),
          'https://is1-ssl.mzstatic.com/512.jpg');
      final lookup = s.requests.singleWhere((r) => r.url.path == '/lookup');
      expect(lookup.url.host, 'itunes.apple.com');
      expect(lookup.headers.containsKey('Authorization'), isFalse);
    });

    test('sin build ni ficha pública devuelve null', () async {
      final s = FakeStore([
        Route('GET', '/v1/builds', _builds([])),
        Route('GET', '/lookup', jsonEncode({'resultCount': 0, 'results': []})),
      ]);
      expect(await asc(s).appIconUrl('111'), isNull);
    });

    test('plantillas: tamaño acotado, huecos sin rellenar y http', () {
      expect(
          AscClient.imageAssetUrl(
              {'templateUrl': _template, 'width': 256, 'height': 256}, 512),
          'https://is1-ssl.mzstatic.com/image/thumb/a/256x256bb.png');
      expect(
          AscClient.imageAssetUrl(
              {'templateUrl': 'https://x.test/{w}x{h}{c}.{f}'}, 512),
          isNull);
      expect(
          AscClient.imageAssetUrl(
              {'templateUrl': 'http://x.test/{w}.{f}'}, 512),
          isNull);
      expect(AscClient.imageAssetUrl({}, 512), isNull);
    });
  });

  group('PlayClient.appIconUrl', () {
    const edits = '/androidpublisher/v3/applications/com.example.demo/edits';

    test('lee el icono de la ficha por defecto y descarta la edición',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', edits, jsonEncode({'id': 'e1'})),
        Route('GET', '$edits/e1/details',
            jsonEncode({'defaultLanguage': 'es-ES'})),
        Route(
            'GET',
            '$edits/e1/listings/es-ES/icon',
            jsonEncode({
              'images': [
                {'id': 'x', 'url': 'https://play-lh.googleusercontent.com/i'}
              ]
            })),
        Route('DELETE', '$edits/e1', '{}'),
      ]);
      expect(await play(s).appIconUrl('com.example.demo'),
          'https://play-lh.googleusercontent.com/i');
      expect(s.to('$edits/e1').single.method, 'DELETE');
      // Nunca se confirma la edición.
      expect(s.requests.where((r) => r.url.path.endsWith(':commit')), isEmpty);
    });

    test('si falla la lectura, la edición se descarta igual', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', edits, jsonEncode({'id': 'e1'})),
        Route('GET', '$edits/e1/details', '{"error":{"message":"no"}}',
            status: 403),
        Route('DELETE', '$edits/e1', '{}'),
      ]);
      await expectLater(
          play(s).appIconUrl('com.example.demo'), throwsA(isA<ApiException>()));
      expect(s.to('$edits/e1').single.method, 'DELETE');
    });
  });
}
