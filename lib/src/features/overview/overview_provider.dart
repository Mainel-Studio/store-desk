import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show AppOverview, LocalData, isStale;

import '../../data/apple/asc_client.dart';
import '../../data/google/play_client.dart';
import '../../domain/models.dart';
import '../../domain/overview_service.dart';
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

final overviewRefresherProvider =
    Provider<OverviewRefresher>((ref) => refreshOverview);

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
  bool _disposed = false;

  @override
  Future<AppOverview?> build(String appId) async {
    _disposed = false;
    final data = await ref.read(localDataProvider.future);
    final shot = data.overviews[appId];
    // Tras devolver la foto: la página la pinta y el refresco llega después.
    final timer = Timer(Duration.zero, refresh);
    ref.onDispose(() {
      _disposed = true;
      timer.cancel();
    });
    return shot;
  }

  bool get refreshing => ref.read(overviewRefreshingProvider(arg));

  /// Pide una foto nueva si no hay, si la que hay es antigua o si [force].
  /// Una sola a la vez por app. Nunca lanza: un fallo queda en
  /// [overviewRefreshErrorProvider].
  Future<void> refresh({bool force = false}) async {
    if (_disposed) return;
    final busy = ref.read(overviewRefreshingProvider(arg).notifier);
    if (busy.state) return;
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
      if (_disposed) return;
      final data = await ref.read(localDataProvider.future);
      if (_disposed) return;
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
      if (_disposed) return;
      // Si la app se borró mientras tanto, la foto no se enseña ni se guarda.
      final latest = ref.read(localDataProvider).valueOrNull;
      if (latest != null && !latest.apps.any((a) => a.id == arg)) return;
      state = AsyncData(fresh);
      error.state = null;
      await ref.read(localDataProvider.notifier).mutate((d) =>
          d.apps.any((a) => a.id == arg)
              ? d.copyWith(overviews: {...d.overviews, arg: fresh})
              : d);
    } catch (e) {
      // La foto que había sigue a la vista; la página enseña el fallo.
      if (!_disposed) error.state = e;
    } finally {
      if (!_disposed) busy.state = false;
    }
  }
}

final overviewProvider =
    AsyncNotifierProvider.family<OverviewNotifier, AppOverview?, String>(
        OverviewNotifier.new);
