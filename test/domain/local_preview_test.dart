import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

const _app = LinkedApp(
  id: 'app-local',
  name: 'Juego',
  appleAppId: 'apple-app',
  googlePackage: 'com.ejemplo.juego',
  basePrices: {'google:iap:coins_100:buy': 4.99},
);
const _path = '/androidpublisher/v3/applications/com.ejemplo.juego';
const _preview = PreviewInput(
  appId: 'app-local',
  productKey: 'google:iap:coins_100:buy',
  territories: ['US'],
);

void main() {
  test('el lector distingue ausencia, respaldo y catálogo primario dañado',
      () async {
    final directory = await Directory.systemTemp.createTemp('store-desk');
    addTearDown(() => directory.delete(recursive: true));
    final primary = File('${directory.path}/new/catalog.json');
    final legacy = File('${directory.path}/legacy.json');
    final reader = CatalogReader(primary, legacyFile: legacy);

    expect((await reader.read()).apps, isEmpty);
    expect(await primary.parent.exists(), isFalse);
    await legacy.writeAsString(jsonEncode(const LocalData(apps: [_app])));
    expect((await reader.read()).apps.single.id, _app.id);
    await primary.parent.create();
    await primary.writeAsString('{');
    await expectLater(reader.read(), throwsFormatException);
    await primary.writeAsString('{}');
    await expectLater(reader.read(), throwsFormatException);
    await primary.writeAsString(jsonEncode(const LocalData()));
    expect((await reader.read()).apps, isEmpty);
  });

  test('preserva resultados parciales y simula sin escrituras remotas',
      () async {
    final keys = await TestKeys.generate();
    final apple = FakeStore([
      Route('GET', '/v1/apps/apple-app/inAppPurchasesV2',
          '{"errors":[{"detail":"SECRET_CENTINELA"}]}',
          status: 403),
      Route('GET', '/v1/apps/apple-app/subscriptionGroups',
          '{"errors":[{"detail":"SECRET_CENTINELA"}]}',
          status: 403),
    ]);
    final google = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('GET', '$_path/oneTimeProducts', '{"oneTimeProducts":[]}',
          query: {'pageToken': 'p2'}),
      Route('GET', '$_path/oneTimeProducts',
          fixture('google/onetime_page1.json')),
      Route('GET', '$_path/subscriptions', '{"subscriptions":[]}'),
      Route('GET', '$_path/oneTimeProducts/coins_100',
          fixture('google/onetime_raw.json')),
      Route('POST', '$_path/pricing:convertRegionPrices',
          '{"convertedRegionPrices":{"US":{"regionCode":"US","price":{"currencyCode":"USD","units":"100"}}},"regionVersion":{"version":"2025/03"}}'),
    ]);
    final queries = DeskQueries(
      planners: kPricePlanners,
      listing: kListingRequests,
      () async => const LocalData(apps: [_app]),
      (stores) async => PricingReader(
        asc: stores.contains(Store.apple)
            ? AscClient(AppleCredentials('issuer', 'key', keys.ecPem),
                httpClient: apple.client)
            : null,
        play: PlayClient(
            GoogleCredentials('account@example.test', keys.rsaPem,
                'https://oauth2.test/token'),
            httpClient: google.client),
      ),
    );
    final catalog = await queries.listProducts(_app.id);
    expect(catalog.status, 'partial');
    expect(catalog.issues, isNotEmpty);
    expect(catalog.issues.every((issue) => issue.store == 'apple'), isTrue);
    expect(jsonEncode(catalog), isNot(contains('SECRET_CENTINELA')));
    expect(jsonEncode(catalog), contains(_preview.productKey));
    final appleReads = apple.requests.length;

    final preview = await queries.preview(_preview);
    expect(preview.status, 'ok');
    final data = preview.data as Map<String, Object?>;
    expect(data['writeCount'], 1);
    expect(data['rows'], hasLength(1));
    expect(data['writes'], hasLength(1));
    expect(apple.requests, hasLength(appleReads));
    expect(
      google.requests
          .where((request) => request.method != 'GET')
          .map((r) => r.url.path),
      everyElement(isIn(['/token', '$_path/pricing:convertRegionPrices'])),
    );
  });

  test('un territorio omitido sale en el JSON con su motivo en español',
      () async {
    final keys = await TestKeys.generate();
    final google = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('GET', '$_path/oneTimeProducts', '{"oneTimeProducts":[]}',
          query: {'pageToken': 'p2'}),
      Route('GET', '$_path/oneTimeProducts',
          fixture('google/onetime_page1.json')),
      Route('GET', '$_path/subscriptions', '{"subscriptions":[]}'),
      Route('GET', '$_path/oneTimeProducts/coins_100',
          fixture('google/onetime_raw.json')),
      // DE existe en Google pero no está configurada en el producto.
      Route('POST', '$_path/pricing:convertRegionPrices',
          '{"convertedRegionPrices":{"US":{"regionCode":"US","price":{"currencyCode":"USD","units":"100"}},"DE":{"regionCode":"DE","price":{"currencyCode":"EUR","units":"92"}}},"regionVersion":{"version":"2025/03"}}'),
    ]);
    final queries = DeskQueries(
      planners: kPricePlanners,
      listing: kListingRequests,
      () async => const LocalData(apps: [_app]),
      (stores) async => PricingReader(
        play: PlayClient(
            GoogleCredentials('account@example.test', keys.rsaPem,
                'https://oauth2.test/token'),
            httpClient: google.client),
      ),
    );
    final preview = await queries.preview(const PreviewInput(
      appId: 'app-local',
      productKey: 'google:iap:coins_100:buy',
      territories: ['US', 'DE'],
    ));
    expect(preview.status, 'ok');
    final json = jsonDecode(jsonEncode(preview)) as Map<String, dynamic>;
    expect(
        (json['data'] as Map)['warnings'],
        contains(equals({
          'code': 'skipped',
          'territory': 'DE',
          'message': 'La región no está configurada en este producto',
        })));
  });

  test('una app con tabla elegida también se simula desde CLI y MCP', () async {
    final keys = await TestKeys.generate();
    final google = FakeStore([
      Route('POST', '/token', googleToken()),
      Route('GET', '$_path/oneTimeProducts', '{"oneTimeProducts":[]}',
          query: {'pageToken': 'p2'}),
      Route('GET', '$_path/oneTimeProducts',
          fixture('google/onetime_page1.json')),
      Route('GET', '$_path/subscriptions', '{"subscriptions":[]}'),
      Route('GET', '$_path/oneTimeProducts/coins_100',
          fixture('google/onetime_raw.json')),
      Route('POST', '$_path/pricing:convertRegionPrices',
          '{"convertedRegionPrices":{"US":{"regionCode":"US","price":{"currencyCode":"USD","units":"100"}}},"regionVersion":{"version":"2025/03"}}'),
    ]);
    final local = LocalData(apps: [
      _app.copyWith(settings: const PricingSettings().withRateTable('t')),
    ]).createRateTable(
        id: 't',
        name: 'T',
        source: '',
        plr: const {},
        fx: const {},
        now: DateTime(2026, 12, 2));
    final queries = DeskQueries(
      planners: kPricePlanners,
      listing: kListingRequests,
      () async => local,
      (stores) async => PricingReader(
        play: PlayClient(
            GoogleCredentials('account@example.test', keys.rsaPem,
                'https://oauth2.test/token'),
            httpClient: google.client),
      ),
    );
    final preview = await queries.preview(_preview);
    expect(preview.status, 'ok', reason: jsonEncode(preview));
  });

  test('Apple IAP no sustituye por USA un territorio base inaccesible',
      () async {
    final keys = await TestKeys.generate();
    final store = FakeStore([
      Route('GET', '/v1/inAppPurchasePriceSchedules/item/baseTerritory', '{}',
          status: 403),
    ]);
    final apple = AscClient(AppleCredentials('issuer', 'key', keys.ecPem),
        httpClient: store.client);
    addTearDown(apple.close);
    const product = StoreProduct(
      store: Store.apple,
      kind: ProductKind.iap,
      id: 'item',
      productId: 'item',
      name: 'Compra',
      state: 'READY',
    );
    await expectLater(apple.baseTerritory(product), throwsException);
  });
}
