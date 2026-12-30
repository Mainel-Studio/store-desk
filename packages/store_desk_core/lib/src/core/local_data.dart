import 'custom_pages.dart';
import 'game_services.dart';
import 'listing_text.dart';
import 'models.dart';
import 'overview.dart';
import 'rate_tables.dart';
import 'releases.dart';
import 'screenshots.dart';

enum Appearance {
  system,
  light,
  dark;

  static Appearance fromJson(Object? value) => switch (value) {
        'light' => light,
        'dark' => dark,
        _ => system,
      };
}

/// Idioma de la interfaz. `system` sigue al de macOS.
enum AppLanguage {
  system,
  es,
  en;

  static AppLanguage fromJson(Object? value) => switch (value) {
        'es' => es,
        'en' => en,
        _ => system,
      };
}

/// Estado local persistido en `~/Library/Application Support/<app>/store_desk.json`.
/// Las claves NO se guardan aquí: van al llavero.
class LocalData {
  final List<LinkedApp> apps;

  /// Tablas de índices y tipos de cambio del usuario. La integrada no está
  /// aquí: es virtual ([kBuiltInRateTableId]).
  final List<RateTable> rateTables;

  /// Tabla que usan las apps sin tabla elegida.
  final String defaultRateTableId;
  final String googleRegionsVersion;
  final bool preserveCurrentSubscribers;
  final bool useStoreFx;

  /// El servidor MCP de la app está encendido (spec mcp-en-ajustes).
  final bool mcpServerEnabled;

  /// Modo consulta (spec modo-consulta): en este dispositivo solo se leen las
  /// tiendas. No sale ningún cambio hacia ellas, aunque la clave lo permita.
  final bool viewOnly;
  final Appearance appearance;
  final AppLanguage language;
  final List<HistoryEntry> history;

  /// Descuentos de App Store creados por Store Desk y aún por retirar.
  final List<AppleDiscountRecord> appleDiscounts;

  /// Última app y último producto elegidos, para restaurarlos al abrir.
  final String? lastAppId;
  final String? lastProductKey;

  /// Borradores de textos de ficha por id de app. Son de la app, no de la
  /// tienda: sobreviven a cerrarla (CA-2).
  final Map<String, ListingDraft> listingDrafts;

  /// Última lectura de Google Play por id de app (CA-19).
  final Map<String, CachedGoogleListing> googleListingCache;

  /// Última lectura de las pistas de Google Play por id de app, para la CLI
  /// y el MCP (gestion-de-versiones, CA-3).
  final Map<String, CachedGoogleTracks> googleTracksCache;

  /// Versión en preparación por id de app (gestion-de-versiones, fase 2).
  final Map<String, ReleaseDraft> releaseDrafts;

  /// Capturas por id de app: biblioteca, borrador y assets de App Store
  /// (gestion-de-versiones, fase 5).
  final Map<String, AppScreenshots> screenshots;

  /// Logros y leaderboards por id de app: cambios sin aplicar, parejas e
  /// iconos (spec juegos).
  final Map<String, GameDraft> gameDrafts;

  /// Páginas personalizadas por id de app: cambios sin aplicar (spec
  /// paginas-personalizadas).
  final Map<String, PagesDraft> pageDrafts;

  /// Última foto del Resumen por id de app (CA-3).
  final Map<String, AppOverview> overviews;

  /// Número de vendedor de App Store Connect para los informes de ventas.
  final String? appleVendorNumber;

  /// Bucket de informes de Play Console (`pubsite_prod_rev_…`).
  final String? googleReportsBucket;

  /// La cifra del gráfico del Resumen: el nombre de su métrica, vacío si el
  /// usuario lo ocultó, o null si nunca lo ha tocado.
  final String? overviewChart;

  const LocalData({
    this.apps = const [],
    this.rateTables = const [],
    this.defaultRateTableId = kBuiltInRateTableId,
    this.googleRegionsVersion = '2022/02',
    this.preserveCurrentSubscribers = true,
    this.useStoreFx = true,
    this.mcpServerEnabled = false,
    this.viewOnly = false,
    this.appearance = Appearance.system,
    this.language = AppLanguage.system,
    this.history = const [],
    this.appleDiscounts = const [],
    this.lastAppId,
    this.lastProductKey,
    this.listingDrafts = const {},
    this.googleListingCache = const {},
    this.googleTracksCache = const {},
    this.releaseDrafts = const {},
    this.screenshots = const {},
    this.gameDrafts = const {},
    this.pageDrafts = const {},
    this.overviews = const {},
    this.appleVendorNumber,
    this.googleReportsBucket,
    this.overviewChart,
  });

  LocalData copyWith({
    List<LinkedApp>? apps,
    List<RateTable>? rateTables,
    String? defaultRateTableId,
    String? googleRegionsVersion,
    bool? preserveCurrentSubscribers,
    bool? useStoreFx,
    bool? mcpServerEnabled,
    bool? viewOnly,
    Appearance? appearance,
    AppLanguage? language,
    List<HistoryEntry>? history,
    List<AppleDiscountRecord>? appleDiscounts,
    Map<String, ListingDraft>? listingDrafts,
    Map<String, CachedGoogleListing>? googleListingCache,
    Map<String, CachedGoogleTracks>? googleTracksCache,
    Map<String, ReleaseDraft>? releaseDrafts,
    Map<String, AppScreenshots>? screenshots,
    Map<String, GameDraft>? gameDrafts,
    Map<String, PagesDraft>? pageDrafts,
    Map<String, AppOverview>? overviews,
    String? overviewChart,
  }) =>
      LocalData(
        apps: apps ?? this.apps,
        rateTables: rateTables ?? this.rateTables,
        defaultRateTableId: defaultRateTableId ?? this.defaultRateTableId,
        googleRegionsVersion: googleRegionsVersion ?? this.googleRegionsVersion,
        preserveCurrentSubscribers:
            preserveCurrentSubscribers ?? this.preserveCurrentSubscribers,
        useStoreFx: useStoreFx ?? this.useStoreFx,
        mcpServerEnabled: mcpServerEnabled ?? this.mcpServerEnabled,
        viewOnly: viewOnly ?? this.viewOnly,
        appearance: appearance ?? this.appearance,
        language: language ?? this.language,
        history: history ?? this.history,
        appleDiscounts: appleDiscounts ?? this.appleDiscounts,
        lastAppId: lastAppId,
        lastProductKey: lastProductKey,
        listingDrafts: listingDrafts ?? this.listingDrafts,
        googleListingCache: googleListingCache ?? this.googleListingCache,
        googleTracksCache: googleTracksCache ?? this.googleTracksCache,
        releaseDrafts: releaseDrafts ?? this.releaseDrafts,
        screenshots: screenshots ?? this.screenshots,
        gameDrafts: gameDrafts ?? this.gameDrafts,
        pageDrafts: pageDrafts ?? this.pageDrafts,
        overviews: overviews ?? this.overviews,
        appleVendorNumber: appleVendorNumber,
        googleReportsBucket: googleReportsBucket,
        overviewChart: overviewChart ?? this.overviewChart,
      );

  LocalData upsertApp(LinkedApp app) {
    final next = [...apps];
    final index = next.indexWhere((existing) => existing.id == app.id);
    if (index < 0) {
      next.add(app);
    } else {
      next[index] = app;
    }
    return copyWith(apps: next);
  }

  LocalData withAppleDiscount(AppleDiscountRecord record) =>
      copyWith(appleDiscounts: [...appleDiscounts, record]);

  LocalData withoutAppleDiscount(AppleDiscountRecord record) => copyWith(
        appleDiscounts: appleDiscounts
            .where((existing) =>
                existing.iapId != record.iapId ||
                existing.startDate != record.startDate ||
                existing.endDate != record.endDate ||
                existing.createdAt != record.createdAt)
            .toList(),
      );

  LocalData prependHistory(HistoryEntry entry) =>
      copyWith(history: [entry, ...history].take(500).toList());

  LocalData withListingDraft(String appId, ListingDraft draft) {
    final drafts = {...listingDrafts};
    if (draft.isEmpty) {
      drafts.remove(appId);
    } else {
      drafts[appId] = draft;
    }
    return copyWith(listingDrafts: drafts);
  }

  /// Fija los accesos a informes tal cual: null los borra.
  LocalData withReportAccess(
          {String? appleVendorNumber, String? googleReportsBucket}) =>
      LocalData(
        apps: apps,
        rateTables: rateTables,
        defaultRateTableId: defaultRateTableId,
        googleRegionsVersion: googleRegionsVersion,
        preserveCurrentSubscribers: preserveCurrentSubscribers,
        useStoreFx: useStoreFx,
        mcpServerEnabled: mcpServerEnabled,
        viewOnly: viewOnly,
        appearance: appearance,
        language: language,
        history: history,
        appleDiscounts: appleDiscounts,
        lastAppId: lastAppId,
        lastProductKey: lastProductKey,
        listingDrafts: listingDrafts,
        googleListingCache: googleListingCache,
        googleTracksCache: googleTracksCache,
        releaseDrafts: releaseDrafts,
        screenshots: screenshots,
        gameDrafts: gameDrafts,
        pageDrafts: pageDrafts,
        overviews: overviews,
        appleVendorNumber: appleVendorNumber,
        googleReportsBucket: googleReportsBucket,
        overviewChart: overviewChart,
      );

  /// Cambia la selección recordada; admite null para olvidarla.
  LocalData withSelection(String? appId, String? productKey) => LocalData(
        apps: apps,
        rateTables: rateTables,
        defaultRateTableId: defaultRateTableId,
        googleRegionsVersion: googleRegionsVersion,
        preserveCurrentSubscribers: preserveCurrentSubscribers,
        useStoreFx: useStoreFx,
        mcpServerEnabled: mcpServerEnabled,
        viewOnly: viewOnly,
        appearance: appearance,
        language: language,
        history: history,
        appleDiscounts: appleDiscounts,
        lastAppId: appId,
        lastProductKey: productKey,
        listingDrafts: listingDrafts,
        googleListingCache: googleListingCache,
        googleTracksCache: googleTracksCache,
        releaseDrafts: releaseDrafts,
        screenshots: screenshots,
        gameDrafts: gameDrafts,
        pageDrafts: pageDrafts,
        overviews: overviews,
        appleVendorNumber: appleVendorNumber,
        googleReportsBucket: googleReportsBucket,
        overviewChart: overviewChart,
      );

  /// Quita una app y todo lo suyo: borrador, caché de Google y foto del
  /// Resumen.
  LocalData deleteApp(String id) => copyWith(
        apps: apps.where((a) => a.id != id).toList(),
        listingDrafts: Map.of(listingDrafts)..remove(id),
        googleListingCache: Map.of(googleListingCache)..remove(id),
        googleTracksCache: Map.of(googleTracksCache)..remove(id),
        releaseDrafts: Map.of(releaseDrafts)..remove(id),
        screenshots: Map.of(screenshots)..remove(id),
        gameDrafts: Map.of(gameDrafts)..remove(id),
        pageDrafts: Map.of(pageDrafts)..remove(id),
        overviews: Map.of(overviews)..remove(id),
      );

  /// Junta borrador y caché al unir [removedId] en [keepId].
  /// Lo de [keepId] gana si los dos tienen el mismo campo o la caché.
  /// La foto del Resumen de [removedId] se va: la de [keepId] ya no
  /// describe la app unida, pero es la única que se conserva hasta refrescar.
  LocalData mergeListingData(String keepId, String removedId) {
    final gone = listingDrafts[removedId];
    final goneCache = googleListingCache[removedId];
    final goneTracks = googleTracksCache[removedId];
    var data = overviews.containsKey(removedId)
        ? copyWith(overviews: Map.of(overviews)..remove(removedId))
        : this;
    if (goneTracks != null) {
      final tracks = Map.of(googleTracksCache)..remove(removedId);
      tracks[keepId] = googleTracksCache[keepId] ?? goneTracks;
      data = data.copyWith(googleTracksCache: tracks);
    }
    final goneRelease = releaseDrafts[removedId];
    if (goneRelease != null) {
      final drafts = Map.of(releaseDrafts)..remove(removedId);
      drafts[keepId] =
          releaseDrafts[keepId]?.fillFrom(goneRelease) ?? goneRelease;
      data = data.copyWith(releaseDrafts: drafts);
    }
    final goneShots = screenshots[removedId];
    if (goneShots != null) {
      final shots = Map.of(screenshots)..remove(removedId);
      shots[keepId] = screenshots[keepId]?.fillFrom(goneShots) ?? goneShots;
      data = data.copyWith(screenshots: shots);
    }
    final goneGames = gameDrafts[removedId];
    if (goneGames != null) {
      final games = Map.of(gameDrafts)..remove(removedId);
      games[keepId] = gameDrafts[keepId]?.fillFrom(goneGames) ?? goneGames;
      data = data.copyWith(gameDrafts: games);
    }
    final gonePages = pageDrafts[removedId];
    if (gonePages != null) {
      final pages = Map.of(pageDrafts)..remove(removedId);
      pages[keepId] = pageDrafts[keepId]?.fillFrom(gonePages) ?? gonePages;
      data = data.copyWith(pageDrafts: pages);
    }
    if (gone == null && goneCache == null) return data;
    return data._mergeListing(keepId, removedId, gone, goneCache);
  }

  LocalData _mergeListing(String keepId, String removedId, ListingDraft? gone,
      CachedGoogleListing? goneCache) {
    final drafts = Map.of(listingDrafts)..remove(removedId);
    if (gone != null) {
      final kept = listingDrafts[keepId];
      drafts[keepId] = kept == null
          ? gone
          : ListingDraft(
              edits: {...gone.edits, ...kept.edits},
              newLocales: {...gone.newLocales, ...kept.newLocales},
              pendingVersion: kept.pendingVersion ?? gone.pendingVersion,
            );
    }
    final cache = Map.of(googleListingCache)..remove(removedId);
    if (goneCache != null) {
      cache[keepId] = googleListingCache[keepId] ?? goneCache;
    }
    return copyWith(listingDrafts: drafts, googleListingCache: cache);
  }

  /// Reparte borrador, caché y foto del Resumen al separar una app: lo de
  /// [store] (por defecto Google Play) pasa a [newId]; el resto se queda en
  /// [originalId].
  LocalData splitListingData(String originalId, String newId,
      {Store store = Store.google}) {
    final shot = overviews[originalId];
    StoreOverview part(Store s, bool moved) =>
        (s == store) == moved ? shot!.of(s) : StoreOverview.notLinked(s);
    AppOverview half(String id, bool moved) => AppOverview(
          appId: id,
          apple: part(Store.apple, moved),
          google: part(Store.google, moved),
          microsoft: part(Store.microsoft, moved),
          refreshedAt: shot!.refreshedAt,
        );
    final data = shot == null
        ? this
        : copyWith(overviews: {
            ...overviews,
            originalId: half(originalId, false),
            newId: half(newId, true),
          });
    final tracks = googleTracksCache[originalId];
    var moved = tracks == null || store != Store.google
        ? data
        : data.copyWith(
            googleTracksCache: {...googleTracksCache}
              ..remove(originalId)
              ..[newId] = tracks);
    final release = releaseDrafts[originalId];
    // Microsoft no tiene borrador de versión: con ella todo se queda.
    if (release != null && store != Store.microsoft) {
      final drafts = Map.of(releaseDrafts)..remove(originalId);
      final apple = release.appleOnly;
      final google = release.googleOnly;
      final kept = store == Store.apple ? google : apple;
      final gone = store == Store.apple ? apple : google;
      if (kept != null) drafts[originalId] = kept;
      if (gone != null) drafts[newId] = gone;
      moved = moved.copyWith(releaseDrafts: drafts);
    }
    final shots = screenshots[originalId];
    if (shots != null) {
      // La biblioteca va a las dos; lo de [store] pasa a la nueva.
      moved = moved.copyWith(screenshots: {
        ...screenshots,
        originalId: shots.withoutStore(store),
        newId: shots.onlyStore(store),
      });
    }
    final games = gameDrafts[originalId];
    if (games != null) {
      final kept = games.withoutStore(store);
      final gone = games.onlyStore(store);
      moved = moved.copyWith(gameDrafts: {
        for (final e in gameDrafts.entries)
          if (e.key != originalId) e.key: e.value,
        if (!kept.isEmpty) originalId: kept,
        if (!gone.isEmpty) newId: gone,
      });
    }
    final pages = pageDrafts[originalId];
    if (pages != null && store == Store.apple) {
      // Solo existen en App Store: van con ella.
      moved = moved.copyWith(pageDrafts: {
        for (final e in pageDrafts.entries)
          e.key == originalId ? newId : e.key: e.value,
      });
    }
    return moved._splitListing(originalId, newId, store);
  }

  LocalData _splitListing(String originalId, String newId, Store store) {
    final draft = listingDrafts[originalId];
    final cached = googleListingCache[originalId];
    if (draft == null && cached == null) return this;
    final drafts = Map.of(listingDrafts);
    if (draft != null) {
      final (rest, gone) = splitListingDraft(draft, store: store);
      // Un borrador vacío no se guarda.
      if (rest.isEmpty) {
        drafts.remove(originalId);
      } else {
        drafts[originalId] = rest;
      }
      if (!gone.isEmpty) drafts[newId] = gone;
    }
    final cache = Map.of(googleListingCache);
    if (cached != null && store == Store.google) {
      cache.remove(originalId);
      cache[newId] = cached;
    }
    return copyWith(listingDrafts: drafts, googleListingCache: cache);
  }

  // ------------------------------------------------------ Tablas de valores

  RateTable? rateTable(String id) =>
      rateTables.where((t) => t.id == id).firstOrNull;

  /// Valores con los que calcula una app: su tabla si existe, si no la de
  /// por defecto, si no la integrada. Siempre la última versión.
  RateSet ratesFor(String? appTableId) {
    // La integrada es virtual: elegirla expresamente da los de fábrica.
    if (appTableId == kBuiltInRateTableId) return RateSet.builtIn;
    final table = (appTableId == null ? null : rateTable(appTableId)) ??
        rateTable(defaultRateTableId);
    if (table == null || table.versions.isEmpty) return RateSet.builtIn;
    final v = table.latest;
    return RateSet(
        tableId: table.id,
        tableName: table.name,
        version: v.number,
        plr: v.plr,
        fx: v.fx);
  }

  /// Valores de una versión concreta de una tabla (null: la última).
  RateSet ratesOfVersion(String tableId, int? number) {
    final table = rateTable(tableId);
    if (table == null || table.versions.isEmpty) return RateSet.builtIn;
    final v = table.versions.where((v) => v.number == number).firstOrNull ??
        table.latest;
    return RateSet(
        tableId: table.id,
        tableName: table.name,
        version: v.number,
        plr: v.plr,
        fx: v.fx);
  }

  /// Apps que eligieron esta tabla expresamente.
  List<LinkedApp> appsUsingTable(String id) =>
      apps.where((a) => a.settings.rateTableId == id).toList();

  /// Crea una tabla con su versión 1. Solo guarda lo que difiere de fábrica.
  LocalData createRateTable({
    required String id,
    required String name,
    required String source,
    required Map<String, double> plr,
    required Map<String, double> fx,
    required DateTime now,
  }) {
    if (id == kBuiltInRateTableId || rateTable(id) != null) {
      throw StateError('Ya existe una tabla con id $id.');
    }
    final diff = factoryDiff(plr, fx);
    return copyWith(rateTables: [
      ...rateTables,
      RateTable(id: id, name: name, source: source, versions: [
        RateTableVersion(number: 1, date: now, plr: diff.plr, fx: diff.fx),
      ]),
    ]);
  }

  /// Añade una versión si los valores cambian respecto a la última.
  LocalData saveRateVersion(String id,
      {required Map<String, double> plr,
      required Map<String, double> fx,
      required DateTime now}) {
    final table = rateTable(id);
    if (table == null) {
      throw StateError('La tabla $id no se puede editar.');
    }
    final diff = factoryDiff(plr, fx);
    if (table.versions.isNotEmpty &&
        table.latest.sameValues(diff.plr, diff.fx)) {
      return this;
    }
    final next = RateTableVersion(
        number: table.versions.isEmpty ? 1 : table.latest.number + 1,
        date: now,
        plr: diff.plr,
        fx: diff.fx);
    return _replaceTable(table.copyWith(versions: [...table.versions, next]));
  }

  /// Cambia nombre y origen de una tabla del usuario.
  LocalData renameRateTable(String id, {String? name, String? source}) {
    final table = rateTable(id);
    if (table == null) throw StateError('La tabla $id no se puede editar.');
    return _replaceTable(table.copyWith(name: name, source: source));
  }

  LocalData setDefaultRateTable(String id) {
    if (id != kBuiltInRateTableId && rateTable(id) == null) {
      throw StateError('No existe la tabla $id.');
    }
    return copyWith(defaultRateTableId: id);
  }

  /// Borra una tabla del usuario. Las apps que la usaban vuelven a la de
  /// Ajustes. La de por defecto no se borra.
  LocalData deleteRateTable(String id) {
    if (id == kBuiltInRateTableId || id == defaultRateTableId) {
      throw StateError('La tabla $id no se puede borrar.');
    }
    return copyWith(
      rateTables: rateTables.where((t) => t.id != id).toList(),
      apps: [
        for (final a in apps)
          a.settings.rateTableId == id
              ? a.copyWith(settings: a.settings.withRateTable(null))
              : a,
      ],
    );
  }

  LocalData _replaceTable(RateTable table) => copyWith(rateTables: [
        for (final t in rateTables) t.id == table.id ? table : t,
      ]);

  Map<String, dynamic> toJson() {
    final defaults = ratesFor(null);
    return {
      'version': 1,
      'apps': apps.map((a) => a.toJson()).toList(),
      'rateTables': rateTables.map((t) => t.toJson()).toList(),
      'defaultRateTableId': defaultRateTableId,
      // Claves de antes de las tablas, con la tabla por defecto: así una
      // versión anterior de Store Desk sigue leyendo los mismos valores.
      'plrOverrides': defaults.plr,
      'fxOverrides': defaults.fx,
      'googleRegionsVersion': googleRegionsVersion,
      'preserveCurrentSubscribers': preserveCurrentSubscribers,
      'useStoreFx': useStoreFx,
      'mcpServerEnabled': mcpServerEnabled,
      'viewOnly': viewOnly,
      'appearance': appearance.name,
      'language': language.name,
      'history': history.map((h) => h.toJson()).toList(),
      'appleDiscounts': appleDiscounts.map((d) => d.toJson()).toList(),
      if (lastAppId != null) 'lastAppId': lastAppId,
      if (lastProductKey != null) 'lastProductKey': lastProductKey,
      if (listingDrafts.isNotEmpty)
        'listingDrafts': {
          for (final e in listingDrafts.entries) e.key: e.value.toJson(),
        },
      if (googleListingCache.isNotEmpty)
        'googleListingCache': {
          for (final e in googleListingCache.entries) e.key: e.value.toJson(),
        },
      if (googleTracksCache.isNotEmpty)
        'googleTracksCache': {
          for (final e in googleTracksCache.entries) e.key: e.value.toJson(),
        },
      if (releaseDrafts.isNotEmpty)
        'releaseDrafts': {
          for (final e in releaseDrafts.entries) e.key: e.value.toJson(),
        },
      if (screenshots.isNotEmpty)
        'screenshots': {
          for (final e in screenshots.entries) e.key: e.value.toJson(),
        },
      if (gameDrafts.isNotEmpty)
        'gameDrafts': {
          for (final e in gameDrafts.entries) e.key: e.value.toJson(),
        },
      if (pageDrafts.isNotEmpty)
        'pageDrafts': {
          for (final e in pageDrafts.entries) e.key: e.value.toJson(),
        },
      if (overviews.isNotEmpty)
        'overviews': {
          for (final e in overviews.entries) e.key: e.value.toJson(),
        },
      if (appleVendorNumber != null) 'appleVendorNumber': appleVendorNumber,
      if (googleReportsBucket != null)
        'googleReportsBucket': googleReportsBucket,
      if (overviewChart != null) 'overviewChart': overviewChart,
    };
  }

  /// Lee los datos locales entrada a entrada. Una app, tabla, entrada del
  /// historial, descuento, borrador o caché que no se puede leer se salta y
  /// se avisa por [onSkip] con su ubicación (p. ej. `listingDrafts.a2`); un
  /// ajuste con un tipo inesperado vuelve a su valor por defecto y también se
  /// avisa. Así una entrada dañada no se lleva por delante el resto.
  factory LocalData.fromJson(Map<String, dynamic> j,
      {void Function(String where)? onSkip}) {
    void skip(String where) => onSkip?.call(where);

    List<T> list<T>(String key, T Function(Map<String, dynamic>) read) {
      final raw = j[key];
      if (raw == null) return [];
      if (raw is! List) {
        skip(key);
        return [];
      }
      final out = <T>[];
      for (var i = 0; i < raw.length; i++) {
        try {
          out.add(read((raw[i] as Map).cast<String, dynamic>()));
        } catch (_) {
          skip('$key[$i]');
        }
      }
      return out;
    }

    Map<String, T> byId<T>(String key, T Function(Map<String, Object?>) read) {
      final raw = j[key];
      if (raw == null) return {};
      if (raw is! Map) {
        skip(key);
        return {};
      }
      final out = <String, T>{};
      for (final e in raw.entries) {
        try {
          out[e.key as String] = read((e.value as Map).cast<String, Object?>());
        } catch (_) {
          skip('$key.${e.key}');
        }
      }
      return out;
    }

    T scalar<T>(String key, T fallback) {
      final raw = j[key];
      if (raw == null) return fallback;
      if (raw is T) return raw;
      skip(key);
      return fallback;
    }

    var tables = list('rateTables', RateTable.fromJson)
        .where((t) =>
            t.id.isNotEmpty &&
            t.id != kBuiltInRateTableId &&
            t.versions.isNotEmpty)
        .toList();
    // Un id repetido se queda con la primera tabla.
    final seen = <String>{};
    tables = [
      for (final t in tables)
        if (seen.add(t.id)) t
    ];
    var defaultId = scalar('defaultRateTableId', kBuiltInRateTableId);
    if (!j.containsKey('rateTables')) {
      // Datos de antes de las tablas: lo editado en Ajustes pasa a una tabla.
      final legacy =
          factoryDiff(numMap(j['plrOverrides']), numMap(j['fxOverrides']));
      if (legacy.plr.isNotEmpty || legacy.fx.isNotEmpty) {
        tables = [
          RateTable(
            id: kCustomRateTableId,
            name: 'Personalizada',
            source: 'Ajustes anteriores',
            versions: [
              RateTableVersion(
                  number: 1,
                  date: DateTime.now(),
                  plr: legacy.plr,
                  fx: legacy.fx),
            ],
          ),
        ];
        defaultId = kCustomRateTableId;
      }
    }
    final overviews = byId('overviews', (m) => AppOverview.fromJson(m));
    // Una foto guardada bajo otro id no es de esa app: se salta.
    for (final id in [...overviews.keys]) {
      if (overviews[id]!.appId != id) {
        overviews.remove(id);
        skip('overviews.$id');
      }
    }
    final apps = list('apps', LinkedApp.fromJson);
    // Una foto de una app que ya no está no sirve: se descarta sin avisar.
    overviews.removeWhere((id, _) => !apps.any((a) => a.id == id));
    if (defaultId != kBuiltInRateTableId &&
        !tables.any((t) => t.id == defaultId)) {
      defaultId = kBuiltInRateTableId;
    }
    return LocalData(
      apps: apps,
      rateTables: tables,
      defaultRateTableId: defaultId,
      googleRegionsVersion: scalar('googleRegionsVersion', '2022/02'),
      preserveCurrentSubscribers: scalar('preserveCurrentSubscribers', true),
      useStoreFx: scalar('useStoreFx', true),
      mcpServerEnabled: scalar('mcpServerEnabled', false),
      viewOnly: scalar('viewOnly', false),
      appearance: Appearance.fromJson(j['appearance']),
      language: AppLanguage.fromJson(j['language']),
      history: list('history', HistoryEntry.fromJson),
      appleDiscounts: list('appleDiscounts', AppleDiscountRecord.fromJson),
      lastAppId: scalar<String?>('lastAppId', null),
      lastProductKey: scalar<String?>('lastProductKey', null),
      listingDrafts: byId('listingDrafts', ListingDraft.fromJson),
      googleListingCache:
          byId('googleListingCache', CachedGoogleListing.fromJson),
      googleTracksCache: byId('googleTracksCache', CachedGoogleTracks.fromJson),
      releaseDrafts: byId('releaseDrafts', ReleaseDraft.fromJson),
      screenshots: byId('screenshots', AppScreenshots.fromJson),
      gameDrafts: byId('gameDrafts', GameDraft.fromJson),
      pageDrafts: byId('pageDrafts', PagesDraft.fromJson),
      overviews: overviews,
      appleVendorNumber: scalar<String?>('appleVendorNumber', null),
      googleReportsBucket: scalar<String?>('googleReportsBucket', null),
      overviewChart: scalar<String?>('overviewChart', null),
    );
  }
}
