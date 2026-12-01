import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/countries.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/pricing_service.dart';

import '../support/fake_store.dart';

// CA-7: aplicar precios normales en un IAP de Apple no puede borrar ni volver
// permanente un cambio de precio con fecha (temporal activo o programado).
// Los datos son respuestas sintéticas con el formato de App Store Connect servidas
// con FakeStore; la fecha de hoy se fija para que el test no caduque.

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
final _today = DateTime.utc(2026, 11, 29, 12);

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  Future<ProductPricingData> load(String manualBody, String autoBody) async {
    final s = FakeStore([
      Route('GET', _manual, manualBody),
      Route('GET', _automatic, autoBody),
    ]);
    final asc = AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
        httpClient: s.client);
    final cur = <String, String>{for (final c in kCountries) c.iso3: 'USD'};
    final r = await asc.readPrices(_iap, cur, nowUtc: _today);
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
      appleSchedule: r.schedule,
    );
  }

  PriceRow row(String iso2, String iso3, String point) => PriceRow(
      iso2: iso2,
      iso3: iso3,
      country: iso2,
      region: '',
      plr: 1,
      factor: 1,
      proposed: const LocalPrice(1.29, 'EUR', 2),
      proposedApplePointId: point);

  WritePlan plan(ProductPricingData d, List<PriceRow> sel) => planChanges(
      product: _iap,
      data: d,
      selected: sel,
      app: _app,
      local: const LocalData());

  /// "punto|startDate|endDate" de cada entrada que lleva la petición, ordenado.
  List<String> sent(WritePlan p) => [
        for (final i in p.writes.single.request.body['included'] as List)
          '${i['relationships']['inAppPurchasePricePoint']['data']['id']}'
              '|${i['attributes']['startDate']}|${i['attributes']['endDate']}'
      ]..sort();

  String key(Map e) =>
      '${e['relationships']['inAppPurchasePricePoint']['data']['id']}'
      '|${e['attributes']['startDate']}|${e['attributes']['endDate']}';

  group('temporal activo (fixture sintético)', () {
    final fixtureJson =
        jsonDecode(fixture('apple/schedule_temporary_manual.json')) as Map;
    final entries = (fixtureJson['data'] as List).cast<Map>();

    test('seleccionar solo territorios con fecha: no se envía nada y se omiten',
        () async {
      final d = await load(jsonEncode(fixtureJson),
          fixture('apple/schedule_temporary_automatic.json'));
      final p = plan(d, [row('ES', 'ESP', 'p-esp-new')]);
      expect(p.writes, isEmpty,
          reason: 'reenviar el calendario sin cambios no aporta nada');
      expect(p.skipped.map((s) => (s.$1.iso3, s.$2.es)), [('ESP', _reason)]);
    });

    test('con un territorio sin fecha: el calendario conserva todas las fechas',
        () async {
      // ESP pasa a precio permanente; el resto sigue con su temporal.
      final modified = jsonDecode(jsonEncode(fixtureJson)) as Map;
      for (final e in (modified['data'] as List).cast<Map>()) {
        if (e['relationships']['territory']['data']['id'] == 'ESP') {
          e['attributes']['endDate'] = null;
        }
      }
      final d = await load(jsonEncode(modified),
          fixture('apple/schedule_temporary_automatic.json'));
      final p = plan(d, [
        row('ES', 'ESP', 'p-esp-new'),
        row('JP', 'JPN', 'p-jpn-new'),
      ]);

      final expected = [
        for (final e in entries)
          if (e['relationships']['territory']['data']['id'] != 'ESP') key(e),
        'p-esp-new|null|null',
      ]..sort();
      expect(sent(p), expected);
      // El territorio base conserva su precio normal programado.
      expect(sent(p), contains(endsWith('|2027-01-31|null')));
      expect(sent(p).where((k) => k.endsWith('|null|null')).toList(),
          ['p-esp-new|null|null'],
          reason: 'ningún territorio con fecha se envía sin fechas');
      expect(p.writes.single.rows.map((r) => r.iso3), ['ESP']);
      expect(p.skipped.map((s) => (s.$1.iso3, s.$2.es)), [('JPN', _reason)]);
    });
  });

  test('temporal programado: las tres entradas se reenvían sin cambios',
      () async {
    final d = await load(fixture('apple/schedule_future_temporary_manual.json'),
        jsonEncode({'data': [], 'included': []}));
    final p = plan(d, [
      row('FR', 'FRA', 'p-fra-new'),
      row('ES', 'ESP', 'p-esp-new'),
    ]);
    expect(
        sent(p),
        [
          'p-fra-new|null|null',
          'pp-esp-0.99|2026-12-01|2026-12-09',
          'pp-esp-1.99|2026-12-09|null',
          'pp-esp-1.99|null|2026-12-01',
          'pp-usa-1.99|null|null',
        ]..sort());
    expect(p.skipped.map((s) => (s.$1.iso3, s.$2.es)), [('ESP', _reason)]);
  });

  test('sin entradas con fecha: el cuerpo es el de la Fase 3', () async {
    String manual() => jsonEncode({
          'data': [
            for (final (id, terr, point, start) in [
              ('m-usa', 'USA', 'pp-usa-1.99', '2020-01-01'),
              ('m-fra', 'FRA', 'pp-fra-1.99', null),
            ])
              {
                'type': 'inAppPurchasePrices',
                'id': id,
                'attributes': {'startDate': start, 'endDate': null},
                'relationships': {
                  'inAppPurchasePricePoint': {
                    'data': {'type': 'inAppPurchasePricePoints', 'id': point}
                  },
                  'territory': {
                    'data': {'type': 'territories', 'id': terr}
                  }
                }
              }
          ],
          'included': [
            for (final (p, c) in [
              ('pp-usa-1.99', '1.99'),
              ('pp-fra-1.99', '1.99')
            ])
              {
                'type': 'inAppPurchasePricePoints',
                'id': p,
                'attributes': {'customerPrice': c}
              }
          ]
        });
    final d = await load(manual(), fixture('apple/automatic_prices.json'));
    final p = plan(d, [row('FR', 'FRA', 'p-fra-new')]);
    final expected = AscClient.iapPricesRequest(
        'iap1', 'USA', {'USA': 'pp-usa-1.99', 'FRA': 'p-fra-new'});
    expect(p.writes.single.request.body, expected.body);
    expect(p.writes.single.request.url, expected.url);
    expect(p.skipped, isEmpty);
  });
}
