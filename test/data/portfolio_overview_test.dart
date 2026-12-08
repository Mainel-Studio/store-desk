import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

void main() {
  test('finite windows end today with the requested day offset', () {
    final now = DateTime(2026, 12, 7, 19);
    for (final (period, days) in [
      (PortfolioPeriod.week, 7),
      (PortfolioPeriod.month, 30),
      (PortfolioPeriod.quarter, 90),
      (PortfolioPeriod.year, 365),
    ]) {
      final window = portfolioWindow(period, now);
      expect(window.through, DateTime.utc(2026, 12, 7));
      expect(window.through.difference(window.from).inDays, days);
    }
  });

  test('calendar year clamps leap day and dates are local calendar labels', () {
    final w = portfolioWindow(PortfolioPeriod.year, DateTime(2024, 2, 29, 23));
    expect(w.from, DateTime.utc(2023, 2, 28));
    expect(w.through, DateTime.utc(2024, 2, 29));
  });

  test('an account with no readable reports has no historical bounds',
      () async {
    final result = await readPortfolioOverview(
      data: LocalData(
          apps: const [LinkedApp(id: 'a', name: 'A', appleAppId: '1')]),
      asc: null,
      play: null,
      now: DateTime(2026, 12, 7),
      period: PortfolioPeriod.all,
    );
    expect(result.availableWindow, isNull);
    expect(result.total.downloads, isNull);
  });

  test('slices cover the exact requested dates without gaps or overlap', () {
    final now = DateTime(2026, 12, 7);
    for (final p in PortfolioPeriod.values) {
      final w = portfolioWindow(p, now);
      final slices = applePortfolioSlices(w, history: p == PortfolioPeriod.all);
      expect(slices.first.from,
          p == PortfolioPeriod.all ? DateTime.utc(2015) : w.from);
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

  test(
      'history: yearly reports before the daily ones (Apple keeps monthly '
      'ones only 12 months), and the first daily year is the yearly report '
      'minus its days', () async {
    final keys = await TestKeys.generate();
    final hits = <String>[];
    const rows =
        'Apple Identifier\tParent Identifier\tProduct Type Identifier\t'
        'Units\tCustomer Price\tCustomer Currency\tBegin Date\n';
    final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
        httpClient: MockClient((r) async {
      if (r.url.path == '/v1/apps/1') {
        return http.Response('{"data":{"attributes":{"sku":"one"}}}', 200);
      }
      if (r.url.host == 'itunes.apple.com') {
        return http.Response('{"results":[]}', 200);
      }
      final date = r.url.queryParameters['filter[reportDate]'];
      final frequency = r.url.queryParameters['filter[frequency]'];
      final key = '$frequency:$date';
      hits.add(key);
      final (count, start) = switch (key) {
        'YEARLY:2024-01-01' => (70, '01/01/2024'),
        'YEARLY:2025-01-01' => (40, '01/01/2025'),
        'DAILY:2025-02-20' => (1, '02/20/2025'),
        'DAILY:2026-02-06' => (2, '02/06/2026'),
        _ => (0, ''),
      };
      if (frequency == 'MONTHLY') {
        return http.Response(
            '{"errors":[{"status":"410","detail":"Report is no longer available."}]}',
            410);
      }
      // Los días sin ventas de la última semana llegan sin filas; los más
      // antiguos, sin informe (Apple ya no los da y son días sin ventas).
      if (count == 0 && frequency == 'DAILY' && date!.startsWith('2026')) {
        return http.Response(rows, 200);
      }
      return count == 0
          ? http.Response('{}', 404)
          : http.Response(
              '$rows${key == 'YEARLY:2024-01-01' ? '999' : '1'}\t\t1\t$count\t1\tUSD\t$start\n',
              200);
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
    // 39 (January 1 to February 11: 40 in the year, 1 on a daily day)
    // + 1 + 2. The yearly 2024 report is another app's.
    expect(result.total.downloads, 42);
    expect(result.availableWindow,
        (from: DateTime.utc(2025), through: DateTime.utc(2026, 2, 6)));
    expect(result.total.revenue?.usd, 42);
    expect(result.total.downloadsPartial, false);
    expect(
        hits,
        containsAll([
          'YEARLY:2024-01-01',
          'YEARLY:2025-01-01',
          'DAILY:2025-02-12',
          'DAILY:2026-02-06',
        ]));
    // Daily reports only for the days Apple still keeps, and no monthly
    // ones: Apple answers 410 for those older than 12 months.
    expect(hits, isNot(contains('DAILY:2025-02-11')));
    expect(hits.where((h) => h.startsWith('MONTHLY')), isEmpty);
    for (final hit in hits.toSet()) {
      expect(hits.where((h) => h == hit).length, lessThanOrEqualTo(2),
          reason: hit);
    }
  });

  test('January and February use aggregate reports on their release dates', () {
    final jan = portfolioWindow(PortfolioPeriod.all, DateTime(2026, 1, 6));
    final janSlices = applePortfolioSlices(jan, history: true);
    expect(
        janSlices.any(
            (s) => s.from == DateTime.utc(2025) && s.frequency == 'YEARLY'),
        true);
    final feb = portfolioWindow(PortfolioPeriod.quarter, DateTime(2026, 2, 5));
    final febSlices = applePortfolioSlices(feb, history: false);
    expect(
        febSlices.any(
            (s) => s.from == DateTime.utc(2026) && s.frequency == 'MONTHLY'),
        true);
  });

  test('a quarter is read day by day, each day at most twice', () async {
    final keys = await TestKeys.generate();
    final hits = <String>[];
    const header =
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
      hits.add(key);
      if (key == 'MONTHLY:2026-11-01') {
        return http.Response(
            '{"errors":[{"detail":"Invalid combination of date type and date."}]}',
            400);
      }
      if (key == 'DAILY:2026-11-30') {
        return http.Response('${header}1\t\t1\t5\t1\tUSD\t11/30/2026\n', 200);
      }
      if (key == 'DAILY:2026-12-07') {
        return http.Response('${header}1\t\t1\t2\t1\tUSD\t12/07/2026\n', 200);
      }
      return http.Response('{}', 404);
    }));
    addTearDown(asc.close);
    final result = await readPortfolioOverview(
      data: LocalData(appleVendorNumber: '123', apps: const [
        LinkedApp(id: 'a', name: 'A', appleAppId: '1'),
      ]),
      asc: asc,
      play: null,
      period: PortfolioPeriod.quarter,
      now: DateTime(2026, 12, 7),
    );
    // The history keeps one figure per day: the last year is never read
    // by months.
    expect(hits, containsAll(['DAILY:2026-11-30', 'DAILY:2026-12-07']));
    expect(hits.where((h) => h.startsWith('MONTHLY') || h.startsWith('YEARLY')),
        isEmpty);
    // cache-informes-tiendas: a failed day gets one more try, never more.
    for (final hit in hits.toSet()) {
      expect(hits.where((h) => h == hit).length, lessThanOrEqualTo(2),
          reason: hit);
    }
    expect(result.total.downloads, 7);
    // Days 3 to 7 days old without a report may still be on their way: the
    // figure is partial. Older ones count as no sales.
    expect(result.total.downloadsPartial, true);
    expect(result.total.downloadsThrough, isNull);
    expect(result.availableWindow,
        (from: DateTime.utc(2026, 11, 30), through: DateTime.utc(2026, 12, 7)));
  });

  for (final status in [401, 403, 429]) {
    test('Apple $status stops new report batches', () async {
      final keys = await TestKeys.generate();
      final requested = <String>{};
      final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
          retryDelay: (_) async {}, httpClient: MockClient((r) async {
        expect(r.url.path, '/v1/salesReports');
        requested.add(r.url.queryParameters['filter[reportDate]']!);
        return http.Response('{}', status);
      }));
      addTearDown(asc.close);
      final result = await readPortfolioOverview(
        data: LocalData(appleVendorNumber: '123', apps: const [
          LinkedApp(id: 'a', name: 'A', appleAppId: '1'),
        ]),
        asc: asc,
        play: null,
        period: PortfolioPeriod.month,
        now: DateTime(2026, 12, 7),
      );
      expect(requested, hasLength(4));
      final apple = result.apps['a']![Store.apple]!;
      expect(apple.downloads, isNull);
      expect(apple.downloadsPartial, isTrue);
    });
  }

  test('after an Apple block with days read, the SKU is not asked', () async {
    final keys = await TestKeys.generate();
    const header =
        'Apple Identifier\tParent Identifier\tProduct Type Identifier\t'
        'Units\tCustomer Price\tCustomer Currency\tBegin Date\n';
    var served = 0;
    var skuAsked = false;
    final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
        retryDelay: (_) async {}, httpClient: MockClient((r) async {
      if (r.url.path == '/v1/apps/1') {
        skuAsked = true;
        return http.Response('{"data":{"attributes":{"sku":"one"}}}', 200);
      }
      final date = DateTime.parse(r.url.queryParameters['filter[reportDate]']!);
      // The first batch answers; every later request is rate limited.
      if (served++ >= 4) return http.Response('{}', 429);
      final us = '${date.month.toString().padLeft(2, '0')}/'
          '${date.day.toString().padLeft(2, '0')}/${date.year}';
      return http.Response('${header}1\t\t1\t2\t0\tUSD\t$us\n', 200);
    }));
    addTearDown(asc.close);
    final result = await readPortfolioOverview(
      data: LocalData(appleVendorNumber: '123', apps: const [
        LinkedApp(id: 'a', name: 'A', appleAppId: '1'),
      ]),
      asc: asc,
      play: null,
      period: PortfolioPeriod.month,
      now: DateTime(2026, 12, 7),
    );
    final apple = result.apps['a']![Store.apple]!;
    expect(apple.downloads, isNotNull);
    expect(apple.downloadsPartial, isTrue);
    expect(skuAsked, isFalse);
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
    // Eight days; the ones 3 to 7 days old without a report are tried twice.
    expect(requests.toSet(), hasLength(8));
    for (final day in requests.toSet()) {
      expect(requests.where((d) => d == day).length, lessThanOrEqualTo(2),
          reason: day);
    }
    expect(requests, contains('2026-12-07'));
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
