import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

const _search = '/v1beta1/apps:search';

/// Permiso pedido en el JWT de una petición de token.
String _scopeOf(String tokenBody) {
  final assertion = Uri.splitQueryString(tokenBody)['assertion']!;
  final payload = base64Url.normalize(assertion.split('.')[1]);
  return (jsonDecode(utf8.decode(base64Url.decode(payload))) as Map)['scope']
      as String;
}

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  PlayClient client(FakeStore s) => PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: s.client);

  group('PlayClient.listApps (servicio de informes)', () {
    test('recorre todas las páginas y ordena por nombre', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _search, fixture('google/apps_search_page2.json'),
            query: {'pageToken': 'p2'}),
        Route('GET', _search, fixture('google/apps_search_page1.json')),
      ]);
      final apps = await client(s).listApps();

      final reqs = s.to(_search);
      expect(reqs, hasLength(2));
      expect(reqs.first.url.host, 'playdeveloperreporting.googleapis.com');
      expect(reqs.first.url.queryParameters['pageSize'], '1000');
      expect(reqs.last.url.queryParameters['pageToken'], 'p2');
      expect(reqs.every((r) => r.method == 'GET'), isTrue);
      expect(apps.map((a) => a.packageName), [
        'com.example.android_only',
        'com.example.orbit',
        'com.example.pixel'
      ]);
      expect(apps[1].displayName, 'Orbit Notes');
      expect(apps.first.displayName, '',
          reason: 'sin displayName, nombre vacío');
    });

    test('pide su propio permiso y no cambia el de publicación', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _search, fixture('google/apps_search_page2.json')),
        Route('GET', '/androidpublisher/v3/applications/com.x/subscriptions',
            '{}'),
      ]);
      final c = client(s);
      await c.listApps();
      await c.ping('com.x');

      final scopes = s.to('/token').map((r) => _scopeOf(r.body)).toList();
      expect(scopes, [
        'https://www.googleapis.com/auth/playdeveloperreporting',
        'https://www.googleapis.com/auth/androidpublisher',
      ]);
    });

    test('reutiliza el token del servicio de informes', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _search, fixture('google/apps_search_page2.json')),
      ]);
      final c = client(s);
      await c.listApps();
      await c.listApps();
      expect(s.to('/token'), hasLength(1));
    });

    test('descarta entradas sin paquete', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route(
            'GET',
            _search,
            jsonEncode({
              'apps': [
                {'packageName': '', 'displayName': 'Vacía'},
                {'displayName': 'Sin paquete'},
                {'packageName': 'com.ok', 'displayName': 'Ok'},
              ]
            })),
      ]);
      final apps = await client(s).listApps();
      expect(apps.map((a) => a.packageName), ['com.ok']);
    });

    test('si Google repite el token de página, se detiene con un error',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _search, fixture('google/apps_search_page1.json')),
      ]);
      await expectLater(client(s).listApps(), throwsA(isA<ApiException>()));
      expect(s.to(_search).length, lessThanOrEqualTo(2));
    });

    test('sin apps devuelve una lista vacía', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _search, '{}'),
      ]);
      expect(await client(s).listApps(), isEmpty);
    });

    test('servicio no activado: ApiException con el mensaje de Google',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _search, fixture('google/service_disabled.json'),
            status: 403),
      ]);
      await expectLater(
          client(s).listApps(),
          throwsA(isA<ApiException>()
              .having((e) => e.status, 'status', 403)
              .having((e) => e.message, 'message',
                  contains('Reporting API has not been used'))));
    });

    test('send sigue rechazando URLs que no son de publicación', () async {
      final s = FakeStore([]);
      expect(
          () => client(s).send(const WriteRequest(
              'GET',
              'https://playdeveloperreporting.googleapis.com/v1beta1/apps:search',
              {})),
          throwsArgumentError);
    });
  });
}
