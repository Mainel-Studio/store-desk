import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/domain/models.dart';

import '../support/fake_store.dart';

const _pkg = 'com.ejemplo.juego';
const _api = 'https://androidpublisher.googleapis.com/androidpublisher/v3';
const _base = '/androidpublisher/v3/applications/$_pkg';
const _offers = '$_base/oneTimeProducts/gema/purchaseOptions/base/offers';

const _product = StoreProduct(
  store: Store.google,
  kind: ProductKind.iap,
  id: 'gema',
  productId: 'gema',
  name: 'Gema',
  state: 'ACTIVE',
  googleSubId: 'base',
  googleSource: 'onetime',
);

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  PlayClient client(FakeStore s) => PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: s.client);

  group('listOffers', () {
    test(
        'lee el fixture sintético: dos ofertas, estados, fechas y 174 regiones',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _offers, fixture('google/offers_list.json')),
      ]);
      final out = await client(s).listOffers(_pkg, _product);
      expect(out, hasLength(2));
      final a = out[0];
      expect(a.offerId, 'discount-50');
      expect(a.productId, 'demo_supporter_pack');
      expect(a.purchaseOptionId, 'legacy-base');
      expect(a.state, 'ACTIVE');
      expect(a.startTime, '2026-11-15T10:00:00Z');
      expect(a.endTime, '2027-02-01T00:00:00Z');
      expect(a.relativeByRegion, hasLength(174));
      expect(a.relativeByRegion.values.every((v) => v == 0.5), isTrue);
      expect(a.absoluteRegions, isEmpty);
      final b = out[1];
      expect(b.offerId, 'test');
      expect(b.state, 'DRAFT');
      expect(b.startTime, '2026-11-29T15:00:00Z');
      expect(b.endTime, isNull);
      expect(b.relativeByRegion, hasLength(174));
      expect(b.relativeByRegion.values.every((v) => v == 0.2), isTrue);
    });

    test('pide con productId y purchaseOptionId del producto y pageSize',
        () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _offers, '{}', query: {'pageSize': '1000'}),
      ]);
      expect(await client(s).listOffers(_pkg, _product), isEmpty);
      expect(s.to(_offers), hasLength(1));
    });

    test('sin purchaseOptionId usa "-"', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', '$_base/oneTimeProducts/gema/purchaseOptions/-/offers',
            '{}'),
      ]);
      const p = StoreProduct(
          store: Store.google,
          kind: ProductKind.iap,
          id: 'gema',
          productId: 'gema',
          name: 'Gema',
          state: 'ACTIVE',
          googleSource: 'onetime');
      await client(s).listOffers(_pkg, p);
      expect(s.to('$_base/oneTimeProducts/gema/purchaseOptions/-/offers'),
          hasLength(1));
    });

    test('sigue nextPageToken y junta las páginas', () async {
      Map<String, dynamic> offer(String id) => {
            'productId': 'gema',
            'purchaseOptionId': 'base',
            'offerId': id,
            'state': 'ACTIVE',
            'discountedOffer': {'startTime': '2026-12-01T08:00:00Z'},
            'regionalPricingAndAvailabilityConfigs': [
              {'regionCode': 'ES', 'relativeDiscount': 0.3},
              {
                'regionCode': 'JP',
                'absoluteDiscount': {
                  'currencyCode': 'JPY',
                  'units': '100',
                  'nanos': 0
                }
              },
              {'regionCode': 'US', 'noOverride': {}},
            ],
          };
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route(
            'GET',
            _offers,
            jsonEncode({
              'oneTimeProductOffers': [offer('b')]
            }),
            query: {'pageToken': 'T2'}),
        Route(
            'GET',
            _offers,
            jsonEncode({
              'oneTimeProductOffers': [offer('a')],
              'nextPageToken': 'T2'
            })),
      ]);
      final out = await client(s).listOffers(_pkg, _product);
      expect(out.map((o) => o.offerId), ['a', 'b']);
      expect(out.first.relativeByRegion, {'ES': 0.3});
      expect(out.first.absoluteRegions, {'JP'});
      expect(s.to(_offers), hasLength(2));
    });

    test('incluye IDs de preOrder y gameReward para reservarlos', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route(
            'GET',
            _offers,
            jsonEncode({
              'oneTimeProductOffers': [
                {
                  'productId': 'gema',
                  'purchaseOptionId': 'base',
                  'offerId': 'pre',
                  'state': 'ACTIVE',
                  'preOrderOffer': {'startTime': '2026-12-01T08:00:00Z'}
                },
                {
                  'productId': 'gema',
                  'purchaseOptionId': 'base',
                  'offerId': 'rew',
                  'state': 'ACTIVE',
                  'gameRewardOffer': {}
                },
              ]
            })),
      ]);
      final offers = await client(s).listOffers(_pkg, _product);
      expect(offers.map((o) => o.offerId), ['pre', 'rew']);
      expect(offers.where((o) => o.isDiscount), isEmpty);
    });

    Map<String, dynamic> good([Map<String, dynamic>? extra]) => {
          'productId': 'gema',
          'purchaseOptionId': 'base',
          'offerId': 'ok',
          'state': 'ACTIVE',
          'discountedOffer': {'startTime': '2026-12-01T08:00:00Z'},
          ...?extra,
        };
    for (final e in <String, Map<String, dynamic>>{
      'oferta sin offerId': {
        'oneTimeProductOffers': [good()..remove('offerId')]
      },
      'offerId que no es texto': {
        'oneTimeProductOffers': [
          good({'offerId': 5})
        ]
      },
      'elemento que no es objeto': {
        'oneTimeProductOffers': ['x']
      },
      'lista que no es lista': {'oneTimeProductOffers': 'x'},
      'startTime que no es texto': {
        'oneTimeProductOffers': [
          good({
            'discountedOffer': {'startTime': 5}
          })
        ]
      },
      'endTime que no es texto': {
        'oneTimeProductOffers': [
          good({
            'discountedOffer': {
              'startTime': '2026-12-01T08:00:00Z',
              'endTime': []
            }
          })
        ]
      },
      'región sin regionCode': {
        'oneTimeProductOffers': [
          good({
            'regionalPricingAndAvailabilityConfigs': [
              {'relativeDiscount': 0.3}
            ]
          })
        ]
      },
      'configuración que no es objeto': {
        'oneTimeProductOffers': [
          good({
            'regionalPricingAndAvailabilityConfigs': [1]
          })
        ]
      },
      'relativeDiscount que no es número': {
        'oneTimeProductOffers': [
          good({
            'regionalPricingAndAvailabilityConfigs': [
              {'regionCode': 'ES', 'relativeDiscount': 'x'}
            ]
          })
        ]
      },
      'nextPageToken que no es texto': {
        'oneTimeProductOffers': [],
        'nextPageToken': 7
      },
    }.entries) {
      test('respuesta malformada -> ApiException: ${e.key}', () async {
        final s = FakeStore([
          Route('POST', '/token', googleToken()),
          Route('GET', _offers, jsonEncode(e.value)),
        ]);
        await expectLater(
            client(s).listOffers(_pkg, _product),
            throwsA(isA<ApiException>().having((x) => x.message, 'message',
                startsWith('Respuesta inesperada de Google Play'))));
      });
    }

    test('pageToken con + y = se codifica en la consulta', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _offers, '{}', query: {'pageToken': 'a+b=='}),
        Route('GET', _offers,
            jsonEncode({'oneTimeProductOffers': [], 'nextPageToken': 'a+b=='})),
      ]);
      await client(s).listOffers(_pkg, _product);
      final second = s.to(_offers).last;
      expect(second.url.query, contains('pageToken=a%2Bb%3D%3D'));
      expect(second.url.queryParameters['pageToken'], 'a+b==');
    });

    test('nextPageToken vacío termina tras una página', () async {
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('GET', _offers,
            jsonEncode({'oneTimeProductOffers': [], 'nextPageToken': ''})),
      ]);
      await client(s).listOffers(_pkg, _product);
      expect(s.to(_offers), hasLength(1));
    });

    test('legacy y suscripción devuelven [] sin ninguna petición', () async {
      final s = FakeStore([]);
      const legacy = StoreProduct(
          store: Store.google,
          kind: ProductKind.iap,
          id: 'gema',
          productId: 'gema',
          name: 'Gema',
          state: 'active',
          googleSource: 'legacy');
      const sub = StoreProduct(
          store: Store.google,
          kind: ProductKind.subscription,
          id: 'pro',
          productId: 'pro',
          name: 'Pro',
          state: 'ACTIVE',
          googleSubId: 'mensual');
      expect(await client(s).listOffers(_pkg, legacy), isEmpty);
      expect(await client(s).listOffers(_pkg, sub), isEmpty);
      expect(s.requests, isEmpty);
    });

    for (final status in [403, 500]) {
      test('HTTP $status -> ApiException con el mensaje de la tienda',
          () async {
        final s = FakeStore([
          Route('POST', '/token', googleToken()),
          Route(
              'GET',
              _offers,
              jsonEncode({
                'error': {
                  'code': status,
                  'message': 'Mensaje de Google $status'
                }
              }),
              status: status),
        ]);
        await expectLater(
            client(s).listOffers(_pkg, _product),
            throwsA(isA<ApiException>()
                .having((e) => e.status, 'status', status)
                .having(
                    (e) => e.message, 'message', 'Mensaje de Google $status')));
      });
    }
  });

  group('offerUpsertRequest', () {
    WriteRequest build({
      String offerId = 'sd-20261201-30',
      String start = '2026-12-01T08:00:00Z',
      String end = '2026-12-08T08:00:00Z',
      List<GoogleOfferRegion>? regions,
      Iterable<String> existing = const [],
    }) =>
        PlayClient.offerUpsertRequest(
          pkg: _pkg,
          productId: 'gema',
          purchaseOptionId: 'base',
          offerId: offerId,
          startTime: start,
          endTime: end,
          regions: regions ??
              const [
                GoogleOfferRegion('ES', relativeDiscount: 0.3),
                GoogleOfferRegion('JP', absoluteDiscount: 700, currency: 'JPY'),
              ],
          regionsVersion: '2025/03',
          existingIds: existing,
        );

    test('cuerpo y URL exactos', () {
      final w = build();
      expect(w.method, 'POST');
      expect(
          w.url,
          '$_api/applications/$_pkg/oneTimeProducts/gema'
          '/purchaseOptions/base/offers:batchUpdate');
      expect(w.body, {
        'requests': [
          {
            'oneTimeProductOffer': {
              'packageName': _pkg,
              'productId': 'gema',
              'purchaseOptionId': 'base',
              'offerId': 'sd-20261201-30',
              'discountedOffer': {
                'startTime': '2026-12-01T08:00:00Z',
                'endTime': '2026-12-08T08:00:00Z',
              },
              'regionalPricingAndAvailabilityConfigs': [
                {
                  'regionCode': 'ES',
                  'availability': 'AVAILABLE',
                  'relativeDiscount': 0.3,
                },
                {
                  'regionCode': 'JP',
                  'availability': 'AVAILABLE',
                  'absoluteDiscount': {
                    'currencyCode': 'JPY',
                    'units': '700',
                    'nanos': 0
                  },
                },
              ],
            },
            'updateMask':
                'discountedOffer,regionalPricingAndAvailabilityConfigs',
            'regionsVersion': {'version': '2025/03'},
            'allowMissing': true,
          }
        ]
      });
    });

    test('codifica los segmentos de la ruta', () {
      final w = PlayClient.offerUpsertRequest(
        pkg: _pkg,
        productId: 'a/b',
        purchaseOptionId: 'c d',
        offerId: 'sd-20261201-30',
        startTime: '2026-12-01T08:00:00Z',
        endTime: '2026-12-08T08:00:00Z',
        regions: const [GoogleOfferRegion('ES', relativeDiscount: 0.3)],
        regionsVersion: 'v',
        existingIds: const [],
      );
      expect(w.url, contains('/oneTimeProducts/a%2Fb/purchaseOptions/c%20d/'));
    });

    final bad = <String, void Function()>{
      'offerId con mayúsculas': () => build(offerId: 'Sd-1'),
      'offerId vacío': () => build(offerId: ''),
      'offerId de la consola (discount-50)': () =>
          build(offerId: 'discount-50'),
      'offerId de la consola (test)': () => build(offerId: 'test'),
      'offerId sd con porcentaje de 3 cifras': () =>
          build(offerId: 'sd-20261201-100'),
      'sd con fecha imposible (mes 13)': () => build(offerId: 'sd-20261301-30'),
      'sd con 99999999': () => build(offerId: 'sd-99999999-0-0'),
      'sd con porcentaje con cero a la izquierda': () =>
          build(offerId: 'sd-20261201-05'),
      'sd con sufijo 1': () => build(offerId: 'sd-20261201-30-1'),
      'id ya existente': () =>
          build(offerId: 'sd-20261201-30', existing: const ['sd-20261201-30']),
      'absoluto >= 1e9': () => build(regions: const [
            GoogleOfferRegion('US', absoluteDiscount: 1e9, currency: 'USD')
          ]),
      'absoluto 1e17': () => build(regions: const [
            GoogleOfferRegion('US', absoluteDiscount: 1e17, currency: 'USD')
          ]),
      'absoluto 1e306': () => build(regions: const [
            GoogleOfferRegion('US', absoluteDiscount: 1e306, currency: 'USD')
          ]),
      'offerId sd con fecha corta': () => build(offerId: 'sd-2026121-30'),
      'offerId sd con sufijo de 3 cifras': () =>
          build(offerId: 'sd-20261201-30-100'),
      'absoluto que redondea a cero': () => build(regions: const [
            GoogleOfferRegion('US', absoluteDiscount: 0.0004, currency: 'USD')
          ]),
      'absoluto infinito': () => build(regions: const [
            GoogleOfferRegion('US',
                absoluteDiscount: double.infinity, currency: 'USD')
          ]),
      'absoluto NaN': () => build(regions: const [
            GoogleOfferRegion('US',
                absoluteDiscount: double.nan, currency: 'USD')
          ]),
      'moneda vacía': () => build(regions: const [
            GoogleOfferRegion('US', absoluteDiscount: 5, currency: '')
          ]),
      'inicio con fecha imposible': () => build(start: '2026-13-45T25:61:61Z'),
      'fin con 30 de febrero': () => build(end: '2027-02-30T00:00:00Z'),
      'offerId empieza por guion': () => build(offerId: '-sd'),
      'offerId con guion bajo': () => build(offerId: 'sd_1'),
      'relativo 0': () =>
          build(regions: const [GoogleOfferRegion('ES', relativeDiscount: 0)]),
      'relativo 1': () =>
          build(regions: const [GoogleOfferRegion('ES', relativeDiscount: 1)]),
      'relativo negativo': () => build(
          regions: const [GoogleOfferRegion('ES', relativeDiscount: -0.1)]),
      'absoluto 0': () => build(regions: const [
            GoogleOfferRegion('JP', absoluteDiscount: 0, currency: 'JPY')
          ]),
      'absoluto sin moneda': () =>
          build(regions: const [GoogleOfferRegion('JP', absoluteDiscount: 5)]),
      'relativo y absoluto a la vez': () => build(regions: const [
            GoogleOfferRegion('JP',
                relativeDiscount: 0.2, absoluteDiscount: 5, currency: 'JPY')
          ]),
      'ni relativo ni absoluto': () =>
          build(regions: const [GoogleOfferRegion('JP')]),
      'sin regiones': () => build(regions: const []),
      'región duplicada': () => build(regions: const [
            GoogleOfferRegion('ES', relativeDiscount: 0.3),
            GoogleOfferRegion('ES', relativeDiscount: 0.4),
          ]),
      'inicio sin Z': () => build(start: '2026-12-01T08:00:00'),
      'inicio con milisegundos': () => build(start: '2026-12-01T08:00:00.000Z'),
      'fin con offset': () => build(end: '2026-12-08T08:00:00+01:00'),
      'fin igual al inicio': () => build(end: '2026-12-01T08:00:00Z'),
      'fin anterior al inicio': () => build(end: '2026-11-30T08:00:00Z'),
    };
    bad.forEach((name, f) {
      test('ArgumentError: $name', () {
        expect(f, throwsArgumentError);
      });
    });
  });

  group('activate / deactivate', () {
    test('activate', () {
      final w = PlayClient.activateRequest(
          pkg: _pkg,
          productId: 'gema',
          purchaseOptionId: 'base',
          offerId: 'sd-20261201-30');
      expect(w.method, 'POST');
      expect(w.url,
          '$_api/applications/$_pkg/oneTimeProducts/gema/purchaseOptions/base/offers/sd-20261201-30:activate');
      expect(w.body, isEmpty);
    });

    test('deactivate', () {
      final w = PlayClient.deactivateRequest(
          pkg: _pkg,
          productId: 'gema',
          purchaseOptionId: 'base',
          offerId: 'sd-20261201-30');
      expect(w.method, 'POST');
      expect(w.url,
          '$_api/applications/$_pkg/oneTimeProducts/gema/purchaseOptions/base/offers/sd-20261201-30:deactivate');
      expect(w.body, isEmpty);
    });

    test('activate solo acepta ids de Store Desk', () {
      for (final id in ['discount-50', 'test']) {
        expect(
            () => PlayClient.activateRequest(
                pkg: _pkg,
                productId: 'gema',
                purchaseOptionId: 'base',
                offerId: id),
            throwsArgumentError);
      }
      expect(
          PlayClient.activateRequest(
                  pkg: _pkg,
                  productId: 'gema',
                  purchaseOptionId: 'base',
                  offerId: 'sd-20261201-30-2')
              .url,
          endsWith('/offers/sd-20261201-30-2:activate'));
    });

    test('deactivate acepta ofertas de la consola', () {
      for (final id in ['discount-50', 'test']) {
        final w = PlayClient.deactivateRequest(
            pkg: _pkg,
            productId: 'gema',
            purchaseOptionId: 'base',
            offerId: id);
        expect(w.url, endsWith('/offers/$id:deactivate'));
      }
    });

    test('deactivate: 63 caracteres sí, 64 no', () {
      PlayClient.deactivateRequest(
          pkg: _pkg,
          productId: 'gema',
          purchaseOptionId: 'base',
          offerId: 'a' * 63);
      expect(
          () => PlayClient.deactivateRequest(
              pkg: _pkg,
              productId: 'gema',
              purchaseOptionId: 'base',
              offerId: 'a' * 64),
          throwsArgumentError);
    });

    test('offerId inválido lanza ArgumentError', () {
      expect(
          () => PlayClient.activateRequest(
              pkg: _pkg,
              productId: 'gema',
              purchaseOptionId: 'base',
              offerId: 'A/B'),
          throwsArgumentError);
      expect(
          () => PlayClient.deactivateRequest(
              pkg: _pkg,
              productId: 'gema',
              purchaseOptionId: 'base',
              offerId: ''),
          throwsArgumentError);
    });
  });

  group('discountOfferId', () {
    final day = DateTime.utc(2026, 12, 1);
    test('formato sd-aaaammdd-pct', () {
      expect(PlayClient.discountOfferId(day, 30, existingIds: const []),
          'sd-20261201-30');
      expect(
          PlayClient.discountOfferId(DateTime.utc(2027, 1, 9), 5,
              existingIds: const []),
          'sd-20270109-5');
    });

    test('sin colisión ignora otros ids', () {
      expect(
          PlayClient.discountOfferId(day, 30,
              existingIds: ['discount-50', 'sd-20261201-31']),
          'sd-20261201-30');
    });

    test('una y dos colisiones añaden sufijo', () {
      expect(
          PlayClient.discountOfferId(day, 30, existingIds: ['sd-20261201-30']),
          'sd-20261201-30-2');
      expect(
          PlayClient.discountOfferId(day, 30,
              existingIds: ['sd-20261201-30', 'sd-20261201-30-2']),
          'sd-20261201-30-3');
    });

    test('-99 cuando -2..-98 están ocupados', () {
      final taken = [
        'sd-20261201-30',
        for (var i = 2; i <= 98; i++) 'sd-20261201-30-$i'
      ];
      expect(PlayClient.discountOfferId(day, 30, existingIds: taken),
          'sd-20261201-30-99');
    });

    test('id existente ACTIVE: el helper da -2 y el upsert rechaza el viejo',
        () {
      expect(
          PlayClient.discountOfferId(day, 30, existingIds: ['sd-20261201-30']),
          'sd-20261201-30-2');
    });

    test('sufijos agotados -> ArgumentError', () {
      final all = [
        'sd-20261201-30',
        for (var i = 2; i <= 99; i++) 'sd-20261201-30-$i'
      ];
      expect(() => PlayClient.discountOfferId(day, 30, existingIds: all),
          throwsArgumentError);
    });

    for (final pct in [0, 100, -5]) {
      test('porcentaje $pct -> ArgumentError', () {
        expect(
            () => PlayClient.discountOfferId(day, pct, existingIds: const []),
            throwsArgumentError);
      });
    }

    test('el id resultante lo acepta offerUpsertRequest', () {
      final id =
          PlayClient.discountOfferId(day, 99, existingIds: ['sd-20261201-99']);
      PlayClient.offerUpsertRequest(
          pkg: _pkg,
          productId: 'gema',
          purchaseOptionId: 'base',
          offerId: id,
          startTime: '2026-12-01T08:00:00Z',
          endTime: '2026-12-08T08:00:00Z',
          regions: const [GoogleOfferRegion('ES', relativeDiscount: 0.3)],
          regionsVersion: 'v',
          existingIds: const []);
    });
  });

  group('send', () {
    test('envía exactamente la URL y el cuerpo construidos', () async {
      final w = PlayClient.offerUpsertRequest(
        pkg: _pkg,
        productId: 'gema',
        purchaseOptionId: 'base',
        offerId: 'sd-20261201-30',
        startTime: '2026-12-01T08:00:00Z',
        endTime: '2026-12-08T08:00:00Z',
        regions: const [GoogleOfferRegion('ES', relativeDiscount: 0.3)],
        regionsVersion: '2025/03',
        existingIds: const [],
      );
      final s = FakeStore([
        Route('POST', '/token', googleToken()),
        Route('POST', '$_offers:batchUpdate', '{}'),
        Route('POST', '$_offers/sd-20261201-30:activate', '{}'),
      ]);
      final c = client(s);
      await c.send(w);
      final sent = s.to('$_offers:batchUpdate');
      expect(sent, hasLength(1));
      expect(sent.single.url.toString(), w.url);
      expect(jsonDecode(sent.single.body), w.body);

      await c.send(PlayClient.activateRequest(
          pkg: _pkg,
          productId: 'gema',
          purchaseOptionId: 'base',
          offerId: 'sd-20261201-30'));
      expect(s.to('$_offers/sd-20261201-30:activate'), hasLength(1));
    });
  });
}
