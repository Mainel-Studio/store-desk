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
      snapshot: () => ref.read(localDataProvider).valueOrNull,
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

/// El historial de envíos: solo se añade.
class HistoryLog {
  HistoryLog(this._store);
  final LocalDataNotifier Function() _store;

  Future<void> add(HistoryEntry entry) => _store().addHistory(entry);
}

final historyLogProvider = Provider<HistoryLog>(
    (ref) => HistoryLog(() => ref.read(localDataProvider.notifier)));
