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

/// La foto del Resumen de una app: la guardada al instante y, si falta o
/// tiene más de una hora, otra nueva en segundo plano (CA-2, CA-15).
class OverviewNotifier extends FamilyAsyncNotifier<AppOverview?, String> {
  @override
  Future<AppOverview?> build(String appId) async {
    final data = await ref.read(localDataProvider.future);
    final shot = data.overviews[appId];
    // Tras devolver la foto: la página la pinta y el refresco llega después.
    Timer.run(() => refresh());
    return shot;
  }

  bool get refreshing => ref.read(overviewRefreshingProvider(arg));

  /// Pide una foto nueva si no hay, si la que hay es antigua o si [force].
  /// Una sola a la vez por app.
  Future<void> refresh({bool force = false}) async {
    final busy = ref.read(overviewRefreshingProvider(arg).notifier);
    if (busy.state) return;
    final now = ref.read(overviewClockProvider)();
    final current = state.valueOrNull;
    if (!force && current != null && !isStale(current.refreshedAt, now)) {
      return;
    }
    busy.state = true;
    try {
      // Las claves salen del llavero sin esperar: sin ellas, la tienda
      // parecería no enlazada.
      await ref.read(credentialsProvider.future);
      final data = await ref.read(localDataProvider.future);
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
      state = AsyncData(fresh);
      await ref.read(localDataProvider.notifier).mutate((d) =>
          d.apps.any((a) => a.id == arg)
              ? d.copyWith(overviews: {...d.overviews, arg: fresh})
              : d);
    } catch (_) {
      // La foto nueva ya se ve; si no se pudo guardar, se pedirá otra al
      // volver a abrir.
    } finally {
      busy.state = false;
    }
  }
}

final overviewProvider =
    AsyncNotifierProvider.family<OverviewNotifier, AppOverview?, String>(
        OverviewNotifier.new);
