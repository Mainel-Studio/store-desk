import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/report_cache.dart';
import '../../local_repositories.dart';
import '../../providers.dart';

final _log = deskLogger('app');

/// Firma de [refreshOverview]; se sustituye en las pruebas.
typedef OverviewRefresher = Future<AppOverview> Function({
  required LinkedApp app,
  required LocalData data,
  required AscClient? asc,
  required PlayClient? play,
  required DateTime now,
  AppOverview? previous,
});

final overviewRefresherProvider = Provider<OverviewRefresher>((ref) {
  final reports = ref.watch(reportLibraryProvider);
  return (
          {required app,
          required data,
          required asc,
          required play,
          required now,
          previous}) =>
      refreshOverview(
          app: app,
          data: data,
          asc: asc,
          play: play,
          // Microsoft se lee al llamar: la firma la comparten las pruebas.
          microsoft: ref.read(msClientProvider),
          now: now,
          previous: previous,
          reports: reports);
});

/// The local copy of store reports, shared by every app summary and the
/// period filter so that a day is asked for once (spec
/// cache-informes-tiendas). Demo mode replaces it with one that keeps
/// nothing.
///
/// Only the accounts saved in Settings are kept: a late request of an
/// account that was just replaced (CA15) leaves nothing on disk.
final reportLibraryProvider = Provider<ReportLibrary>((ref) => ReportLibrary(
      store: ref.watch(reportCacheStoreProvider),
      clock: ref.watch(overviewClockProvider),
      keeps: (space) {
        final data = ref.read(localDataProvider).value;
        if (data == null) return true;
        final tenant = ref.read(credentialsProvider).value?.microsoft;
        return space == appleReportSpace(data.appleVendorNumber ?? '') ||
            space == googleReportSpace(data.googleReportsBucket ?? '') ||
            (tenant != null && space == microsoftReportSpace(tenant.tenantId));
      },
    ));

/// Where the copy lives on disk; replaced in tests.
final reportCacheStoreProvider =
    Provider<ReportCacheStore>((ref) => AppReportCacheStore());

/// Reloj del Resumen; se fija en las pruebas.
final overviewClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Si el Resumen de una app se está actualizando ahora mismo.
final overviewRefreshingProvider =
    NotifierProvider.family<ValueState<bool>, bool, String>(
        (appId) => ValueState(false));

/// El último fallo al refrescar el Resumen de una app (no de una tienda:
/// esos van dentro de cada cifra). Null si el último refresco fue bien.
final overviewRefreshErrorProvider =
    NotifierProvider.family<ValueState<Object?>, Object?, String>(
        (appId) => ValueState(null));

/// La foto del Resumen de una app: la guardada al instante y, si falta o
/// tiene más de una hora, otra nueva en segundo plano (CA-2, CA-15).
///
/// El proveedor vive toda la sesión: la página llama a [refresh] cada vez que
/// se abre, para que una foto que se hizo antigua mientras tanto se renueve.
class OverviewNotifier extends AsyncNotifier<AppOverview?> {
  OverviewNotifier(this.arg);

  /// La app de esta foto.
  final String arg;

  /// Vida actual del proveedor: cada `build` estrena una y la anterior
  /// queda cerrada, así un refresco de una vida pasada no escribe nada.
  _Life _life = _Life();

  /// Un refresco forzado llegó mientras otro corría (p. ej. tras guardar un
  /// número de vendedor): se repite al acabar, con los datos nuevos.
  bool _forceAgain = false;

  /// La foto en curso se tiró porque cambiaron las tiendas de la app: al
  /// acabar se mira si hace falta otra.
  bool _dropped = false;

  @override
  Future<AppOverview?> build() async {
    final appId = arg;
    final life = _life = _Life();
    _forceAgain = false;
    _dropped = false;
    Timer? timer;
    ref.onDispose(() {
      life.closed = true;
      timer?.cancel();
    });
    final data = await ref.read(localDataProvider.future);
    final shot = data.overviews[appId];
    if (life.closed) return shot;
    // La foto guardada puede cambiar fuera de este proveedor (al separar o
    // unir apps): lo que se ve la sigue sin esperar al siguiente refresco.
    ref.listen<AppOverview?>(
        localDataProvider.select((d) => d.value?.overviews[appId]), (_, next) {
      if (!life.closed && next != null && !identical(next, state.value)) {
        state = AsyncData(next);
      }
    });
    // Al unir la app con otra gana una tienda que la foto no tiene: se pide
    // sin esperar a que nadie pulse Actualizar.
    ref.listen(localDataProvider.select((d) => _storeIdsOf(d.value, appId)),
        (_, __) {
      timer?.cancel();
      if (!life.closed) timer = Timer(Duration.zero, refresh);
    });
    // Tras devolver la foto: la página la pinta y el refresco llega después.
    if (!life.closed) timer = Timer(Duration.zero, refresh);
    return shot;
  }

  bool get refreshing => ref.read(overviewRefreshingProvider(arg));

  /// Si la app está en una tienda que [shot] da por no enlazada.
  bool _lacksStore(AppOverview shot) {
    final app = ref
        .read(localDataProvider)
        .value
        ?.apps
        .where((a) => a.id == arg)
        .firstOrNull;
    return app != null && app.linkedStores.any((s) => !shot.of(s).linked);
  }

  /// Pide una foto nueva si no hay, si la que hay es antigua, si le falta una
  /// tienda de la app o si [force].
  /// Una sola a la vez por app. Nunca lanza: un fallo queda en
  /// [overviewRefreshErrorProvider].
  Future<void> refresh({bool force = false}) async {
    final life = _life;
    bool gone() => life.closed;
    if (gone()) return;
    final busy = ref.read(overviewRefreshingProvider(arg).notifier);
    if (busy.value) {
      if (force) _forceAgain = true;
      return;
    }
    final now = ref.read(overviewClockProvider)();
    final current = state.value;
    if (!force &&
        current != null &&
        !isStale(current.refreshedAt, now) &&
        !_lacksStore(current)) {
      return;
    }
    final error = ref.read(overviewRefreshErrorProvider(arg).notifier);
    busy.value = true;
    try {
      // Las claves salen del llavero sin esperar: sin ellas, la tienda
      // parecería no enlazada.
      await ref.read(credentialsProvider.future);
      if (gone()) return;
      final data = await ref.read(localDataProvider.future);
      if (gone()) return;
      final app = data.apps.where((a) => a.id == arg).firstOrNull;
      if (app == null) return;
      final fresh = await ref.read(overviewRefresherProvider)(
        app: app,
        data: data,
        asc: ref.read(ascClientProvider),
        play: ref.read(playClientProvider),
        now: now,
        previous: data.overviews[arg] ?? current,
      );
      if (gone()) return;
      // Si la app se borró mientras tanto, la foto no se enseña ni se guarda.
      // Si cambiaron sus tiendas (p. ej. al separarla), la foto ya no le
      // corresponde: se tira y vale la que dejó ese cambio.
      final latest = ref.read(localDataProvider).value;
      if (latest != null) {
        final now = _storeIdsOf(latest, arg);
        if (now == null || now != _storeIdsOf(data, arg)) {
          _dropped = now != null;
          return;
        }
      }
      state = AsyncData(fresh);
      error.value = null;
      await ref.read(overviewSnapshotsProvider).keep(app, fresh);
    } catch (e) {
      // La foto que había sigue a la vista; la página enseña el fallo.
      if (!gone()) error.value = e;
    } finally {
      if (!gone()) {
        busy.value = false;
        if (_forceAgain) {
          _forceAgain = false;
          _dropped = false;
          unawaited(refresh(force: true));
        } else if (_dropped) {
          _dropped = false;
          unawaited(refresh());
        }
      }
    }
  }
}

/// Los identificadores de una app en cada tienda; null si ya no está.
(String?, String?, String?)? _storeIdsOf(LocalData? data, String appId) {
  final app = data?.apps.where((a) => a.id == appId).firstOrNull;
  return app == null
      ? null
      : (app.appleAppId, app.googlePackage, app.microsoftStoreId);
}

class _Life {
  bool closed = false;
}

final overviewProvider =
    AsyncNotifierProvider.family<OverviewNotifier, AppOverview?, String>(
        OverviewNotifier.new);

/// Los históricos locales de las dos cuentas de informes (spec
/// historico-local-metricas). Null en una tienda sin cuenta guardada.
class MetricsHistories {
  const MetricsHistories({this.apple, this.google, this.microsoft});
  final MetricsHistory? apple;
  final MetricsHistory? google;
  final MetricsHistory? microsoft;
}

/// Si el histórico local se está descargando ahora mismo.
final metricsSyncingProvider =
    NotifierProvider<ValueState<bool>, bool>(() => ValueState(false));

/// Los fallos del último refresco del histórico, por tienda: cada uno se ve
/// aparte, para que el de una tienda no tape el de la otra. Vacío si fue bien.
final metricsSyncErrorProvider =
    NotifierProvider<ValueState<Map<Store, Object>>, Map<Store, Object>>(
        () => ValueState(const {}));

/// Cada cuánto se vuelve a preguntar a las tiendas sin que nadie lo pida: los
/// informes son diarios.
const kMetricsHistoryLife = Duration(minutes: 60);

/// El histórico local de cifras: lo guardado se lee al instante del disco y,
/// si falta, es antiguo o le falta alguna app enlazada, se descarga de las
/// tiendas. La primera vez se descarga todo el histórico; después solo lo
/// que puede haber cambiado (la copia de informes guarda lo definitivo).
///
/// Cambiar el periodo no pasa por aquí: [portfolioOverviewProvider] solo
/// filtra lo que ya hay.
class MetricsHistoryNotifier extends AsyncNotifier<MetricsHistories> {
  _Life _life = _Life();
  bool _forceAgain = false;

  /// Se enlazó una app durante una descarga: al acabar se mira si falta.
  bool _checkAgain = false;

  /// La descarga en curso; una de una vida anterior ya no cuenta.
  Object? _running;

  @override
  Future<MetricsHistories> build() async {
    final life = _life = _Life();
    _forceAgain = false;
    _checkAgain = false;
    Timer? timer;
    ref.onDispose(() {
      life.closed = true;
      timer?.cancel();
    });
    // Los datos locales primero: así la cuenta ya está a la vista y la
    // primera vida no se gasta en «sin cuenta».
    await ref.read(localDataProvider.future);
    if (life.closed) return const MetricsHistories();
    // Otra cuenta es otro histórico.
    final (vendor, bucket) = ref.watch(localDataProvider.select((d) => (
          d.value?.appleVendorNumber,
          d.value?.googleReportsBucket,
        )));
    // La cuenta de Microsoft es su inquilino; las claves llegan del llavero.
    final tenant = ref
        .watch(credentialsProvider.select((c) => c.value?.microsoft?.tenantId));
    final library = ref.watch(reportLibraryProvider);
    Future<MetricsHistory?> load(String? account, String space) async {
      if (account == null || account.isEmpty) return null;
      final raw = await library.readHistory(space);
      if (raw == null) return null;
      try {
        return MetricsHistory.fromJson(jsonDecode(raw));
      } catch (e) {
        // Un histórico dañado se descarga de nuevo.
        _log.warning('histórico guardado ilegible, se descarga de nuevo', e);
        return null;
      }
    }

    // Una app recién enlazada (al unirla con otra o al importarla) no tiene
    // histórico: se pide sin esperar a la próxima apertura.
    ref.listen(
        localDataProvider.select((d) => [
              for (final a in d.value?.apps ?? const <LinkedApp>[])
                for (final s in a.linkedStores) '${s.name}:${a.idIn(s)}'
            ].join('|')), (_, __) {
      timer?.cancel();
      if (!life.closed) {
        timer = Timer(Duration.zero, () {
          if (_running != null) {
            _checkAgain = true;
          } else {
            sync();
          }
        });
      }
    });
    final saved = MetricsHistories(
      apple: await load(vendor, appleReportSpace(vendor ?? '')),
      google: await load(bucket, googleReportSpace(bucket ?? '')),
      microsoft: await load(tenant, microsoftReportSpace(tenant ?? '')),
    );
    if (life.closed) return saved;
    final data = await ref.read(localDataProvider.future);
    if (life.closed) return saved;
    _log.fine('histórico guardado: Apple '
        '${saved.apple?.products.length ?? 0} app(s), Google '
        '${saved.google?.products.length ?? 0} paquete(s)');
    if (_missing(saved, data)) {
      _log.info('sin histórico de alguna cuenta: se espera a la descarga');
      // Nada guardado: se espera a la primera descarga, para no enseñar
      // ceros mientras llega.
      return await _run(life, saved, force: false) ?? saved;
    }
    timer = Timer(Duration.zero, () => sync());
    return saved;
  }

  /// Si falta el histórico de una cuenta guardada con apps enlazadas.
  bool _missing(MetricsHistories h, LocalData data) {
    final apple = data.appleVendorNumber?.isNotEmpty == true &&
        data.apps.any((a) => a.appleAppId != null);
    final google = data.googleReportsBucket?.isNotEmpty == true &&
        data.apps.any((a) => a.googlePackage != null);
    final microsoft = ref.read(credentialsProvider).value?.microsoft != null &&
        data.apps.any((a) => a.linkedTo(Store.microsoft));
    return (apple && h.apple == null) ||
        (google && h.google == null) ||
        (microsoft && h.microsoft == null);
  }

  /// Si hay que preguntar a las tiendas: nunca se ha hecho, lo guardado
  /// tiene más de [kMetricsHistoryLife] o falta alguna app enlazada.
  bool _due(MetricsHistories h, LocalData data, DateTime now) {
    if (_missing(h, data)) return true;
    for (final (history, ids) in [
      (h.apple, data.apps.map((a) => a.appleAppId)),
      (h.google, data.apps.map((a) => a.googlePackage)),
      (h.microsoft, data.apps.map((a) => a.microsoftStoreId)),
    ]) {
      if (history == null) continue;
      final at = history.syncedAt;
      if (at == null || now.difference(at) > kMetricsHistoryLife) return true;
      if (ids
          .whereType<String>()
          .any((id) => !history.products.containsKey(id))) {
        return true;
      }
    }
    return false;
  }

  /// Pide a las tiendas lo que falte si toca, o siempre si [force] (el botón
  /// Actualizar): entonces también se vuelven a pedir los días provisionales
  /// y los fallidos. Uno a la vez. Nunca lanza: un fallo queda en
  /// [metricsSyncErrorProvider].
  Future<void> sync({bool force = false}) async {
    final life = _life;
    if (life.closed) return;
    if (_running != null) {
      if (force) _forceAgain = true;
      _log.fine('refresco ya en marcha${force ? ': se repetirá forzado' : ''}');
      return;
    }
    final current = state.value;
    if (current == null) return;
    if (!force) {
      final data = await ref.read(localDataProvider.future);
      if (life.closed) return;
      if (!_due(current, data, ref.read(overviewClockProvider)())) {
        _log.fine('histórico al día: no se pregunta a las tiendas');
        return;
      }
      // Otro sync() pudo empezar mientras se esperaba: uno a la vez.
      if (_running != null) return;
    }
    final fresh = await _run(life, current, force: force);
    if (fresh != null && !life.closed) state = AsyncData(fresh);
  }

  Future<MetricsHistories?> _run(_Life life, MetricsHistories previous,
      {required bool force}) async {
    final busy = ref.read(metricsSyncingProvider.notifier);
    final error = ref.read(metricsSyncErrorProvider.notifier);
    final token = _running = Object();
    busy.value = true;
    final watch = Stopwatch()..start();
    _log.info('refresco del histórico: empieza${force ? ' (forzado)' : ''}');
    try {
      // Las claves salen del llavero sin esperar: sin ellas, la tienda
      // parecería no enlazada.
      await ref.read(credentialsProvider.future);
      if (life.closed) return null;
      final data = await ref.read(localDataProvider.future);
      if (life.closed) return null;
      final library = ref.read(reportLibraryProvider);
      final appleSpace = appleReportSpace(data.appleVendorNumber ?? '');
      final googleSpace = googleReportSpace(data.googleReportsBucket ?? '');
      final msTenant = ref.read(credentialsProvider).value?.microsoft?.tenantId;
      final microsoftSpace = microsoftReportSpace(msTenant ?? '');
      // Tomadas antes de preguntar: si la cuenta se borra mientras tanto, lo
      // que llegue no se guarda.
      final appleGeneration = library.historyGeneration(appleSpace);
      final googleGeneration = library.historyGeneration(googleSpace);
      final microsoftGeneration = library.historyGeneration(microsoftSpace);
      final result = await syncPortfolioHistories(
        library: library,
        data: data,
        asc: ref.read(ascClientProvider),
        play: ref.read(playClientProvider),
        microsoft: ref.read(msClientProvider),
        now: ref.read(overviewClockProvider)(),
        apple: previous.apple,
        google: previous.google,
        microsoftHistory: previous.microsoft,
        force: force,
        isObsolete: () => life.closed,
      );
      if (life.closed) return null;
      final failures = <Store, Object>{
        if (result.apple?.error case final e?) Store.apple: e,
        if (result.google?.error case final e?) Store.google: e,
        if (result.microsoft?.error case final e?) Store.microsoft: e,
      };
      // Cada tienda se guarda por su lado: un fallo al guardar una no
      // impide enseñar ni guardar la otra.
      Future<MetricsHistory?> keep(Store store, MetricsHistory? history,
          String space, int generation) async {
        if (history == null) return null;
        try {
          await library.writeHistory(
              space, jsonEncode(history.toJson()), generation);
        } catch (e) {
          _log.warning('no se pudo guardar el histórico de ${store.name}', e);
          failures[store] ??= e;
        }
        return history;
      }

      final apple = await keep(
          Store.apple, result.apple?.history, appleSpace, appleGeneration);
      final google = await keep(
          Store.google, result.google?.history, googleSpace, googleGeneration);
      final microsoft = msTenant == null
          ? null
          : await keep(Store.microsoft, result.microsoft?.history,
              microsoftSpace, microsoftGeneration);
      if (life.closed) {
        _log.fine('refresco descartado: la pantalla cambió');
        return null;
      }
      error.value = failures;
      _log.info('refresco del histórico: termina en '
          '${watch.elapsedMilliseconds} ms'
          '${failures.isEmpty ? '' : ', fallos en ${failures.keys.map((s) => s.name).join(', ')}'}');
      return MetricsHistories(
          apple: apple ?? previous.apple,
          google: google ?? previous.google,
          microsoft: microsoft ?? previous.microsoft);
    } catch (e, st) {
      _log.severe('refresco del histórico: falla', e, st);
      if (!life.closed) {
        error.value = {Store.apple: e, Store.google: e, Store.microsoft: e};
      }
      return null;
    } finally {
      if (identical(_running, token)) {
        _running = null;
        busy.value = false;
        if (_forceAgain && !life.closed) {
          _forceAgain = _checkAgain = false;
          Timer(Duration.zero, () => sync(force: true));
        } else if (_checkAgain && !life.closed) {
          _checkAgain = false;
          Timer(Duration.zero, sync);
        }
      }
    }
  }
}

final metricsHistoryProvider =
    AsyncNotifierProvider<MetricsHistoryNotifier, MetricsHistories>(
        MetricsHistoryNotifier.new);

/// Las cifras de un periodo: solo filtran el histórico local, sin red.
final portfolioOverviewProvider = FutureProvider.autoDispose
    .family<PortfolioOverview, PortfolioPeriod>((ref, period) async {
  final now = ref.watch(overviewClockProvider)();
  final histories = await ref.watch(metricsHistoryProvider.future);
  final data = await ref.watch(localDataProvider.future);
  return summarizePortfolio(
      data: data,
      apple: histories.apple,
      google: histories.google,
      microsoft: histories.microsoft,
      period: period,
      now: now);
});
