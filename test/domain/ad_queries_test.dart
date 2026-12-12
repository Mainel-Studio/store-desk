import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Consultas de anuncios para la CLI y el MCP (spec ingresos-admob, CA8):
// solo leen lo guardado, sin red, y dan los importes por día.

DateTime _d(int m, int d) => DateTime.utc(2026, m, d);

const _local = LocalData(apps: [
  LinkedApp(id: 'L1', name: 'Uno', googlePackage: 'com.a'),
]);

AdHistory _history() => AdHistory(
      publisherId: 'p',
      syncedAt: _d(12, 9),
      apps: {
        'and': AdApp(
            name: 'A',
            platform: AdPlatform.android,
            storeId: 'com.a',
            earnings: MetricSeries(spans: [
              Span(_d(12, 1), _d(12, 1), {'EUR': 1.5}),
              Span(_d(12, 2), _d(12, 2), {'EUR': 0.25}),
            ])),
        'loose': const AdApp(name: 'Suelta'),
      },
    );

void main() {
  late AdHistory? stored;
  DeskQueries queries() => DeskQueries(
        planners: kPricePlanners,
        listing: kListingRequests,
        () async => _local,
        (_) => throw UnimplementedError(),
        readAds: () async => stored,
        writeAds: (h) async => stored = h,
      );

  setUp(() => stored = _history());
  group('adSync', syncTests);

  test('adRevenue: total y días de cada app, y las apps sin asignar', () async {
    final r = await queries().adRevenue(from: _d(12, 1), through: _d(12, 2));
    expect(r.status, 'ok');
    final data = r.data! as Map;
    final app = (data['apps'] as List).single as Map;
    expect(app['appId'], 'L1');
    expect(app['amounts'], {'EUR': 1.75});
    expect(app['estimated'], isFalse);
    expect(app['days'], [
      {
        'date': '2026-12-01',
        'amounts': {'EUR': 1.5}
      },
      {
        'date': '2026-12-02',
        'amounts': {'EUR': 0.25}
      },
    ]);
    expect(data['unassigned'], [
      {'adMobAppId': 'loose', 'name': 'Suelta'}
    ]);
  });

  test('adRevenue de una app concreta; app desconocida es entrada inválida',
      () async {
    final r = await queries()
        .adRevenue(appId: 'L1', from: _d(12, 2), through: _d(12, 2));
    expect(((r.data! as Map)['apps'] as List).single['amounts'], {'EUR': 0.25});
    final bad = await queries()
        .adRevenue(appId: 'nope', from: _d(12, 1), through: _d(12, 2));
    expect(bad.invalidInput, isTrue);
  });

  test('sin histórico de AdMob: error explicativo, sin red', () async {
    stored = null;
    final r = await queries().adRevenue(from: _d(12, 1), through: _d(12, 2));
    expect(r.status, 'error');
    expect(r.issues.single.code, 'admob_not_linked');
  });

  test('días: solo los del periodo, ordenados y sumando apps de AdMob (CA8)',
      () async {
    stored = _history().withLink('loose', 'L1').merge(AdHistory(
          publisherId: 'p',
          apps: {
            'loose': AdApp(
                name: 'Suelta',
                earnings: MetricSeries(spans: [
                  Span(_d(12, 3), _d(12, 3), {'EUR': 9}),
                  Span(_d(12, 2), _d(12, 2), {'EUR': 1}),
                ])),
          },
        ));
    final r = await queries()
        .adRevenue(appId: 'L1', from: _d(12, 2), through: _d(12, 3));
    final app = ((r.data! as Map)['apps'] as List).single as Map;
    expect(app['amounts'], {'EUR': 10.25});
    expect(app['partial'], isFalse);
    expect(app['days'], [
      {
        'date': '2026-12-02',
        'amounts': {'EUR': 1.25}
      },
      {
        'date': '2026-12-03',
        'amounts': {'EUR': 9.0}
      },
    ]);
  });

  test('fecha final anterior a la inicial: entrada inválida', () async {
    final r = await queries().adRevenue(from: _d(12, 2), through: _d(12, 1));
    expect(r.invalidInput, isTrue);
  });

  test('linkAd asocia a mano y se guarda (CA5)', () async {
    final r = await queries().linkAd('loose', 'L1');
    expect(r.status, 'ok');
    expect(stored!.links, {'loose': 'L1'});
    final bad = await queries().linkAd('nope', 'L1');
    expect(bad.invalidInput, isTrue);
  });

  test('linkAd sin app deja de ignorar, como «Sin asociar» en la app',
      () async {
    stored = stored!.withIgnored('loose', true);
    final r = await queries().linkAd('loose', null);
    expect(r.status, 'ok');
    expect(stored!.ignored, isEmpty);
  });
}

class _Source implements AdRevenueSource {
  _Source([this.error]);
  final Object? error;
  @override
  Future<Map<String, AdApp>> listApps() async {
    if (error != null) throw error!;
    return {'and': const AdApp(name: 'A', storeId: 'com.a')};
  }

  @override
  Future<List<AdEarningRow>> networkReport(DateTime f, DateTime t) async => [
        (appId: 'and', appName: null, day: t, currency: 'EUR', amount: 2.0),
      ];
}

void syncTests() {
  AdHistory? stored;
  DeskQueries q(AdRevenueSource? src) => DeskQueries(
        planners: kPricePlanners,
        listing: kListingRequests,
        () async => _local,
        (_) => throw UnimplementedError(),
        readAds: () async => stored,
        writeAds: (h) async => stored = h,
        openAds: () async => src == null ? null : (src, 'p'),
        clock: () => DateTime.utc(2026, 12, 10, 9),
      );

  test('adSync conserva lo guardado y las asociaciones a mano (CA5)', () async {
    stored = _history().withLink('loose', 'L1');
    await q(_Source()).adSync();
    expect(stored!.links, {'loose': 'L1'});
    expect(stored!.apps['and']!.earnings.spans.first.value, {'EUR': 1.5});
    expect(stored!.apps['loose']!.name, 'Suelta');
  });

  test('adSync guarda lo nuevo', () async {
    stored = _history();
    final r = await q(_Source()).adSync();
    expect(r.status, 'ok');
    expect(stored!.syncedAt, DateTime.utc(2026, 12, 10, 9));
    expect(stored!.apps['and']!.earnings.spans.last.value, {'EUR': 2.0});
  });

  test('adSync sin cuenta: admob_not_linked', () async {
    expect((await q(null).adSync()).issues.single.code, 'admob_not_linked');
  });

  test('adSync con enlace revocado: admob_relink y nada cambia (CA6)',
      () async {
    stored = _history();
    final before = stored;
    final r = await q(_Source(
            ApiException.coded(400, const CoreText(CoreCode.adMobRelink))))
        .adSync();
    expect(r.issues.single.code, 'admob_relink');
    expect(stored, same(before));
  });
}
