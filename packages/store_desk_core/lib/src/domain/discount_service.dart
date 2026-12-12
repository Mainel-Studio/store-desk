import '../core/google_offers.dart';
import '../core/core_text.dart';
import '../core/countries.dart';
import '../core/discount_engine.dart';
import '../ports/discount_writing.dart';
import 'apple_discount_plan.dart';
import '../core/models.dart';
import 'pricing_service.dart';

enum DiscountStatus { scheduled, active, ended, draft }

enum DiscountSource { storeDesk, console }

class Discount {
  final Store store;
  final DiscountStatus status;
  final DiscountSource source;
  final String startLabel;
  final String? endLabel;
  final int? percent;
  final bool removable;

  /// Por qué no se puede retirar, para traducir.
  final CoreText? notRemovable;

  /// [notRemovable] en español.
  String? get notRemovableReason => notRemovable?.es;
  final AppleDiscountRecord? appleRecord;
  final GoogleOffer? googleOffer;

  /// Apple: el registro local ya no tiene respaldo en la tienda.
  final bool stale;
  const Discount({
    required this.store,
    required this.status,
    required this.source,
    required this.startLabel,
    this.endLabel,
    this.percent,
    required this.removable,
    this.notRemovable,
    this.appleRecord,
    this.googleOffer,
    this.stale = false,
  });
}

class DiscountDraftException implements Exception {
  final List<DraftError> errors;
  const DiscountDraftException(this.errors);
  @override
  String toString() => 'DiscountDraftException($errors)';
}

class DiscountCreatePlan {
  final Map<Store, WritePlan> plans;
  final AppleDiscountRecord? appleRecord;
  final String? googleOfferId;
  final Map<Store, List<DiscountRow>> rows;
  const DiscountCreatePlan(
      {required this.plans,
      this.appleRecord,
      this.googleOfferId,
      required this.rows});
}

const _consoleReason = CoreText(CoreCode.discountConsoleCreated);
const _scheduledChangeReason = CoreText(CoreCode.discountScheduledChange);
const _unknownDay = '—';

String _ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Día anterior a una fecha `AAAA-MM-DD` (el fin exclusivo pasa a último día).
String _dayBefore(String ymd) {
  final d = DateTime.parse('${ymd}T00:00:00Z');
  return _ymd(d.subtract(const Duration(days: 1)));
}

/// Fecha del Pacífico de un instante UTC en formato `AAAA-MM-DD`.
String _pacificDay(DateTime instant) =>
    _ymd(DiscountEngine.todayInDiscountZone(instant));

DiscountStatus _appleStatus(String today, String start, String end) {
  if (today.compareTo(end) >= 0) return DiscountStatus.ended;
  if (today.compareTo(start) < 0) return DiscountStatus.scheduled;
  return DiscountStatus.active;
}

bool _explained(AppleScheduleEntry e, List<AppleDiscountRecord> records) {
  for (final r in records) {
    final isDiscount = r.discountedPointByIso3[e.iso3] == e.pointId &&
        e.endDate == r.endDate &&
        (e.startDate == r.startDate || e.startDate == null);
    final normal = r.normalPointByIso3[e.iso3];
    final before =
        normal != null && normal == e.pointId && e.endDate == r.startDate;
    final after = normal != null &&
        normal == e.pointId &&
        e.startDate == r.endDate &&
        e.endDate == null;
    if (isDiscount || before || after) return true;
  }
  return false;
}

/// ¿Conserva la tienda alguna entrada rebajada del registro?
bool _backed(AppleDiscountRecord r, List<AppleScheduleEntry> schedule) =>
    schedule.any((e) =>
        e.manual &&
        r.discountedPointByIso3[e.iso3] == e.pointId &&
        e.endDate == r.endDate &&
        (e.startDate == r.startDate || e.startDate == null));

const _staleReason = CoreText(CoreCode.discountStale);

List<Discount> _readApple(ProductPricingData data,
    List<AppleDiscountRecord> mine, String today, StoreProduct product) {
  final out = <Discount>[];
  for (final r in mine) {
    var status = _appleStatus(today, r.startDate, r.endDate);
    // La tienda manda: un registro sin ninguna de sus entradas ya no es un
    // descuento vigente (un descuento terminado no la tiene, y es normal).
    final stale =
        status != DiscountStatus.ended && !_backed(r, data.appleSchedule);
    if (stale) status = DiscountStatus.ended;
    final ended = status == DiscountStatus.ended;
    CoreText? reason = stale
        ? _staleReason
        : (ended ? const CoreText(CoreCode.discountEnded) : null);
    if (reason == null) {
      // Simulacro: solo es retirable si el plan de retirada se puede construir.
      try {
        checkAppleDiscountRemovable(product: product, data: data, record: r);
      } on CoreStateError catch (e) {
        reason = e.text;
      } on StateError catch (e) {
        reason = CoreText.raw(e.message.toString());
      }
    }
    out.add(Discount(
      store: Store.apple,
      status: status,
      source: DiscountSource.storeDesk,
      startLabel: r.startDate,
      endLabel: _dayBefore(r.endDate),
      percent: r.percent,
      removable: reason == null,
      notRemovable: reason,
      appleRecord: r,
      stale: stale,
    ));
  }
  final manual = [
    for (final e in data.appleSchedule)
      if (e.manual) e
  ];
  final foreign = [
    for (final e in manual)
      if (e.dated && !_explained(e, mine)) e
  ];
  List<AppleScheduleEntry> sameTerritory(AppleScheduleEntry e) => [
        for (final f in manual)
          if (f.iso3 == e.iso3 && !identical(f, e)) f
      ];
  // Precio normal de antes de un descuento: {null->S} con otra entrada de
  // este territorio (también las de Store Desk) que empieza en S y acaba.
  bool isBefore(AppleScheduleEntry e) =>
      e.startDate == null &&
      e.endDate != null &&
      sameTerritory(e)
          .any((f) => f.startDate == e.endDate && f.endDate != null);
  // Entradas del descuento: las que tienen fin y no son el normal de antes.
  bool isDiscountEntry(AppleScheduleEntry e) =>
      e.endDate != null && !isBefore(e);
  // Precio normal de después: {E->null} justo cuando acaba un descuento.
  bool isAfter(AppleScheduleEntry e) =>
      e.endDate == null &&
      e.startDate != null &&
      sameTerritory(e)
          .any((f) => f.endDate == e.startDate && isDiscountEntry(f));
  final discountEntries = [
    for (final e in foreign)
      if (isDiscountEntry(e)) e
  ];
  final leftovers = [
    for (final e in foreign)
      if (!isDiscountEntry(e) && !isBefore(e) && !isAfter(e)) e
  ];
  if (discountEntries.isNotEmpty) {
    final starts = [
      for (final e in discountEntries)
        if (e.startDate != null) e.startDate!
    ]..sort();
    final ends = [for (final e in discountEntries) e.endDate!]..sort();
    final anyOpen = discountEntries.any((e) => e.startDate == null);
    final started = anyOpen || starts.first.compareTo(today) <= 0;
    out.add(Discount(
      store: Store.apple,
      status: started ? DiscountStatus.active : DiscountStatus.scheduled,
      source: DiscountSource.console,
      startLabel: anyOpen || starts.isEmpty ? _unknownDay : starts.first,
      endLabel: _dayBefore(ends.last),
      removable: false,
      notRemovable: _consoleReason,
    ));
  }
  if (leftovers.isNotEmpty) {
    final starts = [
      for (final e in leftovers)
        if (e.startDate != null) e.startDate!
    ]..sort();
    out.add(Discount(
      store: Store.apple,
      status: DiscountStatus.scheduled,
      source: DiscountSource.console,
      startLabel: starts.isEmpty ? _unknownDay : starts.first,
      removable: false,
      notRemovable: _scheduledChangeReason,
    ));
  }
  out.addAll(_expiredConsolePrices(data.appleExpiredSchedule, manual, mine));
  return out;
}

int? _sharedPercent(GoogleOffer o) {
  if (o.relativeByRegion.isEmpty) return null;
  final first = o.relativeByRegion.values.first;
  if (o.relativeByRegion.values.any((v) => (v - first).abs() > 1e-9)) {
    return null;
  }
  return (first * 100).round();
}

Iterable<Discount> _expiredConsolePrices(
  List<AppleScheduleEntry> expired,
  List<AppleScheduleEntry> manual,
  List<AppleDiscountRecord> mine,
) sync* {
  // Apple devuelve periodos de precio, sin etiquetar los descuentos de
  // consola. Para un periodo vencido solo afirmamos que fue un descuento si
  // bajó el precio y después se restauró el punto anterior.
  final timeline = <String, List<AppleScheduleEntry>>{};
  for (final e in [...expired, ...manual]) {
    (timeline[e.iso3] ??= []).add(e);
  }
  final restored = <AppleScheduleEntry>{};
  final priorNormal = <AppleScheduleEntry>{};
  for (final e in expired) {
    if (e.startDate == null) continue;
    final same = timeline[e.iso3]!;
    for (final prior in same) {
      if (prior.endDate != e.startDate ||
          prior.price <= e.price ||
          e.price <= 0) {
        continue;
      }
      if (same.any((next) =>
          (next.originalStartDate ?? next.startDate) == e.endDate &&
          next.pointId == prior.pointId)) {
        restored.add(e);
        priorNormal.add(prior);
      }
    }
  }
  final periods = <(String?, String), bool>{};
  for (final e in expired) {
    final end = e.endDate;
    if (end == null || priorNormal.contains(e) || _explained(e, mine)) continue;
    final period = (e.startDate, end);
    periods[period] = (periods[period] ?? false) || restored.contains(e);
  }
  for (final MapEntry(key: (start, end), value: isDiscount)
      in periods.entries) {
    yield Discount(
      store: Store.apple,
      status: DiscountStatus.ended,
      source: DiscountSource.console,
      startLabel: start ?? _unknownDay,
      endLabel: _dayBefore(end),
      removable: false,
      notRemovable: CoreText(
          isDiscount ? CoreCode.discountEnded : CoreCode.pricePeriodEnded),
    );
  }
}

Discount _readGoogleOffer(GoogleOffer o, DateTime nowUtc) {
  final start = o.startTime == null ? null : DateTime.tryParse(o.startTime!);
  final end = o.endTime == null ? null : DateTime.tryParse(o.endTime!);
  final DiscountStatus status;
  switch (o.state) {
    case 'DRAFT':
      status = DiscountStatus.draft;
    case 'INACTIVE' || 'CANCELLED':
      status = DiscountStatus.ended;
    default:
      // ACTIVE y cualquier estado desconocido (que por prudencia bloquea).
      if (start != null && start.isAfter(nowUtc)) {
        status = DiscountStatus.scheduled;
      } else if (end != null && !end.isAfter(nowUtc)) {
        status = DiscountStatus.ended;
      } else {
        status = DiscountStatus.active;
      }
  }
  final ended = status == DiscountStatus.ended;
  return Discount(
    store: Store.google,
    status: status,
    source: o.offerId.startsWith('sd-')
        ? DiscountSource.storeDesk
        : DiscountSource.console,
    startLabel: start == null ? _unknownDay : _pacificDay(start),
    // Fin exclusivo: el último día incluido es el del instante anterior.
    endLabel: end == null
        ? null
        : _pacificDay(end.subtract(const Duration(seconds: 1))),
    percent: _sharedPercent(o),
    removable: !ended,
    notRemovable: ended ? const CoreText(CoreCode.offerEnded) : null,
    googleOffer: o,
  );
}

/// Descuentos del producto en su tienda (CA-5). Los que creó Store Desk llevan
/// su registro u oferta; los de la consola solo se muestran.
List<Discount> readDiscounts({
  required StoreProduct product,
  required ProductPricingData data,
  required List<AppleDiscountRecord> records,
  required List<GoogleOffer> offers,
  required DateTime nowUtc,
}) {
  if (product.store == Store.apple) {
    final mine = [
      for (final r in records)
        if (r.iapId == product.id) r
    ];
    return _readApple(data, mine, _pacificDay(nowUtc), product);
  }
  return [
    for (final o in offers)
      if (o.isDiscount) _readGoogleOffer(o, nowUtc)
  ];
}

/// CA-2b: Apple no admite un segundo precio con fecha y Google una segunda
/// oferta vigente. Un borrador de Google no bloquea.
bool hasBlockingDiscount(List<Discount> ds) =>
    ds.any((d) => d.store == Store.apple
        ? d.status != DiscountStatus.ended
        : d.status == DiscountStatus.scheduled ||
            d.status == DiscountStatus.active);

/// CA-8: motivo por el que el producto no admite descuentos, o null.
String? unsupportedReason(StoreProduct p) => unsupportedText(p)?.es;

/// [unsupportedReason] para traducir.
CoreText? unsupportedText(StoreProduct p) {
  if (p.kind == ProductKind.app) {
    return const CoreText(CoreCode.discountAppUnsupported);
  }
  if (p.kind == ProductKind.subscription) {
    return const CoreText(CoreCode.discountSubscriptionUnsupported);
  }
  if (p.store == Store.google && p.googleSource == 'legacy') {
    return const CoreText(CoreCode.discountLegacyUnsupported);
  }
  return null;
}

/// Precios normales por país, base de las filas del descuento. En Apple un
/// territorio con fecha no entra: su precio actual puede ser ya el rebajado.
List<DiscountNormal> discountNormals(StoreProduct p, ProductPricingData data) {
  final dated = {
    for (final e in data.appleSchedule)
      if (e.manual && e.dated) e.iso3
  };
  final out = <DiscountNormal>[];
  for (final c in kCountries) {
    final cur = data.current[c.iso2];
    if (cur == null) continue;
    if (p.store == Store.apple && dated.contains(c.iso3)) continue;
    out.add(DiscountNormal(
      iso2: c.iso2,
      iso3: c.iso3,
      amount: cur.amount,
      currency: cur.currency,
      applePoints: p.store == Store.apple
          ? [
              for (final pt in data.applePoints[c.iso3] ?? const [])
                DiscountPoint(pt.id, pt.customerPrice)
            ]
          : const [],
    ));
  }
  return out;
}

/// Plan para crear un descuento en la tienda del producto. No envía nada:
/// Simular y Aplicar usan el mismo [WritePlan].
DiscountCreatePlan buildCreate({
  required StoreProduct product,
  required ProductPricingData data,
  required DiscountDraft draft,
  required List<Discount> existing,
  required List<GoogleOffer> offers,
  required String regionsVersion,
  required DateTime nowUtc,
  required DiscountRequests requests,
  String? googlePackage,
}) {
  final unsupported = unsupportedText(product);
  if (unsupported != null) throw CoreStateError(unsupported);
  final errors = DiscountEngine.validate(
    draft,
    today: DiscountEngine.todayInDiscountZone(nowUtc),
    hasExistingDiscount: hasBlockingDiscount(existing),
    requireFutureStart: product.store == Store.apple,
  );
  if (errors.isNotEmpty) throw DiscountDraftException(errors);

  final normals = discountNormals(product, data);
  final dates = DiscountEngine.storeDates(draft);

  if (product.store == Store.apple) {
    final rows = DiscountEngine.rowsApple(normals, draft.percent);
    if (rows.isEmpty) {
      throw CoreStateError(const CoreText(CoreCode.discountNoCountries));
    }
    final r = planAppleDiscountCreate(
      product: product,
      data: data,
      rows: rows,
      appleStart: dates.appleStart,
      appleEnd: dates.appleEnd,
      percent: draft.percent,
      createdAt: nowUtc,
      requests: requests.apple,
    );
    return DiscountCreatePlan(
        plans: {Store.apple: r.plan},
        appleRecord: r.record,
        rows: {Store.apple: rows});
  }

  final rows = DiscountEngine.rowsGoogle(normals, draft.percent);
  if (rows.isEmpty) {
    throw CoreStateError(const CoreText(CoreCode.discountNoCountries));
  }
  final pkg = googlePackage;
  if (pkg == null || pkg.isEmpty) {
    throw CoreStateError(const CoreText(CoreCode.missingGooglePackage));
  }
  final option = product.googleSubId;
  if (option == null) {
    throw CoreStateError(const CoreText(CoreCode.noGooglePurchaseOption));
  }
  final ids = [for (final o in offers) o.offerId];
  final offerId = requests.google.offerId(
      DateTime.utc(
          draft.startDay.year, draft.startDay.month, draft.startDay.day),
      draft.percent,
      existingIds: ids);
  final regions = [
    for (final r in rows)
      if (r.atMinimum)
        GoogleOfferRegion(r.iso2,
            absoluteDiscount: _round(
                r.normal.amount - r.discounted.amount, r.normal.decimals),
            currency: r.normal.currency)
      else
        GoogleOfferRegion(r.iso2, relativeDiscount: draft.percent / 100)
  ];
  final plan = WritePlan(Store.google, [
    PlannedWrite(
        requests.google.upsertOffer(
          pkg: pkg,
          productId: product.id,
          purchaseOptionId: option,
          offerId: offerId,
          startTime: dates.googleStart,
          endTime: dates.googleEnd,
          regions: regions,
          regionsVersion: regionsVersion,
          existingIds: ids,
        ),
        const []),
    PlannedWrite(
        requests.google.activateOffer(
            pkg: pkg,
            productId: product.id,
            purchaseOptionId: option,
            offerId: offerId),
        const []),
  ], const []);
  return DiscountCreatePlan(
      plans: {Store.google: plan},
      googleOfferId: offerId,
      rows: {Store.google: rows});
}

double _round(double v, int decimals) {
  var scale = 1;
  for (var i = 0; i < decimals; i++) {
    scale *= 10;
  }
  return (v * scale).round() / scale;
}

/// Plan para retirar un descuento. Apple solo retira los que creó Store Desk;
/// Google desactiva cualquier oferta (la acción es explícita).
WritePlan buildRemove({
  required StoreProduct product,
  required ProductPricingData data,
  required Discount discount,
  required DiscountRequests requests,
  String? googlePackage,
}) {
  if (discount.store == Store.apple) {
    final record = discount.appleRecord;
    if (record == null) {
      throw CoreStateError(discount.notRemovable ?? _consoleReason);
    }
    return planAppleDiscountRemove(
        product: product, data: data, record: record, requests: requests.apple);
  }
  final offer = discount.googleOffer;
  if (offer == null) {
    throw CoreStateError(const CoreText(CoreCode.missingGoogleOffer));
  }
  final pkg = googlePackage;
  if (pkg == null || pkg.isEmpty) {
    throw CoreStateError(const CoreText(CoreCode.missingGooglePackage));
  }
  return WritePlan(Store.google, [
    PlannedWrite(
        requests.google.deactivateOffer(
            pkg: pkg,
            productId: offer.productId,
            purchaseOptionId: offer.purchaseOptionId,
            offerId: offer.offerId),
        const [])
  ], const []);
}
