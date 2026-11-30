import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/pricing_service.dart';

import '../support/fake_store.dart';

// Constitución, principio 17: Simular envía exactamente lo mismo que Aplicar.
// Cada test construye el plan (Simular), aplica contra FakeStore (Aplicar) y
// compara petición a petición: método, URL y cuerpo, en el mismo orden.

const _pkg = 'com.ejemplo.juego';
const _gBase =
    '/androidpublisher/v3/applications/$_pkg'; // ruta, sin host, para FakeStore
const _app = LinkedApp(id: 'a1', name: 'Juego', googlePackage: _pkg);

PriceRow _row(String iso2, String iso3, double to, String cur,
        {String? point, CurrentPrice? current}) =>
    PriceRow(
        iso2: iso2,
        iso3: iso3,
        country: iso2,
        region: '',
        plr: 1,
        factor: 1,
        current: current,
        proposed: LocalPrice(to, cur, 2),
        proposedApplePointId: point);

/// Aplica y comprueba que lo enviado es idéntico al plan.
Future<(WritePlan, ApplyResult, FakeStore)> _simulateAndApply({
  required FakeStore store,
  required StoreProduct product,
  required ProductPricingData data,
  required List<PriceRow> selected,
  required TestKeys keys,
  LocalData local = const LocalData(),
}) async {
  final plan = planChanges(
      product: product,
      data: data,
      selected: selected,
      app: _app,
      local: local);
  final result = await applyChanges(
    product: product,
    data: data,
    selected: selected,
    app: _app,
    local: local,
    asc: AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
        httpClient: store.client),
    play: PlayClient(
        GoogleCredentials(
            'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
        httpClient: store.client),
    progress: (_) {},
  );
  final sent = store.requests
      .where((r) => r.method == 'POST' || r.method == 'PATCH')
      .where((r) => r.url.path != '/token')
      .toList();
  expect(sent, hasLength(plan.writes.length), reason: 'número de peticiones');
  for (var i = 0; i < sent.length; i++) {
    final w = plan.writes[i].request;
    expect(sent[i].method, w.method, reason: 'método $i');
    expect(sent[i].url.toString(), w.url, reason: 'URL $i');
    expect(jsonDecode(sent[i].body), w.body, reason: 'cuerpo $i');
  }
  return (plan, result, store);
}

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  group('Apple IAP', () {
    const iap = StoreProduct(
        store: Store.apple,
        kind: ProductKind.iap,
        id: 'iap1',
        productId: 'coins_100',
        name: '100 monedas',
        state: 'APPROVED');
    const data = ProductPricingData(
      current: {
        'US': CurrentPrice(0.99, 'USD',
            applePointId: 'p-usa-0.99', appleManualPointId: 'p-usa-0.99'),
        'ES': CurrentPrice(0.99, 'EUR',
            applePointId: 'p-esp-0.99', appleManualPointId: 'p-esp-0.99'),
        'IT': CurrentPrice(0.99, 'EUR',
            applePointId: 'p-ita-0.99', appleManualPointId: 'p-ita-0.99'),
        // Automático: Apple lo calcula desde USA; no se envía.
        'FR': CurrentPrice(0.99, 'EUR', applePointId: 'p-fra-0.99'),
      },
      currencies: {},
      storeFx: {},
      appleBaseTerritory: 'USA',
    );

    List<Route> scheduleReads({String manual = '{"data":[]}'}) => [
          Route('GET', '/v1/inAppPurchasePriceSchedules/iap1/manualPrices',
              manual),
          Route('GET', '/v1/inAppPurchasePriceSchedules/iap1/automaticPrices',
              '{"data":[]}'),
          Route('GET', '/v1/inAppPurchasePriceSchedules/iap1/baseTerritory',
              '{"data":{"id":"USA"}}'),
        ];

    test('una petición con el calendario completo, igual a la simulada',
        () async {
      final store = FakeStore([
        ...scheduleReads(),
        Route('POST', '/v1/inAppPurchasePriceSchedules', '{}', status: 201),
      ]);
      final (plan, result, _) = await _simulateAndApply(
        store: store,
        product: iap,
        data: data,
        keys: keys,
        selected: [
          _row('ES', 'ESP', 1.29, 'EUR', point: 'p-esp-1.29'),
          _row('JP', 'JPN', 160, 'JPY', point: 'p-jpn-160'),
          _row('DE', 'DEU', 1.29, 'EUR'), // sin punto: no se envía
        ],
      );
      expect(plan.writes, hasLength(1));
      final body = plan.writes.single.request.body;
      final included = (body['included'] as List).cast<Map>();
      final points = {
        for (final i in included)
          i['relationships']['inAppPurchasePricePoint']['data']['id']
      };
      // Los manuales no seleccionados (USA, ITA) conservan su punto; ES y JP
      // cambian; FRA es automático y no se envía, para que siga siéndolo.
      expect(points, {'p-usa-0.99', 'p-ita-0.99', 'p-esp-1.29', 'p-jpn-160'});
      final refs =
          (body['data']['relationships']['manualPrices']['data'] as List)
              .map((r) => r['id'])
              .toList();
      expect(refs, included.map((i) => i['id']).toList());
      expect(
          body['data']['relationships']['baseTerritory']['data']['id'], 'USA');
      expect(plan.skipped.map((s) => s.$1.iso2), ['DE']);
      expect(result.ok, 2);
      expect(result.failed, 1);
    });

    test('si aparece un precio con fecha después de confirmar, no escribe',
        () async {
      final store = FakeStore(scheduleReads(
          manual: fixture('apple/schedule_future_temporary_manual.json')));
      final result = await applyChanges(
        product: iap,
        data: data,
        selected: [_row('ES', 'ESP', 1.29, 'EUR', point: 'p-esp-1.29')],
        app: _app,
        local: const LocalData(),
        asc: AscClient(AppleCredentials('i', 'k', keys.ecPem),
            httpClient: store.client),
        progress: (_) {},
      );
      expect(result.fatal, contains('El calendario de Apple cambió'));
      expect(store.requests.map((r) => r.method), ['GET', 'GET', 'GET']);
    });

    test('sin precio en el territorio base: mismo error y nada enviado',
        () async {
      const noBase = ProductPricingData(
          current: {}, currencies: {}, storeFx: {}, appleBaseTerritory: 'USA');
      final selected = [_row('ES', 'ESP', 1.29, 'EUR', point: 'p-esp-1.29')];
      expect(
          () => planChanges(
              product: iap,
              data: noBase,
              selected: selected,
              app: _app,
              local: const LocalData()),
          throwsA(isA<StateError>().having(
              (e) => e.message, 'message', contains('territorio base'))));
      final store = FakeStore([]);
      final result = await applyChanges(
        product: iap,
        data: noBase,
        selected: selected,
        app: _app,
        local: const LocalData(),
        asc: AscClient(AppleCredentials('i', 'k', keys.ecPem),
            httpClient: store.client),
        progress: (_) {},
      );
      expect(result.fatal, contains('territorio base'));
      expect(store.requests, isEmpty);
    });
  });

  group('Apple suscripción', () {
    const sub = StoreProduct(
        store: Store.apple,
        kind: ProductKind.subscription,
        id: 'sub1',
        productId: 'premium',
        name: 'Premium',
        state: 'APPROVED');

    test('una petición por país, en orden, iguales a las simuladas', () async {
      final store = FakeStore([
        Route('POST', '/v1/subscriptionPrices', '{}', status: 201),
      ]);
      final (plan, result, _) = await _simulateAndApply(
        store: store,
        product: sub,
        data:
            const ProductPricingData(current: {}, currencies: {}, storeFx: {}),
        keys: keys,
        local: const LocalData(preserveCurrentSubscribers: false),
        selected: [
          _row('ES', 'ESP', 3.99, 'EUR', point: 's-esp-3.99'),
          _row('MX', 'MEX', 59, 'MXN', point: 's-mex-59'),
        ],
      );
      expect(
          plan.writes.map((w) => w.request.body['data']['relationships']
              ['territory']['data']['id']),
          ['ESP', 'MEX']);
      expect(
          plan.writes.first.request.body['data']['attributes']
              ['preserveCurrentPrice'],
          isFalse);
      expect(result.ok, 2);
    });
  });

  group('Google', () {
    ProductPricingData raw(String name, {String? rv}) => ProductPricingData(
        current: const {},
        currencies: const {},
        storeFx: const {},
        googleRaw: jsonDecode(fixture(name)) as Map<String, dynamic>,
        googleRegionsVersion: rv);

    test('one-time: PATCH igual al simulado, solo regiones configuradas',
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
      final store = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('PATCH', '$_gBase/onetimeproducts/coins_100', '{}'),
      ]);
      final (plan, result, _) = await _simulateAndApply(
        store: store,
        product: p,
        data: raw('google/onetime_raw.json', rv: '2025/03'),
        keys: keys,
        selected: [
          _row('US', 'USA', 1.99, 'USD'),
          _row('JO', 'JOR', 0.85, 'JOD'),
          _row('BR', 'BRA', 9.90, 'BRL'), // no configurada
        ],
      );
      final w = plan.writes.single.request;
      expect(
          w.url,
          endsWith(
              '?updateMask=purchaseOptions&regionsVersion.version=2025%2F03'));
      final opts = (w.body['purchaseOptions'] as List).cast<Map>();
      final buy = (opts.first['regionalPricingAndAvailabilityConfigs'] as List)
          .cast<Map>();
      expect(buy.map((c) => c['regionCode']), ['US', 'JO', 'KP']);
      expect(buy[0]['price'],
          {'currencyCode': 'USD', 'units': '1', 'nanos': 990000000});
      expect(buy[1]['price'],
          {'currencyCode': 'JOD', 'units': '0', 'nanos': 850000000});
      // La opción de alquiler no se toca.
      expect(opts[1]['regionalPricingAndAvailabilityConfigs'][0]['price'],
          {'currencyCode': 'USD', 'units': '9'});
      expect(plan.skipped.map((s) => s.$1.iso2), ['BR']);
      expect(result.ok, 2);
      expect(result.failed, 1);
    });

    test('sin versión de Google usa la de Ajustes', () {
      const p = StoreProduct(
          store: Store.google,
          kind: ProductKind.subscription,
          id: 'premium',
          productId: 'premium',
          name: 'Premium',
          state: 'ACTIVE',
          googleSubId: 'monthly');
      final plan = planChanges(
          product: p,
          data: raw('google/subscription_raw.json'),
          selected: [_row('KR', 'KOR', 6000, 'KRW')],
          app: _app,
          local: const LocalData(googleRegionsVersion: '2023/09'));
      expect(plan.writes.single.request.url,
          endsWith('?updateMask=basePlans&regionsVersion.version=2023%2F09'));
    });

    test('suscripción: PATCH igual al simulado, solo el plan base elegido',
        () async {
      const p = StoreProduct(
          store: Store.google,
          kind: ProductKind.subscription,
          id: 'premium',
          productId: 'premium',
          name: 'Premium',
          state: 'ACTIVE',
          googleSubId: 'monthly');
      final store = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('PATCH', '$_gBase/subscriptions/premium', '{}'),
      ]);
      final (plan, result, _) = await _simulateAndApply(
        store: store,
        product: p,
        data: raw('google/subscription_raw.json', rv: '2025/03'),
        keys: keys,
        selected: [
          _row('KR', 'KOR', 6000, 'KRW'),
          _row('US', 'USA', 1.5, 'USD')
        ],
      );
      expect(
          plan.writes.single.request.url,
          startsWith(
              'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/$_pkg/subscriptions/premium?'));
      expect(result.ok, 2);
      final plans =
          (plan.writes.single.request.body['basePlans'] as List).cast<Map>();
      expect(plans[0]['regionalConfigs'][1]['price'],
          {'currencyCode': 'KRW', 'units': '6000', 'nanos': 0});
      // week-pass no se toca aunque también tenga US.
      expect(plans[1]['regionalConfigs'][0]['price'],
          {'currencyCode': 'USD', 'units': '1'});
    });

    test('legacy: PATCH de inappproducts igual al simulado', () async {
      const p = StoreProduct(
          store: Store.google,
          kind: ProductKind.iap,
          id: 'coins_100',
          productId: 'coins_100',
          name: '100 monedas',
          state: 'active',
          googleSource: 'legacy');
      final store = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('PATCH', '$_gBase/inappproducts/coins_100', '{}'),
      ]);
      final (plan, result, _) = await _simulateAndApply(
        store: store,
        product: p,
        data: raw('google/inapp_raw_legacy.json'),
        keys: keys,
        selected: [_row('US', 'USA', 1.49, 'USD')],
      );
      final w = plan.writes.single.request;
      expect(w.url,
          endsWith('/inappproducts/coins_100?autoConvertMissingPrices=false'));
      expect(w.body['prices']['US'],
          {'priceMicros': '1490000', 'currency': 'USD'});
      expect(
          w.body['prices']['JO'], {'priceMicros': '705000', 'currency': 'JOD'});
      expect(result.ok, 1);
    });

    test('ninguna región configurada: ninguna petición', () async {
      const p = StoreProduct(
          store: Store.google,
          kind: ProductKind.iap,
          id: 'coins_100',
          productId: 'coins_100',
          name: '100 monedas',
          state: 'ACTIVE',
          googleSubId: 'buy',
          googleSource: 'onetime');
      final store = FakeStore([Route('POST', '/token', googleToken())]);
      final (plan, result, _) = await _simulateAndApply(
        store: store,
        product: p,
        data: raw('google/onetime_raw.json'),
        keys: keys,
        selected: [_row('BR', 'BRA', 9.90, 'BRL')],
      );
      expect(plan.writes, isEmpty);
      expect(result.ok, 0);
      expect(result.failed, 1);
    });
  });

  test('el texto de la simulación no lleva cabeceras ni tokens', () {
    final plan = planChanges(
        product: const StoreProduct(
            store: Store.apple,
            kind: ProductKind.subscription,
            id: 'sub1',
            productId: 'premium',
            name: 'Premium',
            state: 'APPROVED'),
        data:
            const ProductPricingData(current: {}, currencies: {}, storeFx: {}),
        selected: [_row('ES', 'ESP', 3.99, 'EUR', point: 's-esp-3.99')],
        app: _app,
        local: const LocalData());
    final text = plan.toText();
    expect(
        text,
        startsWith(
            'POST https://api.appstoreconnect.apple.com/v1/subscriptionPrices\n'));
    expect(text, isNot(contains('Authorization')));
    expect(text, isNot(contains('Bearer')));
  });
}
