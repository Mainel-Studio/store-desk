import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// T009 (CA-2, CA-2b, CA-3, CA-4, CA-5, CA-8): leer, validar y planificar
// descuentos de las dos tiendas, sin enviar nada.

// Hoy en el Pacífico: 2026-12-05.
final _now = DateTime.utc(2026, 12, 5, 12);
const _pkg = 'com.example.app';

const _apple = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'soundbank.buzz',
    name: 'Buzz',
    state: 'APPROVED');
const _google = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'demo_supporter_pack',
    productId: 'demo_supporter_pack',
    name: 'Supporter',
    state: 'ACTIVE',
    googleSubId: 'legacy-base',
    googleSource: 'onetime');

AppleDiscountRecord rec(String s, String e,
        {String iap = 'iap1', int p = 30}) =>
    AppleDiscountRecord(
        iapId: iap,
        startDate: s,
        endDate: e,
        percent: p,
        discountedPointByIso3: const {'USA': 'p-usa-1.39'},
        normalPointByIso3: const {'USA': 'p-usa-1.99'},
        createdAt: DateTime.utc(2026, 11, 1));

AppleScheduleEntry entry(String iso3, String point, String? s, String? e,
        {bool manual = true}) =>
    AppleScheduleEntry(
        iso3: iso3,
        pointId: point,
        startDate: s,
        endDate: e,
        manual: manual,
        price: 0);

ProductPricingData appleData(List<AppleScheduleEntry> schedule) {
  final current = <String, CurrentPrice>{};
  for (final e in schedule) {
    final c = countryByIso3(e.iso3);
    if (c == null) continue;
    final manualUndated = e.manual && !e.dated;
    current[c.iso2] = CurrentPrice(
        e.iso3 == 'ESP' ? 4.99 : 1.99, e.iso3 == 'ESP' ? 'EUR' : 'USD',
        applePointId: e.pointId,
        appleManualPointId: manualUndated ? e.pointId : null);
  }
  return ProductPricingData(
      current: current,
      currencies: const {},
      storeFx: const {},
      appleBaseTerritory: 'USA',
      appleSchedule: schedule,
      applePoints: const {
        'USA': [
          ApplePricePoint('p-usa-1.39', 1.39),
          ApplePricePoint('p-usa-1.99', 1.99),
          ApplePricePoint('p-usa-2.99', 2.99),
        ],
        'ESP': [
          ApplePricePoint('p-esp-3.49', 3.49),
          ApplePricePoint('p-esp-4.99', 4.99),
        ],
      });
}

final _plain = [
  entry('USA', 'p-usa-1.99', null, null),
  entry('ESP', 'p-esp-4.99', null, null),
];

ProductPricingData googleData() => const ProductPricingData(
      current: {
        'US': CurrentPrice(9.99, 'USD'),
        'CA': CurrentPrice(0.12, 'CAD'),
      },
      currencies: {},
      storeFx: {},
    );

GoogleOffer offer(String id, String state, String? s, String? e,
        {Map<String, double> rel = const {'ES': 0.5}}) =>
    GoogleOffer(
        productId: 'demo_supporter_pack',
        purchaseOptionId: 'legacy-base',
        offerId: id,
        state: state,
        startTime: s,
        endTime: e,
        relativeByRegion: rel);

List<GoogleOffer> fixtureOffers() {
  final j = jsonDecode(
          File('test/fixtures/google/offers_list.json').readAsStringSync())
      as Map<String, dynamic>;
  return [
    for (final o in j['oneTimeProductOffers'] as List)
      () {
        final m = o as Map<String, dynamic>;
        final d = m['discountedOffer'] as Map<String, dynamic>;
        final rel = <String, double>{
          for (final c in m['regionalPricingAndAvailabilityConfigs'] as List)
            (c as Map)['regionCode'] as String:
                (c['relativeDiscount'] as num).toDouble()
        };
        return GoogleOffer(
            productId: m['productId'] as String,
            purchaseOptionId: m['purchaseOptionId'] as String,
            offerId: m['offerId'] as String,
            state: m['state'] as String,
            startTime: d['startTime'] as String?,
            endTime: d['endTime'] as String?,
            relativeByRegion: rel);
      }()
  ];
}

/// Calendario coherente con los registros: cada uno deja el precio normal de
/// antes, el rebajado y el normal de después, como lo escribe Store Desk.
List<AppleScheduleEntry> scheduleFor(List<AppleDiscountRecord> records) {
  final mine = [
    for (final r in records)
      if (r.iapId == 'iap1') r
  ];
  return [
    for (final e in _plain)
      if (mine.isEmpty || e.iso3 != 'USA') e,
    for (final r in mine) ...[
      entry('USA', 'p-usa-1.99', null, r.startDate),
      entry('USA', 'p-usa-1.39', r.startDate, r.endDate),
      entry('USA', 'p-usa-1.99', r.endDate, null),
    ],
  ];
}

List<Discount> readApple(List<AppleDiscountRecord> records,
        [List<AppleScheduleEntry>? schedule]) =>
    readDiscounts(
        product: _apple,
        data: appleData(schedule ?? scheduleFor(records)),
        records: records,
        offers: const [],
        nowUtc: _now);

List<Discount> readGoogle(List<GoogleOffer> offers) => readDiscounts(
    product: _google,
    data: googleData(),
    records: const [],
    offers: offers,
    nowUtc: _now);

DiscountDraft draft(DateTime s, DateTime e, [int p = 30]) =>
    DiscountDraft(percent: p, startDay: s, endDay: e);

DiscountCreatePlan createGoogle(
        {DiscountDraft? d, List<GoogleOffer> offers = const []}) =>
    buildCreate(
        requests: kDiscountRequests,
        product: _google,
        data: googleData(),
        draft: d ?? draft(DateTime(2026, 12, 10), DateTime(2026, 12, 16)),
        existing: const [],
        offers: offers,
        regionsVersion: '2025/03',
        nowUtc: _now,
        googlePackage: _pkg);

DiscountCreatePlan createApple() => buildCreate(
    requests: kDiscountRequests,
    product: _apple,
    data: appleData(_plain),
    draft: draft(DateTime(2026, 12, 10), DateTime(2026, 12, 16)),
    existing: const [],
    offers: const [],
    regionsVersion: '',
    nowUtc: _now);

void main() {
  group('CA-5 leer descuentos de Apple', () {
    test('tres estados desde los registros, con etiquetas en hora del Pacífico',
        () {
      final ds = readApple([
        rec('2026-12-10', '2026-12-15'),
        rec('2026-12-01', '2026-12-09'),
        rec('2026-11-01', '2026-11-05'),
        rec('2026-12-10', '2026-12-15', iap: 'otro'),
      ]);
      expect(ds.map((d) => d.status), [
        DiscountStatus.scheduled,
        DiscountStatus.active,
        DiscountStatus.ended,
      ]);
      final s = ds.first;
      expect(s.store, Store.apple);
      expect(s.source, DiscountSource.storeDesk);
      expect(s.startLabel, '2026-12-10');
      expect(s.endLabel, '2026-12-14'); // último día incluido
      expect(s.percent, 30);
      expect(s.appleRecord, isNotNull);
    });

    test('un precio con fecha de la consola sale una vez y no se retira', () {
      final j = jsonDecode(
          File('test/fixtures/apple/schedule_temporary_manual.json')
              .readAsStringSync()) as Map<String, dynamic>;
      final es = <AppleScheduleEntry>[
        entry('USA', 'p-usa-1.99', null, null),
        for (final d in j['data'] as List)
          entry(
              (d['relationships']['territory']['data']['id']) as String,
              (d['relationships']['inAppPurchasePricePoint']['data']['id'])
                  as String,
              d['attributes']['startDate'] as String?,
              d['attributes']['endDate'] as String?),
      ];
      final ds = readApple(const [], es);
      expect(ds, hasLength(1));
      final d = ds.single;
      expect(d.source, DiscountSource.console);
      expect(d.status, DiscountStatus.active);
      expect(d.removable, isFalse);
      expect(d.notRemovableReason,
          'Creado fuera de Store Desk: retíralo desde App Store Connect.');
      expect(d.endLabel, '2027-01-30');
      expect(d.appleRecord, isNull);
    });

    test('un precio normal vencido se distingue de un descuento restaurado',
        () {
      const oldNormal = AppleScheduleEntry(
        iso3: 'USA',
        pointId: 'normal',
        startDate: '2026-10-01',
        endDate: '2026-11-01',
        manual: true,
        price: 1.99,
      );
      const lowerPrice = AppleScheduleEntry(
        iso3: 'USA',
        pointId: 'lower',
        startDate: '2026-11-01',
        endDate: '2026-11-08',
        manual: true,
        price: 1.39,
      );
      List<Discount> history(
          String point, String start, List<AppleScheduleEntry> expired) {
        return readDiscounts(
          product: _apple,
          data: ProductPricingData(
            current: const {},
            currencies: const {},
            storeFx: const {},
            appleSchedule: [
              AppleScheduleEntry(
                iso3: 'USA',
                pointId: point,
                originalStartDate: start,
                manual: true,
                price: 1.99,
              ),
            ],
            appleExpiredSchedule: expired,
          ),
          records: const [],
          offers: const [],
          nowUtc: _now,
        );
      }

      final regular =
          history('another-price', '2026-11-01', [oldNormal]).single;
      expect(regular.status, DiscountStatus.ended);
      expect(regular.notRemovableReason,
          startsWith('Periodo de precio terminado'));

      final discount =
          history('normal', '2026-11-08', [oldNormal, lowerPrice]).single;
      expect(discount.status, DiscountStatus.ended);
      expect(discount.startLabel, '2026-11-01');
      expect(discount.endLabel, '2026-11-07');
      expect(discount.notRemovableReason, 'Este descuento ya ha terminado.');
    });

    test('las entradas que explica un registro no cuentan como consola', () {
      final ds = readApple([
        rec('2026-12-10', '2026-12-15')
      ], [
        entry('USA', 'p-usa-1.99', null, '2026-12-10'),
        entry('USA', 'p-usa-1.39', '2026-12-10', '2026-12-15'),
        entry('USA', 'p-usa-1.99', '2026-12-15', null),
        entry('ESP', 'p-esp-4.99', null, null),
      ]);
      expect(ds, hasLength(1));
      expect(ds.single.source, DiscountSource.storeDesk);
    });
  });

  group('CA-5 leer ofertas de Google', () {
    test('fixture: ACTIVE y DRAFT sin endTime', () {
      final ds = readGoogle(fixtureOffers());
      expect(ds, hasLength(2));
      final a = ds[0];
      expect(a.status, DiscountStatus.active);
      expect(a.source, DiscountSource.console);
      expect(a.percent, 50);
      expect(a.removable, isTrue);
      expect(a.startLabel, '2026-11-15');
      expect(a.endLabel, '2027-01-31');
      final d = ds[1];
      expect(d.status, DiscountStatus.draft);
      expect(d.endLabel, isNull);
      expect(d.percent, 20);
      expect(d.removable, isTrue);
    });

    test('estados por fecha y por estado de la oferta', () {
      final ds = readGoogle([
        offer('sd-20261210-30', 'ACTIVE', '2026-12-10T08:00:00Z',
            '2026-12-17T08:00:00Z'),
        offer('x1', 'ACTIVE', '2026-12-01T08:00:00Z', '2026-12-04T08:00:00Z'),
        offer('x2', 'ACTIVE', '2026-12-01T08:00:00Z', null),
        offer('x3', 'INACTIVE', '2026-12-01T08:00:00Z', null),
        offer('x4', 'CANCELLED', '2026-12-01T08:00:00Z', null),
      ]);
      expect(ds.map((d) => d.status), [
        DiscountStatus.scheduled,
        DiscountStatus.ended,
        DiscountStatus.active,
        DiscountStatus.ended,
        DiscountStatus.ended,
      ]);
      expect(ds[0].source, DiscountSource.storeDesk);
      expect(ds[0].endLabel, '2026-12-16');
      expect(ds[1].source, DiscountSource.console);
      expect(ds[2].endLabel, isNull);
    });

    test('porcentaje nulo si las regiones no comparten descuento', () {
      final ds = readGoogle([
        offer('x', 'ACTIVE', '2026-12-01T08:00:00Z', null,
            rel: const {'ES': 0.5, 'FR': 0.3})
      ]);
      expect(ds.single.percent, isNull);
    });
  });

  group('CA-5 resumen de un descuento de la consola (review r1)', () {
    test('el fixture sintético: activo, sin fecha de inicio, fin correcto', () {
      final j = jsonDecode(
          File('test/fixtures/apple/schedule_temporary_manual.json')
              .readAsStringSync()) as Map<String, dynamic>;
      final es = <AppleScheduleEntry>[
        entry('USA', 'p-usa-1.99', null, null),
        for (final d in j['data'] as List)
          entry(
              (d['relationships']['territory']['data']['id']) as String,
              (d['relationships']['inAppPurchasePricePoint']['data']['id'])
                  as String,
              d['attributes']['startDate'] as String?,
              d['attributes']['endDate'] as String?),
      ];
      final d = readApple(const [], es).single;
      expect(d.status, DiscountStatus.active);
      expect(d.endLabel, '2027-01-30');
      expect(d.startLabel, '—');
    });

    test('programado: el precio normal anterior y posterior no cuentan', () {
      final d = readApple(const [], [
        entry('USA', 'p-usa-1.99', null, '2026-12-20'),
        entry('USA', 'p-usa-1.39', '2026-12-20', '2026-12-31'),
        entry('USA', 'p-usa-1.99', '2026-12-31', null),
        entry('ESP', 'p-esp-4.99', null, null),
      ]).single;
      expect(d.status, DiscountStatus.scheduled);
      expect(d.startLabel, '2026-12-20');
      expect(d.endLabel, '2026-12-30');
      expect(d.source, DiscountSource.console);
    });
  });

  group('CA-2b registro que la tienda ya no respalda (review r1)', () {
    test('sin sus entradas en el calendario: obsoleto, no bloquea', () {
      final records = [rec('2026-12-10', '2026-12-15')];
      final ds = readApple(records, _plain);
      expect(ds, hasLength(1));
      final d = ds.single;
      expect(d.stale, isTrue);
      expect(d.removable, isFalse);
      expect(d.notRemovableReason,
          'Ya no está en App Store Connect: se creó con Store Desk y se cambió o retiró fuera.');
      expect(hasBlockingDiscount(ds), isFalse);
      final c = buildCreate(
          requests: kDiscountRequests,
          product: _apple,
          data: appleData(_plain),
          draft: draft(DateTime(2026, 12, 10), DateTime(2026, 12, 16)),
          existing: ds,
          offers: const [],
          regionsVersion: '',
          nowUtc: _now);
      expect(c.appleRecord, isNotNull);
    });

    test('con alguna entrada presente no es obsoleto y bloquea', () {
      final r = AppleDiscountRecord(
          iapId: 'iap1',
          startDate: '2026-12-10',
          endDate: '2026-12-15',
          percent: 30,
          discountedPointByIso3: const {
            'USA': 'p-usa-1.39',
            'ESP': 'p-esp-3.49'
          },
          normalPointByIso3: const {'USA': 'p-usa-1.99', 'ESP': 'p-esp-4.99'},
          createdAt: DateTime.utc(2026, 11, 1));
      final ds = readApple([
        r
      ], [
        ..._plain,
        entry('USA', 'p-usa-1.39', '2026-12-10', '2026-12-15'),
      ]);
      expect(ds.single.stale, isFalse);
      expect(hasBlockingDiscount(ds), isTrue);
    });

    test('los registros normales no son obsoletos', () {
      final ds = readApple([rec('2026-12-10', '2026-12-15')]);
      expect(ds.single.stale, isFalse);
    });
  });

  group('CA-5/CA-2b review r2', () {
    test('P1: el precio normal anterior de otro punto no es un descuento', () {
      final ds = readApple([
        rec('2026-12-10', '2026-12-15')
      ], [
        entry('USA', 'p-usa-2.99', null, '2026-12-10'),
        entry('USA', 'p-usa-1.39', '2026-12-10', '2026-12-15'),
        entry('USA', 'p-usa-1.99', '2026-12-15', null),
        entry('ESP', 'p-esp-4.99', null, null),
      ]);
      expect(ds, hasLength(1));
      expect(ds.single.source, DiscountSource.storeDesk);
    });

    test('la forma ya empezada respalda el registro', () {
      final ds = readApple([
        rec('2026-12-01', '2026-12-09')
      ], [
        entry('USA', 'p-usa-1.39', null, '2026-12-09'),
        entry('USA', 'p-usa-1.99', '2026-12-09', null),
        entry('ESP', 'p-esp-4.99', null, null),
      ]);
      final d = ds.single;
      expect(d.source, DiscountSource.storeDesk);
      expect(d.status, DiscountStatus.active);
      expect(d.stale, isFalse);
      expect(d.removable, isTrue);
      expect(hasBlockingDiscount(ds), isTrue);
    });

    test('con un normal de después sin fin, el descuento sigue contando', () {
      final ds = readApple(const [], [
        entry('USA', 'p-usa-1.39', null, '2027-01-31'),
        entry('USA', 'p-usa-1.99', '2027-01-31', null),
        entry('ESP', 'p-esp-4.99', null, null),
      ]);
      expect(ds, hasLength(1));
      expect(ds.single.source, DiscountSource.console);
      expect(ds.single.status, DiscountStatus.active);
      expect(hasBlockingDiscount(ds), isTrue);
    });

    test('un cambio de precio programado suelto sale y bloquea', () {
      final ds = readApple(const [], [
        entry('USA', 'p-usa-1.99', null, null),
        entry('ESP', 'p-esp-3.49', '2026-12-20', null),
      ]);
      expect(ds, hasLength(1));
      final d = ds.single;
      expect(d.source, DiscountSource.console);
      expect(d.status, DiscountStatus.scheduled);
      expect(d.startLabel, '2026-12-20');
      expect(d.endLabel, isNull);
      expect(d.removable, isFalse);
      expect(d.notRemovableReason,
          'Cambio de precio programado fuera de Store Desk: Apple no admite un descuento mientras exista.');
      expect(hasBlockingDiscount(ds), isTrue);
    });

    test('Store Desk con presencia parcial: no se podría retirar', () {
      final r = AppleDiscountRecord(
          iapId: 'iap1',
          startDate: '2026-12-10',
          endDate: '2026-12-15',
          percent: 30,
          discountedPointByIso3: const {
            'USA': 'p-usa-1.39',
            'ESP': 'p-esp-3.49'
          },
          normalPointByIso3: const {'USA': 'p-usa-1.99', 'ESP': 'p-esp-4.99'},
          createdAt: DateTime.utc(2026, 11, 1));
      final ds = readApple([
        r
      ], [
        entry('USA', 'p-usa-1.99', null, '2026-12-10'),
        entry('USA', 'p-usa-1.39', '2026-12-10', '2026-12-15'),
        entry('USA', 'p-usa-1.99', '2026-12-15', null),
        entry('ESP', 'p-esp-4.99', null, null),
      ]);
      final d = ds.single;
      expect(d.stale, isFalse);
      expect(d.removable, isFalse);
      expect(
          d.notRemovableReason, contains('cambiaron fuera de Store Desk: ESP'));
      expect(hasBlockingDiscount(ds), isTrue);
    });

    test('un registro intacto se puede retirar', () {
      final ds = readApple([rec('2026-12-10', '2026-12-15')]);
      expect(ds.single.removable, isTrue);
      expect(ds.single.notRemovableReason, isNull);
    });
  });

  group('CA-2b descuento que bloquea', () {
    test('Apple no terminado bloquea; terminado no', () {
      expect(hasBlockingDiscount(readApple([rec('2026-12-01', '2026-12-09')])),
          isTrue);
      expect(hasBlockingDiscount(readApple([rec('2026-12-10', '2026-12-15')])),
          isTrue);
      expect(hasBlockingDiscount(readApple([rec('2026-11-01', '2026-11-05')])),
          isFalse);
    });

    test('Google programada o activa bloquea; un borrador no', () {
      expect(
          hasBlockingDiscount(
              readGoogle([offer('a', 'ACTIVE', '2026-12-01T08:00:00Z', null)])),
          isTrue);
      expect(
          hasBlockingDiscount(
              readGoogle([offer('a', 'ACTIVE', '2026-12-10T08:00:00Z', null)])),
          isTrue);
      expect(
          hasBlockingDiscount(
              readGoogle([offer('a', 'DRAFT', '2026-12-10T08:00:00Z', null)])),
          isFalse);
      expect(hasBlockingDiscount(const []), isFalse);
    });

    test('crear con un descuento activo lanza alreadyHasDiscount', () {
      final existing =
          readGoogle([offer('a', 'ACTIVE', '2026-12-01T08:00:00Z', null)]);
      expect(
          () => buildCreate(
              requests: kDiscountRequests,
              product: _google,
              data: googleData(),
              draft: draft(DateTime(2026, 12, 10), DateTime(2026, 12, 16)),
              existing: existing,
              offers: const [],
              regionsVersion: 'v',
              nowUtc: _now,
              googlePackage: _pkg),
          throwsA(isA<DiscountDraftException>().having(
              (e) => e.errors, 'errors', [DraftError.alreadyHasDiscount])));
    });
  });

  group('CA-8 productos sin soporte', () {
    test('suscripciones y API antigua tienen motivo', () {
      const sub = 'Las suscripciones no admiten descuentos en esta versión.';
      expect(
          unsupportedReason(const StoreProduct(
              store: Store.apple,
              kind: ProductKind.subscription,
              id: 's',
              productId: 's',
              name: 's',
              state: 'x')),
          sub);
      expect(
          unsupportedReason(const StoreProduct(
              store: Store.google,
              kind: ProductKind.subscription,
              id: 's',
              productId: 's',
              name: 's',
              state: 'x')),
          sub);
      expect(
          unsupportedReason(const StoreProduct(
              store: Store.google,
              kind: ProductKind.iap,
              id: 's',
              productId: 's',
              name: 's',
              state: 'x',
              googleSource: 'legacy')),
          'Producto de la API antigua de Google: sin soporte de descuentos.');
      expect(unsupportedReason(_apple), isNull);
      expect(unsupportedReason(_google), isNull);
    });

    test('crear en un producto sin soporte lanza StateError', () {
      expect(
          () => buildCreate(
              requests: kDiscountRequests,
              product: const StoreProduct(
                  store: Store.apple,
                  kind: ProductKind.subscription,
                  id: 's',
                  productId: 's',
                  name: 's',
                  state: 'x'),
              data: appleData(_plain),
              draft: draft(DateTime(2026, 12, 10), DateTime(2026, 12, 16)),
              existing: const [],
              offers: const [],
              regionsVersion: '',
              nowUtc: _now),
          throwsStateError);
    });
  });

  group('precios normales', () {
    test('Apple: con puntos; Google: sin puntos', () {
      final a = discountNormals(_apple, appleData(_plain));
      final usa = a.firstWhere((n) => n.iso3 == 'USA');
      expect(usa.iso2, 'US');
      expect(usa.amount, 1.99);
      expect(usa.applePoints.map((p) => p.id),
          ['p-usa-1.39', 'p-usa-1.99', 'p-usa-2.99']);
      final g = discountNormals(_google, googleData());
      expect(g.map((n) => n.iso2), containsAll(['US', 'CA']));
      expect(g.every((n) => n.applePoints.isEmpty), isTrue);
    });

    test('Apple: un territorio con fecha no entra como normal', () {
      final n = discountNormals(
          _apple,
          appleData([
            entry('USA', 'p-usa-1.99', null, null),
            entry('ESP', 'p-esp-3.49', null, '2027-01-01'),
          ]));
      expect(n.map((x) => x.iso3), ['USA']);
    });
  });

  group('CA-2 fecha de inicio', () {
    final today = DateTime(2026, 12, 5);
    test('empezar hoy es startTooSoon solo en Apple', () {
      expect(
          () => buildCreate(
              requests: kDiscountRequests,
              product: _apple,
              data: appleData(_plain),
              draft: draft(today, DateTime(2026, 12, 9)),
              existing: const [],
              offers: const [],
              regionsVersion: '',
              nowUtc: _now),
          throwsA(isA<DiscountDraftException>()
              .having((e) => e.errors, 'errors', [DraftError.startTooSoon])));
      final g = createGoogle(d: draft(today, DateTime(2026, 12, 9)));
      expect(g.plans[Store.google]!.writes, hasLength(2));
    });

    test('una fecha en el pasado lanza startInPast', () {
      expect(
          () => createGoogle(
              d: draft(DateTime(2026, 12, 1), DateTime(2026, 12, 9))),
          throwsA(isA<DiscountDraftException>().having(
              (e) => e.errors, 'errors', contains(DraftError.startInPast))));
    });
  });

  group('CA-4 crear en Google', () {
    test('subida y luego activación, con relativo y absoluto', () {
      final c = createGoogle();
      final plan = c.plans[Store.google]!;
      expect(c.plans.keys, [Store.google]);
      expect(c.appleRecord, isNull);
      expect(plan.writes, hasLength(2));
      final up = plan.writes[0].request;
      final act = plan.writes[1].request;
      expect(up.url, endsWith('/offers:batchUpdate'));
      expect(up.url, contains(_pkg));
      expect(act.url, endsWith('/offers/sd-20261210-30:activate'));
      final o = (up.body['requests'] as List).single['oneTimeProductOffer']
          as Map<String, dynamic>;
      expect(o['offerId'], 'sd-20261210-30');
      expect(o['purchaseOptionId'], 'legacy-base');
      expect(o['discountedOffer'], {
        'startTime': '2026-12-10T08:00:00Z',
        'endTime': '2026-12-17T08:00:00Z',
      });
      final cfgs = <String, Map<String, dynamic>>{
        for (final r in o['regionalPricingAndAvailabilityConfigs'] as List)
          (r as Map<String, dynamic>)['regionCode'] as String: r
      };
      expect(cfgs['US']!['relativeDiscount'], 0.3);
      expect(cfgs['US']!.containsKey('absoluteDiscount'), isFalse);
      // 0,12 CAD al 30 % cae bajo el mínimo (0,10): rebaja absoluta de 0,02.
      expect(cfgs['CA']!.containsKey('relativeDiscount'), isFalse);
      expect(cfgs['CA']!['absoluteDiscount'],
          {'currencyCode': 'CAD', 'units': '0', 'nanos': 20000000});
      expect(
          c.rows[Store.google]!.map((r) => r.iso2), containsAll(['US', 'CA']));
    });

    test('el id de la oferta evita los existentes', () {
      final c = createGoogle(offers: [
        const GoogleOffer(
          productId: 'demo_supporter_pack',
          purchaseOptionId: 'legacy-base',
          offerId: 'sd-20261210-30',
          state: 'ACTIVE',
          isDiscount: false,
        )
      ]);
      expect(c.plans[Store.google]!.writes[1].request.url,
          endsWith('/offers/sd-20261210-30-2:activate'));
    });

    test('sin paquete o sin opción de compra falla', () {
      expect(
          () => buildCreate(
              requests: kDiscountRequests,
              product: _google,
              data: googleData(),
              draft: draft(DateTime(2026, 12, 10), DateTime(2026, 12, 16)),
              existing: const [],
              offers: const [],
              regionsVersion: 'v',
              nowUtc: _now),
          throwsStateError);
    });
  });

  group('CA-3 crear en Apple', () {
    test('devuelve el plan y el registro', () {
      final c = createApple();
      expect(c.plans.keys, [Store.apple]);
      final r = c.appleRecord!;
      expect(r.iapId, 'iap1');
      expect(r.startDate, '2026-12-10');
      expect(r.endDate, '2026-12-17');
      expect(r.percent, 30);
      expect(
          r.discountedPointByIso3, {'USA': 'p-usa-1.39', 'ESP': 'p-esp-3.49'});
      expect(r.createdAt, _now);
      expect(c.plans[Store.apple]!.writes, hasLength(1));
      expect(c.rows[Store.apple]!.map((x) => x.iso3), ['USA', 'ESP']);
    });

    test('un precio con fecha previo lo rechaza el plan de Apple', () {
      expect(
          () => buildCreate(
              requests: kDiscountRequests,
              product: _apple,
              data: appleData([
                entry('USA', 'p-usa-1.99', null, null),
                entry('ESP', 'p-esp-4.99', '2027-03-01', null),
              ]),
              draft: draft(DateTime(2026, 12, 10), DateTime(2026, 12, 16)),
              existing: const [],
              offers: const [],
              regionsVersion: '',
              nowUtc: _now),
          throwsStateError);
    });
  });

  group('CA-6 retirar', () {
    test('Apple de la consola: StateError con el motivo', () {
      final j = readApple(const [], [
        entry('USA', 'p-usa-1.99', null, null),
        entry('ESP', 'p-esp-4.99', null, '2027-01-31'),
      ]).single;
      expect(
          () => buildRemove(
              requests: kDiscountRequests,
              product: _apple,
              data: appleData(_plain),
              discount: j),
          throwsA(isA<StateError>().having((e) => e.message, 'message',
              contains('Creado fuera de Store Desk'))));
    });

    test('Apple con registro: un plan que deja el precio normal', () {
      final c = createApple();
      final data = appleData([
        entry('USA', 'p-usa-1.99', null, '2026-12-10'),
        entry('USA', 'p-usa-1.39', '2026-12-10', '2026-12-17'),
        entry('USA', 'p-usa-1.99', '2026-12-17', null),
        entry('ESP', 'p-esp-4.99', null, '2026-12-10'),
        entry('ESP', 'p-esp-3.49', '2026-12-10', '2026-12-17'),
        entry('ESP', 'p-esp-4.99', '2026-12-17', null),
      ]);
      final d = readDiscounts(
              product: _apple,
              data: data,
              records: [c.appleRecord!],
              offers: const [],
              nowUtc: _now)
          .single;
      final plan = buildRemove(
          requests: kDiscountRequests,
          product: _apple,
          data: data,
          discount: d);
      expect(plan.store, Store.apple);
      expect(plan.writes, hasLength(1));
    });

    test('Google: desactiva la oferta, también si es de la consola', () {
      final ds = readGoogle(fixtureOffers());
      final plan = buildRemove(
          requests: kDiscountRequests,
          product: _google,
          data: googleData(),
          discount: ds[0],
          googlePackage: _pkg);
      expect(plan.store, Store.google);
      expect(plan.writes, hasLength(1));
      expect(plan.writes.single.request.url,
          endsWith('/offers/discount-50:deactivate'));
    });
  });

  test('Simular y Aplicar: las mismas entradas dan las mismas peticiones', () {
    String text(DiscountCreatePlan c) =>
        c.plans.values.map((p) => p.toText()).join('\n');
    expect(text(createApple()), text(createApple()));
    expect(text(createGoogle()), text(createGoogle()));
    expect(text(createGoogle()), isNotEmpty);
  });
}
