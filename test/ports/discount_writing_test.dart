import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Puertos de la escritura de descuentos: el dominio arma el calendario o la
// oferta y pide la petición a quien le dan. No conoce a los clientes.

class _Apple implements AppleDiscountRequests {
  final calls = <(String, String, int)>[];

  @override
  WriteRequest schedule(
      String iapId, String baseIso3, List<AppleScheduleEntry> entries) {
    calls.add((iapId, baseIso3, entries.length));
    return const WriteRequest('POST', 'https://tienda.test/calendario', {});
  }
}

const _iap = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'coins',
    name: 'Monedas',
    state: 'APPROVED');

AppleScheduleEntry _e(String iso3, String point, String? start, String? end) =>
    AppleScheduleEntry(
        iso3: iso3,
        pointId: point,
        manual: true,
        price: 0,
        startDate: start,
        endDate: end);

void main() {
  final record = AppleDiscountRecord(
      iapId: 'iap1',
      startDate: '2027-01-10',
      endDate: '2027-01-20',
      percent: 30,
      discountedPointByIso3: const {'USA': 'p-low'},
      normalPointByIso3: const {'USA': 'p-normal'},
      createdAt: DateTime.utc(2026, 12, 1));
  final data = ProductPricingData(
      current: const {},
      currencies: const {},
      storeFx: const {},
      appleBaseTerritory: 'USA',
      appleSchedule: [
        _e('USA', 'p-normal', null, '2027-01-10'),
        _e('USA', 'p-low', '2027-01-10', '2027-01-20'),
        _e('USA', 'p-normal', '2027-01-20', null),
      ]);

  test('retirar un descuento de App Store usa las peticiones que le dan', () {
    final apple = _Apple();
    final plan = planAppleDiscountRemove(
        product: _iap, data: data, record: record, requests: apple);
    expect(apple.calls, [('iap1', 'USA', 1)]);
    expect(plan.writes.single.request.url, 'https://tienda.test/calendario');
  });

  test('comprobar si se puede retirar no construye ninguna petición', () {
    checkAppleDiscountRemovable(product: _iap, data: data, record: record);
    final other = AppleDiscountRecord(
        iapId: 'otro',
        startDate: record.startDate,
        endDate: record.endDate,
        percent: 30,
        discountedPointByIso3: record.discountedPointByIso3,
        normalPointByIso3: record.normalPointByIso3,
        createdAt: record.createdAt);
    expect(
        () => checkAppleDiscountRemovable(
            product: _iap, data: data, record: other),
        throwsA(isA<CoreStateError>()));
  });

  test('las peticiones de las tiendas son las de sus clientes', () {
    final entries = [_e('USA', 'p-normal', null, null)];
    final viaPort = kDiscountRequests.apple.schedule('iap1', 'USA', entries);
    final direct = AscClient.scheduleRequest('iap1', 'USA', entries);
    expect(viaPort.toText(), direct.toText());

    final day = DateTime.utc(2027, 1, 10);
    expect(kDiscountRequests.google.offerId(day, 30, existingIds: const []),
        PlayClient.discountOfferId(day, 30, existingIds: const []));
    final a = kDiscountRequests.google.deactivateOffer(
        pkg: 'com.x', productId: 'p', purchaseOptionId: 'o', offerId: 'sd-1');
    final b = PlayClient.deactivateRequest(
        pkg: 'com.x', productId: 'p', purchaseOptionId: 'o', offerId: 'sd-1');
    expect(a.toText(), b.toText());
  });
}
