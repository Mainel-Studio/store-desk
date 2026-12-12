import '../core/ad_history.dart';
import '../core/core_text.dart';
import '../core/keychain.dart';
import '../core/listing_text.dart';
import '../core/local_data.dart';
import '../core/metrics_history.dart';
import '../core/models.dart';
import '../core/pricing_engine.dart';
import '../core/releases.dart';
import '../core/screenshots.dart';
import '../core/api_exception.dart';
import '../adapters/listing_requests.dart';
import '../data/apple/asc_client.dart';
import '../adapters/price_planners.dart';
import '../adapters/admob/admob_client.dart';
import '../ports/ad_revenue_source.dart';
import '../data/google/play_client.dart';
import '../data/local/ad_history_file.dart';
import '../data/local/catalog_reader.dart';
import '../data/local/mac_paths.dart';
import 'ad_revenue.dart';
import 'listing_preview.dart';
import 'price_table.dart';
import 'pricing_service.dart';
import 'screenshot_service.dart';

class QueryIssue {
  final String code;
  final String message;
  final String? store;

  /// Translatable form of [message], when the core wrote it.
  final CoreText? text;

  const QueryIssue(this.code, this.message, {this.store, this.text});

  Map<String, Object?> toJson() => {
        'code': code,
        'message': message,
        if (store != null) 'store': store,
      };
}

class QueryResult {
  final String status;
  final Object? data;
  final List<QueryIssue> issues;

  const QueryResult(this.status, {this.data, this.issues = const []});

  bool get invalidInput => issues.any((issue) => issue.code == 'invalid_input');

  Map<String, Object?> toJson() => {
        'status': status,
        'data': data,
        'issues': issues.map((issue) => issue.toJson()).toList(),
      };
}

class PreviewInput {
  final String appId;
  final String productKey;
  final double? baseUsd;
  final Map<String, Object?>? settings;
  final List<String>? territories;

  const PreviewInput({
    required this.appId,
    required this.productKey,
    this.baseUsd,
    this.settings,
    this.territories,
  });
}

class StoreProducts {
  final List<StoreProduct> products;
  final List<QueryIssue> issues;
  final bool hasResult;

  const StoreProducts(this.products, this.issues, {required this.hasResult});
}

/// Falta la credencial de la tienda para leer.
class MissingCredentials implements Exception {
  final Store store;
  const MissingCredentials(this.store);
}

class PricingReader {
  final AscClient? asc;
  final PlayClient? play;

  const PricingReader({this.asc, this.play});

  bool canRead(Store store) =>
      store == Store.apple ? asc != null : play != null;

  Future<StoreProducts> listProducts(LinkedApp app, Store store) async {
    if (!canRead(store)) {
      return StoreProducts([], [missingCredentials(store)], hasResult: false);
    }
    final List<Future<List<StoreProduct>> Function()> requests;
    if (store == Store.apple) {
      requests = [
        () async => [
              await asc!.listAppPrice(
                  AppleApp(app.appleAppId!, app.name, app.bundleId ?? ''))
            ],
        () => asc!.listIaps(app.appleAppId!),
        () => asc!.listSubscriptions(app.appleAppId!),
      ];
    } else {
      requests = [
        () => play!.listOneTime(app.googlePackage!),
        () => play!.listSubscriptions(app.googlePackage!),
      ];
    }
    final products = <StoreProduct>[];
    final issues = <QueryIssue>[];
    var hasResult = false;
    for (final request in requests) {
      try {
        products.addAll(await request());
        hasResult = true;
      } catch (error) {
        issues.add(storeIssue(store, error));
      }
    }
    return StoreProducts(products, issues, hasResult: hasResult);
  }

  /// Lectura en vivo de la ficha de App Store (solo lectura).
  Future<AppleListingSnapshot> readAppleListing(LinkedApp app,
      {String? platform}) {
    final client = asc;
    if (client == null) throw const MissingCredentials(Store.apple);
    return client.readListing(app.appleAppId!, platform: platform);
  }

  /// Capturas de App Store de la versión editable (o la publicada). Solo
  /// lee: nunca abre nada en Google.
  Future<AppleShotsState?> readAppleShots(LinkedApp app, {String? platform}) {
    final client = asc;
    if (client == null) throw const MissingCredentials(Store.apple);
    return loadAppleShotsState(
      listing: () => client.readListing(app.appleAppId!, platform: platform),
      groups: client.readShotGroups,
      placements: client.readPlacements,
    );
  }

  Future<List<AppleStoreVersion>> readAppleVersions(LinkedApp app) {
    final client = asc;
    if (client == null) throw const MissingCredentials(Store.apple);
    return client.listVersions(app.appleAppId!);
  }

  Future<ProductPricingData> loadPricing(LinkedApp app, StoreProduct product,
          {ProgressCallback? onProgress}) =>
      product.store == Store.apple
          ? asc!.loadPricing(product, onProgress: onProgress)
          : play!.loadPricing(app.googlePackage!, product);

  void close() {
    asc?.close();
    play?.close();
  }
}

QueryIssue _coded(String code, Store store, CoreText text) =>
    QueryIssue(code, text.es, store: store.name, text: text);

QueryIssue missingCredentials(Store store) => _coded('missing_credentials',
    store, CoreText(CoreCode.missingCredentials, [store]));

QueryIssue storeIssue(Store store, Object error) => _coded(
    'store_unavailable',
    store,
    CoreText(CoreCode.storeUnavailable, [
      store,
      if (error is ApiException && error.status > 0) error.status else null,
    ]));

class PricePreview {
  final List<PriceRow> rows;
  final WritePlan plan;
  final List<String> fallbackFxTerritories;

  const PricePreview(this.rows, this.plan, this.fallbackFxTerritories);
}

PricePreview preparePricePreview({
  required LinkedApp app,
  required StoreProduct product,
  required ProductPricingData data,
  required LocalData local,
  required PricingSettings settings,
  required double baseUsd,
  List<String>? territories,
}) {
  final rows = computeRows(
      product: product,
      data: data,
      settings: settings,
      local: local,
      baseUsd: baseUsd);
  final included = territories?.toSet();
  if (included != null &&
      !rows.map((row) => row.iso2).toSet().containsAll(included)) {
    throw const FormatException('Hay territorios ajenos al producto.');
  }
  final selected = rows
      .where(
          (row) => included == null ? row.changes : included.contains(row.iso2))
      .toList();
  final changes = selected.where((row) => row.changes).toList();
  final plan = changes.isEmpty
      ? WritePlan(product.store, const [], const [])
      : planChanges(
          planners: kPricePlanners,
          product: product,
          data: data,
          selected: changes,
          app: app,
          local: local);
  return PricePreview(
    selected,
    plan,
    rowsOnFallbackFx(selected, data, local, rateTableId: settings.rateTableId)
        .map((row) => row.iso2)
        .toList(),
  );
}

class DeskQueries {
  final Future<LocalData> Function() _readCatalog;
  final Future<PricingReader> Function(Set<Store>) _openPricing;
  final Future<AdHistory?> Function() _readAds;
  final Future<void> Function(AdHistory) _writeAds;
  final Future<(AdRevenueSource, String)?> Function() _openAds;
  final DateTime Function() _clock;
  DeskQueries(this._readCatalog, this._openPricing,
      {Future<AdHistory?> Function()? readAds,
      Future<void> Function(AdHistory)? writeAds,
      Future<(AdRevenueSource, String)?> Function()? openAds,
      DateTime Function()? clock})
      : _readAds = readAds ?? _noAds,
        _writeAds = writeAds ?? _ignoreAds,
        _openAds = openAds ?? _noSource,
        _clock = clock ?? DateTime.now;

  /// Lo que usan la CLI y el MCP aparte en macOS: el catálogo y el histórico
  /// de la app, y las credenciales del llavero.
  factory DeskQueries.local() => DeskQueries.withSecrets(
        readCatalog: () => CatalogReader.macOS().read(),
        readSecret: Keychain.read,
        ads: LocalAdHistory.macOS(),
      );

  /// Consultas sobre un catálogo y unas credenciales dadas: [readSecret] lee
  /// una cuenta (`apple.p8`, `admob.credentials`…) del almacén de la
  /// plataforma. La app las usa para servir el MCP en macOS y en Windows
  /// (spec mcp-en-ajustes).
  factory DeskQueries.withSecrets({
    required Future<LocalData> Function() readCatalog,
    required Future<String?> Function(String account) readSecret,
    LocalAdHistory? ads,
  }) =>
      DeskQueries(readCatalog, (stores) => openPricingWith(readSecret, stores),
          readAds: ads?.read, writeAds: ads?.write, openAds: () async {
        final raw = await readSecret(kAdMobKeychainAccount);
        if (raw == null) return null;
        final creds = AdMobCredentials.parse(raw);
        return (AdMobClient(creds) as AdRevenueSource, creds.publisherId);
      });

  static Future<(AdRevenueSource, String)?> _noSource() async => null;

  /// Trae de AdMob los días nuevos y los que aún pueden cambiar, y los
  /// guarda. Con fallo, lo guardado no cambia.
  Future<QueryResult> adSync() async {
    try {
      return await _adSync();
    } catch (e) {
      if (isMacAppDataDenied(e)) return _macAppDataDenied;
      rethrow;
    }
  }

  Future<QueryResult> _adSync() async {
    final (AdRevenueSource, String)? opened;
    try {
      opened = await _openAds();
    } on FormatException {
      return _adsNotLinked;
    }
    if (opened == null) return _adsNotLinked;
    final (source, publisher) = opened;
    final r = await syncAds(source, await _adHistory(),
        publisherId: publisher, now: _clock().toUtc());
    if (r.error != null) {
      final e = r.error;
      return QueryResult('error', issues: [
        QueryIssue(
            e is ApiException && e.text?.code == CoreCode.adMobRelink
                ? 'admob_relink'
                : 'admob_unavailable',
            e is ApiException ? e.message : 'No se pudo leer AdMob.'),
      ]);
    }
    await _writeAds(r.history);
    return QueryResult('ok', data: {
      'apps': r.history.apps.length,
      'syncedAt': r.history.syncedAt?.toUtc().toIso8601String(),
    });
  }

  static Future<AdHistory?> _noAds() async => null;
  static Future<void> _ignoreAds(AdHistory _) async {}

  /// Ingresos por anuncios guardados, por app enlazada (o solo [appId]) y
  /// por día, de [from] a [through]. Solo lee lo guardado: sin red.
  Future<QueryResult> adRevenue(
          {String? appId, required DateTime from, required DateTime through}) =>
      _withCatalog((local) async {
        if (through.isBefore(from)) {
          return _invalid('La fecha final es anterior a la inicial.');
        }
        if (appId != null && _findApp(local, appId) == null) {
          return _invalid('La app no está vinculada.');
        }
        final history = await _adHistory();
        if (history == null) return _adsNotLinked;
        final window = (from: from, through: through);
        final r = adRevenueByApp(history, local.apps, window);
        String day(DateTime d) => d.toIso8601String().substring(0, 10);
        return QueryResult('ok', data: {
          'apps': [
            for (final app in local.apps)
              if ((appId == null || app.id == appId) && r.byApp[app.id] != null)
                {
                  'appId': app.id,
                  'name': app.name,
                  'amounts': r.byApp[app.id]!.figure.value,
                  'estimated': r.byApp[app.id]!.estimated,
                  'partial': r.byApp[app.id]!.figure.partial,
                  'days': [
                    for (final e
                        in _adDays(history, r.byApp[app.id]!.sources, window)
                            .entries)
                      {'date': day(e.key), 'amounts': e.value},
                  ],
                },
          ],
          if (appId == null)
            'unassigned': [
              for (final e in r.unassigned.entries)
                {'adMobAppId': e.key, 'name': e.value.name},
            ],
          if (history.syncedAt case final at?)
            'syncedAt': at.toUtc().toIso8601String(),
        });
      });

  /// Asocia a mano una app de AdMob a una app enlazada ([appId] null quita
  /// la asociación).
  Future<QueryResult> linkAd(String adMobAppId, String? appId) =>
      _withCatalog((local) async {
        final history = await _adHistory();
        if (history == null) return _adsNotLinked;
        if (!history.apps.containsKey(adMobAppId)) {
          return _invalid('La app de AdMob no está en el histórico.');
        }
        if (appId != null && _findApp(local, appId) == null) {
          return _invalid('La app no está vinculada.');
        }
        await _writeAds(
            history.withIgnored(adMobAppId, false).withLink(adMobAppId, appId));
        return QueryResult('ok',
            data: {'adMobAppId': adMobAppId, 'appId': appId});
      });

  Future<AdHistory?> _adHistory() async {
    try {
      return await _readAds();
    } catch (e) {
      // Sin permiso de macOS no es «sin histórico»: lo dice (ver _withCatalog).
      if (isMacAppDataDenied(e)) rethrow;
      return null;
    }
  }

  Future<QueryResult> listApps() => _withCatalog((local) async => QueryResult(
        'ok',
        data: [
          for (final app in local.apps)
            {
              'appId': app.id,
              'name': app.name,
              if (app.appleAppId != null) 'appleAppId': app.appleAppId,
              if (app.googlePackage != null) 'googlePackage': app.googlePackage,
            },
        ],
      ));

  Future<QueryResult> listProducts(String appId) => _withCatalog((local) async {
        final app = _findApp(local, appId);
        if (app == null) return _invalid('La app no está vinculada.');
        final stores = {
          if (app.appleAppId != null) Store.apple,
          if (app.googlePackage?.isNotEmpty ?? false) Store.google,
        };
        final reader = await _openPricing(stores);
        try {
          final results = await Future.wait(
              stores.map((store) => reader.listProducts(app, store)));
          final issues = results.expand((result) => result.issues).toList();
          final products = results.expand((result) => result.products);
          final status = issues.isEmpty
              ? 'ok'
              : results.any((result) => result.hasResult)
                  ? 'partial'
                  : 'error';
          return QueryResult(status,
              data: status == 'error'
                  ? null
                  : products.map(_productJson).toList(),
              issues: issues);
        } finally {
          reader.close();
        }
      });

  Future<QueryResult> preview(PreviewInput input) =>
      _withCatalog((local) async {
        final app = _findApp(local, input.appId);
        if (app == null) return _invalid('La app no está vinculada.');
        final store = switch (input.productKey.split(':').first) {
          'apple' => Store.apple,
          'google' => Store.google,
          _ => null,
        };
        if (store == null ||
            (store == Store.apple
                ? app.appleAppId == null
                : !(app.googlePackage?.isNotEmpty ?? false))) {
          return _invalid('El producto no pertenece a la app.');
        }
        final PricingSettings settings;
        try {
          settings = _settings(app.settings, input.settings);
          final base = input.baseUsd;
          if (base != null && (!base.isFinite || base <= 0)) {
            throw const FormatException(
                'El precio base debe ser positivo y finito.');
          }
        } on FormatException catch (error) {
          return _invalid(error.message);
        }
        final reader = await _openPricing({store});
        try {
          final result = await reader.listProducts(app, store);
          final matches =
              result.products.where((p) => p.key == input.productKey);
          if (matches.isEmpty) {
            return result.issues.isEmpty
                ? _invalid('El producto no pertenece a la app.')
                : QueryResult('error', issues: result.issues);
          }
          final product = matches.first;
          if (!product.editable) {
            return _invalid(notEditableReason(product));
          }
          final ProductPricingData data;
          try {
            data = await reader.loadPricing(app, product);
          } catch (error) {
            return QueryResult('error', issues: [storeIssue(store, error)]);
          }
          final base = input.baseUsd ?? resolveBaseUsd(app, product, data);
          final PricePreview preview;
          try {
            preview = preparePricePreview(
              app: app,
              product: product,
              data: data,
              local: local,
              settings: settings,
              baseUsd: base,
              territories: input.territories,
            );
          } on FormatException catch (error) {
            return _invalid(error.message);
          } catch (_) {
            return QueryResult('error', issues: [
              QueryIssue('price_plan_unavailable',
                  'No se pudo preparar el plan de precios.',
                  store: store.name),
            ]);
          }
          return QueryResult(result.issues.isEmpty ? 'ok' : 'partial',
              issues: result.issues,
              data: _previewJson(app, product, base, settings, preview));
        } finally {
          reader.close();
        }
      });

  /// Textos de la ficha. App Store se lee en vivo (solo lectura); Google sale
  /// de la última lectura de la app de escritorio y nunca se consulta.
  Future<QueryResult> listTexts(String appId, {String? platform}) =>
      _withTexts(appId, platform, (app, apple, cache, draft) {
        // El plan actúa sobre la plataforma de la versión pendiente si la hay
        // y, si no, sobre la que se leyó.
        final applePlatform = draft.pendingVersion?.platform ?? apple?.platform;
        return QueryResult('ok', data: {
          'appId': app.id,
          if (apple != null)
            'apple': {
              'platform': applePlatform,
              'readPlatform': apple.platform,
              'platforms': apple.platforms,
              'locales': _textsLocales(
                Store.apple,
                {for (final e in apple.locales.entries) e.key: e.value.values},
                draft,
                (key) => key.platform == null || key.platform == applePlatform,
                applePlatform,
              ),
            },
          if (_hasGoogle(app))
            'google': {
              ..._googleRead(cache),
              'locales': _textsLocales(
                Store.google,
                cache?.snapshot.locales ?? const {},
                draft,
                (_) => true,
                null,
              ),
            },
        });
      });

  /// Simula el borrador de textos con el mismo plan que la app. No envía ni
  /// guarda nada.
  Future<QueryResult> previewTexts(String appId, {String? platform}) =>
      _withTexts(appId, platform, (app, apple, cache, draft) {
        // La misma simulación que la app (CA-12): poda, plan, reconcile y
        // obligatorios sin escribir, con la lectura en vivo de Apple y la
        // última de Google guardada.
        final ListingPreview preview;
        try {
          preview = previewListingPlan(
              requests: kListingRequests,
              app,
              apple: apple,
              google: cache?.snapshot,
              draft: draft);
        } catch (_) {
          return const QueryResult('error', issues: [
            QueryIssue('listing_plan_unavailable',
                'No se pudo preparar el plan de textos.'),
          ]);
        }
        final plan = preview.plan;
        return QueryResult('ok', data: {
          'appId': app.id,
          if (_hasGoogle(app)) 'google': _googleRead(cache),
          'steps': [
            for (final step in plan.steps)
              {
                'store': step.store.name,
                'kind': step.kind.name,
                'method': step.request.method,
                'url': step.request.url,
                'body': step.request.body,
                'changes': [
                  for (final change in step.changes)
                    {
                      'key': change.key.toKeyString(),
                      'before': change.before,
                      'after': change.after,
                    },
                ],
              },
          ],
          'skipped': [
            for (final skip in preview.skipped)
              {'key': skip.key.toKeyString(), 'reason': skip.reason},
          ],
          'conflicts': [
            for (final conflict in plan.conflicts)
              {
                'key': conflict.key.toKeyString(),
                'base': conflict.base,
                'current': conflict.current,
                'mine': conflict.mine,
              },
          ],
        });
      });

  /// Versiones de la app (gestion-de-versiones, CA-3). App Store se lee en
  /// vivo; Google sale de la última lectura de la app de escritorio y nunca
  /// se consulta (no se abre ninguna edición).
  Future<QueryResult> listVersions(String appId, {String? platform}) =>
      _withCatalog((local) async {
        final app = _findApp(local, appId);
        if (app == null) return _invalid('La app no está vinculada.');
        if (platform != null && app.appleAppId == null) {
          return _invalid('La plataforma solo aplica a App Store.');
        }
        if (platform != null && platform.trim().isEmpty) {
          return _invalid('La plataforma no es válida.');
        }
        final issues = <QueryIssue>[];
        List<AppleStoreVersion>? apple;
        if (app.appleAppId != null) {
          final reader = await _openPricing({Store.apple});
          try {
            apple = await reader.readAppleVersions(app);
          } on MissingCredentials catch (error) {
            issues.add(missingCredentials(error.store));
          } catch (error) {
            issues.add(storeIssue(Store.apple, error));
          } finally {
            reader.close();
          }
        }
        if (platform != null &&
            apple != null &&
            !apple.any((v) => v.platform == platform)) {
          return _invalid('La app no tiene esa plataforma.');
        }
        final cache = _hasGoogle(app) ? local.googleTracksCache[app.id] : null;
        final google = cache?.snapshot.releases ?? const <GoogleTrackRelease>[];
        final rows = buildVersionRows(
            apple: apple ?? const [], google: google, applePlatform: platform);
        // Si App Store falla, lo de Google (la última lectura) sigue valiendo.
        return QueryResult(
          issues.isEmpty
              ? 'ok'
              : _hasGoogle(app)
                  ? 'partial'
                  : 'error',
          issues: issues,
          data: {
            'appId': app.id,
            if (apple != null)
              'apple': {
                'platforms': [
                  for (final p in {for (final v in apple) v.platform}) p
                ],
              },
            if (_hasGoogle(app))
              'google': {
                'read': cache != null,
                'readAt': cache?.readAt.toUtc().toIso8601String(),
              },
            'versions': [for (final r in rows) r.toJson()],
          },
        );
      });

  /// Capturas de una app (gestion-de-versiones, fase 5). App Store se lee
  /// en vivo; de Google Play no se lee nada (haría falta abrir una edición):
  /// solo sale lo guardado en este Mac (biblioteca y borrador).
  Future<QueryResult> listScreenshots(String appId, {String? platform}) =>
      _withCatalog((local) async {
        final app = _findApp(local, appId);
        if (app == null) return _invalid('La app no está vinculada.');
        if (platform != null && app.appleAppId == null) {
          return _invalid('La plataforma solo aplica a App Store.');
        }
        if (platform != null && platform.trim().isEmpty) {
          return _invalid('La plataforma no es válida.');
        }
        final issues = <QueryIssue>[];
        AppleShotsState? apple;
        var appleRead = false;
        if (app.appleAppId != null) {
          final reader = await _openPricing({Store.apple});
          try {
            apple = await reader.readAppleShots(app, platform: platform);
            appleRead = true;
          } on MissingCredentials catch (error) {
            issues.add(missingCredentials(error.store));
          } catch (error) {
            if (platform != null && error is ArgumentError) {
              return _invalid('La app no tiene esa plataforma.');
            }
            issues.add(storeIssue(Store.apple, error));
          } finally {
            reader.close();
          }
        }
        final shots = local.screenshots[app.id] ?? AppScreenshots();
        String name(String id) => shots.image(id)?.fileName ?? id;
        final draftKeys = shots.draft.keys.toList()
          ..sort((a, b) => a.toKeyString().compareTo(b.toKeyString()));
        final hasLocal = shots.library.isNotEmpty || shots.draft.isNotEmpty;
        return QueryResult(
          issues.isEmpty
              ? 'ok'
              : hasLocal || _hasGoogle(app)
                  ? 'partial'
                  : 'error',
          issues: issues,
          data: {
            'appId': app.id,
            if (appleRead)
              'apple': apple == null
                  ? null
                  : {
                      'version': apple.versionString,
                      'platform': apple.platform,
                      'editable': apple.editable,
                      'slots': [
                        for (final loc
                            in (apple.localeIds.keys.toList()..sort()))
                          for (final g in apple.groups)
                            if (apple.inSlot(loc, g.slotId).isNotEmpty)
                              {
                                'locale': loc,
                                'slot': g.slotId,
                                'maxCount': g.maxCount,
                                'screenshots': [
                                  for (final p in apple.inSlot(loc, g.slotId))
                                    p.fileName ?? p.id
                                ],
                              },
                      ],
                    },
            if (_hasGoogle(app)) 'google': {'read': false},
            'library': [
              for (final i in shots.library)
                {
                  'fileName': i.fileName,
                  'format': i.format,
                  'width': i.width,
                  'height': i.height,
                  'fileSize': i.fileSize,
                },
            ],
            'draft': [
              for (final k in draftKeys)
                {
                  'store': k.store.name,
                  'locale': k.locale,
                  'slot': k.slot,
                  'images': [for (final id in shots.draft[k]!) name(id)],
                },
            ],
          },
        );
      });

  Future<QueryResult> _withTexts(
    String appId,
    String? platform,
    QueryResult Function(LinkedApp, AppleListingSnapshot?, CachedGoogleListing?,
            ListingDraft)
        build,
  ) =>
      _withCatalog((local) async {
        final app = _findApp(local, appId);
        if (app == null) return _invalid('La app no está vinculada.');
        if (platform != null && app.appleAppId == null) {
          return _invalid('La plataforma solo aplica a App Store.');
        }
        if (platform != null && platform.trim().isEmpty) {
          return _invalid('La plataforma no es válida.');
        }
        AppleListingSnapshot? apple;
        if (app.appleAppId != null) {
          final reader = await _openPricing({Store.apple});
          try {
            apple = await reader.readAppleListing(app, platform: platform);
          } on MissingCredentials catch (error) {
            return QueryResult('error',
                issues: [missingCredentials(error.store)]);
          } catch (error) {
            // La app no tiene esa plataforma: es la entrada, no la tienda.
            // Cualquier otro error, también otro ArgumentError (p. ej. una
            // clave mal formada), es un fallo de la lectura.
            if (platform != null &&
                error is ArgumentError &&
                error.name == 'platform') {
              return _invalid('La app no tiene esa plataforma.');
            }
            return QueryResult('error',
                issues: [storeIssue(Store.apple, error)]);
          } finally {
            reader.close();
          }
        }
        return build(app, apple, local.googleListingCache[app.id],
            local.listingDrafts[app.id] ?? ListingDraft());
      });

  Future<QueryResult> _withCatalog(
      Future<QueryResult> Function(LocalData) operation) async {
    final LocalData local;
    try {
      local = await _readCatalog();
    } catch (e) {
      if (isMacAppDataDenied(e)) return _macAppDataDenied;
      return const QueryResult('error', issues: [
        QueryIssue('catalog_unreadable', 'No se pudo leer el catálogo local.'),
      ]);
    }
    try {
      return await operation(local);
    } catch (e) {
      if (isMacAppDataDenied(e)) return _macAppDataDenied;
      rethrow;
    }
  }
}

double resolveBaseUsd(
        LinkedApp app, StoreProduct product, ProductPricingData data) =>
    app.basePrices[product.key] ?? data.current['US']?.amount ?? 0.99;

LinkedApp? _findApp(LocalData local, String id) {
  for (final app in local.apps) {
    if (app.id == id) return app;
  }
  return null;
}

const _macAppDataDenied = QueryResult('error', issues: [
  QueryIssue('mac_app_data_denied', kMacAppDataDeniedHelp),
]);

const _adsNotLinked = QueryResult('error', issues: [
  QueryIssue('admob_not_linked',
      'No hay datos de AdMob guardados. Enlaza AdMob y actualiza.'),
]);

/// Importes por día de las apps de AdMob [ids] dentro de [window].
Map<DateTime, Map<String, double>> _adDays(
    AdHistory history, List<String> ids, DayWindow window) {
  final out = <DateTime, Map<String, double>>{};
  for (final id in ids) {
    for (final s in history.apps[id]!.earnings.spans) {
      if (s.from.isBefore(window.from) || s.through.isAfter(window.through)) {
        continue;
      }
      out.update(s.from, (v) => addAmounts(v, s.value),
          ifAbsent: () => s.value);
    }
  }
  return Map.fromEntries(
      out.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
}

QueryResult _invalid(String message) =>
    QueryResult('error', issues: [QueryIssue('invalid_input', message)]);

PricingSettings _settings(PricingSettings saved, Map<String, Object?>? input) {
  // La tabla no se cambia desde CLI o MCP: se valida el resto y se conserva.
  final values = {...saved.toJson()..remove('rateTableId'), ...?input};
  final intensity = values['intensity'];
  final min = values['minFactor'];
  final max = values['maxFactor'];
  final ending = values['ending'];
  final extended = values['googleExtendedLimit'];
  if (values.length != 5 ||
      intensity is! int ||
      intensity < 0 ||
      intensity > 100 ||
      min is! num ||
      !min.isFinite ||
      min <= 0 ||
      max is! num ||
      !max.isFinite ||
      max < min ||
      !const ['auto', 'd99', 'r'].contains(ending) ||
      extended is! bool) {
    throw const FormatException('La configuración de precios no es válida.');
  }
  return PricingSettings.fromJson(values).withRateTable(saved.rateTableId);
}

bool _hasGoogle(LinkedApp app) => app.googlePackage?.isNotEmpty ?? false;

Map<String, Object?> _googleRead(CachedGoogleListing? cache) => {
      'read': cache != null,
      'readAt': cache?.readAt.toUtc().toIso8601String(),
    };

/// Valor actual y valor del borrador por idioma y campo. Solo salen los
/// campos que tienen alguno de los dos.
Map<String, Object?> _textsLocales(
  Store store,
  Map<String, Map<ListingField, String>> current,
  ListingDraft draft,
  bool Function(DraftKey) inScope,
  String? platform,
) {
  final edits = {
    for (final e in draft.edits.entries)
      if (e.key.store == store && inScope(e.key)) e.key: e.value,
  };
  final locales = {
    ...current.keys,
    for (final key in edits.keys) key.locale,
    for (final key in draft.newLocales.keys)
      if (key.$1 == store) key.$2,
  }.toList()
    ..sort();
  return {
    for (final locale in locales)
      locale: {
        for (final field in ListingField.forStore(store))
          if (current[locale]?[field] case final value?)
            field.name: {
              'current': value,
              ..._draftOf(edits, locale, field, platform),
            }
          else if (_draftOf(edits, locale, field, platform) case final draftOnly
              when draftOnly.isNotEmpty)
            field.name: draftOnly,
      },
  };
}

/// El borrador de ese idioma y campo para [platform]; el de una entrada sin
/// plataforma solo si no hay una específica. Nunca depende del orden del mapa.
Map<String, Object?> _draftOf(
  Map<DraftKey, DraftValue> edits,
  String locale,
  ListingField field,
  String? platform,
) {
  DraftValue? generic;
  for (final e in edits.entries) {
    if (e.key.locale != locale || e.key.field != field) continue;
    if (e.key.platform == platform && platform != null) {
      return {'draft': e.value.value};
    }
    if (e.key.platform == null || platform == null) generic ??= e.value;
  }
  return generic == null ? const {} : {'draft': generic.value};
}

Map<String, Object?> _productJson(StoreProduct product) => {
      'productKey': product.key,
      'store': product.store.name,
      'kind': product.kind.name,
      'productId': product.productId,
      'name': product.name,
      'state': product.state,
      'editable': product.editable,
    };

Map<String, Object?> _previewJson(LinkedApp app, StoreProduct product,
    double base, PricingSettings settings, PricePreview preview) {
  final plan = preview.plan;
  return {
    'appId': app.id,
    ..._productJson(product),
    'baseUsd': base,
    'settings': settings.toJson(),
    'rows': [
      for (final row in preview.rows)
        {
          'territory': row.iso2,
          if (row.current case final current?)
            'current': {'amount': current.amount, 'currency': current.currency},
          if (row.proposed case final proposed?)
            'proposed': {
              'amount': proposed.amount,
              'currency': proposed.currency
            },
        },
    ],
    'warnings': [
      for (final territory in preview.fallbackFxTerritories)
        {'code': 'fallback_fx', 'territory': territory},
      for (final (row, reason) in plan.skipped)
        {'code': 'skipped', 'territory': row.iso2, 'message': reason.es},
    ],
    'writeCount': plan.writes.length,
    'writes': [
      for (final write in plan.writes)
        {
          'method': write.request.method,
          'url': write.request.url,
          'body': write.request.body,
          'territories': write.rows.map((row) => row.iso2).toList(),
        },
    ],
    'keptDated': plan.keptDated,
  };
}

/// Abre las tiendas con las credenciales que lee [readSecret].
Future<PricingReader> openPricingWith(
    Future<String?> Function(String account) readSecret,
    Set<Store> stores) async {
  AscClient? asc;
  PlayClient? play;
  if (stores.contains(Store.apple)) {
    final issuer = await readSecret('apple.issuer');
    final keyId = await readSecret('apple.keyId');
    final pem = await readSecret('apple.p8');
    if (issuer != null && keyId != null && pem != null) {
      asc = AscClient(AppleCredentials(issuer, keyId, pem));
    }
  }
  if (stores.contains(Store.google)) {
    final json = await readSecret('google.serviceAccount');
    if (json != null) {
      try {
        play = PlayClient(PlayClient.parseServiceAccount(json));
      } catch (_) {
        // El catálogo puede seguir disponible para Apple.
      }
    }
  }
  return PricingReader(asc: asc, play: play);
}
