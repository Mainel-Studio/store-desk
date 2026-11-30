import '../core/countries.dart';
import '../core/discount_engine.dart';
import '../data/apple/asc_client.dart';
import '../core/models.dart';
import 'pricing_service.dart';

// Un precio temporal de Apple en un territorio T, de S a E (E exclusivo), es
// una entrada manual {S->E} con el punto rebajado. Antes de S y desde E el
// territorio vuelve a su precio normal: una entrada manual sin fechas si T
// tenía precio manual, o ninguna (automático) si no. Una vez empezado, Apple
// informa el temporal como {null->E}.

final _isoDate = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Territorios en el orden de [kCountries] y, al final, los que no están.
List<String> _orderedTerritories(Iterable<String> iso3s) {
  final set = iso3s.toSet();
  final known = {for (final c in kCountries) c.iso3};
  return [
    for (final c in kCountries)
      if (set.contains(c.iso3)) c.iso3,
    ...(set.where((i) => !known.contains(i)).toList()..sort()),
  ];
}

AppleScheduleEntry _manual(String iso3, String pointId,
        {String? start, String? end}) =>
    AppleScheduleEntry(
        iso3: iso3,
        pointId: pointId,
        startDate: start,
        endDate: end,
        manual: true,
        price: 0);

bool _isDiscountTerritory(List<AppleScheduleEntry> es) =>
    es.any((e) => e.manual && e.endDate != null);

Map<String, List<AppleScheduleEntry>> _manualByTerritory(
    ProductPricingData data) {
  final out = <String, List<AppleScheduleEntry>>{};
  for (final e in data.appleSchedule) {
    if (e.manual) (out[e.iso3] ??= []).add(e);
  }
  return out;
}

/// Punto manual sin fechas de un territorio: el de la lectura de precios y,
/// fuera de [kCountries], el de la propia entrada.
String? _undatedPoint(ProductPricingData data, String iso3,
    Map<String, List<AppleScheduleEntry>> manual) {
  final c = countryByIso3(iso3);
  if (c != null) return data.current[c.iso2]?.appleManualPointId;
  for (final e in manual[iso3] ?? const <AppleScheduleEntry>[]) {
    if (!e.dated) return e.pointId;
  }
  return null;
}

WritePlan _build(StoreProduct product, ProductPricingData data,
    Map<String, List<AppleScheduleEntry>> byTerritory) {
  final base = data.appleBaseTerritory ?? 'USA';
  if (!(byTerritory[base]?.isNotEmpty ?? false)) {
    throw StateError(
        'El territorio base ($base) no tendría precio en el calendario.');
  }
  final entries = [
    for (final iso3 in _orderedTerritories(byTerritory.keys))
      ...byTerritory[iso3]!
  ];
  checkAppleOneEntryPerStart(entries);
  return WritePlan(Store.apple, [
    // Sin filas de precios normales: la UI de descuentos lista las suyas.
    PlannedWrite(AscClient.scheduleRequest(product.id, base, entries), const [])
  ], const []);
}

/// Plan para crear un descuento temporal: el calendario completo con el
/// temporal de cada fila y el resto de territorios como estaban.
/// Lanza [StateError] si el producto ya tiene un precio con fecha (CA-2b), si
/// las fechas no son válidas o si falta el precio del territorio base.
({WritePlan plan, AppleDiscountRecord record}) planAppleDiscountCreate({
  required StoreProduct product,
  required ProductPricingData data,
  required List<DiscountRow> rows,
  required String appleStart,
  required String appleEnd,
  required int percent,
  required DateTime createdAt,
}) {
  if (!_isoDate.hasMatch(appleStart) || !_isoDate.hasMatch(appleEnd)) {
    throw StateError('Las fechas deben ser AAAA-MM-DD.');
  }
  if (appleStart.compareTo(appleEnd) >= 0) {
    throw StateError('El descuento debe acabar después de empezar.');
  }
  if (rows.isEmpty) {
    throw StateError('No hay países a los que aplicar el descuento.');
  }
  final manual = _manualByTerritory(data);
  if (manual.values.any(_isDiscountTerritory) ||
      data.appleSchedule.any((e) => e.manual && e.dated)) {
    throw StateError(
        'El producto ya tiene un precio con fecha; retíralo antes de crear otro descuento.');
  }
  final discounted = <String, String>{};
  for (final r in rows) {
    final point = r.applePointId;
    if (point == null) {
      throw StateError('${r.iso3}: sin punto de precio de Apple.');
    }
    discounted[r.iso3] = point;
  }

  final byTerritory = <String, List<AppleScheduleEntry>>{};
  for (final iso3 in {...manual.keys, ...discounted.keys}) {
    final normal = _undatedPoint(data, iso3, manual);
    final d = discounted[iso3];
    if (d == null) {
      if (normal != null) byTerritory[iso3] = [_manual(iso3, normal)];
    } else if (normal == null) {
      if (iso3 == (data.appleBaseTerritory ?? 'USA')) {
        throw StateError(
            'El territorio base ($iso3) no tiene precio normal: al acabar el descuento se quedaría sin precio.');
      }
      byTerritory[iso3] = [_manual(iso3, d, start: appleStart, end: appleEnd)];
    } else {
      byTerritory[iso3] = [
        _manual(iso3, normal, end: appleStart),
        _manual(iso3, d, start: appleStart, end: appleEnd),
        _manual(iso3, normal, start: appleEnd),
      ];
    }
  }
  // El registro sale de las mismas entradas que se envían.
  final points = <String, String>{};
  final normals = <String, String?>{};
  for (final iso3 in discounted.keys) {
    final es = byTerritory[iso3]!;
    points[iso3] = es
        .singleWhere((e) => e.startDate == appleStart && e.endDate == appleEnd)
        .pointId;
    final before = es.where((e) => e.endDate == appleStart);
    normals[iso3] = before.isEmpty ? null : before.single.pointId;
  }
  return (
    plan: _build(product, data, byTerritory),
    record: AppleDiscountRecord(
        iapId: product.id,
        startDate: appleStart,
        endDate: appleEnd,
        percent: percent,
        discountedPointByIso3: points,
        normalPointByIso3: normals,
        createdAt: createdAt)
  );
}

const _gone =
    'Este descuento ya no está en App Store Connect tal como lo creó Store Desk.';

/// Plan para retirar un descuento que creó Store Desk (CA-6). Falla cerrado:
/// solo se retira si la tienda conserva exactamente lo que Store Desk creó, y
/// si algún territorio recordado cambió fuera de Store Desk no se envía nada.
/// Cada territorio con descuento queda con una sola entrada sin fechas (su
/// precio normal recordado) o, si era automático, sin entrada. El resto se
/// reenvía tal cual, con sus fechas.
WritePlan planAppleDiscountRemove({
  required StoreProduct product,
  required ProductPricingData data,
  required AppleDiscountRecord record,
}) {
  if (record.iapId != product.id) throw StateError(_gone);
  final manual = _manualByTerritory(data);
  bool isDiscount(AppleScheduleEntry e) =>
      record.discountedPointByIso3[e.iso3] == e.pointId &&
      e.endDate == record.endDate &&
      (e.startDate == record.startDate || e.startDate == null);

  // ¿Sigue el territorio exactamente como lo dejó Store Desk?
  bool untouched(String iso3) {
    final es = manual[iso3] ?? const <AppleScheduleEntry>[];
    final discounts = es.where(isDiscount).toList();
    if (discounts.length != 1) return false;
    if (!record.normalPointByIso3.containsKey(iso3)) {
      return false; // normal desconocido
    }
    final normal = record.normalPointByIso3[iso3];
    final rest = es.where((e) => !isDiscount(e)).toList();
    if (normal == null) return rest.isEmpty;
    final after = rest
        .where((e) =>
            e.startDate == record.endDate &&
            e.endDate == null &&
            e.pointId == normal)
        .toList();
    final before = rest
        .where((e) =>
            e.startDate == null &&
            e.endDate == record.startDate &&
            e.pointId == normal)
        .toList();
    return after.length == 1 &&
        before.length <= 1 &&
        rest.length == 1 + before.length;
  }

  final recorded = record.discountedPointByIso3.keys.toList()..sort();
  if (!recorded.any((i) => (manual[i] ?? const []).any(isDiscount))) {
    throw StateError(_gone);
  }
  final changed = [
    for (final i in recorded)
      if (!untouched(i)) i
  ];
  if (changed.isNotEmpty) {
    throw StateError(
        'No se puede retirar: estos territorios cambiaron fuera de Store Desk: '
        '${changed.join(', ')}. Retíralo desde App Store Connect.');
  }

  final byTerritory = <String, List<AppleScheduleEntry>>{};
  for (final iso3 in manual.keys) {
    if (!record.discountedPointByIso3.containsKey(iso3)) {
      byTerritory[iso3] = [...manual[iso3]!];
      continue;
    }
    final normal = record.normalPointByIso3[iso3];
    if (normal != null) byTerritory[iso3] = [_manual(iso3, normal)];
  }
  return _build(product, data, byTerritory);
}
