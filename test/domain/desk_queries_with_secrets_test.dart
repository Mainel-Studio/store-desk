import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Las consultas que usa el MCP de la app (spec mcp-en-ajustes): el catálogo,
// el histórico de AdMob y las credenciales llegan de la propia app, no del
// llavero ni de las carpetas de la CLI. Así funciona igual en Windows.

DateTime _d(int m, int d) => DateTime.utc(2026, m, d);

const _local = LocalData(apps: [
  LinkedApp(id: 'L1', name: 'Uno', appleAppId: '123', googlePackage: 'com.a'),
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
            ])),
        'loose': const AdApp(name: 'Suelta'),
      },
    );

void main() {
  late List<String> asked;
  late LocalAdHistory ads;

  DeskQueries queries() => DeskQueries.withSecrets(
        readCatalog: () async => _local,
        readSecret: (account) async {
          asked.add(account);
          return null;
        },
        ads: ads,
      );

  setUp(() async {
    asked = [];
    ads = LocalAdHistory(MemoryReportCacheStore(), () async => 'p');
    await ads.write(_history());
  });

  test('lee el histórico de AdMob que se le da', () async {
    final r = await queries().adRevenue(from: _d(12, 1), through: _d(12, 1));
    expect(r.status, 'ok');
    final app = ((r.data! as Map)['apps'] as List).single as Map;
    expect(app['appId'], 'L1');
    expect(app['amounts'], {'EUR': 1.5});
  });

  test('guarda en ese mismo histórico', () async {
    final r = await queries().linkAd('loose', 'L1');
    expect(r.status, 'ok');
    expect((await ads.read())!.links['loose'], 'L1');
  });

  test('abre las tiendas con las credenciales que se le dan', () async {
    await queries().listProducts('L1');
    expect(
        asked,
        containsAll([
          'apple.issuer',
          'apple.keyId',
          'apple.p8',
          'google.serviceAccount'
        ]));
  });
}
