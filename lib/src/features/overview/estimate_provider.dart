import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../l10n.dart';
import '../../providers.dart';
import 'overview_provider.dart';
import 'trend_labels.dart' show shortDay;

// Estimación de descargas recientes con Firebase (spec estimacion-firebase).
// Se guarda aparte del histórico real. Solo se suma al enseñar las descargas
// del Resumen y de los widgets: las comparaciones no la usan.

final _log = deskLogger('sync');

const _key = 'first-opens';

/// De dónde se leen las primeras aperturas; null sin cuenta de Google.
final firstOpensSourceProvider = Provider<FirstOpensSource?>((ref) {
  final play = ref.watch(playClientProvider);
  return play == null ? null : AnalyticsClient(play);
});

/// El fallo de la última lectura de Google Analytics; null si fue bien.
final firstOpensErrorProvider =
    NotifierProvider<ValueState<Object?>, Object?>(() => ValueState(null));

/// Las primeras aperturas guardadas; null si la estimación está desactivada.
/// Se activa a mano en Cuentas: sin permiso en Google Analytics solo daría
/// errores. Después se lee a la vez que los informes de las tiendas.
class FirstOpensNotifier extends AsyncNotifier<FirstOpens?> {
  /// Cambia con cada cuenta y al desactivar: lo que se pidió antes no se
  /// guarda.
  Object _life = Object();
  Future<void>? _running;

  String? get _space => switch (ref.read(credentialsProvider).value?.google) {
        final c? => firebaseReportSpace(c.clientEmail),
        null => null,
      };

  @override
  Future<FirstOpens?> build() async {
    final life = _life = Object();
    _running = null;
    Timer? timer;
    ref.onDispose(() {
      _life = Object();
      timer?.cancel();
    });
    final account = ref
        .watch(credentialsProvider.select((c) => c.value?.google?.clientEmail));
    // Cuando se piden los informes de las tiendas, también esto.
    ref.listen(metricsSyncingProvider, (_, on) {
      if (on) unawaited(sync());
    });
    if (account == null) return null;
    final raw = await ref
        .read(reportCacheStoreProvider)
        .read(firebaseReportSpace(account), _key);
    if (raw == null || !identical(life, _life)) return null;
    final FirstOpens saved;
    try {
      saved = FirstOpens.fromJson(jsonDecode(raw));
    } on FormatException catch (e) {
      _log.warning(
          'estimación guardada ilegible: hay que activarla otra vez', e);
      return null;
    }
    final at = saved.syncedAt;
    final now = ref.read(overviewClockProvider)();
    if (at == null || now.difference(at) > kMetricsHistoryLife) {
      timer = Timer(Duration.zero, sync);
    }
    return saved;
  }

  /// Lee lo nuevo si está activada, o espera a la lectura en marcha. No lanza: el fallo queda en
  /// [firstOpensErrorProvider] y se conserva lo que había.
  Future<void> sync() async {
    if (_running case final run?) return run.catchError((_) {});
    if (state.value == null) return;
    try {
      await _read(force: false);
    } catch (e) {
      _log.warning('no se pudieron leer las primeras aperturas', e);
    }
  }

  /// Activa la estimación o vuelve a buscar las apps. Lanza si no se pudo
  /// leer Google Analytics. Sin ninguna app que coincida no se activa.
  Future<void> connect() async {
    await _running?.catchError((_) {});
    await _read(force: true);
  }

  Future<void> _read({required bool force}) {
    final run = _sync(force);
    _running = run;
    return run.whenComplete(() {
      if (identical(_running, run)) _running = null;
    });
  }

  Future<void> _sync(bool force) async {
    final life = _life;
    final source = ref.read(firstOpensSourceProvider);
    final space = _space;
    if (source == null || space == null) return;
    final store = ref.read(reportCacheStoreProvider);
    final error = ref.read(firstOpensErrorProvider.notifier);
    final data = await ref.read(localDataProvider.future);
    if (!identical(life, _life)) return;
    try {
      final result = await syncFirstOpens(
        source: source,
        apps: data.apps,
        now: ref.read(overviewClockProvider)(),
        previous: state.value,
        force: force,
      );
      if (!identical(life, _life)) return;
      error.value = result.error;
      // La primera vez, sin nada que estimar, no queda activada.
      if (state.value == null && result.data.opens.isEmpty) {
        if (result.error case final e?) throw e;
        return;
      }
      state = AsyncData(result.data);
      await store.write(space, _key, jsonEncode(result.data.toJson()));
      // Desactivada mientras se guardaba.
      if (!identical(life, _life)) await store.clear(space);
    } catch (e) {
      if (identical(life, _life)) error.value = e;
      rethrow;
    }
  }

  /// Desactiva la estimación y borra lo guardado.
  Future<void> disconnect() async {
    final account = ref.read(credentialsProvider).value?.google?.clientEmail;
    if (account != null) await forget(account);
  }

  /// Borra lo guardado de [account], también si ya no está conectada.
  Future<void> forget(String account) async {
    _life = Object();
    ref.read(firstOpensErrorProvider.notifier).value = null;
    state = const AsyncData(null);
    await ref
        .read(reportCacheStoreProvider)
        .clear(firebaseReportSpace(account));
  }
}

final firstOpensProvider =
    AsyncNotifierProvider<FirstOpensNotifier, FirstOpens?>(
        FirstOpensNotifier.new);

/// Las descargas estimadas por ficha y día: solo los días que su tienda aún no
/// ha publicado.
final downloadEstimatesProvider =
    Provider<Map<StoreApp, Map<DateTime, double>>>((ref) {
  final histories = ref.watch(metricsHistoryProvider).value;
  return estimatesByProduct(
      [histories?.apple, histories?.google].nonNulls,
      ref.watch(firstOpensProvider).value,
      ref.watch(localDataProvider).value?.apps ?? const []);
});

/// Lo estimado de una app (null, todas) en una tienda y un periodo.
final estimatedDownloadsProvider = Provider.autoDispose
    .family<EstimatedDownloads?, (String?, Store, PortfolioWindow)>((ref, key) {
  final (appId, store, window) = key;
  final apps = ref.watch(localDataProvider).value?.apps ?? const <LinkedApp>[];
  return sumEstimates(apps.where((a) => appId == null || a.id == appId), store,
      ref.watch(downloadEstimatesProvider), window);
});

/// Las descargas que se enseñan: las publicadas más las estimadas. La nota de
/// [estimateNote] dice cuántas son estimadas.
int? withEstimate(int? published, Iterable<EstimatedDownloads> estimates) =>
    estimates.isEmpty
        ? published
        : estimates.fold(published ?? 0, (n, e) => n! + e.value);

/// «Incluye ~120 estimadas con Firebase del 20 al 23 dic». En varias apps de
/// las que solo algunas tienen Firebase, dice cuántas.
String estimateNote(AppLocalizations l, EstimatedDownloads e) {
  final value = NumberFormat.decimalPattern(l.localeName).format(e.value);
  final through = shortDay(l, e.through);
  final text = e.from == e.through
      ? l.estimateNoteDay(value, through)
      : l.estimateNote(value, shortDay(l, e.from), through);
  return e.apps == e.of ? text : '$text · ${l.estimateApps(e.apps, e.of)}';
}
