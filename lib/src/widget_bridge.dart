import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import 'background_refresh.dart';
import 'features/accounts/admob_association.dart';
import 'features/overview/overview_provider.dart';
import 'providers.dart';

/// Hace llegar a los widgets de escritorio e inicio (spec widgets-metricas)
/// el resumen de descargas e ingresos: cada vez que el histórico local cambia,
/// lo guarda en el App Group a través de [channel]. El widget nunca llama a
/// las tiendas.
class WidgetBridge {
  static const channel = MethodChannel('store_desk/widgets');

  /// Guarda [snapshot] para los widgets. Un fallo no molesta al usuario: los
  /// widgets enseñan el último resumen que sí se guardó.
  static Future<void> save(WidgetSnapshot snapshot,
      {MethodChannel target = channel}) async {
    try {
      await target
          .invokeMethod<void>('save', {'json': jsonEncode(snapshot.toJson())});
    } on PlatformException catch (e) {
      debugPrint('widgets: ${e.code}');
    } on MissingPluginException {
      // Una plataforma sin widgets.
    }
  }
}

/// Guarda el resumen con el histórico de las tiendas, los datos y, si hay
/// cuenta de AdMob, sus anuncios.
Future<void> _saveSnapshot(
    Reader read, MetricsHistories histories, LocalData data) {
  return WidgetBridge.save(buildWidgetSnapshot(
      data: data,
      apple: histories.apple,
      google: histories.google,
      microsoft: histories.microsoft,
      now: read(overviewClockProvider)(),
      adHistory: read(admobHistoryProvider).valueOrNull));
}

/// Si esta plataforma tiene widgets.
final widgetsSupportedProvider =
    Provider<bool>((ref) => Platform.isMacOS || Platform.isIOS);

/// Mientras se escucha, cada histórico nuevo actualiza los widgets. El modo
/// demo no los toca: enseñan siempre las cifras reales.
final widgetSyncProvider = Provider<void>((ref) {
  // El ámbito de la demo tiene su propia copia de este proveedor: no guarda
  // ni atiende el canal, y al salir de la demo no quita el del ámbito real.
  if (!ref.watch(widgetsSupportedProvider) || ref.watch(demoModeProvider)) {
    return;
  }
  // iOS pide aquí el refresco en segundo plano cuando la app sigue viva.
  WidgetBridge.channel.setMethodCallHandler((call) async {
    if (call.method != 'refresh') throw MissingPluginException();
    return refreshForWidgets(ref.read);
  });
  ref.onDispose(() => WidgetBridge.channel.setMethodCallHandler(null));
  ref.listen<AsyncValue<MetricsHistories>>(metricsHistoryProvider,
      (_, next) async {
    final histories = next.valueOrNull;
    if (histories == null) return;
    final data = ref.read(localDataProvider).valueOrNull;
    if (data == null) return;
    await _saveSnapshot(ref.read, histories, data);
  }, fireImmediately: true);
  // Los anuncios llegan cuando se lee el histórico de AdMob: entonces el
  // resumen se vuelve a guardar con ellos.
  ref.listen<AsyncValue<AdHistory?>>(admobHistoryProvider, (prev, next) async {
    // Sin cuenta, el histórico es null antes y después: nada que guardar.
    if (next.isLoading || identical(next.valueOrNull, prev?.valueOrNull)) {
      return;
    }
    final histories = ref.read(metricsHistoryProvider).valueOrNull;
    final data = ref.read(localDataProvider).valueOrNull;
    if (histories == null || data == null) return;
    await _saveSnapshot(ref.read, histories, data);
  });
  // Los borradores por aplicar viven en los datos locales: si cambia cuántos
  // hay, el resumen se vuelve a guardar. Otros cambios no lo tocan.
  ref.listen<AsyncValue<LocalData>>(localDataProvider, (prev, next) async {
    final data = next.valueOrNull;
    if (data == null) return;
    final before = prev?.valueOrNull;
    final count = pendingDrafts(data).length;
    if (before != null && pendingDrafts(before).length == count) return;
    final histories = ref.read(metricsHistoryProvider).valueOrNull;
    if (histories == null) return;
    await _saveSnapshot(ref.read, histories, data);
  });
});

/// Cada cuánto se refresca el histórico solo mientras la app está abierta,
/// para que los widgets no se queden atrás aunque nadie pulse Actualizar.
const kMetricsAutoRefresh = Duration(hours: 3);

/// Mientras se escucha, pide un refresco del histórico cada
/// [kMetricsAutoRefresh]. Si alguien lo refrescó hace poco, no hace nada.
final metricsAutoRefreshProvider = Provider<void>((ref) {
  final timer = Timer.periodic(kMetricsAutoRefresh,
      (_) => ref.read(metricsHistoryProvider.notifier).sync());
  ref.onDispose(timer.cancel);
});
