import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Refresco y cifras de anuncios (spec ingresos-admob): qué días se piden,
// qué pasa si falla, cómo se asocian las apps y qué cifra sale por periodo.

DateTime _d(int m, int d) => DateTime.utc(2026, m, d);

class _FakeSource implements AdRevenueSource {
  _FakeSource({this.rows = const [], this.apps = const {}, this.error});
  final List<AdEarningRow> rows;
  final Map<String, AdApp> apps;
  final Object? error;
  final asked = <(DateTime, DateTime)>[];

  @override
  Future<Map<String, AdApp>> listApps() async {
    if (error != null) throw error!;
    return apps;
  }

  @override
  Future<List<AdEarningRow>> networkReport(
      DateTime from, DateTime through) async {
    asked.add((from, through));
    if (error != null) throw error!;
    return rows;
  }
}

AdEarningRow _row(String app, int m, int d, double v) =>
    (appId: app, appName: null, day: _d(m, d), currency: 'EUR', amount: v);

void main() {
  group('syncAds', () {
    test(
        'primera vez pide el histórico entero; luego desde el primer día estimado',
        () async {
      final src = _FakeSource(
        apps: {'a': const AdApp(name: 'A', storeId: 'com.a')},
        rows: [_row('a', 12, 7, 1), _row('a', 12, 8, 2)],
      );
      final first = await syncAds(src, null,
          publisherId: 'p', now: DateTime.utc(2026, 12, 9, 12));
      expect(first.error, isNull);
      expect(src.asked.single.$1, DateTime.utc(2023, 12, 9));
      expect(src.asked.single.$2, _d(12, 9));
      expect(first.history.apps['a']!.name, 'A');
      final spans = first.history.apps['a']!.earnings.spans;
      expect(spans.where((s) => s.value.isNotEmpty).map((s) => s.from),
          [_d(12, 7), _d(12, 8)]);
      expect(spans.first.from, DateTime.utc(2023, 12, 9));
      expect(first.history.syncedAt, DateTime.utc(2026, 12, 9, 12));

      src.asked.clear();
      await syncAds(src, first.history,
          publisherId: 'p', now: DateTime.utc(2026, 12, 10, 12));
      expect(src.asked.single.$1, _d(12, 6));
    });

    test('de madrugada en UTC no pide el día que en AdMob aún no empezó',
        () async {
      final src = _FakeSource();
      await syncAds(src, null,
          publisherId: 'p', now: DateTime.utc(2026, 12, 10, 2));
      expect(src.asked.single.$2, _d(12, 9));
    });

    test('suma filas repetidas del mismo día y app', () async {
      final src = _FakeSource(rows: [_row('a', 12, 1, 1), _row('a', 12, 1, 2)]);
      final r = await syncAds(src, null, publisherId: 'p', now: _d(12, 2));
      expect(
          r.history.apps['a']!.earnings.spans
              .firstWhere((s) => s.from == _d(12, 1))
              .value,
          {'EUR': 3.0});
    });

    test('un día pedido sin filas queda a 0, no vacío', () async {
      final src = _FakeSource(
          apps: {'a': const AdApp(name: 'A')}, rows: [_row('a', 12, 1, 1)]);
      final saved = AdHistory(
          publisherId: 'p',
          apps: {
            'a': AdApp(
                name: 'A',
                earnings: MetricSeries(spans: [
                  Span(_d(11, 30), _d(11, 30), {'EUR': 1})
                ])),
          },
          syncedAt: _d(12, 2));
      final r = await syncAds(src, saved,
          publisherId: 'p', now: DateTime.utc(2026, 12, 2, 13));
      final days = {
        for (final s in r.history.apps['a']!.earnings.spans) s.from: s.value
      };
      expect(days[_d(12, 2)], isEmpty);
      expect(days[_d(12, 1)], {'EUR': 1.0});
    });

    test('un histórico de otra cuenta no se mezcla', () async {
      final saved = AdHistory(
          publisherId: 'otra',
          apps: {
            'x': AdApp(
                name: 'X',
                earnings: MetricSeries(spans: [
                  Span(_d(12, 1), _d(12, 1), {'EUR': 1})
                ])),
          },
          syncedAt: _d(12, 2));
      final src = _FakeSource();
      final r = await syncAds(src, saved,
          publisherId: 'p', now: DateTime.utc(2026, 12, 9, 13));
      expect(r.history.publisherId, 'p');
      expect(r.history.apps, isEmpty);
      expect(src.asked.single.$1, DateTime.utc(2023, 12, 9));
    });

    test('una app que ya no lista AdMob conserva nombre y plataforma',
        () async {
      final saved = AdHistory(
          publisherId: 'p',
          apps: {
            'a': const AdApp(name: 'A', platform: AdPlatform.ios, storeId: '1'),
          },
          syncedAt: _d(12, 2));
      final r = await syncAds(_FakeSource(rows: [_row('a', 12, 2, 1)]), saved,
          publisherId: 'p', now: DateTime.utc(2026, 12, 2, 13));
      final a = r.history.apps['a']!;
      expect((a.name, a.platform, a.storeId), ('A', AdPlatform.ios, '1'));
    });

    test('con fallo conserva lo guardado y devuelve el error (CA6)', () async {
      final saved = AdHistory(
          publisherId: 'p',
          apps: {
            'a': AdApp(
                name: 'A',
                earnings: MetricSeries(spans: [
                  Span(_d(12, 1), _d(12, 1), {'EUR': 1})
                ])),
          },
          syncedAt: _d(12, 2));
      final err = ApiException.coded(400, const CoreText(CoreCode.adMobRelink));
      final r = await syncAds(_FakeSource(error: err), saved,
          publisherId: 'p', now: _d(12, 3));
      expect(r.error, same(err));
      expect(r.history.apps['a']!.earnings.spans.single.value, {'EUR': 1.0});
      expect(r.history.syncedAt, _d(12, 2));
    });
  });

  group('adRevenueByApp', () {
    test('una app ignorada no cuenta: ni sin asignar ni en ingresos', () {
      const apps = [LinkedApp(id: 'L1', name: 'Uno', googlePackage: 'com.a')];
      final h = AdHistory(publisherId: 'p', apps: {
        'linked': AdApp(
            name: 'A',
            platform: AdPlatform.android,
            storeId: 'com.a',
            earnings: MetricSeries(spans: [
              Span(DateTime.utc(2026, 11, 1), DateTime.utc(2026, 11, 1),
                  {'USD': 5.0})
            ])),
        'hidden': const AdApp(name: 'Oculta'),
      });
      final window =
          (from: DateTime.utc(2026, 11, 1), through: DateTime.utc(2026, 11, 1));
      expect(adRevenueByApp(h, apps, window).unassigned.keys, ['hidden']);
      final ignored = h.withIgnored('hidden', true).withIgnored('linked', true);
      final r = adRevenueByApp(ignored, apps, window);
      expect(r.unassigned, isEmpty);
      expect(r.byApp, isEmpty);
    });

    const apps = [
      LinkedApp(id: 'L1', name: 'Uno', googlePackage: 'com.a'),
      LinkedApp(id: 'L2', name: 'Dos', appleAppId: '123'),
    ];
    Span<Map<String, double>> day(int d, double v) =>
        Span(_d(12, d), _d(12, d), {'EUR': v});
    final history = AdHistory(
      publisherId: 'p',
      syncedAt: _d(12, 9),
      apps: {
        'and': AdApp(
            name: 'A',
            platform: AdPlatform.android,
            storeId: 'com.a',
            earnings: MetricSeries(spans: [day(1, 1), day(2, 2)])),
        'ios': AdApp(
            name: 'B',
            platform: AdPlatform.ios,
            storeId: '123',
            earnings: MetricSeries(spans: [day(1, 4)])),
        'loose':
            AdApp(name: 'Suelta', earnings: MetricSeries(spans: [day(1, 8)])),
      },
    );

    test('asocia por id de tienda y suma por app (CA1)', () {
      final r =
          adRevenueByApp(history, apps, (from: _d(12, 1), through: _d(12, 2)));
      expect(r.byApp['L1']!.figure.value, {'EUR': 3.0});
      expect(r.byApp['L2']!.figure.value, {'EUR': 4.0});
      expect(r.byApp['L1']!.estimated, isFalse);
      expect(r.unassigned.keys, ['loose']);
    });

    test('una asociación a mano manda sobre la automática (CA5)', () {
      final r = adRevenueByApp(history.withLink('loose', 'L2'), apps,
          (from: _d(12, 1), through: _d(12, 1)));
      expect(r.byApp['L2']!.figure.value, {'EUR': 12.0});
      expect(r.unassigned, isEmpty);
    });

    test('un enlace a una app que ya no existe deja la app sin asignar', () {
      final r = adRevenueByApp(history.withLink('loose', 'gone'), apps,
          (from: _d(12, 1), through: _d(12, 1)));
      expect(r.unassigned.keys, ['loose']);
    });

    test('periodo que toca los últimos días: estimado (CA4)', () {
      final r =
          adRevenueByApp(history, apps, (from: _d(12, 1), through: _d(12, 8)));
      expect(r.byApp['L1']!.estimated, isTrue);
    });

    test('dos apps de AdMob: parcial si una falla, y el dato más antiguo', () {
      final h = AdHistory(publisherId: 'p', syncedAt: _d(12, 20), apps: {
        'x': AdApp(
            name: 'X',
            platform: AdPlatform.android,
            storeId: 'com.a',
            earnings: MetricSeries(
                spans: [day(1, 1), day(2, 1), day(3, 1)],
                pending: {_d(12, 4), _d(12, 5)})),
        'y': AdApp(
            name: 'Y',
            earnings: MetricSeries(
                spans: [day(1, 1)], failed: {_d(12, 2)}, pending: {_d(12, 3)})),
      }).withLink('y', 'L1');
      final f = adRevenueByApp(h, apps, (from: _d(12, 1), through: _d(12, 5)))
          .byApp['L1']!;
      expect(f.figure.partial, isTrue);
      expect(f.figure.through, _d(12, 1));
      expect(f.sources.toSet(), {'x', 'y'});
    });

    test(
        'id de tienda vacío no casa con nada; plataforma desconocida casa por los dos',
        () {
      final h = AdHistory(publisherId: 'p', apps: {
        'e': const AdApp(name: 'E', storeId: ''),
        'o': const AdApp(name: 'O', storeId: '123'),
      });
      final r = adRevenueByApp(h, const [
        LinkedApp(id: 'Z', name: 'Z', googlePackage: ''),
        ...apps,
      ], (
        from: _d(12, 1),
        through: _d(12, 1)
      ));
      expect(r.unassigned.keys, ['e']);
      expect(r.byApp['L2']!.sources, ['o']);
    });

    test('app sin días en el periodo: valor null, nunca 0', () {
      final r =
          adRevenueByApp(history, apps, (from: _d(11, 1), through: _d(11, 2)));
      expect(r.byApp['L1']!.figure.value, isNull);
    });
  });

  group('adRevenueByAppPlatform', () {
    const apps = [
      LinkedApp(
          id: 'L1', name: 'Uno', appleAppId: '111', googlePackage: 'com.uno'),
      LinkedApp(id: 'L2', name: 'Dos', appleAppId: '222'),
    ];
    Span<Map<String, double>> day(int d, double v) =>
        Span(_d(12, d), _d(12, d), {'USD': v});
    final window = (from: _d(12, 1), through: _d(12, 2));

    test('separa por plataforma: iOS y Android de la misma app, cada uno suyo',
        () {
      final h = AdHistory(publisherId: 'p', syncedAt: _d(12, 9), apps: {
        'ios-1': AdApp(
            name: 'Uno iOS',
            platform: AdPlatform.ios,
            storeId: '111',
            earnings: MetricSeries(spans: [day(1, 4), day(2, 1)])),
        'ios-1b': AdApp(
            name: 'Uno iOS bis',
            platform: AdPlatform.ios,
            storeId: '111',
            earnings: MetricSeries(spans: [day(1, 10)])),
        'and-1': AdApp(
            name: 'Uno Android',
            platform: AdPlatform.android,
            storeId: 'com.uno',
            earnings: MetricSeries(spans: [day(1, 2)])),
      });
      final r = adRevenueByAppPlatform(h, apps, window);
      expect(r.keys, ['L1']);
      expect(r['L1']![AdPlatform.ios]!.figure.value, {'USD': 15.0});
      expect(r['L1']![AdPlatform.ios]!.sources.toSet(), {'ios-1', 'ios-1b'});
      expect(r['L1']![AdPlatform.android]!.figure.value, {'USD': 2.0});
      expect(r['L1']![AdPlatform.android]!.sources, ['and-1']);
    });

    test('una app sin ningún anuncio de una plataforma no tiene esa entrada',
        () {
      final h = AdHistory(publisherId: 'p', apps: {
        'ios-2': AdApp(
            name: 'Dos',
            platform: AdPlatform.ios,
            storeId: '222',
            earnings: MetricSeries(spans: [day(1, 3)])),
      });
      final r = adRevenueByAppPlatform(h, apps, window);
      expect(r['L2']!.keys, [AdPlatform.ios]);
      expect(r['L2']!.containsKey(AdPlatform.android), isFalse);
      expect(r.containsKey('L1'), isFalse);
    });

    test('ignoradas y sin asociar no cuentan', () {
      final h = AdHistory(publisherId: 'p', apps: {
        'ios-1': AdApp(
            name: 'Uno',
            platform: AdPlatform.ios,
            storeId: '111',
            earnings: MetricSeries(spans: [day(1, 4)])),
        'loose': AdApp(
            name: 'Suelta',
            platform: AdPlatform.ios,
            earnings: MetricSeries(spans: [day(1, 8)])),
      }).withIgnored('ios-1', true);
      expect(adRevenueByAppPlatform(h, apps, window), isEmpty);
    });

    test('la asociación a mano decide la app enlazada de cada plataforma', () {
      final h = AdHistory(publisherId: 'p', apps: {
        'loose': AdApp(
            name: 'Suelta',
            platform: AdPlatform.android,
            earnings: MetricSeries(spans: [day(1, 6)])),
      }).withLink('loose', 'L2');
      final r = adRevenueByAppPlatform(h, apps, window);
      expect(r['L2']![AdPlatform.android]!.figure.value, {'USD': 6.0});
    });
  });

  group('adEarningsBySpan', () {
    const apps = [
      LinkedApp(
          id: 'L1', name: 'Uno', appleAppId: '111', googlePackage: 'com.uno'),
    ];
    Span<Map<String, double>> day(int d, Map<String, double> v) =>
        Span(_d(12, d), _d(12, d), v);

    test('suma iOS y Android de las apps enlazadas por tramo, en su moneda',
        () {
      final h = AdHistory(publisherId: 'p', apps: {
        'ios-1': AdApp(
            name: 'Uno iOS',
            platform: AdPlatform.ios,
            storeId: '111',
            earnings: MetricSeries(spans: [
              day(1, {'USD': 4}),
              day(2, {'EUR': 1}),
            ])),
        'and-1': AdApp(
            name: 'Uno Android',
            platform: AdPlatform.android,
            storeId: 'com.uno',
            earnings: MetricSeries(spans: [
              day(1, {'USD': 2, 'EUR': 3})
            ])),
      });
      final r = adEarningsBySpan(h, apps);
      expect(r[(_d(12, 1), _d(12, 1))], {'USD': 6.0, 'EUR': 3.0});
      expect(r[(_d(12, 2), _d(12, 2))], {'EUR': 1.0});
      expect(r.length, 2);
    });

    test(
        'ignoradas, sin asignar y plataformas distintas de iOS y Android no cuentan',
        () {
      final h = AdHistory(publisherId: 'p', apps: {
        'ios-1': AdApp(
            name: 'Uno',
            platform: AdPlatform.ios,
            storeId: '111',
            earnings: MetricSeries(spans: [
              day(1, {'USD': 4})
            ])),
        'loose': AdApp(
            name: 'Suelta',
            platform: AdPlatform.ios,
            earnings: MetricSeries(spans: [
              day(1, {'USD': 8})
            ])),
        'other': AdApp(
            name: 'Otra',
            platform: AdPlatform.other,
            storeId: '111',
            earnings: MetricSeries(spans: [
              day(2, {'USD': 16})
            ])),
      }).withIgnored('ios-1', true);
      expect(adEarningsBySpan(h, apps), isEmpty);
    });

    test('un día de AdMob sin ganancias es un tramo a 0, no un tramo ausente',
        () {
      final h = AdHistory(publisherId: 'p', apps: {
        'ios-1': AdApp(
            name: 'Uno',
            platform: AdPlatform.ios,
            storeId: '111',
            earnings: MetricSeries(spans: [day(1, const {})])),
      });
      final r = adEarningsBySpan(h, apps);
      expect(r.containsKey((_d(12, 1), _d(12, 1))), isTrue);
      expect(r[(_d(12, 1), _d(12, 1))], isEmpty);
    });
  });
}
