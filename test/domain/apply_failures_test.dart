import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/pricing_service.dart';

import '../support/fake_store.dart';

// Errores de escritura visibles (REVIEW.md: «errores tragados»), filas que no
// se envían y bordes del plan, tras la revisión de mutantes de la Fase 3.

const _pkg = 'com.ejemplo.juego';
const _gBase = '/androidpublisher/v3/applications/$_pkg';
const _app = LinkedApp(id: 'a1', name: 'Juego', googlePackage: _pkg);

PriceRow _row(String iso2, String iso3, double to, String cur,
        {String? point}) =>
    PriceRow(
        iso2: iso2,
        iso3: iso3,
        country: iso2,
        region: '',
        plr: 1,
        factor: 1,
        proposed: LocalPrice(to, cur, 2),
        proposedApplePointId: point);

const _iap = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'APPROVED');
const _sub = StoreProduct(
    store: Store.apple,
    kind: ProductKind.subscription,
    id: 'sub1',
    productId: 'premium',
    name: 'Premium',
    state: 'APPROVED');
const _oneTime = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSubId: 'buy',
    googleSource: 'onetime');
const _legacy = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'active',
    googleSource: 'legacy');
const _noData = ProductPricingData(current: {}, currencies: {}, storeFx: {});
const _iapData = ProductPricingData(current: {
  'US': CurrentPrice(0.99, 'USD',
      applePointId: 'p-usa-0.99', appleManualPointId: 'p-usa-0.99')
}, currencies: {}, storeFx: {});

ProductPricingData _raw(String name) => ProductPricingData(
    current: const {},
    currencies: const {},
    storeFx: const {},
    googleRaw: jsonDecode(fixture(name)) as Map<String, dynamic>);

final _error = jsonEncode({
  'errors': [
    {'status': '409', 'code': 'ENTITY_ERROR', 'detail': 'Precio no válido'}
  ]
});

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  Future<ApplyResult> apply(FakeStore s, StoreProduct p, ProductPricingData d,
          List<PriceRow> selected) =>
      applyChanges(
        product: p,
        data: d,
        selected: selected,
        app: _app,
        local: const LocalData(),
        asc: AscClient(AppleCredentials('i', 'k', keys.ecPem),
            httpClient: s.client),
        play: PlayClient(
            GoogleCredentials('svc@example.invalid', keys.rsaPem,
                'https://oauth2.test/token'),
            httpClient: s.client),
        progress: (_) {},
      );

  group('errores de escritura visibles', () {
    test('Google: un 400 en el PATCH cuenta como fallo y da error', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route(
            'PATCH',
            '$_gBase/onetimeproducts/coins_100',
            jsonEncode({
              'error': {'code': 400, 'message': 'Bad mask'}
            }),
            status: 400),
      ]);
      final r = await apply(s, _oneTime, _raw('google/onetime_raw.json'),
          [_row('US', 'USA', 1.99, 'USD')]);
      expect(r.ok, 0);
      expect(r.failed, 1);
      expect(r.fatal, isNotNull);
      expect(r.details.single['ok'], isFalse);
      expect(r.details.single['error'], isNotEmpty);
    });

    test('Apple suscripción: falla uno de dos, el otro se aplica', () async {
      final s = FakeStore([
        Route('POST', '/v1/subscriptionPrices', _error,
            status: 409, bodyContains: '"MEX"'),
        Route('POST', '/v1/subscriptionPrices', '{}', status: 201),
      ]);
      final r = await apply(s, _sub, _noData, [
        _row('ES', 'ESP', 3.99, 'EUR', point: 's-esp'),
        _row('MX', 'MEX', 59, 'MXN', point: 's-mex'),
      ]);
      expect(r.ok, 1);
      expect(r.failed, 1);
      expect(r.fatal, isNull);
      expect(r.details.map((d) => (d['iso2'], d['ok'])),
          [('ES', true), ('MX', false)]);
      expect(r.details[1]['error'], contains('Precio no válido'));
    });
  });

  group('filas que no se envían', () {
    test('Apple IAP sin ningún punto nuevo: ninguna petición', () async {
      final s = FakeStore([]);
      final plan = planChanges(
          product: _iap,
          data: _iapData,
          selected: [_row('DE', 'DEU', 1.29, 'EUR')],
          app: _app,
          local: const LocalData());
      expect(plan.writes, isEmpty);
      final r =
          await apply(s, _iap, _iapData, [_row('DE', 'DEU', 1.29, 'EUR')]);
      expect(s.requests, isEmpty);
      expect(r.failed, 1);
      expect(r.details.single['error'], 'Sin punto de precio de Apple');
    });

    test('Apple suscripción: la fila sin punto queda fuera y se cuenta',
        () async {
      final s = FakeStore([
        Route('POST', '/v1/subscriptionPrices', '{}', status: 201),
      ]);
      final selected = [
        _row('ES', 'ESP', 3.99, 'EUR', point: 's-esp'),
        _row('DE', 'DEU', 3.99, 'EUR'),
      ];
      final plan = planChanges(
          product: _sub,
          data: _noData,
          selected: selected,
          app: _app,
          local: const LocalData());
      expect(plan.writes, hasLength(1));
      expect(plan.skipped.map((x) => x.$1.iso2), ['DE']);
      expect(plan.pause, const Duration(milliseconds: 250));
      final r = await apply(s, _sub, _noData, selected);
      expect(s.requests, hasLength(1));
      expect((r.ok, r.failed), (1, 1));
    });

    test('Google legacy sin región configurada: ninguna petición', () async {
      final s = FakeStore([Route('POST', '/token', googleToken())]);
      final r = await apply(s, _legacy, _raw('google/inapp_raw_legacy.json'),
          [_row('BR', 'BRA', 9.90, 'BRL')]);
      expect(s.requests.where((q) => q.method == 'PATCH'), isEmpty);
      expect(r.failed, 1);
      expect(r.details.single['error'],
          'La región no está configurada en este producto');
    });

    test('el texto de la simulación lista lo que no se enviará', () {
      final plan = planChanges(
          product: _oneTime,
          data: _raw('google/onetime_raw.json'),
          selected: [
            _row('US', 'USA', 1.99, 'USD'),
            _row('BR', 'BRA', 9.90, 'BRL'),
          ],
          app: _app,
          local: const LocalData());
      expect(
          plan.toText(),
          endsWith('\n\nNo se enviarán:\n'
              '- BR: La región no está configurada en este producto'));
    });
  });

  group('bordes del plan', () {
    test('simular no modifica el producto cargado de Google', () {
      final data = _raw('google/onetime_raw.json');
      final before = jsonEncode(data.googleRaw);
      planChanges(
          product: _oneTime,
          data: data,
          selected: [_row('US', 'USA', 1.99, 'USD')],
          app: _app,
          local: const LocalData());
      expect(jsonEncode(data.googleRaw), before);
      // Un segundo plan con otra selección no arrastra el primero.
      final second = planChanges(
          product: _oneTime,
          data: data,
          selected: [_row('JO', 'JOR', 0.85, 'JOD')],
          app: _app,
          local: const LocalData());
      final us = (second.writes.single.request.body['purchaseOptions'][0]
          ['regionalPricingAndAvailabilityConfigs'][0]['price']);
      expect(us, {'currencyCode': 'USD', 'units': '0', 'nanos': 990000000});
    });

    test('Apple IAP: el territorio base automático y sin seleccionar falla',
        () {
      // Si el precio de USA fuera automático no hay precio manual de base:
      // Apple lo exige, así que mejor fallar aquí que en la tienda.
      const autoBase = ProductPricingData(current: {
        'US': CurrentPrice(0.99, 'USD', applePointId: 'p-usa-0.99')
      }, currencies: {}, storeFx: {}, appleBaseTerritory: 'USA');
      expect(
          () => planChanges(
              product: _iap,
              data: autoBase,
              selected: [_row('ES', 'ESP', 1.29, 'EUR', point: 'p-esp-1.29')],
              app: _app,
              local: const LocalData()),
          throwsA(isA<StateError>()));
    });

    test('Apple IAP sin territorio base conocido usa USA', () {
      final plan = planChanges(
          product: _iap,
          data: _iapData,
          selected: [_row('ES', 'ESP', 1.29, 'EUR', point: 'p-esp-1.29')],
          app: _app,
          local: const LocalData());
      expect(
          plan.writes.single.request.body['data']['relationships']
              ['baseTerritory']['data']['id'],
          'USA');
    });

    test('Google: una versión vacía de regiones cae a la de Ajustes', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route(
            'POST',
            '$_gBase/pricing:convertRegionPrices',
            jsonEncode({
              'convertedRegionPrices': {},
              'regionVersion': {'version': ''}
            })),
      ]);
      final conv = await PlayClient(
              GoogleCredentials('svc@example.invalid', keys.rsaPem,
                  'https://oauth2.test/token'),
              httpClient: s.client)
          .convertFromUsd(_pkg, 100);
      expect(conv.regionsVersion, isNull);
    });

    test('send rechaza URLs fuera de la tienda', () async {
      final s = FakeStore([]);
      final asc = AscClient(AppleCredentials('i', 'k', keys.ecPem),
          httpClient: s.client);
      final play = PlayClient(
          GoogleCredentials(
              'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
          httpClient: s.client);
      const evil = WriteRequest('POST', 'https://evil.example/v1/x', {});
      await expectLater(asc.send(evil), throwsArgumentError);
      await expectLater(play.send(evil), throwsArgumentError);
      expect(s.requests, isEmpty);
    });

    test('Simular y Aplicar fallan igual sin la clave de la tienda', () {
      expect(
          () => checkStoreClient(_sub, hasAsc: false, hasPlay: true),
          throwsA(isA<StateError>().having((e) => e.message, 'message',
              'Falta la clave de App Store Connect.')));
      expect(
          () => checkStoreClient(_oneTime, hasAsc: true, hasPlay: false),
          throwsA(isA<StateError>().having((e) => e.message, 'message',
              'Falta la cuenta de servicio de Google Play.')));
    });
  });
}
