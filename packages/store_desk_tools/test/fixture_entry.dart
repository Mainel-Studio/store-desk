// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';
import 'dart:io';

import 'package:store_desk_tools/src/cli.dart';
import 'package:store_desk_tools/src/mcp.dart';
import 'package:store_desk_core/store_desk_core.dart';

import 'texts_fixture.dart';
import 'versions_fixture.dart';
import 'screenshots_fixture.dart';

/// Deja constancia de qué se abre y se lee, para probar que Google no.
void _log(String line) => File('${Platform.environment['HOME']}/opened.log')
    .writeAsStringSync('$line\n', mode: FileMode.append);

const _product = StoreProduct(
  store: Store.apple,
  kind: ProductKind.iap,
  id: 'demo',
  productId: 'demo',
  name: 'Compra',
  state: 'READY',
);

const _subscription = StoreProduct(
  store: Store.apple,
  kind: ProductKind.subscription,
  id: 'premium',
  productId: 'premium',
  name: 'Suscripción',
  state: 'READY',
);

const _googleProducts = [
  StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_100',
    productId: 'coins_100',
    name: '100 monedas',
    state: 'ACTIVE',
    googleSource: 'onetime',
    googleSubId: 'buy',
  ),
  StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins_legacy',
    productId: 'coins_legacy',
    name: 'Monedas',
    state: 'active',
    googleSource: 'legacy',
  ),
  StoreProduct(
    store: Store.google,
    kind: ProductKind.subscription,
    id: 'premium',
    productId: 'premium',
    name: 'Suscripción',
    state: 'ACTIVE',
    googleSubId: 'monthly',
  ),
];

class _FixturePricing extends PricingReader {
  @override
  Future<StoreProducts> listProducts(LinkedApp app, Store store) async =>
      switch (store) {
        Store.apple => StoreProducts(
            [_product, if (app.id == 'pricing') _subscription], [],
            hasResult: true),
        Store.google when app.id == 'pricing' =>
          const StoreProducts(_googleProducts, [], hasResult: true),
        Store.google => const StoreProducts([], [
            QueryIssue('store_unavailable', 'No se pudo consultar Google Play.',
                store: 'google'),
          ], hasResult: false),
        Store.microsoft => const StoreProducts([], [], hasResult: true),
      };

  @override
  Future<AppleListingSnapshot> readAppleListing(LinkedApp app,
      {String? platform}) async {
    _log('readAppleListing ${app.id} platform=${platform ?? '-'}');
    if (app.id == 'textsfail') {
      throw ApiException(403, 'sentinel-sensitive-secret');
    }
    if (app.id == 'textsargerr') {
      if (platform == null) {
        throw ArgumentError.value(
            null, 'platform', 'sentinel-sensitive-secret');
      }
      throw RangeError('sentinel-sensitive-secret');
    }
    return textsAppleFor(app.id, platform: platform);
  }

  @override
  Future<AppleShotsState?> readAppleShots(LinkedApp app,
      {String? platform}) async {
    _log('readAppleShots ${app.id}');
    return shotsAppleState;
  }

  @override
  Future<List<AppleStoreVersion>> readAppleVersions(LinkedApp app) async {
    _log('readAppleVersions ${app.id}');
    if (app.id == 'versionsfail') {
      throw ApiException(403, 'sentinel-sensitive-secret');
    }
    return versionsAppleFor(app.id);
  }

  @override
  Future<ProductPricingData> loadPricing(LinkedApp app, StoreProduct product,
      {ProgressCallback? onProgress}) async {
    if (app.appleAppId == 'failure') {
      throw StateError('sentinel-sensitive-secret');
    }
    if (product.store == Store.google) {
      final file = switch (product) {
        StoreProduct(kind: ProductKind.subscription) => 'subscription_raw',
        StoreProduct(googleSource: 'legacy') => 'inapp_raw_legacy',
        _ => 'onetime_raw',
      };
      // Las pruebas lo arrancan ya compilado y fuera del repo, así que la
      // carpeta de fixtures llega por entorno.
      final fixtures = Platform.environment['STORE_DESK_TEST_FIXTURES'] ??
          Platform.script.resolve('../../../test/fixtures').toFilePath();
      final raw =
          jsonDecode(await File('$fixtures/google/$file.json').readAsString())
              as Map<String, dynamic>;
      return ProductPricingData(
        current: const {'US': CurrentPrice(2.99, 'USD')},
        currencies: const {'US': 'USD'},
        storeFx: const {'US': 1},
        googleRaw: raw,
      );
    }
    return const ProductPricingData(
      current: {
        'US': CurrentPrice(2.99, 'USD', appleManualPointId: 'us299'),
      },
      currencies: {'US': 'USD'},
      storeFx: {'US': 1},
      applePoints: {
        'USA': [
          ApplePricePoint('us299', 2.99),
          ApplePricePoint('us499', 4.99),
        ],
      },
    );
  }
}

Future<void> main(List<String> args) async {
  final file = File(Platform.environment['STORE_DESK_TEST_CATALOG']!);
  final queries = DeskQueries(
      planners: kPricePlanners,
      listing: kListingRequests,
      CatalogReader(file).read, (stores) async {
    _log('open ${(stores.map((s) => s.name).toList()..sort()).join(',')}');
    return _FixturePricing();
  });
  if (args.first == 'mcp') {
    await runMcp(stdin, stdout, queries);
  } else {
    exitCode = await runCli(args.skip(1).toList(), queries,
        output: stdout, errors: stderr);
  }
}
