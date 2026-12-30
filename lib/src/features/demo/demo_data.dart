import 'package:flutter_riverpod/misc.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/local_store.dart';
import '../../data/local/shot_library.dart';
import '../../providers.dart';
import '../accounts/admob_card.dart';
import '../apps/app_icon.dart';
import '../overview/estimate_provider.dart';
import '../overview/overview_provider.dart';
import 'demo_catalog.dart';
import 'demo_games.dart';
import 'demo_images.dart';
import 'demo_pages.dart';

// Modo demo (spec modo-demo): todo lo que la app leería de las tiendas, del
// llavero y de los datos locales sale de aquí. Ninguna sustitución llega a
// la red ni a los datos habituales, y lo que escribiría en una tienda falla
// con [UnsupportedError]: en la demo «Aplicar» está desactivado.

List<Override> demoOverrides() {
  final now = DateTime.now();
  DemoApp? byApple(String id) =>
      demoApps.where((d) => d.app.appleAppId == id).firstOrNull;
  DemoApp? byPackage(String pkg) =>
      demoApps.where((d) => d.app.googlePackage == pkg).firstOrNull;
  Never readOnly() => throw UnsupportedError('Demo stores are read-only.');

  return [
    localStoreProvider.overrideWithValue(_DemoStore(now)),
    credentialsProvider.overrideWith(_DemoCredentials.new),
    ascClientProvider.overrideWithValue(null),
    playClientProvider.overrideWithValue(null),
    msClientProvider.overrideWithValue(null),
    microsoftAppsProvider.overrideWith((ref) async => [
          for (final app in demoLinkedApps)
            if (app.microsoftStoreId != null)
              MicrosoftApp(
                  id: app.microsoftStoreId!, name: app.name, published: true),
        ]),
    // Demo data never reads or writes the local copy of reports.
    reportLibraryProvider.overrideWithValue(ReportLibrary()),
    appIconsProvider.overrideWith((ref, appId) async {
      final d = demoAppById(appId);
      if (d == null) return const AppIcons();
      final icon = demoIconPng(d.color, d.glyph);
      return AppIcons(
        apple: d.app.appleAppId == null ? null : icon,
        google: d.app.googlePackage == null ? null : icon,
      );
    }),
    appleAppsProvider.overrideWith((ref) async => [
          for (final app in demoLinkedApps)
            if (app.appleAppId != null)
              AppleApp(app.appleAppId!, app.name, app.bundleId!),
        ]),
    googleAppsProvider.overrideWith((ref) async => [
          for (final app in demoLinkedApps)
            if (app.googlePackage != null)
              GoogleApp(app.googlePackage!, app.name),
        ]),
    // Los totales y el gráfico salen de este histórico, como en la app.
    metricsHistoryProvider.overrideWith(() => _DemoMetrics(now)),
    // Los informes de la demo llegan hasta ayer: no hay nada que estimar.
    firstOpensSourceProvider.overrideWithValue(null),
    reportCacheStoreProvider.overrideWithValue(MemoryReportCacheStore()),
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
      return ProductsResult(_products(app));
    }),
    pricingReaderProvider
        .overrideWith((ref, store) => const _DemoPricingReader()),

    // Textos.
    appleListingProvider.overrideWith((ref, key) async {
      final (id, platform) = key;
      final app = demoAppById(id)?.app;
      return ListingSnapshots(
          apple: app?.appleAppId == null
              ? null
              : demoAppleListing(app!, platform));
    }),
    googleListingProvider.overrideWith((ref, id) async {
      final app = demoAppById(id)?.app;
      return ListingSnapshots(
          google: app?.googlePackage == null ? null : demoGoogleListing(app!),
          googleReadAt: now);
    }),

    microsoftListingProvider.overrideWith((ref, id) async {
      final app = demoAppById(id)?.app;
      return ListingSnapshots(
          microsoft: app?.microsoftStoreId == null
              ? null
              : demoMicrosoftListing(app!));
    }),

    // Versiones.
    microsoftSubmissionsProvider.overrideWith((ref, id) async =>
        demoAppById(id)?.app.microsoftStoreId == null
            ? null
            : demoMicrosoftSubmissions()),
    appleVersionsProvider.overrideWith((ref, id) async {
      final app = demoAppById(id)?.app;
      if (app?.appleAppId == null) return const ReleaseSnapshots();
      return ReleaseSnapshots(apple: demoAppleStoreVersions(app!, now));
    }),
    googleTracksProvider.overrideWith((ref, id) async {
      final app = demoAppById(id)?.app;
      if (app == null) return const ReleaseSnapshots();
      final tracks = demoGoogleTracks(app);
      return ReleaseSnapshots(
          google: tracks, googleReadAt: tracks == null ? null : now);
    }),
    releaseOpsProvider.overrideWithValue((
      appleVersions: (appleId) async {
        final d = byApple(appleId);
        return d == null ? const [] : demoAppleStoreVersions(d.app, now);
      },
      appleBuilds: (appleId, version, platform) async {
        final d = byApple(appleId);
        return d == null ? const [] : demoAppleBuilds(d.app, now);
      },
      googleTrack: (pkg, editId, track) async {
        final d = byPackage(pkg);
        return d == null
            ? const []
            : demoGoogleTracks(d.app)?.inTrack(track) ?? const [];
      },
      googleDeleteEdit: (pkg, editId) async {},
      googleUploadBundle: (pkg, editId, file, {onBytes}) async => readOnly(),
      inspectBundle: inspectAab,
    )),

    // Capturas e imágenes: las de ejemplo viven en su propia carpeta
    // temporal, nunca en la biblioteca real.
    shotLibraryProvider
        .overrideWithValue(ShotLibrary(baseDir: () async => demoImagesDir())),
    screenshotOpsProvider.overrideWithValue((
      readApple: (appleId, platform) async {
        final d = byApple(appleId);
        return d == null ? null : demoAppleShots(d, platform, now);
      },
      readGoogle: (pkg, slots) async {
        final d = byPackage(pkg);
        return d == null
            ? GoogleShotsSnapshot(const {})
            : demoGoogleShots(d, slots, now);
      },
      apple: (appleId) => AppleShotOps(
            libraryId: () async => readOnly(),
            send: (w) async => readOnly(),
            upload: (ops, bytes) async => readOnly(),
            readAsset: (id) async => readOnly(),
            readPlacements: (id) async => readOnly(),
          ),
      google: (pkg) => GoogleShotOps(
            send: (w) async => readOnly(),
            list: (edit, locale, type) async => readOnly(),
            upload: (edit, locale, type, bytes, mime) async => readOnly(),
            deleteEdit: (edit) async {},
          ),
    )),

    // Juegos: logros y leaderboards de ejemplo; tampoco escribe.
    gameServiceOpsProvider.overrideWithValue((
      readApple: (id) async => byApple(id)?.id == demoGamesAppId
          ? demoAppleGames()
          : GameSnapshot(store: Store.apple),
      readGoogle: (_) async => demoGoogleGames(),
      usesGameCenter: (_) async => false,
      readReviewTargets: (_) async =>
          (drafts: const <GameReviewDraft>[], platforms: const ['IOS']),
      ops: GameOps(
        apple: (w) async => readOnly(),
        google: (w) async => readOnly(),
        upload: (ops, bytes) async => readOnly(),
        readLocales: (kind, id) async => readOnly(),
        readVersion: (kind, id) async => readOnly(),
      ),
    )),

    // Páginas personalizadas de ejemplo; tampoco escribe.
    customPagesStoreProvider.overrideWithValue(DemoPagesStore(now)),

    // AdMob: una cuenta enlazada con su histórico en memoria.
    admobCanSyncProvider.overrideWithValue(true),
    admobLocalHistoryProvider.overrideWithValue(_DemoAdHistory(now)),
    admobSyncProvider.overrideWithValue((creds) async => null),
    admobLinkProvider.overrideWithValue(() async => readOnly()),
    admobVaultProvider.overrideWithValue(const _DemoAdMobVault()),
    admobExportProvider.overrideWithValue((json) async => null),
  ];
}

StoreProduct _monthly(LinkedApp app) => StoreProduct(
      store: Store.apple,
      kind: ProductKind.subscription,
      id: '${app.id}-monthly',
      productId: '${app.id}.monthly',
      name: '${app.name} Plus Monthly',
      state: 'APPROVED',
      period: 'ONE_MONTH',
    );

StoreProduct _yearly(LinkedApp app) => StoreProduct(
      store: Store.apple,
      kind: ProductKind.subscription,
      id: '${app.id}-yearly',
      productId: '${app.id}.yearly',
      name: '${app.name} Plus Yearly',
      state: 'APPROVED',
      period: 'ONE_YEAR',
    );

StoreProduct _upgrade(LinkedApp app) => StoreProduct(
      store: Store.apple,
      kind: ProductKind.iap,
      id: '${app.id}-pro',
      productId: '${app.id}.pro',
      name: '${app.name} Pro Upgrade',
      state: 'APPROVED',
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

List<StoreProduct> _products(LinkedApp app) => [
      if (app.appleAppId != null) ...[
        _monthly(app),
        _yearly(app),
        if (app.id == 'demo-notes') _upgrade(app),
      ],
      if (app.googlePackage != null) _lifetime(app),
    ];

class _DemoStore extends LocalStore {
  _DemoStore(DateTime now)
      : _data = LocalData(
          apps: [
            for (final app in demoLinkedApps)
              app.copyWith(basePrices: {
                for (final p in _products(app))
                  p.key: switch (p.id.split('-').last) {
                    'yearly' => 39.99,
                    'pro' => 9.99,
                    'lifetime' => 18.99,
                    _ => 5.99,
                  },
              }),
          ],
          overviews: {
            for (final app in demoLinkedApps) app.id: _overview(app, now)
          },
          appleVendorNumber: '80012345',
          googleReportsBucket: 'pubsite_prod_rev_01234567890123456789',
          history: demoHistory(now),
          listingDrafts: {
            demoApps[0].id: demoListingDraft(demoApps[0].app),
          },
          releaseDrafts: {
            demoApps[0].id: demoReleaseDraft(demoApps[0].app),
          },
          gameDrafts: {demoGamesAppId: demoGameDraft()},
          // Solo las dos primeras: pintar las imágenes lleva un momento y el
          // resto se pinta al abrir sus capturas.
          screenshots: {
            for (final d in demoApps.take(2)) d.id: demoScreenshots(d, now),
          },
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
        microsoft: MicrosoftCredentials('demo-tenant', 'demo-client', ''),
        admob: AdMobCredentials(
          clientId: 'demo',
          clientSecret: '',
          refreshToken: 'demo',
          publisherId: demoAdPublisher,
        ),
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

  @override
  Future<void> saveMicrosoft(MicrosoftCredentials creds,
          {Future<void> Function(MicrosoftCredentials)? check}) async =>
      throw UnsupportedError('Demo accounts are read-only.');

  @override
  Future<void> clearMicrosoft() async {}
}

/// Histórico de AdMob en memoria: arranca con el de ejemplo y guarda las
/// asociaciones que se hagan durante la demo.
class _DemoAdHistory extends LocalAdHistory {
  _DemoAdHistory(DateTime now)
      : _history = demoAdHistory(now),
        super(MemoryReportCacheStore(), () async => demoAdPublisher);

  AdHistory? _history;

  @override
  Future<AdHistory?> read() async => _history;

  @override
  Future<void> write(AdHistory history) async => _history = history;
}

class _DemoAdMobVault implements AdMobVault {
  const _DemoAdMobVault();

  @override
  Future<void> save(AdMobCredentials credentials) async =>
      throw UnsupportedError('Demo accounts are read-only.');

  @override
  Future<void> remove() async {}
}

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
      ('FR', 'FRA', 'EUR', 4.49, 0.92),
      ('IT', 'ITA', 'EUR', 4.49, 0.92),
      ('CA', 'CAN', 'CAD', 6.99, 1.37),
      ('MX', 'MEX', 'MXN', 69.0, 18.5),
      ('BR', 'BRA', 'BRL', 16.90, 5.15),
      ('AR', 'ARG', 'USD', 3.99, 1.0),
      ('IN', 'IND', 'INR', 199.0, 84.0),
      ('TR', 'TUR', 'TRY', 99.99, 34.5),
      ('JP', 'JPN', 'JPY', 650.0, 149.0),
      ('KR', 'KOR', 'KRW', 5900.0, 1390.0),
      ('AU', 'AUS', 'AUD', 7.49, 1.52),
    ];
    final apple = product.store == Store.apple;
    final multiplier = switch (product.id.split('-').last) {
      'yearly' => 7,
      'pro' => 2,
      'lifetime' => 3,
      _ => 1,
    };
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
                ApplePricePoint(
                    '${product.id}-$iso3-$i',
                    double.parse((amount * multiplier * (1 + i * 0.15))
                        .toStringAsFixed(2))),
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
    '333' => (4215, 986.40, 4.9, 207, 3880, 871.25),
    _ => null,
  };
  final google = switch (app.googlePackage) {
    'com.example.demonotes' => (18760, 2765.40, 4.6, 945, 18710, 3020.15),
    'com.example.demofocus' => (9120, 1526.80, 4.5, 479, 8240, 1530.10),
    'com.example.demobudget' => (7350, 642.90, 4.4, 391, 7610, 702.35),
    _ => null,
  };
  final microsoft = switch (app.microsoftStoreId) {
    demoMicrosoftStoreId => (2140, 418.30, 4.7, 96, 1980, 389.10),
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
    microsoft: card(Store.microsoft, microsoft),
    refreshedAt: now,
  );
}

/// El histórico por días de la demo: los últimos 30 días y los 30 anteriores
/// suman las cifras de [_overview]; más atrás, menos cada vez.
class _DemoMetrics extends MetricsHistoryNotifier {
  _DemoMetrics(this._now);
  final DateTime _now;

  @override
  Future<MetricsHistories> build() async {
    MetricsHistory of(Store store, String? Function(LinkedApp) id) =>
        MetricsHistory(store: store, syncedAt: _now, products: {
          for (final (i, app) in demoLinkedApps.indexed)
            if (id(app) case final key?)
              key: _demoProduct(
                  _overview(app, _now)
                      .stores
                      .firstWhere((s) => s.store == store),
                  _now,
                  i * 3 + store.index),
        });
    return MetricsHistories(
      apple: of(Store.apple, (a) => a.appleAppId),
      google: of(Store.google, (a) => a.googlePackage),
      microsoft: of(Store.microsoft, (a) => a.microsoftStoreId),
    );
  }

  /// La demo no pide nada a las tiendas.
  @override
  Future<void> sync({bool force = false}) async {}
}

ProductHistory _demoProduct(StoreOverview store, DateTime now, int seed) {
  final today = DateTime.utc(now.year, now.month, now.day);
  DateTime ago(int days) =>
      DateTime.utc(today.year, today.month, today.day - days);
  // Reparte [total] entre los días de [from] a [to] (días atrás), con más los
  // fines de semana. Redondea lo acumulado: la suma es exacta.
  List<(DateTime, double)> spread(
      double total, int from, int to, double unit, int salt) {
    final weights = [
      for (var i = from; i >= to; i--)
        (ago(i).weekday >= 6 ? 1.18 : 1.0) *
            (0.82 + ((i * i * 7 + i * 5 + (seed + salt) * 11) % 23) / 60),
    ];
    final sum = weights.fold(0.0, (a, b) => a + b);
    var run = 0.0, given = 0.0;
    return [
      for (final (n, w) in weights.indexed)
        () {
          run += w;
          final upTo = (total * run / sum / unit).round() * unit;
          final value = upTo - given;
          given = upTo;
          return (ago(from - n), value);
        }(),
    ];
  }

  List<(DateTime, double)> series(
          double current, double previous, double unit, int salt) =>
      [
        for (var block = 17; block >= 2; block--)
          ...spread(previous * (1 - block * .045), block * 30 + 30,
              block * 30 + 1, unit, salt),
        ...spread(previous, 60, 31, unit, salt),
        ...spread(current, 30, 1, unit, salt),
      ];
  final downloads = series((store.downloads as Value<int>).value.toDouble(),
      store.previousDownloads!.toDouble(), 1, 0);
  final revenue = series((store.revenue as Value<Revenue>).value.usd,
      store.previousRevenue!.usd, .01, 5);
  return ProductHistory(
    downloads: MetricSeries(spans: [
      for (final (day, v) in downloads) Span(day, day, v.round()),
    ], pending: {
      today
    }),
    revenue: MetricSeries(spans: [
      for (final (day, v) in revenue) Span(day, day, {'USD': v}),
    ], pending: {
      today
    }),
  );
}
