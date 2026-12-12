import '../core/core_text.dart';
import '../core/countries.dart';
import '../core/pricing_engine.dart';
import '../core/local_data.dart';
import '../core/write_progress.dart';
import '../core/models.dart';
import '../ports/price_writing.dart';

/// Calcula la tabla de precios propuestos para un producto.
List<PriceRow> computeRows({
  required StoreProduct product,
  required ProductPricingData data,
  required PricingSettings settings,
  required LocalData local,
  required double baseUsd,
}) {
  final rows = <PriceRow>[];
  // La tabla de la app (o la de Ajustes), siempre en su última versión.
  final rates = local.ratesFor(settings.rateTableId);
  for (final c in kCountries) {
    final cur = data.currencies[c.iso2];
    if (cur == null) continue;
    if (product.store == Store.apple &&
        !(data.applePoints.containsKey(c.iso3))) {
      continue;
    }

    final plr = rates.plrFor(c);
    final f = PricingEngine.factor(settings, plr, isBase: c.iso2 == 'US');
    double? fx;
    if (local.useStoreFx) fx = data.storeFx[c.iso2];
    fx ??= rates.fxFor(cur);
    if (cur == 'USD') fx ??= 1;

    LocalPrice? proposed;
    String? pointId;
    double? usd;
    if (fx != null && fx > 0) {
      final target = baseUsd * f * fx;
      if (product.store == Store.apple) {
        final pts = data.applePoints[c.iso3]!;
        final best =
            PricingEngine.nearestPoint(target, pts.map((p) => p.customerPrice));
        if (best != null) {
          final pt = pts.firstWhere((p) => p.customerPrice == best);
          pointId = pt.id;
          final dec = (best == best.roundToDouble() && best >= 100) ? 0 : 2;
          proposed = LocalPrice(best, cur, dec);
        }
      } else {
        proposed = PricingEngine.googlePrice(
          s: settings,
          targetLocal: target,
          currency: cur,
          fx: fx,
          isKorea: c.iso2 == 'KR',
        );
      }
      if (proposed != null) usd = proposed.amount / fx;
    }

    rows.add(PriceRow(
      iso2: c.iso2,
      iso3: c.iso3,
      country: c.name,
      region: c.region,
      plr: plr,
      factor: f,
      current: data.current[c.iso2],
      proposed: proposed,
      proposedApplePointId: pointId,
      proposedUsd: usd,
    ));
  }
  return rows;
}

/// Una petición del plan y las filas que cambia.
class PlannedWrite {
  final WriteRequest request;
  final List<PriceRow> rows;
  const PlannedWrite(this.request, this.rows);
}

/// Lo que haría «Aplicar»: las peticiones exactas, en orden, y las filas
/// seleccionadas que no se enviarán (con el motivo).
class WritePlan {
  final Store store;
  final List<PlannedWrite> writes;
  final List<(PriceRow, CoreText)> skipped;

  /// Apple IAP: ISO3 (ordenados) de los territorios cuyos precios con fecha se
  /// reenvían sin cambios.
  final List<String> keptDated;

  /// Pausa entre peticiones (suscripciones de Apple: una por territorio).
  final Duration pause;
  const WritePlan(this.store, this.writes, this.skipped,
      {this.pause = Duration.zero, this.keptDated = const []});

  /// Texto para mostrar o copiar: cada petición separada por una línea en
  /// blanco. En español salvo que se pasen [text] (los mensajes) y [country]
  /// (el nombre de cada fila) en otro idioma.
  String toText(
      {String Function(CoreText)? text, String Function(PriceRow)? country}) {
    final t = text ?? (CoreText m) => m.es;
    final name = country ?? (PriceRow r) => r.country;
    return [
      for (final w in writes) w.request.toText(),
      if (keptDated.isNotEmpty)
        t(CoreText(CoreCode.planKeptDated, [keptDated])),
      if (skipped.isNotEmpty)
        '${t(const CoreText(CoreCode.planNotSent))}\n'
            '${skipped.map((s) => '- ${name(s.$1)}: ${t(s.$2)}').join('\n')}',
    ].join('\n\n');
  }
}

/// Dos entradas del mismo territorio con el mismo inicio se solapan: Apple
/// rechazaría el calendario o se quedaría con una al azar.
void _checkOneEntryPerStart(List<AppleScheduleEntry> entries) {
  final seen = <String>{};
  for (final e in entries) {
    if (!seen.add('${e.iso3}|${e.startDate}')) {
      throw CoreStateError(
          CoreText(CoreCode.duplicateScheduleStart, [e.iso3, e.startDate]));
    }
  }
}

/// Motivo por el que [p] no se puede editar (app gratuita o sin precio).
String notEditableReason(StoreProduct p) => notEditableText(p).es;

/// [notEditableReason] para traducir.
CoreText notEditableText(StoreProduct p) =>
    CoreText(p.state == StoreProduct.appFree
        ? CoreCode.appIsFree
        : CoreCode.appHasNoPrice);

/// Mismo guard para quien arma un calendario fuera de [planChanges].
void checkAppleOneEntryPerStart(List<AppleScheduleEntry> entries) =>
    _checkOneEntryPerStart(entries);

/// Construye el plan de escritura sin enviar nada. Lo usan Simular y Aplicar,
/// así que lo que se muestra es exactamente lo que se envía.
/// Lanza [StateError] si falta algo para poder aplicar.
WritePlan planChanges({
  required StoreProduct product,
  required ProductPricingData data,
  required List<PriceRow> selected,
  required LinkedApp app,
  required LocalData local,
  required PricePlanners planners,
}) {
  // Una app gratuita o sin precio no se edita, venga de donde venga.
  if (!product.editable) throw CoreStateError(notEditableText(product));
  return planners.of(product.store).plan(
      product: product, data: data, selected: selected, app: app, local: local);
}

/// Lanza [StateError] si falta el cliente de la tienda del producto. Lo usan
/// Simular y Aplicar, para que los dos fallen igual.
void checkStoreClient(StoreProduct product,
    {required bool hasAsc, required bool hasPlay}) {
  if (product.store == Store.apple && !hasAsc) {
    throw CoreStateError(const CoreText(CoreCode.missingAscKey));
  }
  if (product.store == Store.google && !hasPlay) {
    throw CoreStateError(const CoreText(CoreCode.missingPlayAccount));
  }
}

/// Resultado de aplicar cambios.
class ApplyResult {
  final int ok;
  final int failed;
  final List<Map<String, dynamic>> details;
  final String? fatal;

  /// El error que dio [fatal], para traducirlo.
  final Object? fatalError;
  const ApplyResult(this.ok, this.failed, this.details,
      {this.fatal, this.fatalError});
}

/// Una línea del registro de Aplicar. `'$line'` es el texto en español.
typedef ProgressFn = void Function(CoreText line);

/// Aplica los cambios seleccionados: envía, en orden, las peticiones de
/// [planChanges] (las mismas que muestra Simular).
Future<ApplyResult> applyChanges({
  required StoreProduct product,
  required ProductPricingData data,
  required List<PriceRow> selected,
  required LinkedApp app,
  required LocalData local,
  required PricePlanners planners,
  PriceSender? asc,
  PriceSender? play,
  required ProgressFn progress,
  WriteProgressFn? onProgress,
}) async {
  final details = <Map<String, dynamic>>[];
  Map<String, dynamic> d(PriceRow r, bool ok, [String? err]) => {
        'iso2': r.iso2,
        'from': r.current?.amount,
        'to': r.proposed?.amount,
        'currency': r.proposed?.currency,
        'ok': ok,
        if (err != null) 'error': err,
      };

  try {
    checkStoreClient(product, hasAsc: asc != null, hasPlay: play != null);
    final plan = planChanges(
        product: product,
        data: data,
        selected: selected,
        app: app,
        local: local,
        planners: planners);
    final sender = product.store == Store.apple ? asc! : play!;
    Future<void> send(WriteRequest w) =>
        sender.sendPrice(w, product: product, reviewed: data);

    var ok = 0, ko = 0;
    Object? lastError;
    // Avance real: una unidad por país, un lote por petición.
    final meter = WriteProgressMeter(
        plan.writes.fold(0, (n, w) => n + w.rows.length), onProgress);
    progress(CoreText(
        CoreCode.progressSending, [plan.writes.length, product.store]));
    for (var i = 0; i < plan.writes.length; i++) {
      final w = plan.writes[i];
      meter.at(
          store: product.store,
          target: w.rows.length == 1 ? w.rows.single.iso2 : null,
          batch: i + 1,
          batches: plan.writes.length);
      if (i > 0 && plan.pause > Duration.zero) await Future.delayed(plan.pause);
      try {
        await send(w.request);
        for (final r in w.rows) {
          ok++;
          details.add(d(r, true));
        }
        progress(w.rows.length == 1
            ? CoreText(CoreCode.progressSentOne,
                [w.rows.single.iso2, w.rows.single.country])
            : CoreText(CoreCode.progressSentMany, [w.rows.length]));
      } catch (e) {
        lastError = e;
        for (final r in w.rows) {
          ko++;
          details.add(d(r, false, '$e'));
        }
        progress(w.rows.length == 1
            ? CoreText(CoreCode.progressFailedOne,
                [w.rows.single.iso2, w.rows.single.country, e])
            : CoreText(CoreCode.progressFailedMany, [w.rows.length, e]));
      }
      meter.advance(w.rows.length);
    }
    meter.finish();
    for (final (r, why) in plan.skipped) {
      ko++;
      details.add(d(r, false, why.es));
    }
    progress(CoreText(CoreCode.progressDone, [ok, ko]));
    final fatal = ok == 0 ? lastError : null;
    return ApplyResult(ok, ko, details,
        fatal: fatal == null ? null : '$fatal', fatalError: fatal);
  } catch (e) {
    progress(CoreText(CoreCode.progressError, [e]));
    return ApplyResult(0, selected.length, details, fatal: '$e', fatalError: e);
  }
}
