import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../core/overview_test.dart' show appleRow, tsv, utf16, zipOf;
import '../support/fake_store.dart';

// Copia local de informes (spec cache-informes-tiendas): vigencia, una sola
// petición, cuentas separadas, copia dañada y contenido sin secretos.

const _vendor = '85012345';
const _bucket = 'pubsite_prod_rev_123';

late TestKeys keys;

/// Apple falso: [status] decide la respuesta de un `FREQ:yyyy-MM-dd`; null
/// da un informe con 10 descargas de la app 1 en ese día.
class _Apple {
  _Apple(this.status);
  int? Function(String key) status;
  final hits = <String>[];
  late final AscClient client = AscClient(
      AppleCredentials('issuer', 'KEY123', keys.ecPem),
      retryDelay: (_) async {}, httpClient: MockClient((r) async {
    final date = r.url.queryParameters['filter[reportDate]']!;
    final key = '${r.url.queryParameters['filter[frequency]']}:$date';
    hits.add(key);
    final code = status(key);
    if (code != null) return http.Response('{}', code);
    final d = DateTime.parse(date);
    final us = '${d.month.toString().padLeft(2, '0')}/'
        '${d.day.toString().padLeft(2, '0')}/${d.year}';
    return http.Response(tsv([appleRow('1', '1', '10', '0', 'USD', us)]), 200);
  }));
}

/// Apple falso cuyo informe diario trae la columna `Country Code`.
class _AppleWithCountry {
  late final AscClient client = AscClient(
      AppleCredentials('issuer', 'KEY123', keys.ecPem),
      retryDelay: (_) async {}, httpClient: MockClient((r) async {
    final d = DateTime.parse(r.url.queryParameters['filter[reportDate]']!);
    final us = '${d.month.toString().padLeft(2, '0')}/'
        '${d.day.toString().padLeft(2, '0')}/${d.year}';
    return http.Response(
        'Provider\tApple Identifier\tParent Identifier\t'
        'Product Type Identifier\tUnits\tCustomer Price\t'
        'Customer Currency\tCountry Code\tBegin Date\n'
        'APPLE\t1\t\t1\t3\t0\tEUR\tes\t$us\n',
        200);
  }));
}

/// Google falso con objetos en memoria y contador de peticiones.
class _Google {
  final objects = <String, List<int>>{};
  final hits = <String>[];
  late final PlayClient client = PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: MockClient((r) async {
    if (r.url.host == 'oauth2.test') {
      return http.Response(
          jsonEncode({'access_token': 't', 'expires_in': 3600}), 200);
    }
    hits.add(r.url.toString());
    if (r.url.queryParameters['alt'] == 'media') {
      final name = Uri.decodeComponent(r.url.pathSegments.last);
      return http.Response.bytes(objects[name]!, 200);
    }
    final prefix = r.url.queryParameters['prefix'] ?? '';
    return http.Response(
        jsonEncode({
          'items': [
            for (final n in objects.keys)
              if (n.startsWith(prefix)) {'name': n}
          ]
        }),
        200);
  }));
}

String _installsCsv(String pkg, Map<String, int> perDay) =>
    'Date,Package Name,Install events,Daily Device Installs\n'
    '${perDay.entries.map((e) => '${e.key},$pkg,${e.value},99').join('\n')}\n';

void main() {
  setUpAll(() async => keys = await TestKeys.generate());

  var now = DateTime(2026, 12, 8, 10);
  DateTime clock() => now;
  setUp(() => now = DateTime(2026, 12, 8, 10));

  group('App Store', () {
    test('CA1: a definitive day is asked for once, then read from the copy',
        () async {
      final apple = _Apple((_) => null);
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      final first = await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      now = now.add(const Duration(days: 30));
      final again = await ReportLibrary(store: store, clock: clock)
          .appleRows(apple.client, _vendor, 'DAILY', day);
      expect(first!.single.units, 10);
      expect(again!.single.units, 10);
      expect(again.single.date, day);
      expect(apple.hits, ['DAILY:2026-11-20']);
    });

    test('a recent day is provisional: reused for an hour, then renewed',
        () async {
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      final day = DateTime.utc(2026, 12, 6);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      now = now.add(const Duration(minutes: 59));
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      expect(apple.hits, hasLength(1));
      now = now.add(const Duration(minutes: 2));
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      expect(apple.hits, hasLength(2));
    });

    test('an old day without report is kept as "no sales"', () async {
      final apple = _Apple((_) => 404);
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      final day = DateTime.utc(2026, 11, 30); // 8 days before Dec 8
      expect(await lib.appleRows(apple.client, _vendor, 'DAILY', day), isEmpty);
      now = now.add(const Duration(days: 2));
      expect(await lib.appleRows(apple.client, _vendor, 'DAILY', day), isEmpty);
      expect(apple.hits, hasLength(1));
    });

    test('a recent missing day is not saved and is remembered for 2 minutes',
        () async {
      final apple = _Apple((_) => 404);
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      final day = DateTime.utc(2026, 12, 7);
      expect(await lib.appleRows(apple.client, _vendor, 'DAILY', day), isNull);
      expect(await lib.appleRows(apple.client, _vendor, 'DAILY', day), isNull);
      expect(apple.hits, hasLength(1));
      expect(store.entries, isEmpty);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day, retry: true);
      expect(apple.hits, hasLength(2));
      now = now.add(const Duration(minutes: 3));
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      expect(apple.hits, hasLength(3));
    });

    test('CA3: a failed day is not saved, the error is shared for 2 minutes',
        () async {
      var code = 500;
      final apple = _Apple((_) => code);
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      final day = DateTime.utc(2026, 11, 10);
      Future<Object?> read() =>
          lib.appleRows(apple.client, _vendor, 'DAILY', day);
      await expectLater(read(), throwsA(isA<ApiException>()));
      await expectLater(read(), throwsA(isA<ApiException>()));
      expect(apple.hits, hasLength(1));
      expect(store.entries, isEmpty);
      code = 0;
      apple.status = (_) => null;
      now = now.add(const Duration(minutes: 3));
      expect((await read())! as List, hasLength(1));
      expect(apple.hits, hasLength(2));
    });

    test('a stale provisional copy survives a failed renewal', () async {
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      final day = DateTime.utc(2026, 12, 7);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      apple.status = (_) => 503;
      now = now.add(const Duration(hours: 2));
      final rows = await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      expect(rows!.single.units, 10);
      expect(apple.hits, hasLength(2));
    });

    test('CA2: the same day asked for at once makes one request', () async {
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      final all = await Future.wait([
        for (var i = 0; i < 5; i++)
          lib.appleRows(apple.client, _vendor, 'DAILY', day)
      ]);
      expect(all.every((r) => r!.single.units == 10), true);
      expect(apple.hits, hasLength(1));
    });

    test('CA8: two vendor numbers never share a copy', () async {
      final apple = _Apple((_) => null);
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      await lib.appleRows(apple.client, '111', 'DAILY', day);
      await lib.appleRows(apple.client, '222', 'DAILY', day);
      expect(apple.hits, hasLength(2));
      expect(store.entries.keys, hasLength(2));
      expect(appleReportSpace('111'), isNot(appleReportSpace('222')));
    });

    test('CA9: clearing one account forgets only that account', () async {
      final apple = _Apple((_) => null);
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      await lib.appleRows(apple.client, '111', 'DAILY', day);
      await lib.appleRows(apple.client, '222', 'DAILY', day);
      await lib.clearApple('111');
      await lib.appleRows(apple.client, '111', 'DAILY', day);
      await lib.appleRows(apple.client, '222', 'DAILY', day);
      expect(apple.hits.where((h) => h == 'DAILY:2026-11-20'), hasLength(3));
    });
  });

  group('files', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('reports'));
    tearDown(() => dir.delete(recursive: true));

    test('CA11: a damaged copy counts as absent and is fetched again',
        () async {
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(store: FileReportCacheStore(dir), clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      final files = dir.listSync(recursive: true).whereType<File>().toList();
      expect(files, hasLength(1));
      files.single.writeAsStringSync('{"v":1,"state":');
      final rows =
          await ReportLibrary(store: FileReportCacheStore(dir), clock: clock)
              .appleRows(apple.client, _vendor, 'DAILY', day);
      expect(rows!.single.units, 10);
      expect(apple.hits, hasLength(2));
      expect(
          jsonDecode(files.single.readAsStringSync())['state'], 'definitive');
    });

    test('CA14: copies and paths hold no credential, vendor or bucket',
        () async {
      final apple = _Apple((_) => null);
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202611_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-11-02': 4}), le: true);
      final lib = ReportLibrary(store: FileReportCacheStore(dir), clock: clock);
      await lib.appleRows(
          apple.client, _vendor, 'DAILY', DateTime.utc(2026, 11, 20));
      await lib.googleInstalls(google.client, _bucket, 'com.x', '202611');
      final files = dir.listSync(recursive: true).whereType<File>();
      expect(files, hasLength(2));
      for (final f in files) {
        final text = f.readAsStringSync();
        for (final secret in [
          _vendor,
          _bucket,
          'issuer',
          'KEY123',
          'PRIVATE KEY',
          'svc@example.invalid',
          'access_token',
        ]) {
          expect(text, isNot(contains(secret)), reason: f.path);
          expect(f.path, isNot(contains(secret)));
        }
      }
    });
  });

  group('Google Play', () {
    test(
        'reads install events from the real header, «Package name» in lower case',
        () async {
      // Cabecera tal como la escribe Google (informe real de diciembre).
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202611_overview.csv'] = utf16(
            'Date,Package name,Daily Device Installs,Daily Device Uninstalls,'
            'Daily Device Upgrades,Total User Installs,Daily User Installs,'
            'Daily User Uninstalls,Active Device Installs,Install events,'
            'Update events,Uninstall events\n'
            '2026-11-01,com.x,19,0,0,0,13,10,827,20,152,10\n'
            '2026-11-02,com.x,12,0,0,0,13,9,824,13,101,8\n',
            le: true);
      final lib = ReportLibrary(clock: clock);
      final rows =
          await lib.googleInstalls(google.client, _bucket, 'com.x', '202611');
      expect(rows, hasLength(2));
      expect(rows!.first['Package Name'], 'com.x');
      // Install events, no Daily Device Installs (19, 12).
      expect(rows.map((r) => r['Install events']), ['20', '13']);
      expect(rows.first.containsKey('Daily Device Installs'), isFalse);
    });

    test(
        'CA7: the current month is renewed after an hour; a closed month '
        'is final', () async {
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202612_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-12-01': 3}), le: true)
        ..objects['stats/installs/installs_com.x_202610_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-10-01': 5}), le: true);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      Future<int> sum(String month) async =>
          (await lib.googleInstalls(google.client, _bucket, 'com.x', month))!
              .map((r) => int.parse(r['Install events']!))
              .fold<int>(0, (a, b) => a + b);
      expect(await sum('202612'), 3);
      expect(await sum('202610'), 5);
      final firstHits = google.hits.length;
      google.objects['stats/installs/installs_com.x_202612_overview.csv'] =
          utf16(_installsCsv('com.x', {'2026-12-01': 3, '2026-12-02': 6}),
              le: true);
      now = now.add(const Duration(minutes: 61));
      expect(await sum('202612'), 9);
      expect(await sum('202610'), 5);
      // Only the current month was listed and downloaded again.
      expect(google.hits.length - firstHits, 2);
    });

    test('a month is final from the 15th of the next month', () async {
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202611_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-11-01': 1}), le: true);
      now = DateTime(2026, 12, 15, 9);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      await lib.googleInstalls(google.client, _bucket, 'com.x', '202611');
      final hits = google.hits.length;
      now = now.add(const Duration(days: 3));
      await lib.googleInstalls(google.client, _bucket, 'com.x', '202611');
      expect(google.hits.length, hits);
    });

    test('installs fall back to one breakdown, one row per day and segment',
        () async {
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202611_country.csv'] = utf16(
            'Date,Package Name,Country,Install events\n'
            '2026-11-02,com.x,ES,4\n2026-11-02,com.x,FR,1\n'
            '2026-11-02,com.x,ES,4\n'
            '2026-11-02,com.y,ES,9\n2026-10-31,com.x,ES,7\n',
            le: true)
        ..objects['stats/installs/installs_com.x_202611_device.csv'] = utf16(
            'Date,Package Name,Device,Install events\n'
            '2026-11-02,com.x,phone,50\n',
            le: true);
      final lib = ReportLibrary(clock: clock);
      final rows =
          await lib.googleInstalls(google.client, _bucket, 'com.x', '202611');
      // One breakdown only (8f8ec89): never country and device added up.
      expect(rows, [
        {'Date': '2026-11-02', 'Package Name': 'com.x', 'Install events': '4'},
        {'Date': '2026-11-02', 'Package Name': 'com.x', 'Install events': '1'},
      ]);
    });

    for (final (dimension, column) in [
      ('country', 'Country'),
      ('device', 'Device'),
      ('app_version', 'App Version Code'),
      ('carrier', 'Carrier'),
      ('language', 'Language'),
      ('os_version', 'Android OS Version'),
    ]) {
      test('a $dimension breakdown keeps one row per day and $column',
          () async {
        final google = _Google()
          ..objects['stats/installs/installs_com.x_202611_$dimension.csv'] =
              utf16(
                  'Date,Package Name,$column,Install events\n'
                  '2026-11-02,com.x,A,4\n2026-11-02,com.x,B,1\n'
                  '2026-11-02,com.x, A ,4\n2026-11-03,com.x,A,2\n',
                  le: true);
        final rows = await ReportLibrary(clock: clock)
            .googleInstalls(google.client, _bucket, 'com.x', '202611');
        expect(rows!.map((r) => r['Install events']), ['4', '1', '2']);
      });
    }

    for (final (name, file, header) in [
      ('an unknown breakdown', 'installs_com.x_202611_region.csv', 'Region'),
      (
        'a breakdown without its column',
        'installs_com.x_202611_device.csv',
        'Other'
      ),
    ]) {
      test('$name keeps every row', () async {
        final google = _Google()
          ..objects['stats/installs/$file'] = utf16(
              'Date,Package Name,$header,Install events\n'
              '2026-11-02,com.x,A,4\n2026-11-02,com.x,A,4\n',
              le: true);
        final rows = await ReportLibrary(clock: clock)
            .googleInstalls(google.client, _bucket, 'com.x', '202611');
        expect(rows, hasLength(2));
      });
    }

    test('sales keep late charges and their order identity, nothing else',
        () async {
      final csv = utf16(
          'Order Number,Order Charged Date,Financial Status,Package ID,'
          'Currency of Sale,Charged Amount,Buyer Country\n'
          'GPA.1,2026-11-03,Charged,com.x,EUR,1.99,ES\n'
          'GPA.2,2026-10-31,Charged,com.x,EUR,5.00,ES\n'
          'GPA.3,not-a-day,Charged,com.x,EUR,5.00,ES\n',
          le: true);
      final google = _Google()
        ..objects['sales/salesreport_202611.zip'] =
            zipOf({'salesreport_202611.csv': csv}, stored: {});
      final rows = await ReportLibrary(clock: clock)
          .googleSales(google.client, _bucket, '202611');
      expect(rows, [
        {
          'Package ID': 'com.x',
          'Financial Status': 'Charged',
          'Order Charged Date': '2026-11-03',
          'Currency of Sale': 'EUR',
          'Charged Amount': '1.99',
          'Order Number': 'GPA.1',
        },
        {
          'Package ID': 'com.x',
          'Financial Status': 'Charged',
          'Order Charged Date': '2026-10-31',
          'Currency of Sale': 'EUR',
          'Charged Amount': '5.00',
          'Order Number': 'GPA.2',
        },
      ]);
    });

    test('a missing recent month is not saved; a missing closed one is',
        () async {
      final google = _Google();
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      expect(await lib.googleSales(google.client, _bucket, '202612'), isNull);
      expect(store.entries, isEmpty);
      expect(await lib.googleSales(google.client, _bucket, '202610'), isNull);
      expect(store.entries.values.single.keys, ['sales-202610']);
    });
  });

  // Ronda de revisión (2026-12-08): bordes de las constantes, copia con filas
  // dañadas, borrado durante una descarga y dos paquetes de Google.
  group('review round', () {
    test('Apple: 3 days old is definitive, 2 days old is provisional',
        () async {
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      final threeDays = DateTime.utc(2026, 12, 5);
      final twoDays = DateTime.utc(2026, 12, 6);
      await lib.appleRows(apple.client, _vendor, 'DAILY', threeDays);
      await lib.appleRows(apple.client, _vendor, 'DAILY', twoDays);
      now = now.add(const Duration(minutes: 61));
      await lib.appleRows(apple.client, _vendor, 'DAILY', threeDays);
      await lib.appleRows(apple.client, _vendor, 'DAILY', twoDays);
      expect(apple.hits.where((h) => h == 'DAILY:2026-12-05'), hasLength(1));
      expect(apple.hits.where((h) => h == 'DAILY:2026-12-06'), hasLength(2));
    });

    test('Apple: a 404 is "no sales" from 8 days, not at 7 nor at 360',
        () async {
      final apple = _Apple((_) => 404);
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      final today = DateTime.utc(2026, 12, 8);
      Future<List<AppleSalesRow>?> at(int age) => lib.appleRows(
          apple.client, _vendor, 'DAILY', today.subtract(Duration(days: age)));
      expect(await at(7), isNull);
      expect(await at(8), isEmpty);
      expect(await at(359), isEmpty);
      expect(await at(360), isNull);
      expect(store.entries.values.single, hasLength(2));
    });

    test('Google: on the 14th of the next month a month is still renewed',
        () async {
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202611_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-11-01': 1}), le: true);
      now = DateTime(2026, 12, 14, 9);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      await lib.googleInstalls(google.client, _bucket, 'com.x', '202611');
      final hits = google.hits.length;
      now = now.add(const Duration(minutes: 61));
      await lib.googleInstalls(google.client, _bucket, 'com.x', '202611');
      expect(google.hits.length, greaterThan(hits));
    });

    test('Google: two packages of one bucket never share installs', () async {
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202610_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-10-01': 5}), le: true)
        ..objects['stats/installs/installs_com.y_202610_overview.csv'] =
            utf16(_installsCsv('com.y', {'2026-10-01': 7}), le: true);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      final x =
          await lib.googleInstalls(google.client, _bucket, 'com.x', '202610');
      final y =
          await lib.googleInstalls(google.client, _bucket, 'com.y', '202610');
      expect(x!.single['Install events'], '5');
      expect(y!.single['Package Name'], 'com.y');
      expect(y.single['Install events'], '7');
    });

    test('an old Apple monthly copy, without countries, is still used',
        () async {
      final apple = _Apple((_) => null);
      final store = MemoryReportCacheStore();
      await store.write(
          appleReportSpace(_vendor),
          'MONTHLY-2026-10-01',
          '{"v":1,"state":"definitive","at":"2026-11-21T00:00:00Z",'
              '"rows":[{"id":"1","parent":"","type":"1","units":4,'
              '"price":0,"currency":"USD","date":"2026-10-01"}]}');
      final lib = ReportLibrary(store: store, clock: clock);
      final got = await lib.appleRows(
          apple.client, _vendor, 'MONTHLY', DateTime.utc(2026, 10, 1));
      expect(got!.single.units, 4);
      expect(apple.hits, isEmpty);
    });

    test('an old Apple daily copy is asked again once, to learn countries',
        () async {
      final apple = _Apple((_) => null);
      final store = MemoryReportCacheStore();
      final space = appleReportSpace(_vendor);
      await store.write(
          space,
          'DAILY-2026-11-20',
          '{"v":1,"state":"definitive","at":"2026-11-21T00:00:00Z",'
              '"rows":[{"id":"1","parent":"","type":"1","units":4,'
              '"price":0,"currency":"USD","date":"2026-11-20"}]}');
      final lib = ReportLibrary(store: store, clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      expect(
          (await lib.appleRows(apple.client, _vendor, 'DAILY', day))!
              .single
              .units,
          10);
      expect(apple.hits, ['DAILY:2026-11-20']);
      expect(jsonDecode((await store.read(space, 'DAILY-2026-11-20'))!)['v'],
          kAppleReportCopyVersion);
      await ReportLibrary(store: store, clock: clock)
          .appleRows(apple.client, _vendor, 'DAILY', day);
      expect(apple.hits, hasLength(1));
    });

    test('an old Apple daily copy stays if Apple no longer has the report',
        () async {
      final apple = _Apple((_) => 404);
      final store = MemoryReportCacheStore();
      await store.write(
          appleReportSpace(_vendor),
          'DAILY-2026-11-20',
          '{"v":1,"state":"definitive","at":"2026-11-21T00:00:00Z",'
              '"rows":[{"id":"1","parent":"","type":"1","units":4,'
              '"price":0,"currency":"USD","date":"2026-11-20"}]}');
      final lib = ReportLibrary(store: store, clock: clock);
      final got = await lib.appleRows(
          apple.client, _vendor, 'DAILY', DateTime.utc(2026, 11, 20));
      expect(got!.single.units, 4);
    });

    test('an Apple daily copy keeps the country of each row', () async {
      final apple = _Apple((_) => null);
      final store = MemoryReportCacheStore();
      final day = DateTime.utc(2026, 11, 20);
      await ReportLibrary(store: store, clock: clock)
          .appleRows(_AppleWithCountry().client, _vendor, 'DAILY', day);
      final got = await ReportLibrary(store: store, clock: clock)
          .appleRows(apple.client, _vendor, 'DAILY', day);
      expect(got!.single.country, 'ES');
      expect(apple.hits, isEmpty);
    });

    test('a Google copy of the old format is fetched again', () async {
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202610_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-10-01': 5}), le: true);
      final store = MemoryReportCacheStore();
      await store.write(
          googleReportSpace(_bucket),
          'installs-com.x-202610',
          // Formato 4: guardaba Daily Device Installs.
          '{"v":4,"state":"definitive","at":"2026-11-21T00:00:00Z",'
              '"rows":[{"Date":"2026-10-01","Package Name":"com.x",'
              '"Daily Device Installs":"9"}]}');
      final lib = ReportLibrary(store: store, clock: clock);
      final rows =
          await lib.googleInstalls(google.client, _bucket, 'com.x', '202610');
      expect(rows!.single['Install events'], '5');
    });

    test('Google: a stale provisional copy survives a failed renewal',
        () async {
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202612_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-12-01': 3}), le: true);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      await lib.googleInstalls(google.client, _bucket, 'com.x', '202612');
      google.objects.clear(); // listing now finds no file: download fails
      google.objects['stats/installs/installs_com.x_202612_overview.csv'] = [];
      now = now.add(const Duration(minutes: 61));
      final rows =
          await lib.googleInstalls(google.client, _bucket, 'com.x', '202612');
      expect(rows, isNotNull);
    });

    for (final (name, rows) in [
      ('a row of the wrong shape', '[1]'),
      ('a field of the wrong type', '[{"id":1}]'),
    ]) {
      test('CA11: Apple copy with $name is fetched again', () async {
        final apple = _Apple((_) => null);
        final store = MemoryReportCacheStore();
        final space = appleReportSpace(_vendor);
        await store.write(space, 'DAILY-2026-11-20',
            '{"v":1,"state":"definitive","at":"2026-11-21T00:00:00Z","rows":$rows}');
        final lib = ReportLibrary(store: store, clock: clock);
        final got = await lib.appleRows(
            apple.client, _vendor, 'DAILY', DateTime.utc(2026, 11, 20));
        expect(got!.single.units, 10);
        expect(apple.hits, ['DAILY:2026-11-20']);
      });
    }

    test('a format 4 Google sales copy is still read, not fetched again',
        () async {
      final google = _Google();
      final store = MemoryReportCacheStore();
      await store.write(
          googleReportSpace(_bucket),
          'sales-202610',
          '{"v":4,"state":"definitive","at":"2026-11-21T00:00:00Z",'
              '"rows":[{"Order Charged Date":"2026-10-01"}]}');
      final lib = ReportLibrary(store: store, clock: clock);
      final rows = await lib.googleSales(google.client, _bucket, '202610');
      expect(rows!.single['Order Charged Date'], '2026-10-01');
      expect(google.hits, isEmpty);
    });

    test('CA11: Google copy with non-text values is fetched again', () async {
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202610_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-10-01': 5}), le: true);
      final store = MemoryReportCacheStore();
      await store.write(
          googleReportSpace(_bucket),
          'installs-com.x-202610',
          '{"v":1,"state":"definitive","at":"2026-11-21T00:00:00Z",'
              '"rows":[{"Date":1}]}');
      final lib = ReportLibrary(store: store, clock: clock);
      final rows =
          await lib.googleInstalls(google.client, _bucket, 'com.x', '202610');
      expect(rows!.single['Install events'], '5');
    });

    test('CA9: a request running during a clear does not bring the copy back',
        () async {
      final gate = Completer<void>();
      var hits = 0;
      final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
          retryDelay: (_) async {}, httpClient: MockClient((r) async {
        hits++;
        if (hits == 1) await gate.future;
        return http.Response(
            tsv([appleRow('1', '1', '10', '0', 'USD', '11/20/2026')]), 200);
      }));
      addTearDown(asc.close);
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      final running = lib.appleRows(asc, _vendor, 'DAILY', day);
      await Future<void>.delayed(Duration.zero);
      await lib.clearApple(_vendor);
      gate.complete();
      expect((await running)!.single.units, 10);
      expect(store.entries, isEmpty);
      // The next request asks the store again instead of joining the old one.
      await lib.appleRows(asc, _vendor, 'DAILY', day);
      expect(hits, 2);
      expect(store.entries.values.single, hasLength(1));
    });
  });

  group('clear during a request', () {
    // Apple whose first answer waits for [gate]; [first] is that answer.
    (AscClient, List<int>) gated(Completer<void> gate, int first) {
      final hits = <int>[0];
      final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
          retryDelay: (_) async {}, httpClient: MockClient((r) async {
        final n = ++hits[0];
        if (n == 1) {
          await gate.future;
          if (first != 200) return http.Response('{}', first);
        }
        return http.Response(
            tsv([appleRow('1', '1', '10', '0', 'USD', '12/07/2026')]), 200);
      }));
      addTearDown(asc.close);
      return (asc, hits);
    }

    for (final status in [404, 500]) {
      test('a $status that lands after a clear is not remembered', () async {
        final gate = Completer<void>();
        final (asc, hits) = gated(gate, status);
        final lib =
            ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
        final day = DateTime.utc(2026, 12, 7);
        final running = lib.appleRows(asc, _vendor, 'DAILY', day);
        await Future<void>.delayed(Duration.zero);
        await lib.clearApple(_vendor);
        gate.complete();
        await running.then((_) {}, onError: (_) {});
        final rows = await lib.appleRows(asc, _vendor, 'DAILY', day);
        expect(rows!.single.units, 10);
        expect(hits[0], 2);
      });
    }

    test('a request made after a clear does not join the old one', () async {
      final gate = Completer<void>();
      final (oldClient, _) = _client(gate);
      final (freshClient, freshHits) = _client();
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(store: store, clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      final old = lib.appleRows(oldClient, _vendor, 'DAILY', day);
      await Future<void>.delayed(Duration.zero);
      await lib.clearApple(_vendor);
      final fresh = lib.appleRows(freshClient, _vendor, 'DAILY', day);
      await Future<void>.delayed(Duration.zero);
      expect(freshHits[0], 1);
      gate.complete();
      await old;
      await fresh;
      expect(store.entries.values.single, hasLength(1));
    });
  });

  group('clear during a disk read or write', () {
    test('a write still reaching the disk does not survive the clear',
        () async {
      final gate = Completer<void>();
      final store = _SlowStore(writeGate: gate);
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(store: store, clock: clock);
      final running = lib.appleRows(
          apple.client, _vendor, 'DAILY', DateTime.utc(2026, 11, 20));
      await store.writeStarted.future;
      final clearing = lib.clearApple(_vendor);
      gate.complete();
      await clearing;
      await running;
      expect(store.entries, isEmpty);
    });

    test('a write that starts during a clear lands after it', () async {
      final gate = Completer<void>();
      final store = _SlowStore(clearGate: gate);
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(store: store, clock: clock);
      final clearing = lib.clearApple(_vendor);
      final fresh = lib.appleRows(
          apple.client, _vendor, 'DAILY', DateTime.utc(2026, 11, 20));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      gate.complete();
      await clearing;
      await fresh;
      expect(store.entries.values.single, hasLength(1));
    });

    test('a read that a clear overtakes does not refill memory', () async {
      final apple = _Apple((_) => null);
      final day = DateTime.utc(2026, 11, 20);
      final gate = Completer<void>();
      final store = _SlowStore(readGate: gate);
      await ReportLibrary(store: MemoryReportCacheStore(), clock: clock)
          .appleRows(apple.client, _vendor, 'DAILY', day)
          .then((_) {});
      // Seed the slow store with the copy the first library saved.
      store.entries[appleReportSpace(_vendor)] = {
        'DAILY-2026-11-20':
            '{"v":$kAppleReportCopyVersion,"state":"definitive","at":"2026-11-21T00:00:00Z",'
                '"rows":[{"id":"1","parent":"","type":"1","units":10,'
                '"price":0,"currency":"USD","date":"2026-11-20"}]}',
      };
      final lib = ReportLibrary(store: store, clock: clock);
      final running = lib.appleRows(apple.client, _vendor, 'DAILY', day);
      await store.readStarted.future;
      // The clear queues behind the read, which then finds itself overtaken.
      final clearing = lib.clearApple(_vendor);
      gate.complete();
      await clearing;
      await running;
      final hits = apple.hits.length;
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      expect(apple.hits.length, hits + 1);
      expect(store.entries.values.single, hasLength(1));
    });

    test('an old request ending after a clear leaves the new one shared',
        () async {
      final gates = [Completer<void>(), Completer<void>()];
      final (oldClient, _) = _client(gates[0]);
      final (freshClient, _) = _client(gates[1]);
      final (thirdClient, thirdHits) = _client();
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      final old = lib.appleRows(oldClient, _vendor, 'DAILY', day);
      await Future<void>.delayed(Duration.zero);
      await lib.clearApple(_vendor);
      final fresh = lib.appleRows(freshClient, _vendor, 'DAILY', day);
      await Future<void>.delayed(Duration.zero);
      gates[0].complete();
      await old;
      await Future<void>.delayed(Duration.zero);
      // Joins the fresh request instead of asking the store again.
      final third = lib.appleRows(thirdClient, _vendor, 'DAILY', day);
      await Future<void>.delayed(Duration.zero);
      expect(thirdHits[0], 0);
      gates[1].complete();
      await fresh;
      await third;
    });
  });

  group('one queue per account', () {
    test('a request waiting behind a clear is dropped by a second clear',
        () async {
      final gate = Completer<void>();
      final store = _SlowStore(clearGate: gate);
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(store: store, clock: clock);
      final first = lib.clearApple(_vendor);
      final request = lib.appleRows(
          apple.client, _vendor, 'DAILY', DateTime.utc(2026, 11, 20));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final second = lib.clearApple(_vendor);
      gate.complete();
      await Future.wait([first, second, request]);
      expect(store.entries, isEmpty);
    });

    test('a request after two quick clears is kept', () async {
      final gate = Completer<void>();
      final store = _SlowStore(clearGate: gate);
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(store: store, clock: clock);
      final first = lib.clearApple(_vendor);
      final second = lib.clearApple(_vendor);
      final request = lib.appleRows(
          apple.client, _vendor, 'DAILY', DateTime.utc(2026, 11, 20));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      gate.complete();
      await Future.wait([first, second, request]);
      expect(store.entries.values.single, hasLength(1));
    });

    test('Google: a read that a clear overtakes keeps nothing', () async {
      final google = _Google()
        ..objects['stats/installs/installs_com.x_202612_overview.csv'] =
            utf16(_installsCsv('com.x', {'2026-12-01': 3}), le: true);
      final gate = Completer<void>();
      final store = _SlowStore(readGate: gate);
      final lib = ReportLibrary(store: store, clock: clock);
      final running =
          lib.googleInstalls(google.client, _bucket, 'com.x', '202612');
      await store.readStarted.future;
      final clearing = lib.clearGoogle(_bucket);
      gate.complete();
      await clearing;
      expect((await running)!.single['Install events'], '3');
      expect(store.entries, isEmpty);
    });

    test('a miss after a clear is remembered again', () async {
      final apple = _Apple((_) => 404);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      final day = DateTime.utc(2026, 12, 7);
      await lib.clearApple(_vendor);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      expect(apple.hits, hasLength(1));
    });

    test('a clear forgets a recent miss', () async {
      final apple = _Apple((_) => 404);
      final lib = ReportLibrary(store: MemoryReportCacheStore(), clock: clock);
      final day = DateTime.utc(2026, 12, 7);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      await lib.clearApple(_vendor);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      expect(apple.hits, hasLength(2));
    });

    test('without a store a day is still asked for once per session', () async {
      final apple = _Apple((_) => null);
      final lib = ReportLibrary(clock: clock);
      final day = DateTime.utc(2026, 11, 20);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      await lib.appleRows(apple.client, _vendor, 'DAILY', day);
      expect(apple.hits, hasLength(1));
    });

    test('an account the app does not keep leaves nothing', () async {
      final apple = _Apple((_) => null);
      final store = MemoryReportCacheStore();
      final lib = ReportLibrary(
          store: store,
          clock: clock,
          keeps: (space) => space == appleReportSpace('85'));
      final day = DateTime.utc(2026, 11, 20);
      await lib.appleRows(apple.client, '11', 'DAILY', day);
      await lib.appleRows(apple.client, '11', 'DAILY', day);
      await lib.appleRows(apple.client, '85', 'DAILY', day);
      expect(apple.hits, hasLength(3));
      expect(store.entries.keys, {appleReportSpace('85')});
    });
  });
}

/// A memory store whose read, write or clear waits for a gate.
class _SlowStore extends MemoryReportCacheStore {
  _SlowStore({this.readGate, this.writeGate, this.clearGate});
  final Completer<void>? readGate, writeGate, clearGate;
  final readStarted = Completer<void>();
  final writeStarted = Completer<void>();

  @override
  Future<String?> read(String space, String key) async {
    final value = entries[space]?[key];
    if (!readStarted.isCompleted) readStarted.complete();
    if (readGate case final gate?) await gate.future;
    return value;
  }

  @override
  Future<void> write(String space, String key, String value) async {
    if (!writeStarted.isCompleted) writeStarted.complete();
    if (writeGate case final gate?) await gate.future;
    return super.write(space, key, value);
  }

  @override
  Future<void> clear(String space) async {
    if (clearGate case final gate?) await gate.future;
    return super.clear(space);
  }
}

/// One Apple client per caller, answering one report after [gate]: the
/// client shares identical requests in flight itself (8f8ec89), so only the
/// library can join two callers.
(AscClient, List<int>) _client([Completer<void>? gate]) {
  final hits = <int>[0];
  final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
      retryDelay: (_) async {}, httpClient: MockClient((r) async {
    hits[0]++;
    if (gate != null) await gate.future;
    return http.Response(
        tsv([appleRow('1', '1', '10', '0', 'USD', '11/20/2026')]), 200);
  }));
  addTearDown(asc.close);
  return (asc, hits);
}
