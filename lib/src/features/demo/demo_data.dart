import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/local_store.dart';
import '../../providers.dart';
import '../apps/app_icon.dart';
import '../overview/overview_provider.dart';

List<Override> demoOverrides() => [
      localStoreProvider.overrideWithValue(_DemoStore(DateTime.now())),
      credentialsProvider.overrideWith(_DemoCredentials.new),
      ascClientProvider.overrideWithValue(null),
      playClientProvider.overrideWithValue(null),
      // Demo data never reads or writes the local copy of reports.
      reportLibraryProvider.overrideWithValue(ReportLibrary()),
      appIconsProvider.overrideWith((ref, appId) async => const AppIcons()),
      appleAppsProvider.overrideWith((ref) async => [
            for (final app in _apps)
              AppleApp(app.appleAppId!, app.name, app.bundleId!),
          ]),
      googleAppsProvider.overrideWith((ref) async => [
            for (final app in _apps) GoogleApp(app.googlePackage!, app.name),
          ]),
      portfolioOverviewProvider.overrideWith((ref, period) async {
        final now = ref.read(overviewClockProvider)();
        final factor = switch (period) {
          PortfolioPeriod.week => 7 / 30,
          PortfolioPeriod.month => 1.0,
          PortfolioPeriod.quarter => 3.0,
          PortfolioPeriod.year => 365 / 30,
          PortfolioPeriod.all => 18.0,
        };
        PortfolioMetrics scaled(int count, Revenue revenue,
                {PortfolioMetrics? previous}) =>
            PortfolioMetrics(
              downloads: (count * factor).round(),
              revenue: Revenue(
                usd: revenue.usd * factor,
                unconverted: revenue.unconverted.map(
                    (currency, amount) => MapEntry(currency, amount * factor)),
              ),
              previous: previous,
            );

        PortfolioMetrics sample(StoreOverview store) => scaled(
              (store.downloads as Value<int>).value,
              (store.revenue as Value<Revenue>).value,
              // "All" has no period before it.
              previous: period == PortfolioPeriod.all
                  ? null
                  : scaled(store.previousDownloads!, store.previousRevenue!),
            );

        final window = portfolioWindow(period, now);
        return PortfolioOverview(window, {
          for (final app in _apps)
            app.id: {
              for (final store in [
                _overview(app, now).apple,
                _overview(app, now).google
              ])
                if (store.linked) store.store: sample(store)
            },
        }, availableWindow: (
          from: window.through.subtract(const Duration(days: 539)),
          through: window.through,
        ));
      }),
      overviewRefresherProvider.overrideWith(
        (ref) => (
                {required app,
                required data,
                required asc,
                required play,
                required now,
                previous}) async =>
            _overview(app, now),
      ),
      productsProvider.overrideWith((ref) async {
        final app = ref.watch(selectedAppProvider);
        if (app == null) return const ProductsResult([]);
        return ProductsResult([
          if (app.appleAppId != null) _monthly(app),
          if (app.googlePackage != null) _lifetime(app),
        ]);
      }),
      pricingReaderProvider
          .overrideWith((ref, store) => const _DemoPricingReader()),
      appleListingProvider.overrideWith((ref, key) async {
        final (id, platform) = key;
        final app = (await ref.watch(localDataProvider.future))
            .apps
            .where((app) => app.id == id)
            .firstOrNull;
        return ListingSnapshots(
            apple:
                app?.appleAppId == null ? null : _appleListing(app!, platform));
      }),
      googleListingProvider.overrideWith((ref, id) async {
        final app = (await ref.watch(localDataProvider.future))
            .apps
            .where((app) => app.id == id)
            .firstOrNull;
        return ListingSnapshots(
            google: app?.googlePackage == null ? null : _googleListing(app!),
            googleReadAt: DateTime.now());
      }),
    ];

const _apps = [
  LinkedApp(
    id: 'demo-notes',
    name: 'Demo Notes',
    appleAppId: '111',
    bundleId: 'com.example.demonotes',
    googlePackage: 'com.example.demonotes',
  ),
  LinkedApp(
    id: 'demo-focus',
    name: 'Demo Focus',
    appleAppId: '222',
    bundleId: 'com.example.demofocus',
    googlePackage: 'com.example.demofocus',
  ),
];

StoreProduct _monthly(LinkedApp app) => StoreProduct(
      store: Store.apple,
      kind: ProductKind.subscription,
      id: '${app.id}-monthly',
      productId: '${app.id}.monthly',
      name: '${app.name} Plus Monthly',
      state: 'APPROVED',
      period: 'ONE_MONTH',
    );

StoreProduct _lifetime(LinkedApp app) => StoreProduct(
      store: Store.google,
      kind: ProductKind.iap,
      id: '${app.id}-lifetime',
      productId: '${app.id}.lifetime',
      name: '${app.name} Plus Lifetime',
      state: 'active',
      googleSource: 'legacy',
    );

class _DemoStore extends LocalStore {
  _DemoStore(DateTime now)
      : _data = LocalData(
          apps: [
            for (final app in _apps)
              app.copyWith(basePrices: {
                _monthly(app).key: 5.99,
                _lifetime(app).key: 18.99,
              }),
          ],
          overviews: {for (final app in _apps) app.id: _overview(app, now)},
          history: [
            for (final (i, app) in _apps.indexed)
              HistoryEntry(
                date: now.subtract(Duration(days: i + 1)),
                appId: app.id,
                productKey: _monthly(app).key,
                productName: _monthly(app).name,
                store: Store.apple,
                changed: 2,
                failed: 0,
                details: const [
                  {
                    'iso2': 'US',
                    'from': 4.99,
                    'to': 5.99,
                    'currency': 'USD',
                    'ok': true
                  },
                  {
                    'iso2': 'ES',
                    'from': 3.99,
                    'to': 4.49,
                    'currency': 'EUR',
                    'ok': true
                  },
                ],
              ),
          ],
        );

  LocalData _data;

  @override
  Future<LocalData> load() async => _data;

  @override
  Future<void> save(LocalData data) async {
    _data = data;
  }
}

class _DemoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials(
        apple: AppleCredentials('demo-issuer', 'demo-key', ''),
        google: GoogleCredentials('demo@example.invalid', '', ''),
      );

  @override
  Future<void> saveApple(String issuer, String keyId, String pem) async =>
      throw UnsupportedError('Demo accounts are read-only.');

  @override
  Future<void> saveGoogle(String json) async =>
      throw UnsupportedError('Demo accounts are read-only.');

  @override
  Future<void> clearApple() async {}

  @override
  Future<void> clearGoogle() async {}
}

AppleListingSnapshot _appleListing(LinkedApp app, String? platform) =>
    AppleListingSnapshot(
      platform: platform ?? 'IOS',
      platforms: const ['IOS'],
      editableInfo:
          AppleInfoRef(id: '${app.id}-info', state: 'PREPARE_FOR_SUBMISSION'),
      editableVersion: AppleVersionRef(
        id: '${app.id}-version',
        platform: 'IOS',
        versionString: '1.2',
        state: 'PREPARE_FOR_SUBMISSION',
      ),
      locales: {
        for (final entry in _descriptions.entries)
          entry.key: AppleLocaleTexts(
            infoLocId: '${app.id}-info-${entry.key}',
            versionLocId: '${app.id}-version-${entry.key}',
            values: {
              ListingField.appleName: app.name,
              ListingField.appleSubtitle: entry.key == 'es-ES'
                  ? 'Organiza tu día'
                  : 'Organize your day',
              ListingField.appleDescription: entry.value,
              ListingField.appleKeywords: 'notes,focus,planning',
            },
          ),
      },
    );

GoogleListingSnapshot _googleListing(LinkedApp app) => GoogleListingSnapshot(
      defaultLanguage: 'en-US',
      locales: {
        for (final entry in _descriptions.entries)
          entry.key: {
            ListingField.googleTitle: app.name,
            ListingField.googleShortDescription:
                entry.key == 'es-ES' ? 'Organiza tu día' : 'Organize your day',
            ListingField.googleFullDescription: entry.value,
          },
      },
    );

const _descriptions = {
  'en-US': 'Capture ideas, plan your week, and keep track of what matters.',
  'es-ES': 'Anota ideas, planifica tu semana y ten a mano lo importante.',
};

class _DemoPricingReader extends PricingReader {
  const _DemoPricingReader();

  @override
  bool canRead(Store store) => true;

  @override
  Future<ProductPricingData> loadPricing(LinkedApp app, StoreProduct product,
      {ProgressCallback? onProgress}) async {
    const markets = [
      ('US', 'USA', 'USD', 4.99, 1.0),
      ('GB', 'GBR', 'GBP', 3.99, 0.79),
      ('ES', 'ESP', 'EUR', 4.49, 0.92),
      ('DE', 'DEU', 'EUR', 4.49, 0.92),
      ('CA', 'CAN', 'CAD', 6.99, 1.37),
      ('MX', 'MEX', 'MXN', 69.0, 18.5),
      ('BR', 'BRA', 'BRL', 16.90, 5.15),
      ('JP', 'JPN', 'JPY', 650.0, 149.0),
      ('AU', 'AUS', 'AUD', 7.49, 1.52),
    ];
    final apple = product.store == Store.apple;
    final multiplier = product.kind == ProductKind.iap ? 3 : 1;
    return ProductPricingData(
      current: {
        for (final (iso2, iso3, currency, amount, _) in markets)
          iso2: CurrentPrice(amount * multiplier, currency,
              applePointId: apple ? '${product.id}-$iso3-0' : null),
      },
      currencies: {for (final (iso2, _, code, _, _) in markets) iso2: code},
      storeFx: {for (final (iso2, _, _, _, fx) in markets) iso2: fx},
      appleBaseTerritory: apple ? 'USA' : null,
      applePoints: {
        if (apple)
          for (final (_, iso3, _, amount, _) in markets)
            iso3: [
              for (var i = 0; i < 5; i++)
                ApplePricePoint('${product.id}-$iso3-$i',
                    double.parse((amount * (1 + i * 0.15)).toStringAsFixed(2))),
            ],
      },
      googleRaw: apple
          ? null
          : {
              'sku': product.id,
              'prices': {
                for (final (iso2, _, code, amount, _) in markets)
                  iso2: {
                    'currency': code,
                    'priceMicros':
                        (amount * multiplier * 1000000).round().toString(),
                  },
              },
            },
    );
  }
}

/// Downloads, revenue, rating, ratings, and the previous 30 days' downloads
/// and revenue: up, down and stable all show in the demo.
typedef _Figures = (int, double, double, int, int, double);

AppOverview _overview(LinkedApp app, DateTime now) {
  final apple = switch (app.appleAppId) {
    '111' => (12480, 3248.65, 4.8, 682, 11140, 3251.20),
    '222' => (6340, 1842.30, 4.7, 318, 7010, 1655.90),
    _ => null,
  };
  final google = switch (app.googlePackage) {
    'com.example.demonotes' => (18760, 2765.40, 4.6, 945, 18710, 3020.15),
    'com.example.demofocus' => (9120, 1526.80, 4.5, 479, 8240, 1530.10),
    _ => null,
  };
  final yesterday = DateTime.utc(now.year, now.month, now.day - 1);

  StoreOverview card(Store store, _Figures? figures) {
    if (figures == null) return StoreOverview.notLinked(store);
    final (downloads, revenue, rating, count, before, revenueBefore) = figures;
    return StoreOverview(
      store: store,
      linked: true,
      published: const Value(true),
      downloads: Value(downloads),
      revenue: Value(Revenue(usd: revenue, unconverted: const {})),
      rating: Value(Rating(average: rating, count: count)),
      dataUntil: yesterday,
      previousDownloads: before,
      previousRevenue: Revenue(usd: revenueBefore, unconverted: const {}),
    );
  }

  return AppOverview(
    appId: app.id,
    apple: card(Store.apple, apple),
    google: card(Store.google, google),
    refreshedAt: now,
  );
}
