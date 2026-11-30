import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

const _pkg = 'com.ejemplo.juego';
const _base = '/androidpublisher/v3/applications/$_pkg';

Route _token() => Route('POST', '/token', googleToken());

StoreProduct _onetime(String sub) => StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: sub,
    googleSource: 'onetime');

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  PlayClient client(FakeStore s) => PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: s.client);

  group('PlayClient.listOneTime (onetimeproducts)', () {
    test('pagina con pageToken y da una entrada por opción de compra',
        () async {
      final s = FakeStore([
        _token(),
        Route('GET', '$_base/oneTimeProducts',
            fixture('google/onetime_page2.json'),
            query: {'pageToken': 'p2'}),
        Route('GET', '$_base/oneTimeProducts',
            fixture('google/onetime_page1.json')),
      ]);
      final list = await client(s).listOneTime(_pkg);

      expect(s.to('$_base/oneTimeProducts'), hasLength(2));
      expect(list.map((p) => '${p.productId}/${p.googleSubId}'),
          ['coins_100/buy', 'coins_100/rent', 'no_ads/buy']);
      expect(list.every((p) => p.googleSource == 'onetime'), isTrue);
      expect(list.every((p) => p.kind == ProductKind.iap), isTrue);
      expect(list.first.name, '100 monedas');
      expect(list[1].state, 'INACTIVE');
    });

    test('pide el token una vez, lo firma con RS256 y lo reutiliza', () async {
      final s = FakeStore([
        _token(),
        Route('GET', '$_base/oneTimeProducts',
            fixture('google/onetime_page2.json'),
            query: {'pageToken': 'p2'}),
        Route('GET', '$_base/oneTimeProducts',
            fixture('google/onetime_page1.json')),
      ]);
      await client(s).listOneTime(_pkg);

      final tokenReqs = s.to('/token');
      expect(tokenReqs, hasLength(1));
      final form = Uri.splitQueryString(tokenReqs.single.body);
      expect(form['grant_type'], 'urn:ietf:params:oauth:grant-type:jwt-bearer');
      final header = jsonDecode(utf8.decode(base64Url
          .decode(base64Url.normalize(form['assertion']!.split('.')[0]))));
      expect(header['alg'], 'RS256');
      for (final r in s.to('$_base/oneTimeProducts')) {
        expect(r.headers['Authorization'], 'Bearer test-token');
      }
    });

    test('si la API nueva no responde (404), usa inappproducts', () async {
      final s = FakeStore([
        _token(),
        Route('GET', '$_base/oneTimeProducts', fixture('google/not_found.json'),
            status: 404),
        Route(
            'GET', '$_base/inappproducts', fixture('google/inapp_legacy.json')),
      ]);
      final list = await client(s).listOneTime(_pkg);

      expect(list, hasLength(1), reason: 'la suscripción antigua se descarta');
      final p = list.single;
      expect(p.productId, 'coins_100');
      expect(p.googleSource, 'legacy');
      expect(p.googleSubId, isNull);
      expect(p.name, '100 monedas', reason: 'título en el idioma por defecto');
      expect(p.state, 'active');
    });

    test('un 401 no cae al respaldo: se propaga', () async {
      final s = FakeStore([
        _token(),
        Route('GET', '$_base/oneTimeProducts',
            fixture('google/unauthorized.json'),
            status: 401),
      ]);
      await expectLater(
        client(s).listOneTime(_pkg),
        throwsA(isA<ApiException>()
            .having((e) => e.status, 'status', 401)
            .having((e) => e.message, 'message',
                contains('invalid authentication'))),
      );
      expect(s.to('$_base/inappproducts'), isEmpty);
    });
  });

  group('PlayClient.listSubscriptions', () {
    test('una entrada por plan base, con su periodo', () async {
      final s = FakeStore([
        _token(),
        Route('GET', '$_base/subscriptions',
            fixture('google/subscriptions.json')),
      ]);
      final list = await client(s).listSubscriptions(_pkg);

      expect(list.map((p) => p.googleSubId), ['monthly', 'week-pass']);
      expect(list.map((p) => p.period), ['P1M', 'P1W']);
      expect(list.every((p) => p.kind == ProductKind.subscription), isTrue);
      expect(list.every((p) => p.productId == 'premium'), isTrue);
      expect(list.first.name, 'Premium');
      expect(list.last.state, 'DRAFT');
    });
  });

  group('PlayClient.currentFromRaw', () {
    Map<String, dynamic> raw(String name) =>
        jsonDecode(fixture(name)) as Map<String, dynamic>;

    test('onetimeproducts: solo la opción de compra elegida, con precio', () {
      final cur = PlayClient.currentFromRaw(
          _onetime('buy'), raw('google/onetime_raw.json'));
      expect(cur.keys.toSet(), {'US', 'JO'},
          reason: 'la región sin precio no cuenta');
      expect(cur['US']!.amount, closeTo(0.99, 1e-9));
      expect(cur['US']!.currency, 'USD');
      expect(cur['JO']!.amount, closeTo(0.705, 1e-9));
      expect(cur['JO']!.currency, 'JOD');

      final rent = PlayClient.currentFromRaw(
          _onetime('rent'), raw('google/onetime_raw.json'));
      expect(rent['US']!.amount, 9);
    });

    test('subscriptions: regionalConfigs del plan base elegido', () {
      const sub = StoreProduct(
          store: Store.google,
          kind: ProductKind.subscription,
          id: 'premium',
          productId: 'premium',
          name: 'Premium',
          state: 'ACTIVE',
          googleSubId: 'monthly');
      final cur =
          PlayClient.currentFromRaw(sub, raw('google/subscription_raw.json'));
      expect(cur.keys.toSet(), {'US', 'KR'});
      expect(cur['US']!.amount, closeTo(4.99, 1e-9));
      expect(cur['KR']!.amount, 5500);
      expect(cur['KR']!.currency, 'KRW');
    });

    test('inappproducts: priceMicros por región', () {
      const legacy = StoreProduct(
          store: Store.google,
          kind: ProductKind.iap,
          id: 'coins_100',
          productId: 'coins_100',
          name: '100 monedas',
          state: 'active',
          googleSource: 'legacy');
      final cur = PlayClient.currentFromRaw(
          legacy, raw('google/inapp_raw_legacy.json'));
      expect(cur['US']!.amount, closeTo(0.99, 1e-9));
      expect(cur['JO']!.amount, closeTo(0.705, 1e-9));
      expect(cur['JO']!.currency, 'JOD');
    });

    test('opción o plan inexistente: sin precios', () {
      expect(
          PlayClient.currentFromRaw(
              _onetime('otro'), raw('google/onetime_raw.json')),
          isEmpty);
    });
  });
}
