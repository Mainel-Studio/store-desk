import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

void main() {
  test('finite windows end yesterday and have inclusive dates', () {
    final now = DateTime(2026, 12, 7, 19);
    for (final (period, days) in [
      (PortfolioPeriod.week, 7),
      (PortfolioPeriod.month, 30),
      (PortfolioPeriod.quarter, 90),
      (PortfolioPeriod.year, 365),
    ]) {
      final window = portfolioWindow(period, now);
      expect(window.through, DateTime.utc(2026, 12, 6));
      expect(window.through.difference(window.from).inDays + 1, days);
    }
  });

  test('slices cover the exact requested dates without gaps or overlap', () {
    final now = DateTime(2026, 12, 7);
    for (final p in PortfolioPeriod.values) {
      final w = portfolioWindow(p, now);
      final slices = applePortfolioSlices(w, history: p == PortfolioPeriod.all);
      expect(slices.first.from,
          p == PortfolioPeriod.all ? DateTime.utc(2016) : w.from);
      expect(slices.last.through, w.through);
      for (var i = 1; i < slices.length; i++) {
        expect(slices[i].from.difference(slices[i - 1].through).inDays, 1);
      }
      if (p == PortfolioPeriod.all) {
        expect(slices.first.frequency, 'YEARLY');
        expect(slices.any((s) => s.frequency == 'MONTHLY'), true);
      }
    }
  });

  test('combines currencies, keeps missing separate from known zeros', () {
    final result = PortfolioMetrics.combine([
      const PortfolioMetrics(
          downloads: 0, revenue: Revenue(usd: 5, unconverted: {'AAA': 20})),
      const PortfolioMetrics(
          downloads: 7,
          revenue: Revenue(usd: 6, unconverted: {'AAA': 11, 'BBB': 3})),
      const PortfolioMetrics(),
    ]);
    expect(result.downloads, 7);
    expect(result.downloadsPartial, true);
    expect(result.revenue?.usd, 11);
    expect(result.revenue?.unconverted, {'AAA': 31, 'BBB': 3});
    expect(result.revenuePartial, true);
    final unavailable = PortfolioMetrics.combine([const PortfolioMetrics()]);
    expect(unavailable.downloads, isNull);
    expect(unavailable.revenue, isNull);
  });

  test('uses disjoint Apple yearly, monthly and daily dates for history',
      () async {
    final keys = await TestKeys.generate();
    final hit = <String>{};
    const rows =
        'Apple Identifier\tParent Identifier\tProduct Type Identifier\t'
        'Units\tCustomer Price\tCustomer Currency\tBegin Date\n';
    final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
        httpClient: MockClient((r) async {
      if (r.url.path == '/v1/apps/1') {
        return http.Response('{"data":{"attributes":{"sku":"one"}}}', 200);
      }
      final date = r.url.queryParameters['filter[reportDate]'];
      final frequency = r.url.queryParameters['filter[frequency]'];
      final key = '$frequency:$date';
      expect(hit.add(key), true);
      final (count, start) = switch (key) {
        'YEARLY:2025-01-01' => (30, '01/01/2025'),
        'MONTHLY:2026-01-01' => (4, '01/01/2026'),
        'DAILY:2026-02-06' => (2, '02/06/2026'),
        _ => (0, ''),
      };
      return count == 0
          ? http.Response('{}', 404)
          : http.Response('${rows}1\t\t1\t$count\t1\tUSD\t$start\n', 200);
    }));
    addTearDown(asc.close);
    final result = await readPortfolioOverview(
      data: LocalData(appleVendorNumber: '123', apps: const [
        LinkedApp(id: 'a', name: 'A', appleAppId: '1'),
      ]),
      asc: asc,
      play: null,
      period: PortfolioPeriod.all,
      now: DateTime(2026, 2, 7),
    );
    expect(result.total.downloads, 36);
    expect(result.total.revenue?.usd, 36);
    expect(
        hit,
        containsAll(
            ['YEARLY:2025-01-01', 'MONTHLY:2026-01-01', 'DAILY:2026-02-06']));
    expect(hit, isNot(contains('DAILY:2026-01-01')));
  });

  test('one Apple report serves all apps, bad dates do not enter totals',
      () async {
    final keys = await TestKeys.generate();
    final requests = <String>[];
    const header =
        'Apple Identifier\tParent Identifier\tProduct Type Identifier\t'
        'Units\tCustomer Price\tCustomer Currency\tBegin Date\n';
    final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
        httpClient: MockClient((r) async {
      if (r.url.path == '/v1/salesReports') {
        final date = r.url.queryParameters['filter[reportDate]']!;
        requests.add(date);
        if (date == '2026-12-05') {
          return http.Response(
              '${header}1\t\t1\t300\t2\tUSD\t11/02/2026\n', 200);
        }
        if (date != '2026-12-06') return http.Response('{}', 404);
        return http.Response(
            '${header}1\t\t1\t3.00\t2\tUSD\t12/06/2026\n'
            '2\t\t1\t7\t0\tUSD\t12/06/2026\n'
            '3\tsku-2\tIA1\t2\t5\tUSD\t12/06/2026\n'
            '4\t\t1\t100\t2\tUSD\t12/06/2026\n',
            200);
      }
      return http.Response(
          jsonEncode({
            'data': {
              'attributes': {'sku': 'sku-${r.url.pathSegments.last}'}
            }
          }),
          200);
    }));
    addTearDown(asc.close);
    final result = await readPortfolioOverview(
        data: LocalData(appleVendorNumber: '123', apps: const [
          LinkedApp(id: 'a', name: 'A', appleAppId: '1'),
          LinkedApp(id: 'b', name: 'B', appleAppId: '2'),
          LinkedApp(id: 'duplicate', name: 'Duplicate', appleAppId: '2'),
          LinkedApp(id: 'g', name: 'G', googlePackage: 'com.fake'),
        ]),
        asc: asc,
        play: null,
        period: PortfolioPeriod.week,
        now: DateTime(2026, 12, 7));
    expect(requests, hasLength(7));
    expect(requests.toSet(), hasLength(7));
    expect(result.total.downloads, 10);
    expect(result.total.revenue?.usd, 16);
    expect(result.total.downloadsPartial, true);
    expect(result.total.revenuePartial, true);
    expect(result.apps['g']?[Store.google]?.downloads, isNull);
    expect(result.apps['a']?[Store.apple]?.downloads, 3);
    expect(result.apps['b']?[Store.apple]?.downloads, 7);
    expect(result.apps['duplicate'], isEmpty);
  });
}
