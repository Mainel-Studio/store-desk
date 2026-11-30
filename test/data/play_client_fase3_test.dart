import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

// Correcciones de la Fase 3 tras leer la doc oficial (2026-11-29).
const _pkg = 'com.ejemplo.juego';
const _base = '/androidpublisher/v3/applications/$_pkg';

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  PlayClient client(FakeStore s) => PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: s.client);

  final serverError = jsonEncode({
    'error': {'code': 500, 'message': 'Backend error'}
  });

  group('respaldo a inappproducts solo con 403 o 404', () {
    for (final status in [400, 500, 502, 503]) {
      test('$status se muestra y no consulta inappproducts', () async {
        final s = FakeStore([
          Route('POST', '/token', googleToken()),
          Route('GET', '$_base/oneTimeProducts', serverError, status: status),
        ]);
        await expectLater(
            client(s).listOneTime(_pkg),
            throwsA(
                isA<ApiException>().having((e) => e.status, 'status', status)));
        expect(s.to('$_base/inappproducts'), isEmpty);
      });
    }

    test('si el respaldo también falla, se ve el error del API nuevo',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route(
            'GET',
            '$_base/oneTimeProducts',
            jsonEncode({
              'error': {
                'code': 403,
                'message': 'The caller does not have permission'
              }
            }),
            status: 403),
        Route(
            'GET',
            '$_base/inappproducts',
            jsonEncode({
              'error': {
                'code': 403,
                'message': 'Please migrate to the new publishing API.'
              }
            }),
            status: 403),
      ]);
      await expectLater(
          client(s).listOneTime(_pkg),
          throwsA(isA<ApiException>()
              .having((e) => e.status, 'status', 403)
              .having((e) => e.message, 'message',
                  startsWith('The caller does not have permission'))
              .having((e) => e.message, 'message',
                  contains('Please migrate to the new publishing API'))));
    });

    test('403 cae a inappproducts', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', '$_base/oneTimeProducts', serverError, status: 403),
        Route(
            'GET', '$_base/inappproducts', fixture('google/inapp_legacy.json')),
      ]);
      final list = await client(s).listOneTime(_pkg);
      expect(list, isNotEmpty);
      expect(list.every((p) => p.googleSource == 'legacy'), isTrue);
    });
  });

  test('get de pago único usa oneTimeProducts (P mayúscula, como la doc)',
      () async {
    const p = StoreProduct(
        store: Store.google,
        kind: ProductKind.iap,
        id: 'coins_100',
        productId: 'coins_100',
        name: '100 monedas',
        state: 'ACTIVE',
        googleSubId: 'buy',
        googleSource: 'onetime');
    final s = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('GET', '$_base/oneTimeProducts/coins_100',
          fixture('google/onetime_raw.json')),
      Route(
          'POST',
          '$_base/pricing:convertRegionPrices',
          jsonEncode({
            'convertedRegionPrices': {
              'US': {
                'regionCode': 'US',
                'price': {'currencyCode': 'USD', 'units': '100'}
              },
              'BR': {
                'regionCode': 'BR',
                'price': {'currencyCode': 'BRL', 'units': '500'}
              }
            },
            'regionVersion': {'version': '2025/03'}
          })),
    ]);
    final data = await client(s).loadPricing(_pkg, p);
    expect(data.googleRegionsVersion, '2025/03');
    expect(data.storeFx['BR'], 5);
    expect(data.current['US']!.amount, closeTo(0.99, 1e-9));
  });

  test('sin regionVersion en la conversión, la versión queda vacía', () async {
    final s = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('POST', '$_base/pricing:convertRegionPrices',
          jsonEncode({'convertedRegionPrices': {}})),
    ]);
    final conv = await client(s).convertFromUsd(_pkg, 100);
    expect(conv.regionsVersion, isNull);
    expect(conv.prices, isEmpty);
  });
}
