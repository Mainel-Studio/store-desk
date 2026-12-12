import '../../core/core_text.dart';
import '../../core/countries.dart';
import '../../core/local_data.dart';
import '../../core/models.dart';
import '../../data/apple/asc_client.dart';
import '../../domain/pricing_service.dart';
import '../../ports/price_writing.dart';

const _noAppleTerritory = CoreText(CoreCode.noApplePricePoint);
const _datedPrice = CoreText(CoreCode.datedPrice);

/// El plan de precios de App Store: traduce las filas elegidas a las
/// peticiones de App Store Connect, sin enviar nada.
class ApplePricePlanner implements PricePlanner {
  const ApplePricePlanner();

  @override
  Store get store => Store.apple;

  @override
  WritePlan plan({
    required StoreProduct product,
    required ProductPricingData data,
    required List<PriceRow> selected,
    required LinkedApp app,
    required LocalData local,
  }) {
    final withPoint =
        selected.where((r) => r.proposedApplePointId != null).toList();
    final skipped = [
      for (final r in selected)
        if (r.proposedApplePointId == null) (r, _noAppleTerritory)
    ];
    if (product.usesAppleSchedule) {
      // IAP y precio de la app. El calendario se sustituye entero. Un territorio con alguna entrada
      // manual con fecha (temporal activo, temporal futuro o cambio
      // programado) se reenvía tal cual y sus filas seleccionadas se omiten:
      // recolocar el precio normal alrededor de un temporal exigiría
      // adivinar (CA-7). En el resto, los precios manuales no seleccionados
      // conservan su punto y los automáticos no se envían, así Apple los
      // sigue calculando desde el territorio base.
      final base = data.appleBaseTerritory ?? 'USA';
      final datedIso3 = {
        for (final e in data.appleSchedule)
          if (e.manual && e.dated) e.iso3
      };
      final datedRows = [
        for (final r in withPoint)
          if (datedIso3.contains(r.iso3)) r
      ];
      final toWrite = [
        for (final r in withPoint)
          if (!datedIso3.contains(r.iso3)) r
      ];
      final allSkipped = [
        ...skipped,
        for (final r in datedRows) (r, _datedPrice),
      ];

      final byIso3 = <String, String>{};
      for (final c in kCountries) {
        if (datedIso3.contains(c.iso3)) continue;
        final manualPoint = data.current[c.iso2]?.appleManualPointId;
        if (manualPoint != null) byIso3[c.iso3] = manualPoint;
      }
      for (final r in toWrite) {
        byIso3[r.iso3] = r.proposedApplePointId!;
      }
      if (!byIso3.containsKey(base) && !datedIso3.contains(base)) {
        throw CoreStateError(CoreText(CoreCode.baseTerritoryNoPrice, [base]));
      }
      // Sin nada que cambiar no se reenvía el calendario.
      final kept = datedIso3.toList()..sort();
      if (toWrite.isEmpty) {
        return WritePlan(Store.apple, const [], allSkipped, keptDated: kept);
      }

      final entries = <AppleScheduleEntry>[];
      final seen = <String>{};
      void addDated(String iso3) {
        for (final e in data.appleSchedule) {
          if (e.manual && e.iso3 == iso3) entries.add(e);
        }
      }

      for (final c in kCountries) {
        if (datedIso3.contains(c.iso3)) {
          seen.add(c.iso3);
          addDated(c.iso3);
        }
      }
      for (final iso3 in datedIso3) {
        if (!seen.contains(iso3)) addDated(iso3); // fuera de kCountries
      }
      for (final e in byIso3.entries) {
        entries.add(AppleScheduleEntry(
            iso3: e.key, pointId: e.value, manual: true, price: 0));
      }
      // Precios manuales de territorios fuera de la lista: no se pueden
      // seleccionar, pero reescribir el calendario los borraría.
      final known = {for (final c in kCountries) c.iso3};
      final offList = [
        for (final e in data.appleSchedule)
          if (e.manual &&
              !e.dated &&
              !known.contains(e.iso3) &&
              !datedIso3.contains(e.iso3))
            e
      ];
      entries.addAll(offList);
      checkAppleOneEntryPerStart(entries);
      return WritePlan(
          Store.apple,
          [
            PlannedWrite(
                product.kind == ProductKind.app
                    ? AscClient.appScheduleRequest(product.id, base, entries)
                    : (datedIso3.isEmpty && offList.isEmpty)
                        ? AscClient.iapPricesRequest(product.id, base, byIso3)
                        : AscClient.scheduleRequest(product.id, base, entries),
                toWrite)
          ],
          allSkipped,
          keptDated: kept);
    }
    // Suscripciones: un cambio por territorio.
    return WritePlan(
        Store.apple,
        [
          for (final r in withPoint)
            PlannedWrite(
                AscClient.subscriptionPriceRequest(
                    product.id, r.iso3, r.proposedApplePointId!,
                    preserveCurrentPrice: local.preserveCurrentSubscribers),
                [r])
        ],
        skipped,
        pause: const Duration(milliseconds: 250));
  }
}
