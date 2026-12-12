import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// T007 (CA-3, CA-6, CA-2b): crear y retirar un precio temporal en Apple.
// Un temporal de S a E (E exclusivo) es una entrada manual {S->E} con el punto
// rebajado; antes y después el territorio vuelve a su precio normal: manual
// sin fechas si tenía precio manual, automático (sin entrada) si no.

const _iap = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'soundbank.buzz',
    name: 'Buzz',
    state: 'APPROVED');
const _manualPath = '/v1/inAppPurchasePriceSchedules/iap1/manualPrices';
const _autoPath = '/v1/inAppPurchasePriceSchedules/iap1/automaticPrices';
const _s = '2026-12-01';
const _e = '2026-12-09';
const _alreadyDated =
    'El producto ya tiene un precio con fecha; retíralo antes de crear otro descuento.';
const _usaNormal = 'demo-point-USA-normal';

AppleScheduleEntry entry(String iso3, String point, String? s, String? e,
        {bool manual = true}) =>
    AppleScheduleEntry(
        iso3: iso3,
        pointId: point,
        startDate: s,
        endDate: e,
        manual: manual,
        price: 0);

/// Producto sin fechas: USA, ESP, FRA y RUS (fuera de la lista) con precio
/// manual; JPN automático.
final List<AppleScheduleEntry> _plain = [
  entry('USA', 'p-usa-1.99', null, null),
  entry('ESP', 'p-esp-4.99', null, null),
  entry('FRA', 'p-fra-4.99', null, null),
  entry('JPN', 'p-jpn-1000', null, null, manual: false),
  entry('RUS', 'p-rus-1', null, null),
];

ProductPricingData dataFrom(List<AppleScheduleEntry> schedule) {
  final current = <String, CurrentPrice>{};
  for (final e in schedule) {
    final c = countryByIso3(e.iso3);
    if (c == null) continue;
    final manualUndated = e.manual && !e.dated;
    current[c.iso2] = CurrentPrice(1, 'USD',
        applePointId: e.pointId,
        appleManualPointId: manualUndated ? e.pointId : null);
  }
  return ProductPricingData(
      current: current,
      currencies: const {},
      storeFx: const {},
      appleBaseTerritory: 'USA',
      appleSchedule: schedule);
}

DiscountRow drow(String iso3, String? point) {
  final c = countryByIso3(iso3)!;
  return DiscountRow(
      iso2: c.iso2,
      iso3: iso3,
      normal: const LocalPrice(1.99, 'USD', 2),
      discounted: const LocalPrice(1.39, 'USD', 2),
      applePointId: point,
      realPercent: 30,
      flagged: false,
      atMinimum: false);
}

List<DiscountRow> allRows() => [
      drow('USA', 'p-usa-1.39'),
      drow('ESP', 'p-esp-3.49'),
      drow('JPN', 'p-jpn-800'),
    ];

final _created = DateTime.utc(2026, 11, 29, 12);

({WritePlan plan, AppleDiscountRecord record}) createBoth(
        ProductPricingData d, List<DiscountRow> rows) =>
    planAppleDiscountCreate(
        requests: kDiscountRequests.apple,
        product: _iap,
        data: d,
        rows: rows,
        appleStart: _s,
        appleEnd: _e,
        percent: 30,
        createdAt: _created);

WritePlan create(ProductPricingData d, List<DiscountRow> rows) =>
    createBoth(d, rows).plan;

final _rec = AppleDiscountRecord(
    iapId: 'iap1',
    startDate: _s,
    endDate: _e,
    percent: 30,
    discountedPointByIso3: const {
      'USA': 'p-usa-1.39',
      'ESP': 'p-esp-3.49',
      'JPN': 'p-jpn-800',
    },
    normalPointByIso3: const {
      'USA': 'p-usa-1.99',
      'ESP': 'p-esp-4.99',
      'JPN': null,
    },
    createdAt: DateTime.utc(2026, 11, 29, 12));

/// El plan de retirada. De paso comprueba que [checkAppleDiscountRemovable]
/// (la comprobación sin petición que usa la lectura de descuentos) dice lo
/// mismo: pasa cuando hay plan y falla con el mismo motivo cuando no.
WritePlan remove(ProductPricingData d, [AppleDiscountRecord? r]) {
  Object? checkError;
  try {
    checkAppleDiscountRemovable(product: _iap, data: d, record: r ?? _rec);
  } catch (e) {
    checkError = e;
  }
  try {
    final plan = planAppleDiscountRemove(
        requests: kDiscountRequests.apple,
        product: _iap,
        data: d,
        record: r ?? _rec);
    expect(checkError, isNull, reason: 'hay plan: la comprobación pasa');
    return plan;
  } catch (e) {
    expect('$checkError', '$e', reason: 'el mismo motivo sin petición');
    rethrow;
  }
}

/// Lo que Store Desk deja en el calendario al crear sobre [_plain].
List<AppleScheduleEntry> madeFuture() => [
      entry('USA', 'p-usa-1.99', null, _s),
      entry('USA', 'p-usa-1.39', _s, _e),
      entry('USA', 'p-usa-1.99', _e, null),
      entry('ESP', 'p-esp-4.99', null, _s),
      entry('ESP', 'p-esp-3.49', _s, _e),
      entry('ESP', 'p-esp-4.99', _e, null),
      entry('FRA', 'p-fra-4.99', null, null),
      entry('JPN', 'p-jpn-800', _s, _e),
      entry('RUS', 'p-rus-1', null, null),
    ];

const _plainAfterRemove = [
  'p-esp-4.99|null|null',
  'p-fra-4.99|null|null',
  'p-rus-1|null|null',
  'p-usa-1.99|null|null',
];

/// "punto|startDate|endDate" de cada entrada que lleva el plan, ordenado.
List<String> sent(WritePlan p) => [
      for (final w in p.writes)
        for (final i in w.request.body['included'] as List)
          '${i['relationships']['inAppPurchasePricePoint']['data']['id']}'
              '|${i['attributes']['startDate']}|${i['attributes']['endDate']}'
    ]..sort();

/// Territorio de un punto de prueba `p-<iso3>-...`.
String terrOf(String point) => point.split('-')[1].toUpperCase();

/// Las entradas que Apple guardaría para lo que envía [p].
List<AppleScheduleEntry> stored(WritePlan p) => [
      for (final w in p.writes)
        for (final i in w.request.body['included'] as List)
          entry(
              terrOf(i['relationships']['inAppPurchasePricePoint']['data']['id']
                  as String),
              i['relationships']['inAppPurchasePricePoint']['data']['id']
                  as String,
              i['attributes']['startDate'] as String?,
              i['attributes']['endDate'] as String?)
    ];

/// Lo mismo, una vez empezado el descuento: Apple descarta lo ya terminado y
/// informa de lo ya empezado sin startDate.
List<AppleScheduleEntry> started(List<AppleScheduleEntry> es) => [
      for (final e in es)
        if (e.endDate != _s)
          entry(e.iso3, e.pointId, e.startDate == _s ? null : e.startDate,
              e.endDate)
    ];

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  Future<ProductPricingData> loadSynthetic() async {
    final s = FakeStore([
      Route(
          'GET', _manualPath, fixture('apple/schedule_temporary_manual.json')),
      Route(
          'GET', _autoPath, fixture('apple/schedule_temporary_automatic.json')),
    ]);
    final asc = AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
        httpClient: s.client);
    final r = await asc.readPrices(
        _iap, {for (final c in kCountries) c.iso3: 'USD'},
        nowUtc: DateTime.utc(2026, 11, 29, 12));
    final current = <String, CurrentPrice>{};
    r.current.forEach((iso3, cp) {
      final c = countryByIso3(iso3);
      if (c != null) current[c.iso2] = cp;
    });
    return ProductPricingData(
        current: current,
        currencies: const {},
        storeFx: const {},
        appleBaseTerritory: 'USA',
        appleSchedule: r.schedule);
  }

  group('crear', () {
    test('manual: normal-rebajado-normal; automático: solo el rebajado', () {
      final p = create(dataFrom(_plain), allRows());
      expect(p.store, Store.apple);
      expect(p.skipped, isEmpty);
      expect(p.writes, hasLength(1));
      expect(sent(p), [
        'p-esp-3.49|2026-12-01|2026-12-09',
        'p-esp-4.99|2026-12-09|null',
        'p-esp-4.99|null|2026-12-01',
        'p-fra-4.99|null|null',
        'p-jpn-800|2026-12-01|2026-12-09',
        'p-rus-1|null|null',
        'p-usa-1.39|2026-12-01|2026-12-09',
        'p-usa-1.99|2026-12-09|null',
        'p-usa-1.99|null|2026-12-01',
      ]);
      expect(p.writes.single.request.method, 'POST');
      expect(
          p.writes.single.request.body['data']['relationships']['baseTerritory']
              ['data']['id'],
          'USA');
    });

    test('el territorio base fuera de las filas conserva su precio manual', () {
      final p = create(dataFrom(_plain), [drow('ESP', 'p-esp-3.49')]);
      expect(sent(p), [
        'p-esp-3.49|2026-12-01|2026-12-09',
        'p-esp-4.99|2026-12-09|null',
        'p-esp-4.99|null|2026-12-01',
        'p-fra-4.99|null|null',
        'p-rus-1|null|null',
        'p-usa-1.99|null|null',
      ]);
    });

    test('sin precio manual del base fuera de las filas: error', () {
      final d = dataFrom([entry('ESP', 'p-esp-4.99', null, null)]);
      expect(() => create(d, [drow('ESP', 'p-esp-3.49')]), throwsStateError);
    });

    test('el base en las filas pero automático (sin normal): error', () {
      final d = dataFrom([
        entry('USA', 'p-usa-1.99', null, null, manual: false),
        entry('ESP', 'p-esp-4.99', null, null),
      ]);
      expect(() => create(d, allRows()), throwsStateError);
    });

    test('el producto ya tiene un precio con fecha: error', () async {
      final d = await loadSynthetic();
      expect(
          () => create(d, allRows()),
          throwsA(isA<StateError>()
              .having((e) => e.message, 'message', _alreadyDated)));
    });

    test('un cambio programado también cuenta como precio con fecha', () {
      final d =
          dataFrom([..._plain, entry('FRA', 'p-fra-2', '2027-03-01', null)]);
      expect(() => create(d, allRows()), throwsStateError);
    });

    test(
        'fechas inválidas, fin no posterior al inicio, filas vacías o sin punto',
        () {
      final d = dataFrom(_plain);
      WritePlan with_(String s, String e) => planAppleDiscountCreate(
              requests: kDiscountRequests.apple,
              product: _iap,
              data: d,
              rows: allRows(),
              appleStart: s,
              appleEnd: e,
              percent: 30,
              createdAt: _created)
          .plan;
      expect(() => with_('2026-12-09', '2026-12-09'), throwsStateError);
      expect(() => with_('2026-12-09', '2026-12-01'), throwsStateError);
      expect(() => with_('2026-1-01', '2026-12-09'), throwsStateError);
      expect(() => with_('2026-12-01', '09/12/2026'), throwsStateError);
      expect(() => create(d, const []), throwsStateError);
      expect(() => create(d, [drow('ESP', null)]), throwsStateError);
    });

    test('el cuerpo es igual al fixture aprobado', () {
      final p = create(dataFrom(_plain), allRows());
      final want = jsonDecode(fixture('apple/discount_create_expected.json'))
          as Map<String, dynamic>;
      expect(p.writes, hasLength(1));
      final r = p.writes.single.request;
      expect(r.method, want['method']);
      expect(r.url, want['url']);
      expect(jsonDecode(jsonEncode(r.body)), want['body']);
    });

    test('toText funciona', () {
      expect(create(dataFrom(_plain), allRows()).toText(),
          contains('inAppPurchasePriceSchedules'));
    });
  });

  group('retirar', () {
    test('un descuento futuro vuelve al calendario anterior', () {
      expect(sent(remove(dataFrom(madeFuture()))), _plainAfterRemove);
    });

    test('ida y vuelta con lo que crea el plan, antes y después de empezar',
        () {
      final both = createBoth(dataFrom(_plain), allRows());
      final made = stored(both.plan);
      final rec = both.record;
      for (final es in [made, started(made)]) {
        expect(sent(remove(dataFrom(es), rec)), _plainAfterRemove);
      }
    });

    test(
        'el descuento sintético activo: solo el USA normal, el resto automático',
        () async {
      final d = await loadSynthetic();
      final m = jsonDecode(fixture('apple/schedule_temporary_manual.json'))
          as Map<String, dynamic>;
      final points = <String, String>{};
      for (final x in m['data'] as List) {
        if (x['attributes']['startDate'] == null) {
          points[x['relationships']['territory']['data']['id'] as String] =
              x['relationships']['inAppPurchasePricePoint']['data']['id']
                  as String;
        }
      }
      expect(points, hasLength(175));
      final rec = AppleDiscountRecord(
          iapId: 'iap1',
          startDate: '2026-11-20',
          endDate: '2027-01-31',
          percent: 30,
          discountedPointByIso3: points,
          normalPointByIso3: {
            for (final k in points.keys) k: k == 'USA' ? _usaNormal : null
          },
          createdAt: DateTime.utc(2026, 11, 20));
      expect(sent(remove(d, rec)), ['$_usaNormal|null|null']);
    });

    test('la forma de un descuento futuro (fixture)', () async {
      final s = FakeStore([
        Route('GET', _manualPath,
            fixture('apple/schedule_future_temporary_manual.json')),
        Route('GET', _autoPath, '{"data":[],"included":[]}'),
      ]);
      final asc = AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: s.client);
      final r = await asc.readPrices(
          _iap, {for (final c in kCountries) c.iso3: 'USD'},
          nowUtc: DateTime.utc(2026, 11, 29, 12));
      final current = <String, CurrentPrice>{};
      r.current.forEach((iso3, cp) {
        final c = countryByIso3(iso3);
        if (c != null) current[c.iso2] = cp;
      });
      final d = ProductPricingData(
          current: current,
          currencies: const {},
          storeFx: const {},
          appleBaseTerritory: 'USA',
          appleSchedule: r.schedule);
      final rec = AppleDiscountRecord(
          iapId: 'iap1',
          startDate: _s,
          endDate: _e,
          percent: 50,
          discountedPointByIso3: const {'ESP': 'pp-esp-0.99'},
          normalPointByIso3: const {'ESP': 'pp-esp-1.99'},
          createdAt: DateTime.utc(2026, 11, 29));
      expect(sent(remove(d, rec)), [
        'pp-esp-1.99|null|null',
        'pp-fra-1.99|null|null',
        'pp-usa-1.99|null|null'
      ]);
    });

    test('un cambio programado de otro territorio se reenvía con sus fechas',
        () {
      for (final fra in [
        [entry('FRA', 'p-fra-2', '2027-03-01', null)],
        [
          entry('FRA', 'p-fra-4.99', null, '2027-03-01'),
          entry('FRA', 'p-fra-2', '2027-03-01', null)
        ],
      ]) {
        final es = [
          for (final e in madeFuture())
            if (e.iso3 != 'FRA') e,
          ...fra,
        ];
        expect(
            sent(remove(dataFrom(es))),
            [
              'p-esp-4.99|null|null',
              ...[
                for (final e in fra) '${e.pointId}|${e.startDate}|${e.endDate}'
              ],
              'p-rus-1|null|null',
              'p-usa-1.99|null|null',
            ]..sort());
      }
    });

    test('solo un cambio programado y un registro que no coincide: error', () {
      final d = dataFrom([
        entry('USA', 'p-usa-1.99', null, '2027-03-01'),
        entry('USA', 'p-usa-0.99', '2027-03-01', null),
      ]);
      expect(
          () => remove(d),
          throwsA(isA<StateError>().having((e) => e.message, 'message',
              'Este descuento ya no está en App Store Connect tal como lo creó Store Desk.')));
    });

    String changedMsg(String list) =>
        'No se puede retirar: estos territorios cambiaron fuera de Store Desk: '
        '$list. Retíralo desde App Store Connect.';

    void failsClosed(List<AppleScheduleEntry> es, String list,
        [AppleDiscountRecord? r]) {
      expect(
          () => remove(dataFrom(es), r),
          throwsA(isA<StateError>()
              .having((e) => e.message, 'message', changedMsg(list))));
    }

    List<AppleScheduleEntry> swap(List<AppleScheduleEntry> es,
            bool Function(AppleScheduleEntry) t, AppleScheduleEntry to) =>
        [for (final e in es) t(e) ? to : e];

    test('P1: el descuento de ESP cambió en la consola: no se envía nada', () {
      failsClosed(
          swap(madeFuture(), (e) => e.pointId == 'p-esp-3.49',
              entry('ESP', 'p-esp-9.99', _s, _e)),
          'ESP');
    });

    test('P2: el normal posterior de USA se editó antes de empezar', () {
      failsClosed(
          swap(madeFuture(), (e) => e.iso3 == 'USA' && e.startDate == _e,
              entry('USA', 'p-usa-2.99', _e, null)),
          'USA');
    });

    test('P4: lo mismo con el descuento ya empezado', () {
      failsClosed(
          started(swap(
              madeFuture(),
              (e) => e.iso3 == 'USA' && e.startDate == _e,
              entry('USA', 'p-usa-2.99', _e, null))),
          'USA');
    });

    test('el normal anterior distinto del registrado también falla', () {
      failsClosed(
          swap(madeFuture(), (e) => e.iso3 == 'USA' && e.endDate == _s,
              entry('USA', 'p-usa-2.99', null, _s)),
          'USA');
    });

    test(
        'P3: un cambio programado de la consola tras E en un territorio '
        'recordado', () {
      failsClosed([
        ...madeFuture(),
        entry('ESP', 'p-esp-2', '2027-03-01', null),
      ], 'ESP');
    });

    test('un territorio automático al que se añadió un precio manual', () {
      failsClosed(
          [...madeFuture(), entry('JPN', 'p-jpn-2', null, null)], 'JPN');
    });

    test('lista todos los territorios que cambiaron, ordenados', () {
      final es = swap(
          swap(madeFuture(), (e) => e.pointId == 'p-esp-3.49',
              entry('ESP', 'p-esp-9.99', _s, _e)),
          (e) => e.iso3 == 'USA' && e.startDate == _e,
          entry('USA', 'p-usa-2.99', _e, null));
      failsClosed(es, 'ESP, USA');
    });

    test('un registro de otro producto: error', () {
      final other = AppleDiscountRecord(
          iapId: 'otro',
          startDate: _s,
          endDate: _e,
          percent: 30,
          discountedPointByIso3: _rec.discountedPointByIso3,
          normalPointByIso3: _rec.normalPointByIso3,
          createdAt: _rec.createdAt);
      expect(() => remove(dataFrom(madeFuture()), other), throwsStateError);
    });

    test('un registro antiguo sin el normal: falla cerrado', () {
      final old = AppleDiscountRecord.fromJson({
        'iapId': 'iap1',
        'startDate': _s,
        'endDate': _e,
        'percent': 30,
        'discountedPointByIso3': _rec.discountedPointByIso3,
        'createdAt': '2026-11-29T12:00:00.000Z',
      });
      expect(old.normalPointByIso3, isEmpty);
      failsClosed(madeFuture(), 'ESP, JPN, USA', old);
    });

    test('un descuento ya terminado o movido: nada que retirar', () {
      expect(() => remove(dataFrom(_plain)), throwsStateError);
      final moved = [
        for (final e in madeFuture())
          if (e.endDate == _e && e.startDate == _s)
            entry(e.iso3, e.pointId, _s, '2026-12-20')
          else
            e
      ];
      expect(
          () => remove(dataFrom(moved)),
          throwsA(isA<StateError>().having((e) => e.message, 'message',
              startsWith('Este descuento ya no está'))));
    });

    test('el normal anterior, sin el posterior: falla cerrado', () {
      final d = dataFrom([
        entry('USA', 'p-usa-1.99', null, _s),
        entry('USA', 'p-usa-1.39', _s, _e),
      ]);
      final rec = AppleDiscountRecord(
          iapId: 'iap1',
          startDate: _s,
          endDate: _e,
          percent: 30,
          discountedPointByIso3: const {'USA': 'p-usa-1.39'},
          normalPointByIso3: const {'USA': 'p-usa-1.99'},
          createdAt: DateTime.utc(2026, 11, 29));
      expect(() => remove(d, rec), throwsStateError);
    });

    test('el guard de un inicio por territorio salta al retirar', () {
      final es = [
        ...madeFuture(),
        entry('FRA', 'p-fra-other', null, null),
      ];
      expect(() => remove(dataFrom(es)), throwsStateError);
    });

    test('un descuento sin precio normal del base: error', () {
      final d = dataFrom([entry('USA', 'p-usa-1.39', null, _e)]);
      final rec = AppleDiscountRecord(
          iapId: 'iap1',
          startDate: _s,
          endDate: _e,
          percent: 30,
          discountedPointByIso3: const {'USA': 'p-usa-1.39'},
          normalPointByIso3: const {'USA': 'p-usa-1.99'},
          createdAt: DateTime.utc(2026, 11, 29));
      expect(() => remove(d, rec), throwsStateError);
    });
  });

  group('registro', () {
    test('el registro sale de las mismas entradas que la petición', () {
      final both = createBoth(dataFrom(_plain), allRows());
      final r = both.record;
      expect(r.iapId, 'iap1');
      expect(r.startDate, _s);
      expect(r.endDate, _e);
      expect(r.percent, 30);
      expect(r.createdAt, _created);
      expect(r.discountedPointByIso3,
          {'USA': 'p-usa-1.39', 'ESP': 'p-esp-3.49', 'JPN': 'p-jpn-800'});
      expect(r.normalPointByIso3,
          {'USA': 'p-usa-1.99', 'ESP': 'p-esp-4.99', 'JPN': null});
      // Y es lo que lleva la petición.
      final es = stored(both.plan);
      for (final iso3 in r.discountedPointByIso3.keys) {
        final mine = es.where((e) => e.iso3 == iso3).toList();
        expect(
            mine.where((e) =>
                e.startDate == _s &&
                e.endDate == _e &&
                e.pointId == r.discountedPointByIso3[iso3]),
            hasLength(1));
        final before = mine.where((e) => e.endDate == _s);
        final after = mine.where((e) => e.startDate == _e);
        final n = r.normalPointByIso3[iso3];
        expect([...before, ...after].map((e) => e.pointId),
            n == null ? isEmpty : everyElement(n));
      }
    });

    test('JSON ida y vuelta', () {
      final r = _rec;
      final back = AppleDiscountRecord.fromJson(
          jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
      expect(back.iapId, 'iap1');
      expect(back.startDate, _s);
      expect(back.endDate, _e);
      expect(back.percent, 30);
      expect(back.discountedPointByIso3, r.discountedPointByIso3);
      expect(back.normalPointByIso3, r.normalPointByIso3);
      expect(back.normalPointByIso3.containsKey('JPN'), isTrue);
      expect(back.createdAt, r.createdAt);
    });

    test('LocalData guarda los registros y carga ficheros antiguos', () {
      final ld = const LocalData().copyWith(appleDiscounts: [_rec]);
      final back = LocalData.fromJson(
          jsonDecode(jsonEncode(ld.toJson())) as Map<String, dynamic>);
      expect(back.appleDiscounts, hasLength(1));
      expect(back.appleDiscounts.single.discountedPointByIso3,
          _rec.discountedPointByIso3);
      expect(ld.withSelection('a', 'k').appleDiscounts, hasLength(1));
      final old = LocalData.fromJson({'version': 1, 'apps': []});
      expect(old.appleDiscounts, isEmpty);
    });
  });
}
