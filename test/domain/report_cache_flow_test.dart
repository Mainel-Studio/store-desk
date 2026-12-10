import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../core/overview_test.dart' show appleRow, tsv;
import '../support/fake_store.dart';

// Filtro de fechas y Resumen sobre la copia local (spec
// cache-informes-tiendas): CA2, CA3, CA4, CA5 y CA6 con los datos de la
// revisión del 8 de diciembre de 2026.

const _vendor = '85012345';
final _now = DateTime(2026, 12, 8, 10);

late TestKeys keys;

String _us(DateTime d) => '${d.month.toString().padLeft(2, '0')}/'
    '${d.day.toString().padLeft(2, '0')}/${d.year}';

/// Apple: app 1 has 10 downloads a day; app 2 has 50 a day from Nov 10 to
/// 12. Reports exist up to Dec 6; Dec 7 and 8 answer [unpublished]. [fail]
/// gives a status for a (day, attempt) or null to answer normally.
class _Apple {
  _Apple({this.fail, this.unpublished = 404, DateTime? unpublishedFrom})
      : unpublishedFrom = unpublishedFrom ?? DateTime(2026, 12, 7);
  final int? Function(String day, int attempt)? fail;
  final int unpublished;
  final DateTime unpublishedFrom;
  final salesHits = <String, int>{};

  late final AscClient client = AscClient(
      AppleCredentials('issuer', 'KEY123', keys.ecPem),
      retryDelay: (_) async {}, httpClient: MockClient((r) async {
    final p = r.url.path;
    if (r.url.host == 'itunes.apple.com') {
      return http.Response(jsonEncode({'results': []}), 200);
    }
    if (p.endsWith('/appStoreVersions')) {
      return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 'v',
                'attributes': {'appVersionState': 'READY_FOR_SALE'}
              }
            ]
          }),
          200);
    }
    if (p.startsWith('/v1/apps/')) {
      return http.Response(
          jsonEncode({
            'data': {
              'attributes': {'sku': 'sku${p.split('/').last}'}
            }
          }),
          200);
    }
    final date = r.url.queryParameters['filter[reportDate]']!;
    final attempt = salesHits[date] = (salesHits[date] ?? 0) + 1;
    final d = DateTime.parse(date);
    if (!d.isBefore(unpublishedFrom)) {
      return http.Response('{}', unpublished);
    }
    if (fail?.call(date, attempt) case final code?) {
      return http.Response('{}', code);
    }
    final b = d.month == 11 && d.day >= 10 && d.day <= 12;
    return http.Response(
        tsv([
          appleRow('1', '1', '10', '0', 'USD', _us(d)),
          if (b) appleRow('2', '1', '50', '0', 'USD', _us(d)),
        ]),
        200);
  }));
}

const _apps = [
  LinkedApp(id: 'a', name: 'A', appleAppId: '1'),
  LinkedApp(id: 'b', name: 'B', appleAppId: '2'),
];

Future<PortfolioOverview> _month(_Apple apple, ReportLibrary lib,
        {DateTime? now, PortfolioPeriod period = PortfolioPeriod.month}) =>
    readPortfolioOverview(
      data: LocalData(appleVendorNumber: _vendor, apps: _apps),
      asc: apple.client,
      play: null,
      period: period,
      now: now ?? _now,
      reports: lib,
    );

bool _inNov9to20(String day) {
  final d = DateTime.parse(day);
  return d.month == 11 && d.day >= 9 && d.day <= 20;
}

void main() {
  setUpAll(() async => keys = await TestKeys.generate());

  test('CA5: first-try failures are retried; A=290 and B=150, not 170 and 0',
      () async {
    final apple = _Apple(
        fail: (day, attempt) => _inNov9to20(day) && attempt == 1 ? 500 : null);
    final result = await _month(apple, ReportLibrary(clock: () => _now));
    expect(result.apps['a']![Store.apple]!.downloads, 290);
    expect(result.apps['b']![Store.apple]!.downloads, 150);
    expect(result.total.downloadsPartial, false);
  });

  for (final status in [404, 500]) {
    test(
        'CA4: unpublished Dec 7-8 ($status) show "data through Dec 6", '
        'not partial', () async {
      final result = await _month(
          _Apple(unpublished: status), ReportLibrary(clock: () => _now));
      final a = result.apps['a']![Store.apple]!;
      expect(a.downloads, 290);
      expect(a.downloadsPartial, false);
      expect(a.downloadsThrough, DateTime.utc(2026, 12, 6));
      expect(result.total.downloadsThrough, DateTime.utc(2026, 12, 6));
    });
  }

  test(
      'CA3: a day that keeps failing is partial, is not kept and is asked '
      'for again on the next look', () async {
    final apple = _Apple(fail: (day, _) => day == '2026-11-10' ? 500 : null);
    var now = _now;
    final store = MemoryReportCacheStore();
    final lib = ReportLibrary(store: store, clock: () => now);
    final first = await _month(apple, lib);
    expect(first.apps['a']![Store.apple]!.downloads, 280);
    expect(first.apps['b']![Store.apple]!.downloads, 100);
    expect(first.total.downloadsPartial, true);
    expect(apple.salesHits['2026-11-10'], 2, reason: 'one retry');
    final kept = store.entries.values.expand((e) => e.keys).toSet();
    expect(kept, isNot(contains('DAILY-2026-11-10')));
    expect(kept, contains('DAILY-2026-11-11'));
    now = now.add(const Duration(minutes: 3));
    await _month(apple, lib, now: now);
    expect(apple.salesHits['2026-11-10'], 4);
    expect(apple.salesHits['2026-11-11'], 1, reason: 'kept as definitive');
  });

  test(
      'CA2 + CA6: every app summary and the 30-day filter share one request '
      'per day, and agree on the days they share', () async {
    final apple = _Apple();
    final lib = ReportLibrary(clock: () => _now);
    final data = LocalData(appleVendorNumber: _vendor, apps: _apps);
    final results = await Future.wait([
      for (final app in _apps)
        refreshOverview(
            app: app,
            data: data,
            asc: apple.client,
            play: null,
            now: _now,
            reports: lib),
      _month(apple, lib),
    ]);
    final portfolio = results.last as PortfolioOverview;
    final summaryB = results[1] as AppOverview;
    expect(apple.salesHits.values.where((n) => n > 1), isEmpty,
        reason: '${apple.salesHits}');
    // B only sells on Nov 10-12, inside both windows.
    expect((summaryB.apple.downloads as Value<int>).value, 150);
    expect(portfolio.apps['b']![Store.apple]!.downloads, 150);
    // A: the summary ends on Dec 6 (Nov 7-Dec 6) and the filter on Dec 8
    // (Nov 8-Dec 6 with data): they differ only by Nov 7.
    final summaryA = results[0] as AppOverview;
    expect((summaryA.apple.downloads as Value<int>).value - 10,
        portfolio.apps['a']![Store.apple]!.downloads);
  });

  test('without a library each call still reads the store once per day',
      () async {
    final apple = _Apple();
    await _month(apple, ReportLibrary(clock: () => _now));
    expect(apple.salesHits.values.where((n) => n > 1), isEmpty);
  });

  // Ronda de revisión (2026-12-08).
  group('review round', () {
    PortfolioMetrics a(PortfolioOverview r) => r.apps['a']![Store.apple]!;

    test('a failing day before a day with data is partial, not "data until"',
        () async {
      final apple = _Apple(
          unpublishedFrom: DateTime(2026, 12, 8),
          fail: (day, _) => day == '2026-12-06' ? 503 : null);
      final result = await _month(apple, ReportLibrary(clock: () => _now),
          period: PortfolioPeriod.week);
      expect(a(result).downloadsPartial, true);
      // Dec 8 is still unpublished: the last day with data is Dec 7.
      expect(a(result).downloadsThrough, DateTime.utc(2026, 12, 7));
      expect(apple.salesHits['2026-12-06'], 2);
    });

    test('a 429 on a recent day is partial, not unpublished', () async {
      final apple = _Apple(
          unpublishedFrom: DateTime(2026, 12, 8),
          fail: (day, _) => day == '2026-12-07' ? 429 : null);
      final result = await _month(apple, ReportLibrary(clock: () => _now),
          period: PortfolioPeriod.week);
      expect(a(result).downloadsPartial, true);
      expect(a(result).downloadsThrough, DateTime.utc(2026, 12, 6));
    });

    test('a 404 three to seven days back is retried, then partial', () async {
      final apple = _Apple(fail: (day, _) => day == '2026-12-03' ? 404 : null);
      final result = await _month(apple, ReportLibrary(clock: () => _now),
          period: PortfolioPeriod.week);
      expect(apple.salesHits['2026-12-03'], 2);
      expect(a(result).downloadsPartial, true);
    });

    test('a 404 eight days back is a day without sales', () async {
      final apple = _Apple(fail: (day, _) => day == '2026-11-30' ? 404 : null);
      final result = await _month(apple, ReportLibrary(clock: () => _now));
      expect(apple.salesHits['2026-11-30'], 1);
      expect(a(result).downloadsPartial, false);
      expect(a(result).downloads, 280);
    });

    for (final status in [401, 403]) {
      test('a $status day is asked for once', () async {
        final apple =
            _Apple(fail: (day, _) => day == '2026-11-20' ? status : null);
        final result = await _month(apple, ReportLibrary(clock: () => _now));
        expect(apple.salesHits['2026-11-20'], 1);
        expect(a(result).downloadsPartial, true);
      });
    }

    for (final (name, october) in [
      ('rows from another month', '11/02/2026'),
      ('no rows', null),
    ]) {
      test('a monthly report with $name falls back to its days', () async {
        final hits = <String>[];
        final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
            retryDelay: (_) async {}, httpClient: MockClient((r) async {
          if (r.url.path.startsWith('/v1/apps/')) {
            return http.Response(
                jsonEncode({
                  'data': {
                    'attributes': {'sku': 'sku1'}
                  }
                }),
                200);
          }
          final date = r.url.queryParameters['filter[reportDate]']!;
          final frequency = r.url.queryParameters['filter[frequency]']!;
          hits.add('$frequency:$date');
          if (frequency == 'MONTHLY' && date.startsWith('2026-10')) {
            return http.Response(
                tsv([
                  if (october != null)
                    appleRow('1', '1', '999', '0', 'USD', october),
                ]),
                200);
          }
          if (frequency != 'DAILY') return http.Response('{}', 404);
          return http.Response(
              tsv([
                appleRow('1', '1', '10', '0', 'USD', _us(DateTime.parse(date)))
              ]),
              200);
        }));
        addTearDown(asc.close);
        final result = await readPortfolioOverview(
          data: LocalData(appleVendorNumber: _vendor, apps: _apps),
          asc: asc,
          play: null,
          period: PortfolioPeriod.quarter,
          now: _now,
          reports: ReportLibrary(clock: () => _now),
        );
        final w = result.window;
        final days = w.through.difference(w.from).inDays + 1;
        expect(hits, contains('DAILY:2026-10-15'));
        expect(a(result).downloads, 10 * days);
        expect(a(result).downloadsPartial, false);
      });
    }
  });

  // Segunda revisión de pruebas (2026-12-08).
  group('review round 2', () {
    PortfolioMetrics a(PortfolioOverview r) => r.apps['a']![Store.apple]!;
    Future<PortfolioOverview> week(_Apple apple) =>
        _month(apple, ReportLibrary(clock: () => _now),
            period: PortfolioPeriod.week);

    test('today and the two days before may be unpublished', () async {
      final apple = _Apple(unpublishedFrom: DateTime(2026, 12, 6));
      final result = await week(apple);
      expect(a(result).downloadsPartial, false);
      expect(a(result).downloadsThrough, DateTime.utc(2026, 12, 5));
      expect(apple.salesHits['2026-12-06'], 1);
    });

    test('three days back is not unpublished: retried, then partial', () async {
      final apple = _Apple(unpublishedFrom: DateTime(2026, 12, 5));
      final result = await week(apple);
      expect(apple.salesHits['2026-12-05'], 2);
      expect(a(result).downloadsPartial, true);
    });

    test('a gap that recovers on its retry leaves no "data until"', () async {
      final apple = _Apple(
          unpublishedFrom: DateTime(2026, 12, 9),
          fail: (day, attempt) => switch ((day, attempt)) {
                ('2026-12-06', 1) => 503,
                ('2026-12-08', _) => 429,
                _ => null,
              });
      final result = await week(apple);
      expect(a(result).downloadsPartial, true);
      expect(a(result).downloadsThrough, isNull);
    });

    /// Apple by frequency: [answer] gives a status or null for a report.
    (AscClient, List<String>) byFrequency(
        int? Function(String frequency, String date) answer) {
      final hits = <String>[];
      final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
          retryDelay: (_) async {}, httpClient: MockClient((r) async {
        if (r.url.path.startsWith('/v1/apps/')) {
          return http.Response('{"data":{"attributes":{"sku":"sku1"}}}', 200);
        }
        final date = r.url.queryParameters['filter[reportDate]']!;
        final frequency = r.url.queryParameters['filter[frequency]']!;
        hits.add('$frequency:$date');
        if (answer(frequency, date) case final code?) {
          return http.Response('{}', code);
        }
        return http.Response(
            tsv([
              appleRow('1', '1', '10', '0', 'USD', _us(DateTime.parse(date)))
            ]),
            200);
      }));
      addTearDown(asc.close);
      return (asc, hits);
    }

    Future<PortfolioOverview> read(AscClient asc, PortfolioPeriod period) =>
        readPortfolioOverview(
          data: LocalData(appleVendorNumber: _vendor, apps: _apps),
          asc: asc,
          play: null,
          period: period,
          now: _now,
          reports: ReportLibrary(clock: () => _now),
        );

    test('a network error is partial, never a day without sales', () async {
      final (asc, _) = byFrequency((f, d) {
        if (d == '2026-11-20') throw http.ClientException('offline');
        return f == 'DAILY' ? null : 404;
      });
      final result = await read(asc, PortfolioPeriod.month);
      expect(a(result).downloadsPartial, true);
    });

    test('a rate-limited history month stops the reading and is partial',
        () async {
      final (asc, hits) = byFrequency((f, _) => f == 'YEARLY' ? 429 : null);
      final result = await read(asc, PortfolioPeriod.all);
      // Nothing older than the daily window is read day by day.
      expect(
          hits.where((h) =>
              h.startsWith('DAILY:') &&
              DateTime.parse(h.substring(6))
                  .isBefore(appleDailyFrom(DateTime.utc(2026, 12, 8)))),
          isEmpty);
      expect(a(result).downloadsPartial, true);
    });

    test('days older than the daily window come from the yearly report',
        () async {
      final (asc, hits) =
          byFrequency((f, d) => f != 'DAILY' || d == '2025-12-12' ? 404 : null);
      await read(asc, PortfolioPeriod.year);
      expect(appleDailyFrom(DateTime.utc(2026, 12, 8)),
          DateTime.utc(2025, 12, 13));
      expect(hits, isNot(contains('DAILY:2025-12-12')));
      expect(hits, contains('YEARLY:2025-01-01'));
      expect(hits.where((h) => h.startsWith('MONTHLY')), isEmpty);
    });
  });
}
