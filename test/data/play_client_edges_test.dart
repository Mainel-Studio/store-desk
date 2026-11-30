import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

// Bordes que la primera versión de la suite no fijaba (revisión de mutantes).
const _pkg = 'com.ejemplo.juego';
const _base = '/androidpublisher/v3/applications/$_pkg';

void main() {
  group('PlayClient.money · redondeo, no truncado', () {
    test('valores cuyo producto × 1000 cae justo por debajo del entero', () {
      // 2,01 × 1000 = 2009,9999999999998 en doble precisión.
      expect(PlayClient.money(2.01, 'USD'),
          {'currencyCode': 'USD', 'units': '2', 'nanos': 10000000});
      for (final v in [2.01, 4.02, 8.03, 8.11]) {
        expect(PlayClient.moneyToDouble(PlayClient.money(v, 'USD')),
            closeTo(v, 1e-9),
            reason: '$v');
      }
    });
  });

  group('PlayClient.currentFromRaw · plan base', () {
    test('lee el plan base pedido, no el primero', () {
      const weekPass = StoreProduct(
          store: Store.google,
          kind: ProductKind.subscription,
          id: 'premium',
          productId: 'premium',
          name: 'Premium',
          state: 'ACTIVE',
          googleSubId: 'week-pass');
      final raw = jsonDecode(fixture('google/subscription_raw.json'))
          as Map<String, dynamic>;
      final cur = PlayClient.currentFromRaw(weekPass, raw);
      expect(cur.keys.toSet(), {'US'});
      expect(cur['US']!.amount, 1);
    });
  });

  group('PlayClient.listOneTime · respaldo inappproducts', () {
    late TestKeys keys;
    setUpAll(() async => keys = await TestKeys.generate());

    PlayClient client(FakeStore s) => PlayClient(
        GoogleCredentials(
            'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
        httpClient: s.client);

    test('pagina con tokenPagination.nextPageToken', () async {
      final page1 = jsonEncode({
        'inappproduct': [
          {
            'sku': 'coins_100',
            'status': 'active',
            'purchaseType': 'managedUser',
            'listings': {
              'es-ES': {'title': '100 monedas'}
            }
          }
        ],
        'tokenPagination': {'nextPageToken': 'T2'}
      });
      final page2 = jsonEncode({
        'inappproduct': [
          {
            'sku': 'no_ads',
            'status': 'active',
            'purchaseType': 'managedUser',
            'listings': {
              'es-ES': {'title': 'Sin anuncios'}
            }
          }
        ]
      });
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', '$_base/oneTimeProducts', fixture('google/not_found.json'),
            status: 404),
        Route('GET', '$_base/inappproducts', page2, query: {'token': 'T2'}),
        Route('GET', '$_base/inappproducts', page1),
      ]);
      final list = await client(s).listOneTime(_pkg);
      expect(s.to('$_base/inappproducts'), hasLength(2));
      expect(list.map((p) => p.productId), ['coins_100', 'no_ads']);
    });
  });
}
