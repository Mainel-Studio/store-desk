import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/countries.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/pricing_service.dart';

import '../support/fake_store.dart';

// Bordes del calendario con fechas (CA-5, CA-7): día del Pacífico, inicios ya
// pasados, ends caducados y precios fuera de la lista de países.

const _iap = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: 'iap1',
    productId: 'soundbank.buzz',
    name: 'Buzz',
    state: 'APPROVED');
const _app = LinkedApp(id: 'a1', name: 'Juego');
const _manual = '/v1/inAppPurchasePriceSchedules/iap1/manualPrices';
const _automatic = '/v1/inAppPurchasePriceSchedules/iap1/automaticPrices';
const _reason = 'Tiene un cambio de precio con fecha (temporal o programado)';
const _usaNormal = 'demo-point-USA-normal';
final _nov29 = DateTime.utc(2026, 11, 29, 12);
const _emptyAuto = '{"data":[],"included":[]}';

typedef E = (String terr, String point, String? start, String? end);

String manualJson(List<E> es) => jsonEncode({
      'data': [
        for (final (i, e) in es.indexed)
          {
            'type': 'inAppPurchasePrices',
            'id': 'm$i',
            'attributes': {'startDate': e.$3, 'endDate': e.$4, 'manual': true},
            'relationships': {
              'inAppPurchasePricePoint': {
                'data': {'type': 'inAppPurchasePricePoints', 'id': e.$2}
              },
              'territory': {
                'data': {'type': 'territories', 'id': e.$1}
              }
            }
          }
      ],
      'included': [
        for (final p in {for (final e in es) e.$2})
          {
            'type': 'inAppPurchasePricePoints',
            'id': p,
            'attributes': {'customerPrice': '1.99'}
          }
      ]
    });

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  Future<({ProductPricingData data, List<AppleScheduleEntry> schedule})> load(
      String manual, String auto, DateTime now) async {
    final s = FakeStore([
      Route('GET', _manual, manual),
      Route('GET', _automatic, auto),
    ]);
    final asc = AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
        httpClient: s.client);
    final r = await asc.readPrices(
        _iap, {for (final c in kCountries) c.iso3: 'USD'},
        nowUtc: now);
    final current = <String, CurrentPrice>{};
    r.current.forEach((iso3, cp) {
      final c = countryByIso3(iso3);
      if (c != null) current[c.iso2] = cp;
    });
    return (
      data: ProductPricingData(
        current: current,
        currencies: const {},
        storeFx: const {},
        appleBaseTerritory: 'USA',
        appleSchedule: r.schedule,
      ),
      schedule: r.schedule
    );
  }

  PriceRow row(String iso3, String point) {
    final c = countryByIso3(iso3)!;
    return PriceRow(
        iso2: c.iso2,
        iso3: iso3,
        country: c.iso2,
        region: '',
        plr: 1,
        factor: 1,
        proposed: const LocalPrice(1.29, 'EUR', 2),
        proposedApplePointId: point);
  }

  WritePlan plan(ProductPricingData d, List<PriceRow> sel) => planChanges(
      product: _iap,
      data: d,
      selected: sel,
      app: _app,
      local: const LocalData());

  List<String> sent(WritePlan p) => [
        for (final i in p.writes.single.request.body['included'] as List)
          '${i['relationships']['inAppPurchasePricePoint']['data']['id']}'
              '|${i['attributes']['startDate']}|${i['attributes']['endDate']}'
      ]..sort();

  group('día del Pacífico', () {
    final manual = fixture('apple/schedule_temporary_manual.json');
    final auto = fixture('apple/schedule_temporary_automatic.json');

    test('2027-01-31 07:59Z sigue activo: nada que enviar', () async {
      final d = await load(manual, auto, DateTime.utc(2027, 1, 31, 7, 59));
      final p = plan(d.data, [row('ESP', 'p-esp-new')]);
      expect(p.writes, isEmpty);
      expect(p.skipped.map((s) => s.$2.es), [_reason]);
    });

    test('2027-01-31 08:00Z ya terminó: camino de la Fase 3', () async {
      final d = await load(manual, auto, DateTime.utc(2027, 1, 31, 8));
      final p = plan(d.data, [row('ESP', 'p-esp-new')]);
      expect(p.skipped, isEmpty);
      final want = AscClient.iapPricesRequest(
          'iap1', 'USA', {'USA': _usaNormal, 'ESP': 'p-esp-new'});
      expect(p.writes.single.request.body, want.body);
    });
  });

  test('un temporal ya empezado se reenvía sin startDate', () async {
    final d = await load(
        manualJson([
          ('USA', 'p-usa', null, null),
          ('ESP', 'p-esp', null, null),
          ('FRA', 'p-fra-disc', '2026-11-20', '2026-12-05'),
        ]),
        _emptyAuto,
        _nov29);
    final p = plan(d.data, [row('ESP', 'p-esp-new')]);
    expect(sent(p), [
      'p-esp-new|null|null',
      'p-fra-disc|null|2026-12-05',
      'p-usa|null|null',
    ]);
  });

  test('un precio manual de un territorio fuera de la lista se conserva',
      () async {
    final d = await load(
        manualJson([
          ('USA', 'p-usa', null, null),
          ('FRA', 'p-fra', null, null),
          ('RUS', 'p-rus', null, null),
        ]),
        _emptyAuto,
        _nov29);
    final p = plan(d.data, [row('FRA', 'p-fra-new')]);
    expect(
        sent(p), ['p-fra-new|null|null', 'p-rus|null|null', 'p-usa|null|null']);
  });

  test('cambio permanente programado: cada entrada se reenvía una vez',
      () async {
    final d = await load(
        manualJson([
          ('USA', 'p-usa-0.99', '2020-01-01', null),
          ('USA', 'p-usa-1.99', '2027-01-31', null),
          ('FRA', 'p-fra', null, null),
        ]),
        _emptyAuto,
        _nov29);
    final p = plan(d.data, [row('FRA', 'p-fra-new')]);
    expect(sent(p), [
      'p-fra-new|null|null',
      'p-usa-0.99|null|null',
      'p-usa-1.99|2027-01-31|null',
    ]);
    expect(p.skipped, isEmpty);
  });

  test('temporal terminado: el territorio no cuenta como con fecha', () async {
    final d = await load(
        manualJson([
          ('USA', 'p-usa', null, null),
          ('ESP', 'p-esp-disc', null, '2026-11-01'),
          ('ESP', 'p-esp', '2026-11-01', null),
        ]),
        _emptyAuto,
        _nov29);
    final p = plan(d.data, [row('ESP', 'p-esp-new')]);
    expect(p.skipped, isEmpty);
    expect(sent(p), ['p-esp-new|null|null', 'p-usa|null|null']);
  });

  test('bordes: termina hoy = fuera; empieza hoy = vigente sin fecha',
      () async {
    final d = await load(
        manualJson([
          ('USA', 'p-usa', null, null),
          ('ESP', 'p-esp-disc', null, '2026-11-29'),
          ('FRA', 'p-fra', '2026-11-29', null),
        ]),
        _emptyAuto,
        DateTime.utc(2026, 11, 29, 20));
    expect(d.schedule.where((e) => e.iso3 == 'ESP'), isEmpty);
    final fra = d.schedule.singleWhere((e) => e.iso3 == 'FRA');
    expect(fra.startDate, isNull);
    expect(fra.dated, isFalse);
    expect(d.data.current['FR']!.appleManualPointId, 'p-fra');
  });

  test('lectura del temporal sintético (CA-5): calendario y punto manual',
      () async {
    final d = await load(fixture('apple/schedule_temporary_manual.json'),
        fixture('apple/schedule_temporary_automatic.json'), _nov29);
    expect(d.data.current['ES']!.appleManualPointId, isNull,
        reason: 'el punto rebajado no es el manual normal');
    expect(d.data.current['ES']!.applePointId, isNotNull);
    final manual = d.schedule.where((e) => e.manual).toList();
    final auto = d.schedule.where((e) => !e.manual).toList();
    expect(manual, hasLength(176));
    expect(
        manual.where((e) => e.startDate == null && e.endDate == '2027-01-31'),
        hasLength(175));
    final usaNormal = manual.where((e) => e.startDate == '2027-01-31').single;
    expect((usaNormal.iso3, usaNormal.endDate), ('USA', null));
    expect(auto, hasLength(174));
    expect(auto.every((e) => e.startDate == '2027-01-31' && e.endDate == null),
        isTrue);
  });

  test('la confirmación menciona los territorios con fecha que se conservan',
      () async {
    final raw = jsonDecode(fixture('apple/schedule_temporary_manual.json'))
        as Map<String, dynamic>;
    for (final e in (raw['data'] as List).cast<Map>()) {
      if (e['relationships']['territory']['data']['id'] == 'ESP') {
        e['attributes']['endDate'] = null;
      }
    }
    final d = await load(jsonEncode(raw),
        fixture('apple/schedule_temporary_automatic.json'), _nov29);
    final p = plan(d.data, [row('ESP', 'p-esp-new')]);
    final kept = {
      for (final e in (raw['data'] as List).cast<Map>())
        e['relationships']['territory']['data']['id'] as String
    }.difference({'ESP'}).toList()
      ..sort();
    expect(p.keptDated, kept);
    expect(kept, hasLength(174));
    expect(
        p.toText(),
        contains('Se conservan los precios con fecha de 174 territorios: '
            '${kept.join(', ')}'));
  });

  group('un territorio fuera de la lista (RUS) con fechas', () {
    test('se reenvía completo y sin duplicar su entrada vigente', () async {
      final d = await load(
          manualJson([
            ('USA', 'p-usa', null, null),
            ('FRA', 'p-fra', null, null),
            ('RUS', 'p-rus-0.99', '2020-01-01', null),
            ('RUS', 'p-rus-1.99', '2027-01-31', null),
          ]),
          _emptyAuto,
          _nov29);
      final p = plan(d.data, [row('FRA', 'p-fra-new')]);
      expect(sent(p), [
        'p-fra-new|null|null',
        'p-rus-0.99|null|null',
        'p-rus-1.99|2027-01-31|null',
        'p-usa|null|null',
      ]);
    });

    test('con varios permanentes vigentes envía uno: el de inicio más reciente',
        () async {
      final d = await load(
          manualJson([
            ('USA', 'p-usa', null, null),
            ('FRA', 'p-fra', null, null),
            ('RUS', 'p-rus-a', '2020-01-01', null),
            ('RUS', 'p-rus-b', '2024-01-01', null),
          ]),
          _emptyAuto,
          _nov29);
      final p = plan(d.data, [row('FRA', 'p-fra-new')]);
      expect(sent(p),
          ['p-fra-new|null|null', 'p-rus-b|null|null', 'p-usa|null|null']);
    });
  });

  test('dos entradas del mismo territorio con el mismo inicio: error', () {
    const dup = AppleScheduleEntry(
        iso3: 'ESP',
        pointId: 'p-esp',
        startDate: '2026-12-01',
        manual: true,
        price: 1);
    final data = ProductPricingData(
      current: const {
        'US': CurrentPrice(1, 'USD', appleManualPointId: 'p-usa'),
      },
      currencies: const {},
      storeFx: const {},
      appleBaseTerritory: 'USA',
      appleSchedule: const [
        AppleScheduleEntry(
            iso3: 'USA', pointId: 'p-usa', manual: true, price: 1),
        dup,
        dup,
      ],
    );
    expect(() => plan(data, [row('FRA', 'p-fra-new')]), throwsStateError);
  });

  test('la confirmación usa singular con un solo territorio', () async {
    final d = await load(
        manualJson([
          ('USA', 'p-usa-disc', null, '2027-01-31'),
          ('USA', 'p-usa', '2027-01-31', null),
          ('FRA', 'p-fra', null, null),
        ]),
        _emptyAuto,
        _nov29);
    final t = plan(d.data, [row('FRA', 'p-fra-new')]).toText();
    expect(
        t, contains('Se conservan los precios con fecha de 1 territorio: USA'));
    expect(t, isNot(contains('1 territorios')));
  });
}
