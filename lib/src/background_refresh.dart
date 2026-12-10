import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import 'features/accounts/admob_association.dart';
import 'features/overview/overview_provider.dart';
import 'providers.dart';
import 'widget_bridge.dart';

/// Lee un proveedor: vale `ref.read` y `container.read`.
typedef Reader = T Function<T>(ProviderListenable<T> provider);

/// Lo que iOS deja para un refresco en segundo plano (unos 30 s); se corta
/// antes para guardar lo que haya llegado.
const kBackgroundRefreshBudget = Duration(seconds: 25);

/// Refresca el histórico si toca (más de una hora desde el último) y guarda
/// el resumen de los widgets. Devuelve si fue bien. No lanza.
Future<bool> refreshForWidgets(Reader read,
    {Duration budget = kBackgroundRefreshBudget}) async {
  try {
    await () async {
      await read(metricsHistoryProvider.future);
      await read(metricsHistoryProvider.notifier).sync();
      // Si ya había un refresco en marcha, sync() vuelve en el acto: se
      // espera a que acabe.
      while (read(metricsSyncingProvider)) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }()
        .timeout(budget);
  } catch (e) {
    debugPrint('background refresh: $e');
  }
  try {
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
    debugPrint('background refresh: $e');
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
