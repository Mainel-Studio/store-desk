import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/report_cache.dart';
import '../../providers.dart';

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
        final data = ref.read(localDataProvider).valueOrNull;
        if (data == null) return true;
        return space == appleReportSpace(data.appleVendorNumber ?? '') ||
            space == googleReportSpace(data.googleReportsBucket ?? '');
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
    StateProvider.family<bool, String>((ref, appId) => false);

/// El último fallo al refrescar el Resumen de una app (no de una tienda:
/// esos van dentro de cada cifra). Null si el último refresco fue bien.
final overviewRefreshErrorProvider =
    StateProvider.family<Object?, String>((ref, appId) => null);

/// La foto del Resumen de una app: la guardada al instante y, si falta o
/// tiene más de una hora, otra nueva en segundo plano (CA-2, CA-15).
///
/// El proveedor vive toda la sesión: la página llama a [refresh] cada vez que
/// se abre, para que una foto que se hizo antigua mientras tanto se renueve.
class OverviewNotifier extends FamilyAsyncNotifier<AppOverview?, String> {
  /// Vida actual del proveedor: cada `build` estrena una y la anterior
  /// queda cerrada, así un refresco de una vida pasada no escribe nada.
  _Life _life = _Life();

  /// Un refresco forzado llegó mientras otro corría (p. ej. tras guardar un
  /// número de vendedor): se repite al acabar, con los datos nuevos.
  bool _forceAgain = false;

  @override
  Future<AppOverview?> build(String appId) async {
    final life = _life = _Life();
    _forceAgain = false;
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
        localDataProvider.select((d) => d.valueOrNull?.overviews[appId]),
        (_, next) {
      if (!life.closed && next != null && !identical(next, state.valueOrNull)) {
        state = AsyncData(next);
      }
    });
    // Tras devolver la foto: la página la pinta y el refresco llega después.
    if (!life.closed) timer = Timer(Duration.zero, refresh);
    return shot;
  }

  bool get refreshing => ref.read(overviewRefreshingProvider(arg));

  /// Pide una foto nueva si no hay, si la que hay es antigua o si [force].
  /// Una sola a la vez por app. Nunca lanza: un fallo queda en
  /// [overviewRefreshErrorProvider].
  Future<void> refresh({bool force = false}) async {
    final life = _life;
    bool gone() => life.closed;
    if (gone()) return;
    final busy = ref.read(overviewRefreshingProvider(arg).notifier);
    if (busy.state) {
      if (force) _forceAgain = true;
      return;
    }
    final now = ref.read(overviewClockProvider)();
    final current = state.valueOrNull;
    if (!force && current != null && !isStale(current.refreshedAt, now)) {
      return;
    }
    final error = ref.read(overviewRefreshErrorProvider(arg).notifier);
    busy.state = true;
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
      final latest = ref.read(localDataProvider).valueOrNull;
      if (latest != null) {
        final now = latest.apps.where((a) => a.id == arg).firstOrNull;
        if (now == null ||
            now.appleAppId != app.appleAppId ||
            now.googlePackage != app.googlePackage) {
          return;
        }
      }
      state = AsyncData(fresh);
      error.state = null;
      await ref.read(localDataProvider.notifier).mutate((d) => d.apps.any((a) =>
              a.id == arg &&
              a.appleAppId == app.appleAppId &&
              a.googlePackage == app.googlePackage)
          ? d.copyWith(overviews: {...d.overviews, arg: fresh})
          : d);
    } catch (e) {
      // La foto que había sigue a la vista; la página enseña el fallo.
      if (!gone()) error.state = e;
    } finally {
      if (!gone()) {
        busy.state = false;
        if (_forceAgain) {
          _forceAgain = false;
          unawaited(refresh(force: true));
        }
      }
    }
  }
}

class _Life {
  bool closed = false;
}

final overviewProvider =
    AsyncNotifierProvider.family<OverviewNotifier, AppOverview?, String>(
        OverviewNotifier.new);

final portfolioOverviewProvider = FutureProvider.autoDispose
    .family<PortfolioOverview, PortfolioPeriod>((ref, period) async {
  final now = ref.watch(overviewClockProvider)();
  // The client providers can still carry the previous account while the
  // keychain is refreshing. Do not issue requests under those credentials.
  final credentials = ref.watch(credentialsProvider);
  if (credentials.isLoading || credentials.hasError) {
    return PortfolioOverview(portfolioWindow(period, now), {});
  }
  final asc = ref.watch(ascClientProvider);
  final play = ref.watch(playClientProvider);
  var closed = false;
  Timer? expiry;
  ref.onDispose(() {
    closed = true;
    expiry?.cancel();
  });
  final data = await ref.read(localDataProvider.future);
  final result = await readPortfolioOverview(
      data: data,
      asc: asc,
      play: play,
      period: period,
      now: now,
      isObsolete: () => closed,
      reports: ref.read(reportLibraryProvider));
  if (!closed) {
    final lease = ref.keepAlive();
    expiry = Timer(const Duration(minutes: 15), lease.close);
  }
  return result;
});
