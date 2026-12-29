import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../core/overview_test.dart' show appleRow, tsv;
import '../support/fake_store.dart';

// Histórico local en la app (spec historico-local-metricas): la primera vez
// se descarga y se guarda; cambiar de periodo no pide nada a la tienda; al
// volver a abrir se lee del disco; Actualizar pide lo que puede cambiar.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

String _us(DateTime d) => '${d.month.toString().padLeft(2, '0')}/'
    '${d.day.toString().padLeft(2, '0')}/${d.year}';

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  const data = LocalData(
      appleVendorNumber: '85',
      apps: [LinkedApp(id: 'a', name: 'A', appleAppId: '1')]);

  test('los periodos filtran el histórico guardado sin pedir nada a la tienda',
      () async {
    final sales = <String>[];
    final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
        retryDelay: (_) async {}, httpClient: MockClient((r) async {
      if (r.url.host == 'itunes.apple.com') {
        return http.Response(
            '{"results":[{"averageUserRating":4.5,"userRatingCount":9}]}', 200);
      }
      if (r.url.path == '/v1/apps/1') {
        return http.Response('{"data":{"attributes":{"sku":"sku1"}}}', 200);
      }
      final date = r.url.queryParameters['filter[reportDate]']!;
      final frequency = r.url.queryParameters['filter[frequency]']!;
      sales.add('$frequency:$date');
      if (frequency != 'DAILY') return http.Response('{}', 404);
      final d = DateTime.parse(date);
      if (!d.isBefore(DateTime(2026, 12, 7))) return http.Response('{}', 404);
      return http.Response(
          tsv([appleRow('1', '1', '2', '0', 'USD', _us(d))]), 200);
    }));
    addTearDown(asc.close);
    final cache = MemoryReportCacheStore();
    var now = DateTime(2026, 12, 8, 10);

    ProviderContainer open() {
      final container = ProviderContainer(overrides: [
        localStoreProvider.overrideWithValue(_MemoryStore(data)),
        credentialsProvider.overrideWith(_NoCredentials.new),
        ascClientProvider.overrideWithValue(asc),
        playClientProvider.overrideWithValue(null),
        overviewClockProvider.overrideWithValue(() => now),
        reportLibraryProvider
            .overrideWithValue(ReportLibrary(store: cache, clock: () => now)),
      ]);
      addTearDown(container.dispose);
      return container;
    }

    Future<PortfolioMetrics> figures(
        ProviderContainer c, PortfolioPeriod period) async {
      final provider = portfolioOverviewProvider(period);
      final sub = c.listen(provider, (_, __) {});
      addTearDown(sub.close);
      return (await c.read(provider.future)).apps['a']![Store.apple]!;
    }

    // Primera apertura: se descarga todo el histórico una vez.
    final first = open();
    final month = await figures(first, PortfolioPeriod.month);
    expect(month.downloads, 58); // del 8 nov al 6 dic, 2 al día
    expect(month.downloadsThrough, DateTime.utc(2026, 12, 6));
    expect(month.downloadsPartial, false);
    expect(month.rating?.count, 9);
    expect(sales, isNotEmpty);
    expect(cache.entries[appleReportSpace('85')]!.keys,
        contains('metrics-history'));

    // Cambiar de periodo solo filtra.
    final asked = sales.length;
    expect((await figures(first, PortfolioPeriod.week)).downloads, 12);
    expect((await figures(first, PortfolioPeriod.quarter)).downloads, 178);
    await figures(first, PortfolioPeriod.year);
    await figures(first, PortfolioPeriod.all);
    expect(sales, hasLength(asked));

    // Otra apertura poco después: lo guardado, sin red.
    now = now.add(const Duration(minutes: 10));
    final second = open();
    expect((await figures(second, PortfolioPeriod.month)).downloads, 58);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(sales, hasLength(asked));

    // Actualizar: solo los días que aún pueden cambiar.
    sales.clear();
    await second.read(metricsHistoryProvider.notifier).sync(force: true);
    expect(sales, isNotEmpty);
    // (Aquí Apple no tiene informe del año en el que empiezan los diarios,
    // así que ese año se vuelve a preguntar.)
    expect(
        sales.every(
            (s) => s.startsWith('DAILY:2026-12-0') || s == 'YEARLY:2025-01-01'),
        true,
        reason: '$sales');
    expect(second.read(metricsSyncingProvider), false);
    expect(second.read(metricsSyncErrorProvider), isEmpty);
  });

  test('al enlazar otra app se pide su histórico sin pulsar Actualizar',
      () async {
    final asked = <String>[];
    final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
        retryDelay: (_) async {}, httpClient: MockClient((r) async {
      if (r.url.path.startsWith('/v1/apps/')) asked.add(r.url.path);
      return http.Response('{}', 404);
    }));
    addTearDown(asc.close);
    final now = DateTime(2026, 12, 8, 10);
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(_MemoryStore(data)),
      credentialsProvider.overrideWith(_NoCredentials.new),
      ascClientProvider.overrideWithValue(asc),
      playClientProvider.overrideWithValue(null),
      overviewClockProvider.overrideWithValue(() => now),
      reportLibraryProvider.overrideWithValue(
          ReportLibrary(store: MemoryReportCacheStore(), clock: () => now)),
    ]);
    addTearDown(c.dispose);
    c.listen(metricsHistoryProvider, (_, __) {});
    await c.read(metricsHistoryProvider.future);
    expect(asked, isNot(contains('/v1/apps/2')));
    await c
        .read(localDataProvider.notifier)
        .upsertApp(const LinkedApp(id: 'b', name: 'B', appleAppId: '2'));
    for (var i = 0; i < 50 && !asked.contains('/v1/apps/2'); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(asked, contains('/v1/apps/2'));
  });

  test('un histórico dañado en disco se descarga de nuevo', () async {
    final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
        retryDelay: (_) async {},
        httpClient: MockClient((r) async => http.Response('{}', 404)));
    addTearDown(asc.close);
    final now = DateTime(2026, 12, 8, 10);
    final cache = MemoryReportCacheStore()
      ..entries[appleReportSpace('85')] = {'metrics-history': '{roto'};
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(_MemoryStore(data)),
      credentialsProvider.overrideWith(_NoCredentials.new),
      ascClientProvider.overrideWithValue(asc),
      playClientProvider.overrideWithValue(null),
      overviewClockProvider.overrideWithValue(() => now),
      reportLibraryProvider
          .overrideWithValue(ReportLibrary(store: cache, clock: () => now)),
    ]);
    addTearDown(c.dispose);
    final sub = c.listen(metricsHistoryProvider, (_, __) {});
    addTearDown(sub.close);
    final history = await c.read(metricsHistoryProvider.future);
    expect(history.apple?.syncedAt, now);
    expect(cache.entries[appleReportSpace('85')]!['metrics-history'],
        isNot('{roto'));
  });
}
