import 'models.dart';

/// Avance real de un envío a las tiendas: cuántas unidades (imágenes,
/// países, pasos) van hechas de [total] y qué se está enviando ahora.
class WriteProgress {
  const WriteProgress({
    required this.done,
    required this.total,
    this.store,
    this.locale,
    this.target,
    this.batch,
    this.batches,
  });

  /// Unidades terminadas (bien, mal o saltadas: todas cuentan como hechas).
  final int done;
  final int total;

  /// Lo que se envía ahora; null si no aplica.
  final Store? store;
  final String? locale;

  /// Dispositivo, tipo de imagen, país o paso, tal como lo da la tienda: la
  /// app lo traduce.
  final String? target;

  /// Lote actual (desde 1) y número de lotes.
  final int? batch;
  final int? batches;

  /// De 0 a 1.
  double get fraction => total <= 0 ? 0 : (done / total).clamp(0.0, 1.0);

  @override
  String toString() =>
      'WriteProgress($done/$total, $store, $locale, $target, $batch/$batches)';
}

typedef WriteProgressFn = void Function(WriteProgress p);

/// Cuenta el avance y lo avisa por [onProgress] (que puede ser null).
class WriteProgressMeter {
  WriteProgressMeter(this.total, this.onProgress);

  final int total;
  final WriteProgressFn? onProgress;
  int _done = 0;
  Store? _store;
  String? _locale;
  String? _target;
  int? _batch;
  int? _batches;

  int get done => _done;

  /// Empieza a enviar algo: cambia el contexto, no las unidades.
  void at({
    Store? store,
    String? locale,
    String? target,
    int? batch,
    int? batches,
  }) {
    _store = store;
    _locale = locale;
    _target = target;
    _batch = batch;
    _batches = batches;
    _emit();
  }

  /// Suma [n] unidades hechas.
  void advance([int n = 1]) {
    _done = (_done + n).clamp(0, total);
    _emit();
  }

  /// Lleva la cuenta hasta [value] (nunca hacia atrás).
  void advanceTo(int value) {
    final v = value.clamp(0, total);
    if (v <= _done) return;
    _done = v;
    _emit();
  }

  void finish() {
    _done = total;
    _emit();
  }

  void _emit() => onProgress?.call(WriteProgress(
        done: _done,
        total: total,
        store: _store,
        locale: _locale,
        target: _target,
        batch: _batch,
        batches: _batches,
      ));
}

/// Tiempo que falta, a partir de lo que se tardó en hacer [fraction] del
/// total. Null mientras no hay base para estimar (menos del 2 % hecho o
/// menos de 2 s transcurridos).
Duration? estimateRemaining(Duration elapsed, double fraction) {
  if (fraction >= 1) return Duration.zero;
  if (fraction < 0.02 || elapsed < const Duration(seconds: 2)) return null;
  final totalMs = elapsed.inMilliseconds / fraction;
  return Duration(milliseconds: (totalMs - elapsed.inMilliseconds).round());
}

/// Envuelve un envío para que cada petición cuente una unidad en [meter]
/// (salga bien o mal), con la tienda como contexto.
Future<R> Function(A) countedSend<A, R>(
    Future<R> Function(A) send, WriteProgressMeter meter, Store store) {
  return (a) async {
    meter.at(store: store, batch: meter.done + 1, batches: meter.total);
    try {
      return await send(a);
    } finally {
      meter.advance();
    }
  };
}
