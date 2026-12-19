import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../core/overview_test.dart' show appleRow, tsv, utf16, zipOf;
import '../support/fake_store.dart';

// Orquestación del Resumen: fuentes independientes, estados en gris y
// conversión a US$ con la tabla de la app (CA-4..CA-7, CA-9, CA-10).

const _pkg = 'com.x';
const _bucket = 'pubsite_prod_rev_123';
const _itunes = 'itunes.apple.com';
const _play = 'androidpublisher.googleapis.com';
const _storage = 'storage.googleapis.com';

final _now = DateTime(2026, 12, 3, 10);

http.Response _json(Object o, [int status = 200]) =>
    http.Response(jsonEncode(o), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

String _us(DateTime d) => '${d.month.toString().padLeft(2, '0')}/'
    '${d.day.toString().padLeft(2, '0')}/${d.year}';

/// Tienda falsa de Apple. [salesFor] da el TSV de un día (`yyyy-MM-dd`) o
/// null para 404.
class _AppleFake {
  _AppleFake({
    this.states = const ['READY_FOR_SALE'],
    this.salesFor,
    this.rating = const {'averageUserRating': 4.5, 'userRatingCount': 120},
    this.salesStatus,
    this.versionsStatus,
    this.skuStatus,
    this.salesDetail = 'no sales role',
    this.salesThrows,
    this.salesStatusFor,
  });
  final String? salesThrows;
  final int? Function(String day)? salesStatusFor;
  final String salesDetail;
  final List<String> states;
  final String? Function(String day)? salesFor;
  final Map<String, Object>? rating;
  final int? salesStatus;
  final int? versionsStatus;
  final int? skuStatus;
  final requests = <http.Request>[];

  http.Client get client => MockClient((r) async {
        requests.add(r);
        if (r.url.host == _itunes) {
          return _json({
            'results': [if (rating != null) rating]
          });
        }
        final p = r.url.path;
        if (p == '/v1/apps/111') {
          if (skuStatus != null) {
            return _json({
              'errors': [
                {'status': '$skuStatus', 'detail': 'boom'}
              ]
            }, skuStatus!);
          }
          return _json({
            'data': {
              'id': '111',
              'attributes': {'sku': 'SKU1'}
            }
          });
        }
        if (p == '/v1/apps/111/appStoreVersions') {
          if (versionsStatus != null) {
            return _json({
              'errors': [
                {'status': '$versionsStatus', 'detail': 'boom'}
              ]
            }, versionsStatus!);
          }
          return _json({
            'data': [
              for (final s in states)
                {
                  'id': 'v$s',
                  'attributes': {'appVersionState': s}
                }
            ]
          });
        }
        if (p == '/v1/salesReports') {
          if (salesThrows != null) throw http.ClientException(salesThrows!);
          final failDay = salesStatusFor
              ?.call(r.url.queryParameters['filter[reportDate]']!);
          if (failDay != null) {
            return _json({
              'errors': [
                {'status': '$failDay', 'detail': 'unexpected'}
              ]
            }, failDay);
          }
          if (salesStatus != null) {
            return _json({
              'errors': [
                {'status': '$salesStatus', 'detail': salesDetail}
              ]
            }, salesStatus!);
          }
          final day = r.url.queryParameters['filter[reportDate]']!;
          final body = salesFor?.call(day);
          if (body == null) return http.Response('', 404);
          return http.Response.bytes(
              GZipCodec().encode(utf8.encode(body)), 200);
        }
        return http.Response('unexpected ${r.url}', 599);
      });
}

/// Tienda falsa de Google: edición, pistas y bucket de informes.
class _GoogleFake {
  _GoogleFake({
    this.tracks = const ['completed'],
    this.objects = const {},
    this.storageStatus,
    this.failInstalls = false,
  });
  final List<String> tracks;
  final Map<String, List<int>> objects;
  final int? storageStatus;
  final bool failInstalls;
  final requests = <http.Request>[];

  http.Client get client => MockClient((r) async {
        if (r.url.host == 'oauth2.test') {
          return _json({'access_token': 'tok', 'expires_in': 3600});
        }
        requests.add(r);
        final p = r.url.path;
        if (r.url.host == _play) {
          if (r.method == 'POST') return _json({'id': 'e1'});
          if (r.method == 'DELETE') return http.Response('', 204);
          return _json({
            'track': 'production',
            'releases': [
              for (final s in tracks) {'status': s}
            ]
          });
        }
        if (r.url.host == _storage) {
          if (storageStatus != null) {
            return _json({
              'error': {'code': storageStatus, 'message': 'denied'}
            }, storageStatus!);
          }
          if (p == '/storage/v1/b/$_bucket/o') {
            final prefix = r.url.queryParameters['prefix'] ?? '';
            if (failInstalls && prefix.startsWith('stats/installs/')) {
              return _json({
                'error': {'code': 500, 'message': 'boom'}
              }, 500);
            }
            return _json({
              'items': [
                for (final n in objects.keys)
                  if (n.startsWith(prefix)) {'name': n}
              ]
            });
          }
          final name = Uri.decodeComponent(
              p.substring('/storage/v1/b/$_bucket/o/'.length));
          final bytes = objects[name];
          if (bytes == null) return http.Response('', 404);
          return http.Response.bytes(bytes, 200);
        }
        return http.Response('unexpected ${r.url}', 599);
      });
}

String _installs(Map<String, int> byDay) => 'Date,Package Name,Install events\n'
    '${byDay.entries.map((e) => '${e.key},$_pkg,${e.value}').join('\n')}\n';

String _ratings(Map<String, String> byDay) =>
    'Date,Package Name,Total Average Rating\n'
    '${byDay.entries.map((e) => '${e.key},$_pkg,${e.value}').join('\n')}\n';

String _sales(List<(String day, String amount, String cur, String pkg)> rows) =>
    'Order Charged Date,Financial Status,Package ID,Charged Amount,Currency of Sale\n'
    '${rows.map((r) => '${r.$1},Charged,${r.$4},${r.$2},${r.$3}').join('\n')}\n';

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  AscClient asc(_AppleFake f) =>
      AscClient(AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
          httpClient: f.client, retryDelay: (_) async {});
  PlayClient play(_GoogleFake f) => PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: f.client,
      retryDelay: (_) async {});

  const both =
      LinkedApp(id: 'a1', name: 'A', appleAppId: '111', googlePackage: _pkg);

  // Tabla de la app: 1 US$ = 0,9 EUR.
  final data = LocalData(
    apps: const [both],
    rateTables: [
      RateTable(id: 't1', name: 'T', versions: [
        RateTableVersion(
            number: 1,
            date: DateTime.utc(2026),
            plr: const {},
            fx: const {'EUR': 0.9}),
      ]),
    ],
    defaultRateTableId: 't1',
    appleVendorNumber: '85000000',
    googleReportsBucket: _bucket,
  );

  // Apple: informes del 3 nov al 2 dic (ayer); ventas el 2 dic y el 1 nov.
  String? appleSales(String day) {
    final d = DateTime.parse(day);
    if (d.isAfter(DateTime(2026, 12, 2))) return null;
    final rows = <String>[];
    if (day == '2026-12-02') {
      rows
        ..add(appleRow('111', '1', '5', '0', 'USD', _us(d)))
        ..add(appleRow('111', '1F', '2', '0.99', 'USD', _us(d)))
        ..add(appleRow('999', 'IA1', '1', '9', 'EUR', _us(d), parent: 'SKU1'))
        ..add(appleRow('222', '1', '50', '0', 'USD', _us(d)));
    }
    if (day == '2026-11-03') {
      rows.add(appleRow('111', '1', '1', '0', 'USD', _us(d)));
    }
    if (day == '2026-11-02') {
      rows.add(appleRow('111', '1', '100', '0', 'USD', _us(d)));
    }
    return tsv(rows);
  }

  Map<String, List<int>> googleObjects() => {
        'stats/installs/installs_${_pkg}_202612_overview.csv':
            utf16(_installs({'2026-12-01': 4}), le: true),
        'stats/installs/installs_${_pkg}_202611_overview.csv':
            utf16(_installs({'2026-11-02': 100, '2026-11-15': 6}), le: true),
        'stats/ratings/ratings_${_pkg}_202612_overview.csv':
            utf16(_ratings({'2026-12-01': '4.2'}), le: true),
        'sales/salesreport_202611.zip': zipOf({
          'salesreport_202611.csv': utf8.encode(_sales([
            ('2026-11-20', '9', 'EUR', _pkg),
            ('2026-11-20', '3', 'USD', 'com.other'),
          ])),
        }, stored: {}),
        'sales/salesreport_202612.zip': zipOf({
          'salesreport_202612.csv':
              utf8.encode(_sales([('2026-12-01', '2', 'USD', _pkg)])),
        }, stored: {
          'salesreport_202612.csv'
        }),
      };

  test('portfolio Google filters the same range and excludes other packages',
      () async {
    final g = _GoogleFake(objects: googleObjects());
    final portfolio = await readPortfolioOverview(
        data: data.copyWith(apps: [both]),
        asc: null,
        play: play(g),
        period: PortfolioPeriod.week,
        now: _now);
    final google = portfolio.apps['a1']![Store.google]!;
    expect(google.downloads, 4);
    expect(google.downloadsPartial, true);
    expect(google.revenue?.usd, 2);
    expect(portfolio.total.revenue?.usd, 2);
    expect(portfolio.total.revenuePartial, true); // Apple not connected.
  });

  test('portfolio uses month prefixes and parses quoted grouped sales',
      () async {
    final g = _GoogleFake(objects: {
      'sales/salesreport_202612.zip': zipOf({
        'salesreport_202612.csv': utf8.encode(
            'Order Charged Date,Charged Amount,Currency of Sale,Package ID,Financial Status\n'
            '2026-12-02,"1,234.50",USD,$_pkg,charged\n'),
      }, stored: {}),
    });
    final result = await readPortfolioOverview(
      data: data.copyWith(apps: [both]),
      asc: null,
      play: play(g),
      period: PortfolioPeriod.week,
      now: _now,
    );
    expect(result.total.revenue?.usd, 1234.50);
    final prefixes = g.requests
        .map((r) => r.url.queryParameters['prefix'])
        .whereType<String>()
        .toSet();
    expect(prefixes, {
      'sales/salesreport_202611',
      'sales/salesreport_202612',
      'stats/ratings/ratings_${_pkg}_202611_',
      'stats/ratings/ratings_${_pkg}_202612_',
      // The month is closed by `_`: it cannot match a longer name.
      'stats/installs/installs_${_pkg}_202611_',
      'stats/installs/installs_${_pkg}_202612_',
    });
  });

  test('simultaneous Apple reads share the same daily report request',
      () async {
    final f = _AppleFake(salesFor: appleSales);
    final client = asc(f);
    addTearDown(client.close);
    final day = DateTime.utc(2026, 12, 2);
    final reports = await Future.wait([
      client.salesSummary('85000000', day),
      client.portfolioSalesSummary('85000000', day, 'DAILY'),
      client.salesSummary('different-vendor', day),
    ]);
    expect(reports.every((r) => r != null), isTrue);
    expect(
        f.requests
            .where((r) => r.url.path == '/v1/salesReports')
            .map((r) => r.url.queryParameters['filter[vendorNumber]']),
        ['85000000', 'different-vendor']);
    await client.salesSummary('85000000', day);
    expect(f.requests, hasLength(3));
  });

  test('portfolio matches individual metrics for the same Google rows',
      () async {
    final objects = <String, List<int>>{
      'stats/installs/installs_${_pkg}_202611_device.csv': utf16(
          'Date,Package Name,Device,Install events\n'
          '2026-11-20,$_pkg,device-a,40\n'
          '2026-11-20,$_pkg,device-b,50\n',
          le: true),
      'stats/installs/installs_${_pkg}_202612_overview.csv':
          utf16(_installs({'2026-12-06': 10}), le: true),
      'sales/salesreport_202612.zip': zipOf({
        'report.csv': utf8.encode(_sales([
          ('2026-11-30', '9', 'USD', _pkg),
          ('2026-12-06', '2', 'USD', _pkg),
          ('2026-11-02', '99', 'USD', _pkg),
        ])),
      }, stored: {}),
    };
    final now = DateTime(2026, 12, 7);
    final client = play(_GoogleFake(objects: objects));
    addTearDown(client.close);
    final individual = await refreshOverview(
        app: both, data: data, asc: null, play: client, now: now);
    final portfolio = await readPortfolioOverview(
        data: data,
        asc: null,
        play: client,
        period: PortfolioPeriod.month,
        now: now);
    final legacyDownloads = (individual.google.downloads as Value<int>).value;
    final legacyUsd = (individual.google.revenue as Value<Revenue>).value.usd;
    expect(legacyDownloads, 100);
    expect(legacyUsd, 11);
    expect(portfolio.window.from, DateTime.utc(2026, 11, 7));
    expect(portfolio.window.through, DateTime.utc(2026, 12, 7));
    expect(portfolio.apps['a1']![Store.google]!.downloads, legacyDownloads);
    expect(portfolio.apps['a1']![Store.google]!.revenue!.usd, legacyUsd);
    expect(portfolio.total.downloads, legacyDownloads);
    expect(portfolio.total.revenue!.usd, legacyUsd);
  });

  test('portfolio counts a charged order repeated across archives only once',
      () async {
    const row = 'GPA.123,2026-11-30,Charged,$_pkg,9,USD\n';
    const header =
        'Order Number,Order Charged Date,Financial Status,Package ID,Charged Amount,Currency of Sale\n';
    final client = play(_GoogleFake(objects: {
      'sales/salesreport_202611.zip': zipOf({
        'report.csv': utf8.encode('$header$row'),
      }, stored: {}),
      'sales/salesreport_202612.zip': zipOf({
        'report.csv': utf8
            .encode('$header${row}GPA.456,2026-11-30,Charged,$_pkg,4,USD\n'),
      }, stored: {}),
    }));
    addTearDown(client.close);
    final portfolio = await readPortfolioOverview(
        data: data,
        asc: null,
        play: client,
        period: PortfolioPeriod.month,
        now: DateTime(2026, 12, 7));
    expect(portfolio.total.revenue?.usd, 13);
    expect(portfolio.total.revenuePartial, true);
  });

  test('per-app revenue counts a late charge from the next month archive',
      () async {
    // Installs end on 28 Nov, so the window stays in November; the late
    // 20 Nov charge sits in December's archive.
    final objects = <String, List<int>>{
      'stats/installs/installs_${_pkg}_202611_overview.csv':
          utf16(_installs({'2026-11-28': 3}), le: true),
      'sales/salesreport_202611.zip': zipOf({
        'report.csv': utf8.encode(_sales([('2026-11-10', '5', 'USD', _pkg)])),
      }, stored: {}),
      'sales/salesreport_202612.zip': zipOf({
        'report.csv': utf8.encode(_sales([
          ('2026-11-20', '7', 'USD', _pkg),
          ('2026-12-01', '2', 'USD', _pkg),
        ])),
      }, stored: {}),
    };
    final client = play(_GoogleFake(objects: objects));
    addTearDown(client.close);
    final o = await refreshOverview(
        app: both,
        data: data,
        asc: null,
        play: client,
        now: DateTime(2026, 12, 3));
    expect((o.google.revenue as Value<Revenue>).value.usd, 12);
  });

  group('per-app charges across archives', () {
    const header = 'Order Number,Order Charged Date,Financial Status,'
        'Package ID,SKU ID,Charged Amount,Currency of Sale\n';
    Map<String, List<int>> archives(String nov, String dec) => {
          'stats/installs/installs_${_pkg}_202611_overview.csv':
              utf16(_installs({'2026-11-28': 3}), le: true),
          'sales/salesreport_202611.zip': zipOf({
            'report.csv': utf8.encode('$header$nov'),
          }, stored: {}),
          'sales/salesreport_202612.zip': zipOf({
            'report.csv': utf8.encode('$header$dec'),
          }, stored: {}),
        };
    Future<double> revenue(Map<String, List<int>> objects) async {
      final client = play(_GoogleFake(objects: objects));
      addTearDown(client.close);
      final o = await refreshOverview(
          app: both,
          data: data,
          asc: null,
          play: client,
          now: DateTime(2026, 12, 3));
      return (o.google.revenue as Value<Revenue>).value.usd;
    }

    test('an identical order in two archives counts once', () async {
      const row = 'GPA.1,2026-11-20,Charged,$_pkg,sku,7,USD\n';
      expect(await revenue(archives(row, row)), 7);
    });

    test('a refund in another archive does not hide its charge; it subtracts',
        () async {
      expect(
          await revenue(archives(
            'GPA.1,2026-11-20,Charged,$_pkg,sku,7,USD\n',
            'GPA.1,2026-11-20,Refund,$_pkg,sku,7,USD\n',
          )),
          0);
    });

    test('in January it reads the archive after a December window', () async {
      final client = play(_GoogleFake(objects: {
        'stats/installs/installs_${_pkg}_202612_overview.csv':
            utf16(_installs({'2026-12-31': 3}), le: true),
        'sales/salesreport_202612.zip': zipOf({
          'report.csv': utf8.encode(_sales([('2026-12-10', '5', 'USD', _pkg)])),
        }, stored: {}),
        'sales/salesreport_202701.zip': zipOf({
          'report.csv': utf8.encode(_sales([('2026-12-30', '4', 'USD', _pkg)])),
        }, stored: {}),
      }));
      addTearDown(client.close);
      final o = await refreshOverview(
          app: both,
          data: data,
          asc: null,
          play: client,
          now: DateTime(2027, 1, 2));
      expect((o.google.revenue as Value<Revenue>).value.usd, 9);
    });
  });

  test('per-app revenue does not ask for an archive after this month',
      () async {
    final fake = _GoogleFake(objects: googleObjects());
    final client = play(fake);
    addTearDown(client.close);
    await refreshOverview(
        app: both,
        data: data,
        asc: null,
        play: client,
        now: DateTime(2026, 12, 3));
    final asked = fake.requests
        .map((r) => '${r.url.queryParameters['prefix']}')
        .where((p) => p.startsWith('sales/'));
    expect(asked, isNot(contains('sales/salesreport_202701')));
    expect(asked, contains('sales/salesreport_202612'));
  });

  test('portfolio Google uses disjoint country rows only as a fallback',
      () async {
    final g = _GoogleFake(objects: {
      'stats/installs/installs_${_pkg}_202612_country.csv': utf16(
          'Date,Package Name,Country,Install events\n'
          '2026-12-02,$_pkg,ES,2\n'
          '2026-12-02,$_pkg,US,3\n'
          '2026-12-02,$_pkg,US,3\n',
          le: true),
      'stats/installs/installs_${_pkg}_202611_overview.csv':
          utf16(_installs({'2026-11-30': 7}), le: true),
      'stats/installs/installs_${_pkg}_202611_country.csv': utf16(
          'Date,Package Name,Country,Install events\n'
          '2026-11-30,$_pkg,ES,7\n',
          le: true),
    });
    final result = await readPortfolioOverview(
      data: data.copyWith(apps: [both]),
      asc: null,
      play: play(g),
      period: PortfolioPeriod.week,
      now: _now,
    );
    expect(result.total.downloads, 12);
  });

  test('Todo Google dates exclude the account history of unlinked apps',
      () async {
    final g = _GoogleFake(objects: {
      'sales/salesreport_202401.zip': zipOf({
        'report.csv':
            utf8.encode(_sales([('2024-01-01', '50', 'USD', 'other')])),
      }, stored: {}),
      'sales/salesreport_202610.zip': zipOf({
        'report.csv': utf8.encode(_sales([('2026-10-05', '3', 'USD', _pkg)])),
      }, stored: {}),
      'sales/salesreport_202612.zip': zipOf({
        'report.csv':
            utf8.encode(_sales([('2026-12-02', '80', 'USD', 'other')])),
      }, stored: {}),
      'stats/installs/installs_${_pkg}_202611_overview.csv':
          utf16(_installs({'2026-11-30': 7}), le: true),
    });
    final result = await readPortfolioOverview(
      data: data.copyWith(apps: [both]),
      asc: null,
      play: play(g),
      period: PortfolioPeriod.all,
      now: _now,
    );
    expect(result.availableWindow,
        (from: DateTime.utc(2026, 10, 5), through: DateTime.utc(2026, 11, 30)));
    expect(result.total.revenue?.usd, 3);
  });

  test('portfolio Google does not turn reports outside the window into zero',
      () async {
    final g = _GoogleFake(objects: {
      'stats/installs/installs_${_pkg}_202612_overview.csv':
          utf16(_installs({'2026-12-09': 0}), le: true),
      'sales/salesreport_202612.zip': zipOf({
        'salesreport_202612.csv': utf8.encode('Date,Other\n2026-12-01,0\n'),
      }, stored: {}),
    });
    final portfolio = await readPortfolioOverview(
      data: data.copyWith(apps: [both]),
      asc: null,
      play: play(g),
      period: PortfolioPeriod.week,
      now: _now,
    );
    expect(portfolio.apps['a1']![Store.google]!.downloads, isNull);
    expect(portfolio.apps['a1']![Store.google]!.revenue, isNull);
  });

  test('camino feliz: cifras de las dos tiendas en US\$ con la tabla',
      () async {
    final a = _AppleFake(salesFor: appleSales);
    final g = _GoogleFake(objects: googleObjects());
    final o = await refreshOverview(
        app: both, data: data, asc: asc(a), play: play(g), now: _now);

    expect(o.appId, 'a1');
    expect(o.refreshedAt, _now);
    expect(o.apple.linked, isTrue);
    expect(o.apple.published,
        isA<Value<bool>>().having((v) => v.value, 'v', true));
    // 5 + 2 (2 dic) + 1 (3 nov); 2 nov queda fuera de la ventana.
    expect(o.apple.downloads, isA<Value<int>>().having((v) => v.value, 'v', 8));
    final rev = (o.apple.revenue as Value<Revenue>).value;
    expect(rev.usd, closeTo(2 * 0.99 + 9 / 0.9, 1e-9));
    expect(rev.unconverted, isEmpty);
    expect(
        o.apple.rating,
        isA<Value<Rating>>()
            .having((v) => (v.value.average, v.value.count), 'r', (4.5, 120)));
    expect(o.apple.dataUntil, DateTime.utc(2026, 12, 2));

    expect(o.google.published,
        isA<Value<bool>>().having((v) => v.value, 'v', true));
    // Último día con datos: 1 dic → ventana 2 nov..1 dic.
    expect(o.google.dataUntil, DateTime.utc(2026, 12, 1));
    expect(
        o.google.downloads, isA<Value<int>>().having((v) => v.value, 'v', 110));
    final grev = (o.google.revenue as Value<Revenue>).value;
    expect(grev.usd, closeTo(9 / 0.9 + 2, 1e-9));
    expect(
        o.google.rating,
        isA<Value<Rating>>()
            .having((v) => (v.value.average, v.value.count), 'r', (4.2, null)));

    // Periodo anterior (FTD cambio-frente-periodo-anterior): Apple lee los
    // 30 días previos (4 oct..2 nov) y el 2 nov entra ahí.
    expect(o.apple.previousDownloads, 100);
    expect(o.apple.previousRevenue?.usd, 0);
    expect(o.apple.downloadsChange?.trend, ChangeTrend.down);
    expect(o.apple.downloadsChange?.percent, 92);
    // Antes 0 US\$: sube, sin porcentaje posible.
    expect(o.apple.revenueChange?.trend, ChangeTrend.up);
    expect(o.apple.revenueChange?.percent, isNull);
    // Google no tiene informe de instalaciones de octubre: un mes que falta
    // no se lee como cero descargas, y no hay flecha.
    expect(o.google.previousDownloads, isNull);
    expect(o.google.downloadsChange, isNull);
    expect(o.google.previousRevenue?.usd, 0);
  });

  test('Google compara las descargas solo con 30 días cubiertos', () async {
    final g = _GoogleFake(objects: {
      'stats/installs/installs_${_pkg}_202612_overview.csv':
          utf16(_installs({'2026-12-01': 40}), le: true),
      'stats/installs/installs_${_pkg}_202611_overview.csv': utf16(
          _installs({
            for (var day = 1; day <= 30; day++)
              '2026-11-${day.toString().padLeft(2, '0')}': 1,
          }),
          le: true),
      'stats/installs/installs_${_pkg}_202610_overview.csv': utf16(
          _installs({
            for (var day = 1; day <= 31; day++)
              '2026-10-${day.toString().padLeft(2, '0')}': 2,
          }),
          le: true),
    });
    const onlyGoogle = LinkedApp(id: 'a1', name: 'A', googlePackage: _pkg);
    final o = await refreshOverview(
        app: onlyGoogle, data: data, asc: null, play: play(g), now: _now);
    // Ventana 2 nov..1 dic: 29 + 40. Anterior 3 oct..1 nov: 29 × 2 + 1.
    expect(
        o.google.downloads, isA<Value<int>>().having((v) => v.value, 'v', 69));
    expect(o.google.previousDownloads, 59);
    expect(o.google.downloadsChange?.trend, ChangeTrend.up);
    expect(o.google.downloadsChange?.percent, 17);
  });

  test('tienda no enlazada: gris y sin peticiones', () async {
    final a = _AppleFake(salesFor: appleSales);
    final g = _GoogleFake(objects: googleObjects());
    const onlyApple = LinkedApp(id: 'a1', name: 'A', appleAppId: '111');
    final o = await refreshOverview(
        app: onlyApple, data: data, asc: asc(a), play: play(g), now: _now);
    expect(o.google.linked, isFalse);
    for (final m in [
      o.google.published,
      o.google.downloads,
      o.google.revenue,
      o.google.rating
    ]) {
      expect(
          m,
          isA<Unavailable>()
              .having((u) => u.reason, 'r', UnavailableReason.notLinked));
    }
    expect(g.requests, isEmpty);
  });

  test('sin credenciales: enlazada, con el aviso de conectar la cuenta',
      () async {
    final o = await refreshOverview(
        app: both, data: data, asc: null, play: null, now: _now);
    for (final s in [o.apple, o.google]) {
      expect(s.linked, isTrue);
      for (final m in [s.published, s.downloads, s.revenue, s.rating]) {
        expect(
            m,
            isA<Unavailable>()
                .having((u) => u.reason, 'r', UnavailableReason.noAccount));
      }
    }
    // Microsoft: la app no tiene Store ID, así que no está enlazada.
    expect(o.microsoft.linked, isFalse);
    expect(o.linkedStores.map((s) => s.store), [Store.apple, Store.google]);
  });

  test('no publicada: cifras en gris sin pedir ventas ni informes', () async {
    final a = _AppleFake(
        states: const ['PREPARE_FOR_SUBMISSION'], salesFor: appleSales);
    final g = _GoogleFake(tracks: const ['draft'], objects: googleObjects());
    final o = await refreshOverview(
        app: both, data: data, asc: asc(a), play: play(g), now: _now);
    expect(o.apple.published,
        isA<Value<bool>>().having((v) => v.value, 'v', false));
    expect(o.google.published,
        isA<Value<bool>>().having((v) => v.value, 'v', false));
    for (final m in [
      o.apple.downloads,
      o.apple.revenue,
      o.apple.rating,
      o.google.downloads,
      o.google.revenue,
      o.google.rating,
    ]) {
      expect(
          m,
          isA<Unavailable>()
              .having((u) => u.reason, 'r', UnavailableReason.notPublished));
    }
    expect(a.requests.where((r) => r.url.path == '/v1/salesReports'), isEmpty);
    expect(g.requests.where((r) => r.url.host == _storage), isEmpty);
  });

  test('sin vendedor ni bucket: missingVendor / missingBucket', () async {
    final a = _AppleFake(salesFor: appleSales);
    final g = _GoogleFake(objects: googleObjects());
    final bare = data.withReportAccess();
    final o = await refreshOverview(
        app: both, data: bare, asc: asc(a), play: play(g), now: _now);
    for (final m in [o.apple.downloads, o.apple.revenue]) {
      expect(
          m,
          isA<Unavailable>()
              .having((u) => u.reason, 'r', UnavailableReason.missingVendor));
    }
    // La puntuación de Apple no necesita vendedor.
    expect(o.apple.rating, isA<Value<Rating>>());
    for (final m in [o.google.downloads, o.google.revenue, o.google.rating]) {
      expect(
          m,
          isA<Unavailable>()
              .having((u) => u.reason, 'r', UnavailableReason.missingBucket));
    }
    expect(a.requests.where((r) => r.url.path == '/v1/salesReports'), isEmpty);
    expect(g.requests.where((r) => r.url.host == _storage), isEmpty);
  });

  test('403 de ventas o de informes: noPermission', () async {
    final a = _AppleFake(salesStatus: 403);
    final g = _GoogleFake(storageStatus: 403);
    final o = await refreshOverview(
        app: both, data: data, asc: asc(a), play: play(g), now: _now);
    for (final m in [
      o.apple.downloads,
      o.apple.revenue,
      o.google.downloads,
      o.google.revenue,
      o.google.rating,
    ]) {
      expect(
          m,
          isA<Unavailable>()
              .having((u) => u.reason, 'r', UnavailableReason.noPermission));
    }
    expect(o.apple.rating, isA<Value<Rating>>());
  });

  test('500 en una fuente: Failed con stale, el resto Value', () async {
    final a = _AppleFake(versionsStatus: 500, salesFor: appleSales);
    final g = _GoogleFake(storageStatus: 500);
    final previous = await refreshOverview(
        app: both,
        data: data,
        asc: asc(_AppleFake(salesFor: appleSales)),
        play: play(_GoogleFake(objects: googleObjects())),
        now: _now.subtract(const Duration(hours: 2)));
    final o = await refreshOverview(
        app: both,
        data: data,
        asc: asc(a),
        play: play(g),
        now: _now,
        previous: previous);
    expect(
        o.apple.published,
        isA<Failed<bool>>()
            .having((f) => (f.status, f.stale), 'f', (500, true)));
    expect(o.apple.downloads, isA<Value<int>>());
    expect(o.apple.rating, isA<Value<Rating>>());
    expect(o.google.published, isA<Value<bool>>());
    expect(o.google.downloads,
        isA<Failed<int>>().having((f) => (f.status, f.stale), 'f', (500, 110)));
    expect(o.google.dataUntil, DateTime.utc(2026, 12, 1));
  });

  test('error que no es de la tienda también queda en su cifra', () async {
    final a = _AppleFake(salesFor: (_) => 'not a report');
    final o = await refreshOverview(
        app: both, data: data, asc: asc(a), play: null, now: _now);
    expect(o.apple.downloads, isA<Failed<int>>());
    expect(o.apple.revenue, isA<Failed<Revenue>>());
    expect(o.apple.published, isA<Value<bool>>());
  });

  test('sin valoraciones: noRatings en las dos tiendas', () async {
    final a = _AppleFake(salesFor: appleSales, rating: null);
    final objs = googleObjects()
      ..remove('stats/ratings/ratings_${_pkg}_202612_overview.csv');
    final g = _GoogleFake(objects: objs);
    final o = await refreshOverview(
        app: both, data: data, asc: asc(a), play: play(g), now: _now);
    expect(
        o.apple.rating,
        isA<Unavailable<Rating>>()
            .having((u) => u.reason, 'r', UnavailableReason.noRatings));
    expect(
        o.google.rating,
        isA<Unavailable<Rating>>()
            .having((u) => u.reason, 'r', UnavailableReason.noRatings));
  });

  test('moneda sin tipo va aparte, sin sumar', () async {
    String? sales(String day) => day == '2026-12-02'
        ? tsv([appleRow('111', '1F', '1', '100', 'XTS', '12/02/2026')])
        : (DateTime.parse(day).isAfter(DateTime(2026, 12, 2)) ? null : tsv([]));
    final o = await refreshOverview(
        app: both,
        data: data,
        asc: asc(_AppleFake(salesFor: sales)),
        play: null,
        now: _now);
    final rev = (o.apple.revenue as Value<Revenue>).value;
    expect(rev.usd, 0);
    expect(rev.unconverted, {'XTS': 100});
  });

  test('Apple sin informes en 7 días: 0 sin fecha de datos', () async {
    final a = _AppleFake(salesFor: (_) => null);
    final o = await refreshOverview(
        app: both, data: data, asc: asc(a), play: null, now: _now);
    expect(o.apple.downloads, isA<Value<int>>().having((v) => v.value, 'v', 0));
    expect(o.apple.dataUntil, isNull);
    expect(a.requests.where((r) => r.url.path == '/v1/salesReports').length, 7);
  });

  test('Google: sin fichero overview usa el de países', () async {
    final g = _GoogleFake(objects: {
      'stats/installs/installs_${_pkg}_202612_country.csv': utf16(
          'Date,Package Name,Country,Install events\n'
          '2026-12-01,$_pkg,ES,3\n2026-12-01,$_pkg,US,4\n',
          le: true),
    });
    final o = await refreshOverview(
        app: both, data: data, asc: null, play: play(g), now: _now);
    expect(
        o.google.downloads, isA<Value<int>>().having((v) => v.value, 'v', 7));
  });

  test('Google: nunca escribe ni confirma una edición', () async {
    final g = _GoogleFake(objects: googleObjects());
    await refreshOverview(
        app: both, data: data, asc: null, play: play(g), now: _now);
    expect(g.requests.where((r) => r.url.path.contains(':commit')), isEmpty);
    expect(g.requests.where((r) => r.url.host == _storage && r.method != 'GET'),
        isEmpty);
  });

  // Ronda 2 de T005.
  group('ronda 2', () {
    test('F1 si falla el SKU, las descargas siguen y los ingresos fallan',
        () async {
      final a = _AppleFake(salesFor: appleSales, skuStatus: 500);
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      expect(
          o.apple.downloads, isA<Value<int>>().having((v) => v.value, 'v', 8));
      expect(o.apple.revenue,
          isA<Failed<Revenue>>().having((f) => f.status, 's', 500));
      expect(o.apple.dataUntil, DateTime.utc(2026, 12, 2));
    });

    test('F2 Google sin informe de instalaciones: 0 y sin fecha de datos',
        () async {
      final objs = googleObjects()
        ..removeWhere((k, _) => k.startsWith('stats/installs/'));
      final o = await refreshOverview(
          app: both,
          data: data,
          asc: null,
          play: play(_GoogleFake(objects: objs)),
          now: _now);
      // Sin instalaciones: 0 y la ventana acaba ayer (2 dic).
      expect(
          o.google.downloads, isA<Value<int>>().having((v) => v.value, 'v', 0));
      expect(o.google.revenue, isA<Value<Revenue>>());
      expect(o.google.dataUntil, isNull);
    });

    test(
        'F2 instalaciones con 500 e ingresos bien: la fecha es la de la '
        'ventana de ingresos', () async {
      final o = await refreshOverview(
          app: both,
          data: data,
          asc: null,
          play: play(_GoogleFake(objects: googleObjects(), failInstalls: true)),
          now: _now);
      expect(o.google.downloads, isA<Failed<int>>());
      // Ventana 3 nov..2 dic: solo entra el cobro de 2 US$ del 1 dic y los
      // 9 EUR del 20 nov.
      expect((o.google.revenue as Value<Revenue>).value.usd,
          closeTo(9 / 0.9 + 2, 1e-9));
      expect(o.google.dataUntil, DateTime.utc(2026, 12, 2));
    });

    test(
        'F4a ventas de Apple con 500: descargas e ingresos fallan, la '
        'puntuación sigue', () async {
      final a = _AppleFake(salesStatus: 500);
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      expect(o.apple.downloads,
          isA<Failed<int>>().having((f) => f.status, 's', 500));
      expect(o.apple.revenue, isA<Failed<Revenue>>());
      expect(o.apple.rating, isA<Value<Rating>>());
    });

    // Cierre SEC-3: un mensaje enorme (p. ej. una página HTML de un proxy)
    // no se guarda entero en la foto.
    test('un mensaje de error muy largo se recorta', () async {
      Future<String> message(_AppleFake a) async {
        final o = await refreshOverview(
            app: both, data: data, asc: asc(a), play: null, now: _now);
        return (o.apple.downloads as Failed<int>).message;
      }

      expect(
          await message(_AppleFake(salesStatus: 500, salesDetail: 'x' * 5000)),
          '${'x' * kMaxFailureMessage}…');
      final exact = 'y' * kMaxFailureMessage;
      expect(await message(_AppleFake(salesStatus: 500, salesDetail: exact)),
          exact);
      // Un fallo que no es de la tienda (p. ej. de red) también se recorta.
      final other = await message(_AppleFake(salesThrows: 'z' * 5000));
      expect(other.length, kMaxFailureMessage + 1);
      expect(other, endsWith('…'));
    });

    test('el recorte no parte un carácter en dos', () async {
      final a = _AppleFake(
          salesStatus: 500,
          salesDetail: '${'x' * (kMaxFailureMessage - 1)}😀${'y' * 50}');
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      final m = (o.apple.downloads as Failed<int>).message;
      final last = m.codeUnitAt(m.length - 2);
      expect(last >= 0xD800 && last <= 0xDBFF, isFalse, reason: 'mitad de 😀');
      expect(m, endsWith('…'));
    });

    test('F4b Apple busca el último informe varios días atrás', () async {
      // Informes hasta el 29 nov: ventana 31 oct..29 nov.
      String? sales(String day) {
        final d = DateTime.parse(day);
        if (d.isAfter(DateTime(2026, 11, 29))) return null;
        if (day == '2026-11-29' || day == '2026-10-31') {
          return tsv([appleRow('111', '1', '3', '0', 'USD', _us(d))]);
        }
        if (day == '2026-10-30') {
          return tsv([appleRow('111', '1', '100', '0', 'USD', _us(d))]);
        }
        return tsv([]);
      }

      final a = _AppleFake(salesFor: sales);
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      expect(o.apple.dataUntil, DateTime.utc(2026, 11, 29));
      expect(
          o.apple.downloads, isA<Value<int>>().having((v) => v.value, 'v', 6));
      final asked = a.requests
          .where((r) => r.url.path == '/v1/salesReports')
          .map((r) => r.url.queryParameters['filter[reportDate]'])
          .toList();
      expect(asked.take(4),
          ['2026-12-02', '2026-12-01', '2026-11-30', '2026-11-29']);
      // 3 días sin informe, los 30 de la ventana y los 30 anteriores (para
      // comparar con el periodo anterior).
      expect(asked.toSet().length, 63);
      expect(asked.toSet(), contains('2026-10-01'));
      expect(asked.toSet(), isNot(contains('2026-09-30')));
    });

    test('F4c Google: ingresos y puntuación fallidos guardan el valor previo',
        () async {
      final previous = await refreshOverview(
          app: both,
          data: data,
          asc: null,
          play: play(_GoogleFake(objects: googleObjects())),
          now: _now.subtract(const Duration(hours: 2)));
      final o = await refreshOverview(
          app: both,
          data: data,
          asc: null,
          play: play(_GoogleFake(storageStatus: 503)),
          now: _now,
          previous: previous);
      expect((o.google.revenue as Failed<Revenue>).stale!.usd,
          closeTo(9 / 0.9 + 2, 1e-9));
      expect((o.google.rating as Failed<Rating>).stale!.average, 4.2);
    });

    test('F4d Google el 1 de enero: lee diciembre y noviembre', () async {
      final g = _GoogleFake(objects: {
        'stats/installs/installs_${_pkg}_202612_overview.csv':
            utf16(_installs({'2026-12-30': 2, '2026-12-01': 1}), le: true),
        'stats/installs/installs_${_pkg}_202611_overview.csv':
            utf16(_installs({'2026-11-30': 50}), le: true),
        'stats/ratings/ratings_${_pkg}_202611_overview.csv':
            utf16(_ratings({'2026-11-30': '3.9'}), le: true),
      });
      final o = await refreshOverview(
          app: both,
          data: data,
          asc: null,
          play: play(g),
          now: DateTime(2027, 1, 1, 9));
      expect(o.google.dataUntil, DateTime.utc(2026, 12, 30));
      // Ventana 1 dic..30 dic: el 30 nov queda fuera.
      expect(
          o.google.downloads, isA<Value<int>>().having((v) => v.value, 'v', 3));
      expect(o.google.rating,
          isA<Value<Rating>>().having((v) => v.value.average, 'a', 3.9));
      final prefixes = g.requests
          .where((r) => r.url.queryParameters.containsKey('prefix'))
          .map((r) => r.url.queryParameters['prefix'])
          .toList();
      expect(prefixes, contains('stats/installs/installs_${_pkg}_202612_'));
      expect(prefixes, contains('stats/installs/installs_${_pkg}_202611_'));
      expect(
          prefixes, isNot(contains('stats/installs/installs_${_pkg}_202701_')));
    });
  });

  // Revisión de cierre (lente de pruebas): comportamientos que ningún test
  // fijaba.
  group('cierre', () {
    test('F-S1 READY_FOR_DISTRIBUTION cuenta como publicada', () async {
      final a = _AppleFake(
          states: const ['READY_FOR_DISTRIBUTION'], salesFor: appleSales);
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      expect(o.apple.published,
          isA<Value<bool>>().having((v) => v.value, 'v', true));
      expect(o.apple.downloads, isA<Value<int>>());
    });

    test('F-S2 Google solo con lanzamiento en curso cuenta como publicada',
        () async {
      final g =
          _GoogleFake(tracks: const ['inProgress'], objects: googleObjects());
      final o = await refreshOverview(
          app: both, data: data, asc: null, play: play(g), now: _now);
      expect(o.google.published,
          isA<Value<bool>>().having((v) => v.value, 'v', true));
    });

    test('F-S4 401 también es «sin permiso»', () async {
      final o = await refreshOverview(
          app: both,
          data: data,
          asc: asc(_AppleFake(salesStatus: 401)),
          play: null,
          now: _now);
      expect(
          o.apple.downloads,
          isA<Unavailable<int>>()
              .having((u) => u.reason, 'r', UnavailableReason.noPermission));
    });

    test('F-S5 Apple con 0 valoraciones: «Sin valoraciones», no 0 estrellas',
        () async {
      final a = _AppleFake(
          salesFor: appleSales,
          rating: const {'averageUserRating': 4.0, 'userRatingCount': 0});
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      expect(
          o.apple.rating,
          isA<Unavailable<Rating>>()
              .having((u) => u.reason, 'r', UnavailableReason.noRatings));
    });

    test('F-S13 con los dos ficheros de instalaciones se usa el overview',
        () async {
      final g = _GoogleFake(objects: {
        'stats/installs/installs_${_pkg}_202612_country.csv': utf16(
            'Date,Package Name,Country,Install events\n'
            '2026-12-01,$_pkg,ES,300\n',
            le: true),
        'stats/installs/installs_${_pkg}_202612_overview.csv':
            utf16(_installs({'2026-12-01': 4}), le: true),
      });
      final o = await refreshOverview(
          app: both, data: data, asc: null, play: play(g), now: _now);
      expect(
          o.google.downloads, isA<Value<int>>().having((v) => v.value, 'v', 4));
    });
  });

  // Prueba manual 2026-12-03: Apple responde 500 por el informe de ayer
  // mientras no lo ha publicado; el Resumen usa el último día que sí tiene.
  group('Apple informe de ayer aún no publicado', () {
    test('500 ayer: cifras hasta anteayer', () async {
      final a = _AppleFake(
          salesFor: appleSales,
          salesStatusFor: (day) => day == '2026-12-02' ? 500 : null);
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      expect(o.apple.downloads, isA<Value<int>>());
      expect(o.apple.revenue, isA<Value<Revenue>>());
      expect(o.apple.dataUntil, DateTime.utc(2026, 12, 1));
    });

    test('500 en un día dentro de la ventana sí es un error', () async {
      final a = _AppleFake(
          salesFor: appleSales,
          salesStatusFor: (day) => day == '2026-11-20' ? 500 : null);
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      expect(o.apple.downloads,
          isA<Failed<int>>().having((f) => f.status, 's', 500));
    });

    test('500 ayer y ningún informe los días anteriores: llega el error',
        () async {
      final a = _AppleFake(
          salesFor: (_) => null,
          salesStatusFor: (day) => day == '2026-12-02' ? 500 : null);
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      expect(o.apple.downloads,
          isA<Failed<int>>().having((f) => f.status, 's', 500));
    });

    test('400 ayer no se salta: llega el error', () async {
      final a = _AppleFake(
          salesFor: appleSales,
          salesStatusFor: (day) => day == '2026-12-02' ? 400 : null);
      final o = await refreshOverview(
          app: both, data: data, asc: asc(a), play: null, now: _now);
      expect(o.apple.downloads,
          isA<Failed<int>>().having((f) => f.status, 's', 400));
    });
  });
}
