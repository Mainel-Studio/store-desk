import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import 'features/accounts/admob_association.dart';
import 'features/accounts/admob_card.dart';
import 'features/overview/overview_provider.dart';
import 'providers.dart';
import 'widget_bridge.dart';

final _log = deskLogger('app');

/// Lee un proveedor: vale `ref.read` y `container.read`.
typedef Reader = T Function<T>(ProviderListenable<T> provider);

/// Lo que iOS deja para un refresco en segundo plano (unos 30 s); se corta
/// antes para guardar lo que haya llegado.
const kBackgroundRefreshBudget = Duration(seconds: 25);

/// Trae AdMob si este equipo lo trae y toca (como al abrir la app). No lanza:
/// un fallo queda en la tarjeta de AdMob y no toca las cifras de las tiendas.
Future<void> _syncAdMob(Reader read) async {
  try {
    if (!read(admobCanSyncProvider)) return;
    final creds = (await read(credentialsProvider.future)).admob;
    if (creds == null) return;
    final saved = await read(admobLocalHistoryProvider).read();
    if (!admobSyncDue(saved, read(overviewClockProvider)())) return;
    final err = await read(admobSyncOnceProvider)(creds);
    read(admobSyncFailedProvider.notifier).state = err != null;
  } catch (e) {
    _log.warning('refresco en segundo plano: AdMob ${e.runtimeType}');
  }
}

/// Refresca el histórico si toca (más de una hora desde el último) y guarda
/// el resumen de los widgets. AdMob, si hay cuenta, va a la vez que las
/// tiendas dentro del mismo presupuesto. Devuelve si fue bien. No lanza.
Future<bool> refreshForWidgets(Reader read,
    {Duration budget = kBackgroundRefreshBudget}) async {
  _log.info('refresco en segundo plano: empieza');
  try {
    await Future.wait<void>([
      () async {
        await read(metricsHistoryProvider.future);
        await read(metricsHistoryProvider.notifier).sync();
        // Si ya había un refresco en marcha, sync() vuelve en el acto: se
        // espera a que acabe.
        while (read(metricsSyncingProvider)) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }(),
      _syncAdMob(read),
    ]).timeout(budget);
  } catch (e) {
    _log.warning('refresco en segundo plano', e);
  }
  try {
    // Sin poder leer el Llavero (iPhone bloqueado) no llegó nada nuevo y no
    // se sabe si hay AdMob: el widget se queda con lo último, anuncios
    // incluidos, en vez de perderlos.
    if (read(credentialsProvider).hasError) return false;
    final histories = read(metricsHistoryProvider).valueOrNull;
    if (histories == null) return false;
    final data = await read(localDataProvider.future);
    await WidgetBridge.save(buildWidgetSnapshot(
        data: data,
        apple: histories.apple,
        google: histories.google,
        now: read(overviewClockProvider)(),
        adHistory: await read(admobHistoryProvider.future)));
    return read(metricsSyncErrorProvider).isEmpty;
  } catch (e) {
    _log.warning('refresco en segundo plano', e);
    return false;
  }
}

/// Punto de entrada del motor sin pantalla que lanza iOS para un refresco en
/// segundo plano con la app cerrada (`AppDelegate.handleRefresh`).
@pragma('vm:entry-point')
Future<void> backgroundRefreshMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  final ok = await refreshForWidgets(container.read);
  container.dispose();
  await WidgetBridge.channel.invokeMethod<void>('backgroundDone', {'ok': ok});
}
