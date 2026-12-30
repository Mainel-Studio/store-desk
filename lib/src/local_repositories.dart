import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import 'providers.dart';

// Una puerta por tema a los datos locales. `LocalData` se guarda entero en
// un archivo (así un guardado es todo o nada), pero quien trabaja con los
// textos de una app no tiene por qué ver precios, cuentas ni ajustes: pide
// su repositorio y solo lee y cambia lo suyo.

/// Lo guardado de un tema, por id de app.
class AppRecords<T> {
  AppRecords({
    required LocalData? Function() snapshot,
    required LocalDataNotifier Function() store,
    required T? Function(LocalData data, String appId) get,
    required LocalData Function(LocalData data, String appId, T? value) put,
  })  : _snapshot = snapshot,
        _store = store,
        _get = get,
        _put = put;

  final LocalData? Function() _snapshot;
  final LocalDataNotifier Function() _store;
  final T? Function(LocalData, String) _get;
  final LocalData Function(LocalData, String, T?) _put;

  /// Lo guardado ahora para [appId], o null.
  T? of(String appId) {
    final data = _snapshot();
    return data == null ? null : _get(data, appId);
  }

  /// Cambia lo de [appId] sobre lo guardado en este momento; null lo quita.
  /// Si no se puede guardar, vuelve a lo de antes y lanza (principio 9).
  Future<void> change(String appId, T? Function(T? current) change) =>
      _store().mutateOrRevert((d) => _put(d, appId, change(_get(d, appId))));
}

AppRecords<T> _records<T>(
  Ref ref, {
  required T? Function(LocalData, String) get,
  required LocalData Function(LocalData, String, T?) put,
}) =>
    AppRecords<T>(
      snapshot: () => ref.read(localDataProvider).value,
      store: () => ref.read(localDataProvider.notifier),
      get: get,
      put: put,
    );

/// Borradores de textos de la ficha.
final listingDraftsProvider = Provider<AppRecords<ListingDraft>>((ref) =>
    _records(ref,
        get: (d, id) => d.listingDrafts[id],
        put: (d, id, v) => d.withListingDraft(id, v ?? ListingDraft())));

/// Versiones en preparación.
final releaseDraftsProvider = Provider<AppRecords<ReleaseDraft>>((ref) =>
    _records(ref, get: (d, id) => d.releaseDrafts[id], put: withReleaseDraft));

/// Capturas: biblioteca, borrador y assets.
final screenshotRecordsProvider = Provider<AppRecords<AppScreenshots>>((ref) =>
    _records(ref, get: (d, id) => d.screenshots[id], put: withScreenshots));

/// Juegos: logros y leaderboards sin aplicar, parejas e iconos.
final gameRecordsProvider = Provider<AppRecords<GameDraft>>((ref) =>
    _records(ref, get: (d, id) => d.gameDrafts[id], put: withGameDraft));

/// Páginas personalizadas: cambios sin aplicar.
final pageRecordsProvider = Provider<AppRecords<PagesDraft>>((ref) =>
    _records(ref, get: (d, id) => d.pageDrafts[id], put: withPagesDraft));

/// El historial de envíos: solo se añade.
class HistoryLog {
  HistoryLog(this._store);
  final LocalDataNotifier Function() _store;

  Future<void> add(HistoryEntry entry) => _store().addHistory(entry);
}

final historyLogProvider = Provider<HistoryLog>(
    (ref) => HistoryLog(() => ref.read(localDataProvider.notifier)));

LocalDataNotifier Function() _storeOf(Ref ref) =>
    () => ref.read(localDataProvider.notifier);

/// Las apps enlazadas: alta, baja, y unir o separar sus tiendas.
class AppCatalog {
  AppCatalog(this._store);
  final LocalDataNotifier Function() _store;

  /// Guarda la app: la añade o sustituye a la que tenía su id.
  Future<void> save(LinkedApp app) => _store().upsertApp(app);

  Future<void> remove(String appId) => _store().deleteApp(appId);

  /// De qué tienda sale el icono. Sobre la app guardada en este momento.
  Future<void> setIconStore(String appId, Store store) =>
      _store().mutate((d) => d.copyWith(apps: [
            for (final a in d.apps)
              if (a.id == appId) a.copyWith(iconStore: store) else a
          ]));

  /// Añade lo elegido al importar desde las tiendas.
  Future<void> import(List<ImportChoice> choices, String Function() newId) =>
      _store()
          .mutate((d) => d.copyWith(apps: applyImport(d.apps, choices, newId)));

  /// Separa [store] de una app en una nueva. Borradores, cachés y la foto
  /// del Resumen de esa tienda viajan con ella. Si la app ya no está o ya no
  /// está en esa tienda, no hace nada.
  Future<void> split(String appId, String newId, Store store) =>
      _store().mutate((d) {
        final current = d.apps.where((a) => a.id == appId).firstOrNull;
        if (current == null ||
            current.linkedStores.length < 2 ||
            !current.linkedTo(store)) {
          return d;
        }
        return d
            .copyWith(
                apps: replaceAfterSplit(
                    d.apps, splitApp(current, newId, store: store)))
            .splitListingData(current.id, newId, store: store);
      });

  /// Une [other] a [app]. Se decide sobre las versiones guardadas en este
  /// momento: si alguna ya no está o ya no se pueden unir, no hace nada.
  Future<void> merge(LinkedApp app, LinkedApp other) => _store().mutate((d) {
        LinkedApp? now(LinkedApp a) =>
            a.id.isEmpty ? a : d.apps.where((x) => x.id == a.id).firstOrNull;
        final origin = now(app);
        final second = now(other);
        if (origin == null || second == null || !canMerge(origin, second)) {
          return d;
        }
        return d
            .copyWith(
                apps: replaceAfterMerge(
                    d.apps, mergeApps(origin, second), second.id))
            .mergeListingData(origin.id, second.id);
      });
}

final appCatalogProvider =
    Provider<AppCatalog>((ref) => AppCatalog(_storeOf(ref)));

/// Los descuentos de Apple que Store Desk recuerda haber creado. Regla: se
/// guarda SOLO tras enviar con éxito su plan de creación; se olvida tras una
/// retirada correcta, o a mano cuando quedó obsoleto.
class DiscountRecords {
  DiscountRecords(this._store);
  final LocalDataNotifier Function() _store;

  Future<void> add(AppleDiscountRecord r) => _store().addAppleDiscount(r);
  Future<void> forget(AppleDiscountRecord r) => _store().forgetAppleDiscount(r);
}

final discountRecordsProvider =
    Provider<DiscountRecords>((ref) => DiscountRecords(_storeOf(ref)));

/// Los ajustes generales de la app.
class SettingsStore {
  SettingsStore(this._store);
  final LocalDataNotifier Function() _store;

  Future<void> setAppearance(Appearance v) =>
      _store().mutate((d) => d.copyWith(appearance: v));
  Future<void> setLanguage(AppLanguage v) =>
      _store().mutate((d) => d.copyWith(language: v));

  /// La cifra del gráfico del Resumen; null lo oculta.
  Future<void> setOverviewChart(TrendMetric? v) =>
      _store().mutate((d) => d.copyWith(overviewChart: v?.name ?? ''));
  Future<void> setUseStoreFx(bool v) =>
      _store().mutate((d) => d.copyWith(useStoreFx: v));
  Future<void> setPreserveCurrentSubscribers(bool v) =>
      _store().mutate((d) => d.copyWith(preserveCurrentSubscribers: v));
  Future<void> setGoogleRegionsVersion(String v) =>
      _store().mutate((d) => d.copyWith(googleRegionsVersion: v));

  /// Modo consulta. Si no se puede guardar, vuelve a como estaba: lo que se
  /// ve es lo que habrá al abrir otra vez.
  Future<void> setViewOnly(bool on) =>
      _store().mutateOrRevert((d) => d.copyWith(viewOnly: on));

  /// Si no se puede guardar, el interruptor vuelve a como estaba.
  Future<void> setMcpServerEnabled(bool on) =>
      _store().mutateOrRevert((d) => d.copyWith(mcpServerEnabled: on));

  /// Un dato de acceso a informes de una cuenta (número de proveedor,
  /// bucket…): cada fila de Cuentas sabe cuál es el suyo.
  Future<void> setReportAccess(LocalData Function(LocalData) write) =>
      _store().mutateOrRevert(write);
}

final settingsStoreProvider =
    Provider<SettingsStore>((ref) => SettingsStore(_storeOf(ref)));

/// Las tablas de tipos de cambio y poder adquisitivo del usuario. Si un
/// cambio no se puede guardar, todo vuelve a como estaba y lanza.
class RateTables {
  RateTables(this._store);
  final LocalDataNotifier Function() _store;

  Future<void> create({
    required String id,
    required String name,
    required Map<String, double> plr,
    required Map<String, double> fx,
    required DateTime now,
  }) =>
      _store().mutateOrRevert((d) => d.createRateTable(
          id: id, name: name, source: '', plr: plr, fx: fx, now: now));

  /// Guarda nombre, fuente y valores; un nombre vacío deja el que había.
  /// Devuelve la tabla como quedó.
  Future<RateTable?> saveDetails(
    String id, {
    required String name,
    required String source,
    required Map<String, double> plr,
    required Map<String, double> fx,
    required DateTime now,
  }) async {
    RateTable? after;
    await _store().mutateOrRevert((d) {
      final table = d.rateTable(id)!;
      final next = d
          .renameRateTable(id,
              name: name.isEmpty ? table.name : name, source: source)
          .saveRateVersion(id, plr: plr, fx: fx, now: now);
      after = next.rateTable(id);
      return next;
    });
    return after;
  }

  Future<void> delete(String id) =>
      _store().mutateOrRevert((d) => d.deleteRateTable(id));

  Future<void> setDefault(String id) =>
      _store().mutateOrRevert((d) => d.setDefaultRateTable(id));
}

final rateTablesProvider =
    Provider<RateTables>((ref) => RateTables(_storeOf(ref)));

/// Las cifras del Resumen guardadas por app.
class OverviewSnapshots {
  OverviewSnapshots(this._store);
  final LocalDataNotifier Function() _store;

  /// Guarda las cifras leídas para [app], salvo que mientras tanto la app
  /// se haya quitado o enlazado a otra ficha: serían de otra app.
  Future<void> keep(LinkedApp app, AppOverview fresh) =>
      _store().mutate((d) => d.apps.any((a) =>
              a.id == app.id &&
              a.appleAppId == app.appleAppId &&
              a.googlePackage == app.googlePackage &&
              a.microsoftStoreId == app.microsoftStoreId)
          ? d.copyWith(overviews: {...d.overviews, app.id: fresh})
          : d);
}

final overviewSnapshotsProvider =
    Provider<OverviewSnapshots>((ref) => OverviewSnapshots(_storeOf(ref)));
