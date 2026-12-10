import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

const _app = '/androidpublisher/v3/applications/com.x';
const _edits = '$_app/edits';
const _edit = '$_edits/edit-123';

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  PlayClient client(FakeStore s) => PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: s.client,
      retryDelay: (_) async {});

  List<Route> ok({String listings = 'listing/google_listings.json'}) => [
        Route('POST', '/token', googleToken()),
        Route('POST', _edits, fixture('listing/google_edit.json')),
        Route('GET', '$_edit/listings', fixture(listings)),
        Route('GET', '$_edit/details', fixture('listing/google_details.json')),
        Route('DELETE', _edit, ''),
      ];

  List<String> sequence(FakeStore s) => s.requests
      .where((r) => r.url.host == 'androidpublisher.googleapis.com')
      .map((r) => '${r.method} ${r.url.path}')
      .toList();

  group('PlayClient.readListings', () {
    test('lee los idiomas y el idioma por defecto', () async {
      final snap = await client(FakeStore(ok())).readListings('com.x');

      expect(snap.defaultLanguage, 'en-US');
      expect(snap.locales.keys, ['en-US', 'es-ES']);
      expect(snap.locales['en-US'], {
        ListingField.googleTitle: 'Orbit Notes',
        ListingField.googleShortDescription: 'Notes in orbit',
        ListingField.googleFullDescription: 'Take notes anywhere.',
      });
      expect(
          snap.locales['es-ES'],
          {
            ListingField.googleTitle: 'Orbit Notas',
            ListingField.googleFullDescription: 'Toma notas donde quieras.',
          },
          reason: 'un atributo ausente no aparece');
    });

    test('secuencia exacta: abrir, listings, details, borrar', () async {
      final s = FakeStore(ok());
      await client(s).readListings('com.x');

      expect(sequence(s), [
        'POST $_edits',
        'GET $_edit/listings',
        'GET $_edit/details',
        'DELETE $_edit',
      ]);
      expect(s.requests.every((r) => r.method != 'PUT' && r.method != 'PATCH'),
          isTrue);
      expect(s.to('$_edit:commit'), isEmpty);
      final hosts = s.requests.map((r) => r.url.host).toSet();
      expect(hosts, {'oauth2.test', 'androidpublisher.googleapis.com'});
    });

    test('si listings falla, lanza ese error y aun así borra la edición',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', _edits, fixture('listing/google_edit.json')),
        Route('GET', '$_edit/listings', fixture('google/unauthorized.json'),
            status: 403),
        Route('DELETE', _edit, ''),
      ]);
      await expectLater(client(s).readListings('com.x'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)));
      expect(sequence(s), [
        'POST $_edits',
        'GET $_edit/listings',
        'DELETE $_edit',
      ]);
    });

    test('si borrar falla tras leer bien, lanza el error del borrado',
        () async {
      final routes = ok()..removeLast();
      routes.add(Route('DELETE', _edit, fixture('google/not_found.json'),
          status: 404));
      await expectLater(client(FakeStore(routes)).readListings('com.x'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)));
    });

    test('sin idiomas devuelve un mapa vacío', () async {
      final snap = await client(
              FakeStore(ok(listings: 'listing/google_listings_empty.json')))
          .readListings('com.x');
      expect(snap.locales, isEmpty);
      expect(snap.defaultLanguage, 'en-US');
    });

    test('G1a: error de lectura 403 y borrado 500: gana el 403', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', _edits, fixture('listing/google_edit.json')),
        Route('GET', '$_edit/listings', fixture('google/unauthorized.json'),
            status: 403),
        Route('DELETE', _edit, '{}', status: 500),
      ]);
      await expectLater(client(s).readListings('com.x'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)));
      // Un DELETE con 500 se repite (retry_policy): 1 + los reintentos.
      expect(s.to(_edit).where((r) => r.method == 'DELETE'),
          hasLength(1 + kRetryDelays.length));
    });

    test('G1b: fallo no HTTP en la lectura y borrado 500: gana el de lectura',
        () async {
      final s = FakeStore(ok()..removeLast());
      s.routes.add(Route('DELETE', _edit, '{}', status: 500));
      final inner = s.client;
      final flaky = MockClient((req) async {
        if (req.url.path == '$_edit/listings') {
          s.requests.add(req);
          throw http.ClientException('sin red');
        }
        final copy = http.Request(req.method, req.url)
          ..headers.addAll(req.headers)
          ..body = req.body;
        return http.Response.fromStream(await inner.send(copy));
      });
      final c = PlayClient(
          GoogleCredentials(
              'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
          httpClient: flaky,
          retryDelay: (_) async {});
      await expectLater(
          c.readListings('com.x'), throwsA(isA<http.ClientException>()));
      // Un DELETE con 500 se repite (retry_policy): 1 + los reintentos.
      expect(s.to(_edit).where((r) => r.method == 'DELETE'),
          hasLength(1 + kRetryDelays.length));
    });

    test('G2: defaultLanguage sale de details', () async {
      final routes = ok();
      routes[3] = Route('GET', '$_edit/details', '{"defaultLanguage":"es-ES"}');
      final snap = await client(FakeStore(routes)).readListings('com.x');
      expect(snap.defaultLanguage, 'es-ES');
    });

    test('G3: edición sin id: ApiException y ninguna otra petición', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', _edits, '{}'),
      ]);
      await expectLater(
          client(s).readListings('com.x'), throwsA(isA<ApiException>()));
      expect(sequence(s), ['POST $_edits']);
    });
  });
}
