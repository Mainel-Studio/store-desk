import '../data/api_exception.dart';
import 'discount_service.dart';
import '../core/models.dart';
import 'pricing_service.dart';

typedef WriteSender = Future<Map<String, dynamic>> Function(WriteRequest);

/// Resultado de enviar el plan de una tienda.
class DiscountSendResult {
  final Store store;
  final bool ok;
  final int sent;
  final int total;
  final String? error;
  const DiscountSendResult({
    required this.store,
    required this.ok,
    required this.sent,
    required this.total,
    this.error,
  });
}

/// Texto del fallo según tienda, acción y paso. Con [ApiException] la tienda
/// respondió: su mensaje va tal cual (en Google, activar tras crear lleva
/// aviso de borrador). Con cualquier otro fallo (tiempo agotado, socket) no se
/// sabe si la tienda aplicó la petición.
String _failureMessage(Store store, String action, int step, Object e) {
  if (e is ApiException) {
    return store == Store.google && action == 'create' && step > 0
        ? 'La oferta se creó pero no se activó: $e'
        : '$e';
  }
  if (store == Store.apple) {
    return '$e No se sabe si App Store Connect aplicó el cambio: '
        'revisa los precios del producto.';
  }
  if (action == 'remove') {
    return '$e Puede que la oferta se haya desactivado igualmente: '
        'revisa las ofertas del producto.';
  }
  return step == 0
      ? '$e Puede que la oferta se haya creado igualmente: '
          'revisa las ofertas del producto.'
      : 'La oferta se creó; no se sabe si se activó: $e '
          'Revisa las ofertas del producto.';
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
          store: plan.store, ok: false, sent: sent, total: total, error: error);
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
    {required String action}) async {
  final out = <DiscountSendResult>[];
  for (final e in plans.entries) {
    final send = senders[e.key];
    if (send == null) {
      out.add(DiscountSendResult(
          store: e.key,
          ok: false,
          sent: 0,
          total: e.value.writes.length,
          error: 'Falta la clave de ${e.key.label}.'));
      continue;
    }
    out.add(await sendDiscountPlan(e.value, send, action: action));
  }
  return out;
}

/// Resultados por tienda y, aparte, el fallo al guardar o borrar el registro
/// local (las tiendas ya habían aceptado el cambio).
class DiscountApplyOutcome {
  final List<DiscountSendResult> results;
  final String? recordError;
  const DiscountApplyOutcome(this.results, {this.recordError});
}

/// Crea y, solo si Apple aceptó su plan, deja el registro local.
Future<DiscountApplyOutcome> applyDiscountCreate(
  DiscountCreatePlan plan,
  Map<Store, WriteSender> senders, {
  required Future<void> Function(AppleDiscountRecord) record,
}) async {
  final results =
      await applyDiscountPlans(plan.plans, senders, action: 'create');
  final r = plan.appleRecord;
  if (r != null && results.any((x) => x.store == Store.apple && x.ok)) {
    try {
      await record(r);
    } catch (e) {
      return DiscountApplyOutcome(results,
          recordError: 'El descuento se aplicó en ${Store.apple.label} pero '
              'no se pudo guardar el registro local: $e. Store Desk no podrá '
              'retirarlo; retíralo desde App Store Connect.');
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
}) async {
  final results = await applyDiscountPlans(plans, senders, action: 'remove');
  if (appleRecord != null &&
      results.any((x) => x.store == Store.apple && x.ok)) {
    try {
      await forget(appleRecord);
    } catch (e) {
      return DiscountApplyOutcome(results,
          recordError: 'Se retiró en ${Store.apple.label} pero no se pudo '
              'borrar el registro local: $e.');
    }
  }
  return DiscountApplyOutcome(results);
}
