import '../core/core_text.dart';
import '../data/api_exception.dart';
import 'discount_service.dart';
import '../core/write_progress.dart';
import '../core/models.dart';
import 'pricing_service.dart';

typedef WriteSender = Future<Map<String, dynamic>> Function(WriteRequest);

/// Resultado de enviar el plan de una tienda.
class DiscountSendResult {
  final Store store;
  final bool ok;
  final int sent;
  final int total;

  /// El fallo, para traducir.
  final CoreText? errorText;

  /// [errorText] en español.
  String? get error => errorText?.es;
  const DiscountSendResult({
    required this.store,
    required this.ok,
    required this.sent,
    required this.total,
    this.errorText,
  });
}

/// Texto del fallo según tienda, acción y paso. Con [ApiException] la tienda
/// respondió: su mensaje va tal cual (en Google, activar tras crear lleva
/// aviso de borrador). Con cualquier otro fallo (tiempo agotado, socket) no se
/// sabe si la tienda aplicó la petición.
CoreText _failureMessage(Store store, String action, int step, Object e) {
  final CoreCode code;
  if (e is ApiException) {
    code = store == Store.google && action == 'create' && step > 0
        ? CoreCode.offerCreatedNotActivated
        : CoreCode.storeError;
  } else if (store == Store.apple) {
    code = CoreCode.appleUnknownOutcome;
  } else if (action == 'remove') {
    code = CoreCode.offerMaybeDeactivated;
  } else {
    code = step == 0
        ? CoreCode.offerMaybeCreated
        : CoreCode.offerCreatedMaybeActivated;
  }
  return CoreText(code, [e]);
}

/// Envía, en orden, las peticiones del plan (las mismas instancias que enseña
/// Simular) con la pausa del plan entre ellas; para en la primera que falla.
/// El error es el mensaje de la tienda tal cual (nunca se traga).
Future<DiscountSendResult> sendDiscountPlan(WritePlan plan, WriteSender send,
    {required String action}) async {
  final total = plan.writes.length;
  var sent = 0;
  for (var i = 0; i < total; i++) {
    if (i > 0 && plan.pause > Duration.zero) await Future.delayed(plan.pause);
    try {
      await send(plan.writes[i].request);
      sent++;
    } catch (e) {
      final error = _failureMessage(plan.store, action, sent, e);
      return DiscountSendResult(
          store: plan.store,
          ok: false,
          sent: sent,
          total: total,
          errorText: error);
    }
  }
  return DiscountSendResult(
      store: plan.store, ok: true, sent: sent, total: total);
}

/// Entrada de historial de un descuento. Sin cuerpos de petición ni secretos.
HistoryEntry discountHistoryEntry({
  required LinkedApp app,
  required StoreProduct product,
  required String action,
  required int? percent,
  required String? startDay,
  required String? endDay,
  required DiscountSendResult result,
  String? offerId,
  DateTime? now,
}) =>
    HistoryEntry(
      date: now ?? DateTime.now(),
      appId: app.id,
      productKey: product.key,
      productName: product.name,
      store: result.store,
      changed: result.ok ? 1 : 0,
      failed: result.ok ? 0 : 1,
      details: [
        {
          'type': 'discount',
          'action': action,
          'percent': percent,
          'start': startDay,
          'end': endDay,
          'offerId': offerId,
          'ok': result.ok,
          'error': result.error,
        }
      ],
    );

/// Cada tienda va por su cuenta: una que falla no detiene ni deshace la otra.
Future<List<DiscountSendResult>> applyDiscountPlans(
    Map<Store, WritePlan> plans, Map<Store, WriteSender> senders,
    {required String action, WriteProgressFn? onProgress}) async {
  final out = <DiscountSendResult>[];
  final meter = WriteProgressMeter(
      plans.values.fold(0, (n, p) => n + p.writes.length), onProgress);
  for (final e in plans.entries) {
    final raw = senders[e.key];
    final send = raw == null ? null : countedSend(raw, meter, e.key);
    if (send == null) {
      out.add(DiscountSendResult(
          store: e.key,
          ok: false,
          sent: 0,
          total: e.value.writes.length,
          errorText: CoreText(CoreCode.missingStoreKey, [e.key])));
      continue;
    }
    out.add(await sendDiscountPlan(e.value, send, action: action));
  }
  meter.finish();
  return out;
}

/// Resultados por tienda y, aparte, el fallo al guardar o borrar el registro
/// local (las tiendas ya habían aceptado el cambio).
class DiscountApplyOutcome {
  final List<DiscountSendResult> results;

  /// El fallo del registro local, para traducir.
  final CoreText? recordErrorText;

  /// [recordErrorText] en español.
  String? get recordError => recordErrorText?.es;
  const DiscountApplyOutcome(this.results, {this.recordErrorText});
}

/// Crea y, solo si Apple aceptó su plan, deja el registro local.
Future<DiscountApplyOutcome> applyDiscountCreate(
  DiscountCreatePlan plan,
  Map<Store, WriteSender> senders, {
  required Future<void> Function(AppleDiscountRecord) record,
  WriteProgressFn? onProgress,
}) async {
  final results = await applyDiscountPlans(plan.plans, senders,
      action: 'create', onProgress: onProgress);
  final r = plan.appleRecord;
  if (r != null && results.any((x) => x.store == Store.apple && x.ok)) {
    try {
      await record(r);
    } catch (e) {
      return DiscountApplyOutcome(results,
          recordErrorText: CoreText(CoreCode.discountRecordSaveFailed, [e]));
    }
  }
  return DiscountApplyOutcome(results);
}

/// Retira y, solo si Apple aceptó la retirada, olvida el registro local.
Future<DiscountApplyOutcome> applyDiscountRemove(
  Map<Store, WritePlan> plans,
  Map<Store, WriteSender> senders, {
  AppleDiscountRecord? appleRecord,
  required Future<void> Function(AppleDiscountRecord) forget,
  WriteProgressFn? onProgress,
}) async {
  final results = await applyDiscountPlans(plans, senders,
      action: 'remove', onProgress: onProgress);
  if (appleRecord != null &&
      results.any((x) => x.store == Store.apple && x.ok)) {
    try {
      await forget(appleRecord);
    } catch (e) {
      return DiscountApplyOutcome(results,
          recordErrorText: CoreText(CoreCode.discountRecordDeleteFailed, [e]));
    }
  }
  return DiscountApplyOutcome(results);
}
