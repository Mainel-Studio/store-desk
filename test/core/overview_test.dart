import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

const _appleHeader = 'Provider\tApple Identifier\tParent Identifier\t'
    'Product Type Identifier\tUnits\tCustomer Price\tCustomer Currency\t'
    'Begin Date';

String appleRow(
  String appId,
  String type,
  String units,
  String price,
  String cur,
  String date, {
  String parent = '',
}) =>
    'APPLE\t$appId\t$parent\t$type\t$units\t$price\t$cur\t$date';

String tsv(List<String> rows) => '$_appleHeader\n${rows.join('\n')}\n';

Uint8List utf16(String s, {required bool le, bool bom = true}) {
  final out = <int>[];
  void unit(int u) => out.addAll(le ? [u & 0xff, u >> 8] : [u >> 8, u & 0xff]);
  if (bom) unit(0xFEFF);
  s.codeUnits.forEach(unit);
  return Uint8List.fromList(out);
}

int _crc32(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c ^= b;
    for (var i = 0; i < 8; i++) {
      c = (c & 1) != 0 ? (c >> 1) ^ 0xEDB88320 : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}

Uint8List _struct(int n, void Function(ByteData) f) {
  final b = ByteData(n);
  f(b);
  return b.buffer.asUint8List();
}

/// ZIP construido a mano: cabecera local + datos + directorio central + EOCD.
Uint8List zipOf(Map<String, List<int>> files, {required Set<String> stored}) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  for (final e in files.entries) {
    final name = utf8.encode(e.key);
    final raw = e.value;
    final isStored = stored.contains(e.key);
    final data = isStored ? raw : ZLibEncoder(raw: true).convert(raw);
    final method = isStored ? 0 : 8;
    final crc = _crc32(raw);
    final offset = out.length;
    out.add(_struct(30, (b) {
      b.setUint32(0, 0x04034b50, Endian.little);
      b.setUint16(4, 20, Endian.little);
      b.setUint16(8, method, Endian.little);
      b.setUint32(14, crc, Endian.little);
      b.setUint32(18, data.length, Endian.little);
      b.setUint32(22, raw.length, Endian.little);
      b.setUint16(26, name.length, Endian.little);
    }));
    out.add(name);
    out.add(data);
    central.add(_struct(46, (b) {
      b.setUint32(0, 0x02014b50, Endian.little);
      b.setUint16(4, 20, Endian.little);
      b.setUint16(6, 20, Endian.little);
      b.setUint16(10, method, Endian.little);
      b.setUint32(16, crc, Endian.little);
      b.setUint32(20, data.length, Endian.little);
      b.setUint32(24, raw.length, Endian.little);
      b.setUint16(28, name.length, Endian.little);
      b.setUint32(42, offset, Endian.little);
    }));
    central.add(name);
  }
  final cdOffset = out.length;
  final cd = central.toBytes();
  out.add(cd);
  out.add(_struct(22, (b) {
    b.setUint32(0, 0x06054b50, Endian.little);
    b.setUint16(8, files.length, Endian.little);
    b.setUint16(10, files.length, Endian.little);
    b.setUint32(12, cd.length, Endian.little);
    b.setUint32(16, cdOffset, Endian.little);
  }));
  return out.toBytes();
}

StoreOverview store(
  Store s, {
  bool linked = true,
  Metric<bool>? published,
  Metric<int>? downloads,
  Metric<Revenue>? revenue,
  Metric<Rating>? rating,
  DateTime? dataUntil,
}) =>
    StoreOverview(
      store: s,
      linked: linked,
      published: published ?? const Value(true),
      downloads: downloads ?? const Value(0),
      revenue: revenue ?? const Value(Revenue(usd: 0, unconverted: {})),
      rating: rating ?? const Unavailable(UnavailableReason.noRatings),
      dataUntil: dataUntil,
    );

AppOverview app({StoreOverview? apple, StoreOverview? google, DateTime? at}) =>
    AppOverview(
      appId: 'app1',
      apple: apple ?? store(Store.apple),
      google: google ?? store(Store.google),
      refreshedAt: at ?? DateTime.utc(2026, 12, 3, 10),
    );

void main() {
  group('window30', () {
    test('30 dates, lastDay-29..lastDay, UTC midnight, month boundary', () {
      final w = window30(d(2026, 12, 3));
      expect(w, hasLength(30));
      expect(w.first, d(2026, 11, 4));
      expect(w.last, d(2026, 12, 3));
      expect(w.every((x) => x.isUtc && x.hour == 0), isTrue);
    });

    test('ignores the time of day of lastDay', () {
      final w = window30(DateTime.utc(2026, 3, 1, 15, 30));
      expect(w.last, d(2026, 3, 1));
      expect(w.first, d(2026, 1, 31));
    });
  });

  group('isStale', () {
    final at = DateTime.utc(2026, 12, 3, 10);
    test('59 min is fresh, 60 is fresh, 61 is stale', () {
      expect(isStale(at, at.add(const Duration(minutes: 59))), isFalse);
      expect(isStale(at, at.add(const Duration(minutes: 60))), isFalse);
      expect(isStale(at, at.add(const Duration(minutes: 61))), isTrue);
    });
  });

  group('Apple summary', () {
    final window = window30(d(2026, 12, 1));
    final rows = parseAppleSummary(tsv([
      appleRow('111', '1', '10', '0', 'USD', '12/01/2026'),
      appleRow('111', '1F', '2', '0', 'USD', '11/30/2026'),
      appleRow('111', '1T', '1', '0', 'USD', '11/29/2026'),
      appleRow('111', 'F1', '3', '0', 'USD', '11/28/2026'),
      appleRow('111', '7', '50', '0', 'USD', '12/01/2026'), // update
      appleRow('111', '1', '-4', '0', 'USD', '12/01/2026'), // refund
      appleRow('222', '1', '99', '0', 'USD', '12/01/2026'), // other app
      appleRow('111', '1', '7', '0', 'USD', '10/01/2026'), // out of window
      appleRow('111', '1', '5', '0', 'USD', '12/02/2026'), // after window
      appleRow('555', 'IA1', '2', '1.99', 'USD', '12/01/2026',
          parent: 'sku.app'),
      appleRow('333', 'IA1', '1', '4.99', 'EUR', '11/30/2026',
          parent: 'sku.app'),
      appleRow('111', 'IA1', '-1', '1.99', 'USD', '12/01/2026',
          parent: 'sku.app'),
      appleRow('111', '1', '1', '2.5', 'EUR', '12/01/2026'),
      appleRow('333', 'IA1', '1', '0', 'USD', '12/01/2026', parent: 'sku.app'),
      appleRow('444', 'IA1', '1', '9.99', 'USD', '12/01/2026', parent: 'other'),
    ]));

    test('parses columns by header name, in any order, ignoring blanks', () {
      final r = parseAppleSummary(
          'Units\tApple Identifier\tBegin Date\tParent Identifier\t'
          'Product Type Identifier\tCustomer Price\tCustomer Currency\n'
          '\n'
          '3\t55\t01/31/2026\tskuX\t1\t0.99\tUSD\r\n'
          '\n');
      expect(r, hasLength(1));
      expect(r.single.appleId, '55');
      expect(r.single.parentId, 'skuX');
      expect(r.single.productType, '1');
      expect(r.single.units, 3);
      expect(r.single.customerPrice, 0.99);
      expect(r.single.currency, 'USD');
      expect(r.single.date, d(2026, 1, 31));
    });

    test('empty input is an empty list; wrong header is a FormatException', () {
      expect(parseAppleSummary(''), isEmpty);
      expect(
          () => parseAppleSummary('foo\tbar\n1\t2\n'), throwsFormatException);
    });

    test('downloads: only types 1,1F,1T,F1, units>0, same app, in window', () {
      // 10 + 2 + 1 + 3 + 1 (the EUR priced one is type 1 too)
      expect(appleDownloads(rows, '111', window), 17);
      expect(appleDownloads(rows, '222', window), 99);
      expect(appleDownloads(rows, '999', window), 0);
    });

    test('refunds (negative units) subtract revenue, never downloads', () {
      final only = parseAppleSummary(tsv([
        appleRow('111', '1', '-4', '0', 'USD', '12/01/2026'),
        appleRow('111', 'IA1', '-1', '3', 'USD', '12/01/2026'),
      ]));
      expect(appleDownloads(only, '111', window), 0);
      // Ingresos menos devoluciones: la de precio 0 no tiene importe.
      expect(
          appleRevenue(only, '111', null, window), {'USD': closeTo(-3, 1e-9)});
    });

    test(
        'revenue: units x price per currency, app or SKU parent, no zeros, '
        'minus refunds', () {
      final r = appleRevenue(rows, '111', 'sku.app', window);
      expect(r.keys.toSet(), {'USD', 'EUR'});
      // 2 × 1,99 vendidos menos 1 × 1,99 devuelto.
      expect(r['USD'], closeTo(1.99, 1e-9));
      expect(r['EUR'], closeTo(4.99 + 2.5, 1e-9));
    });

    test('revenue without sku ignores parent matches', () {
      final r = appleRevenue(rows, '111', null, window);
      // La devolución es de la propia app (Apple Identifier 111): cuenta.
      expect(r, {'EUR': closeTo(2.5, 1e-9), 'USD': closeTo(-1.99, 1e-9)});
    });

    test('revenue respects the window', () {
      final r = appleRevenue(rows, '111', 'sku.app', [d(2026, 11, 30)]);
      expect(r, {'EUR': closeTo(4.99, 1e-9)});
    });
  });

  group('decodeUtf16Csv', () {
    const csv = 'Date,Package Name,Daily Device Installs\n'
        '2026-11-30,"com.x, y",3\n'
        '\n'
        '2026-12-01,"say ""hi""",4\n';
    test('UTF-16 LE with BOM', () {
      final rows = decodeUtf16Csv(utf16(csv, le: true));
      expect(rows, hasLength(2));
      expect(rows[0]['Date'], '2026-11-30');
      expect(rows[0]['Package Name'], 'com.x, y');
      expect(rows[1]['Package Name'], 'say "hi"');
      expect(rows[1]['Daily Device Installs'], '4');
    });

    test('UTF-16 BE with BOM', () {
      final rows = decodeUtf16Csv(utf16(csv, le: false));
      expect(rows, hasLength(2));
      expect(rows[0]['Daily Device Installs'], '3');
    });

    test('no BOM is UTF-8, with or without a UTF-8 BOM, CRLF too', () {
      final plain = utf8.encode(csv.replaceAll('\n', '\r\n'));
      expect(decodeUtf16Csv(plain), hasLength(2));
      expect(decodeUtf16Csv([0xEF, 0xBB, 0xBF, ...plain]).first['Date'],
          '2026-11-30');
    });

    test('non-ASCII text survives', () {
      final rows =
          decodeUtf16Csv(utf16('Name,Value\nÁrbol ñandú 😀,1\n', le: true));
      expect(rows.single['Name'], 'Árbol ñandú 😀');
    });

    test('empty input gives no rows', () {
      expect(decodeUtf16Csv(const []), isEmpty);
    });
  });

  group('Google reports', () {
    final rows = decodeUtf16Csv(utf16(
        'Date,Package Name,Daily Device Installs,Total Average Rating\n'
        '2026-11-30,p,5,4.1\n'
        '2026-12-01,p,7,4.2\n'
        '2026-10-31,p,100,3.0\n'
        '2026-12-02,p,2,\n',
        le: true));

    test('installs sum the window across the month boundary; lastDay', () {
      final r = googleInstalls(rows, window30(d(2026, 12, 1)));
      expect(r.installs, 12); // 5 + 7; 10-31 is out; 12-02 after window
      expect(r.lastDay, d(2026, 12, 2));
    });

    test('installs with a window that includes the previous month', () {
      final r = googleInstalls(rows, window30(d(2026, 11, 29)));
      expect(r.installs, 100); // 10-31 in, 11-30 out
    });

    test('installs with no rows: 0 and null lastDay', () {
      final r = googleInstalls(const [], window30(d(2026, 12, 1)));
      expect(r.installs, 0);
      expect(r.lastDay, isNull);
    });

    test('rating: last row by date with a value, count null', () {
      final r = googleRating(rows)!;
      expect(r.average, 4.2);
      expect(r.count, isNull);
    });

    test('rating: rows in any order still pick the latest date', () {
      final r = googleRating([
        {'Date': '2026-12-01', 'Total Average Rating': '4.5'},
        {'Date': '2026-11-01', 'Total Average Rating': '3.5'},
      ])!;
      expect(r.average, 4.5);
    });

    test('rating: no rows with a value gives null', () {
      expect(googleRating(const []), isNull);
      expect(
          googleRating([
            {'Date': '2026-12-01', 'Total Average Rating': ''}
          ]),
          isNull);
    });

    final sales = decodeUtf16Csv(utf16(
        'Order Charged Date,Package ID,Financial Status,Currency of Sale,'
        'Charged Amount\n'
        '2026-11-30,com.x,Charged,EUR,2.50\n'
        '2026-12-01,com.x,Charged,EUR,1.00\n'
        '2026-12-01,com.x,Charged,USD,3.00\n'
        '2026-12-01,com.x,Refund,USD,3.00\n'
        '2026-12-01,com.y,Charged,USD,9.00\n'
        '2026-10-30,com.x,Charged,USD,9.00\n',
        le: true));

    test('revenue: per currency, package, charges minus refunds, in window',
        () {
      final r = googleRevenue(sales, 'com.x', window30(d(2026, 12, 1)));
      expect(r.keys.toSet(), {'EUR', 'USD'});
      expect(r['EUR'], closeTo(3.5, 1e-9));
      // 3 cobrados y 3 devueltos el mismo día.
      expect(r['USD'], closeTo(0, 1e-9));
    });

    test(
        'revenue: partial refunds and chargebacks subtract, other states '
        'do not count', () {
      final rows = decodeUtf16Csv(utf16(
          'Order Charged Date,Package ID,Financial Status,Currency of Sale,'
          'Charged Amount\n'
          '2026-12-01,com.x,Charged,EUR,10.00\n'
          '2026-12-01,com.x,Partial refund,EUR,-2.00\n'
          '2026-12-01,com.x,Chargeback,EUR,1.00\n'
          '2026-12-01,com.x,Pending,EUR,50.00\n',
          le: true));
      expect(googleRevenue(rows, 'com.x', [d(2026, 12, 1)]),
          {'EUR': closeTo(7, 1e-9)});
    });

    test('revenue: month boundary', () {
      final r = googleRevenue(sales, 'com.x', [d(2026, 11, 30)]);
      expect(r, {'EUR': closeTo(2.5, 1e-9)});
    });
  });

  group('isFirstGoogleCharge', () {
    const base = {
      'Order Number': 'GPA.1',
      'Package ID': 'com.x',
      'SKU ID': 'sku',
      'Order Charged Date': '2026-11-20',
      'Currency of Sale': 'USD',
      'Charged Amount': '7',
    };
    test('the same charge in a later archive is not counted again', () {
      final seen = <GoogleChargeKey, String>{};
      expect(isFirstGoogleCharge(base, '202611', seen), isTrue);
      expect(isFirstGoogleCharge(base, '202612', seen), isFalse);
    });
    test('repeated rows inside one archive all count', () {
      final seen = <GoogleChargeKey, String>{};
      expect(isFirstGoogleCharge(base, '202611', seen), isTrue);
      expect(isFirstGoogleCharge(base, '202611', seen), isTrue);
    });
    test('spaces around the order, currency and amount do not matter', () {
      final seen = <GoogleChargeKey, String>{};
      isFirstGoogleCharge(base, '202611', seen);
      expect(
          isFirstGoogleCharge({
            ...base,
            'Order Number': ' GPA.1 ',
            'Currency of Sale': ' USD',
            'Charged Amount': '7 ',
          }, '202612', seen),
          isFalse);
    });
    test('a row without an order number always counts', () {
      final seen = <GoogleChargeKey, String>{};
      final blank = {...base, 'Order Number': ' '};
      expect(isFirstGoogleCharge(blank, '202611', seen), isTrue);
      expect(isFirstGoogleCharge(blank, '202612', seen), isTrue);
      final none = Map.of(base)..remove('Order Number');
      expect(isFirstGoogleCharge(none, '202612', seen), isTrue);
    });
    for (final (field, other) in [
      ('Order Number', 'GPA.2'),
      ('Package ID', 'com.y'),
      ('SKU ID', 'sku2'),
      ('Order Charged Date', '2026-11-21'),
      ('Currency of Sale', 'EUR'),
      ('Charged Amount', '3'),
    ]) {
      test('a different $field is a different charge', () {
        final seen = <GoogleChargeKey, String>{};
        isFirstGoogleCharge(base, '202611', seen);
        expect(isFirstGoogleCharge({...base, field: other}, '202612', seen),
            isTrue);
      });
    }
  });

  group('unzipEntries', () {
    final a = utf8.encode('hello hello hello hello');
    final b = utf8.encode('second file, stored as is');

    test('reads deflate (8) and stored (0) entries', () {
      final zip = zipOf({'a.csv': a, 'dir/b.csv': b}, stored: {'dir/b.csv'});
      final m = unzipEntries(zip);
      expect(m.keys.toSet(), {'a.csv', 'dir/b.csv'});
      expect(m['a.csv'], a);
      expect(m['dir/b.csv'], b);
    });

    test('unsupported method throws FormatException', () {
      final zip = zipOf({'a.csv': a}, stored: {'a.csv'});
      // Directorio central: 46 bytes + nombre de 5; método en el offset 10.
      final cd = zip.length - 22 - (46 + 5);
      zip[cd + 10] = 12; // bzip2
      expect(() => unzipEntries(zip), throwsFormatException);
    });

    test('portfolio decoder ignores other entries and limits decoded bytes',
        () {
      final csv = utf8.encode('col\nvalue\n');
      final ignored = List<int>.filled(8192, 120);
      final archive =
          zipOf({'report.csv': csv, 'ignore.bin': ignored}, stored: {});
      expect(
          unzipEntries(archive,
              include: (name) => name.endsWith('.csv'), maxDecodedBytes: 1024),
          {'report.csv': csv});
      expect(() => unzipEntries(archive, maxDecodedBytes: 1024),
          throwsFormatException);
    });

    test('not a zip throws FormatException', () {
      expect(() => unzipEntries(utf8.encode('nope')), throwsFormatException);
    });
  });

  group('sumUsd', () {
    final table = RateTableVersion(
      number: 1,
      date: DateTime.utc(2026),
      fx: const {'EUR': 0.5, 'MXN': 20.0},
    );

    test('USD direct, others amount/fx, moneda sin tipo → unconverted', () {
      final r = sumUsd({'USD': 10, 'EUR': 5, 'MXN': 40, 'ZZZ': 7}, table);
      expect(r.usd, closeTo(10 + 10 + 2, 1e-9));
      expect(r.unconverted, {'ZZZ': 7.0});
    });

    test('empty input is zero, nothing unconverted', () {
      final r = sumUsd(const {}, table);
      expect(r.usd, 0);
      expect(r.unconverted, isEmpty);
    });
  });

  group('AppOverview JSON', () {
    test('round trip with every Metric variant', () {
      final o = app(
        apple: store(
          Store.apple,
          published: const Value(true),
          downloads: const Failed(status: 500, message: 'boom', stale: 12),
          revenue: const Value(
              Revenue(usd: 12.5, unconverted: {'ZZZ': 3.0, 'XXX': 1.5})),
          rating: const Value(Rating(average: 4.6, count: 321)),
          dataUntil: d(2026, 12, 1),
        ),
        google: store(
          Store.google,
          published: const Unavailable(UnavailableReason.notPublished),
          downloads: const Unavailable(UnavailableReason.missingBucket),
          revenue: const Failed(
              status: 403,
              message: 'denied',
              stale: Revenue(usd: 1, unconverted: {})),
          rating: const Value(Rating(average: 4.3)),
        ),
      );
      final back = AppOverview.fromJson(
          jsonDecode(jsonEncode(o.toJson())) as Map<String, dynamic>);
      expect(back.toJson(), o.toJson());
      expect(back.appId, 'app1');
      expect(back.refreshedAt, o.refreshedAt);
      final dl = back.apple.downloads as Failed<int>;
      expect(dl.status, 500);
      expect(dl.message, 'boom');
      expect(dl.stale, 12);
      expect(back.apple.dataUntil, d(2026, 12, 1));
      expect((back.apple.revenue as Value<Revenue>).value.unconverted,
          {'ZZZ': 3.0, 'XXX': 1.5});
      expect((back.apple.rating as Value<Rating>).value.count, 321);
      expect((back.google.rating as Value<Rating>).value.count, isNull);
      expect((back.google.downloads as Unavailable<int>).reason,
          UnavailableReason.missingBucket);
      expect(back.google.published, isA<Unavailable<bool>>());
      expect(back.google.dataUntil, isNull);
      expect((back.google.revenue as Failed<Revenue>).stale!.usd, 1);
    });

    test('every UnavailableReason survives', () {
      for (final r in UnavailableReason.values) {
        final back = AppOverview.fromJson(
            app(apple: store(Store.apple, downloads: Unavailable(r))).toJson());
        expect((back.apple.downloads as Unavailable<int>).reason, r);
      }
    });

    test('fromJson tolerates missing fields', () {
      final back = AppOverview.fromJson({
        'appId': 'x',
        'refreshedAt': '2026-12-03T10:00:00.000Z',
        'apple': {'store': 'apple'},
      });
      expect(back.appId, 'x');
      expect(back.apple.linked, isFalse);
      expect(back.apple.downloads, isA<Unavailable<int>>());
      expect(back.google.store, Store.google);
      expect(back.google.linked, isFalse);
    });

    test('invalid entries throw FormatException', () {
      expect(() => AppOverview.fromJson(const {}), throwsFormatException);
      expect(() => AppOverview.fromJson({'appId': 3, 'refreshedAt': 'x'}),
          throwsFormatException);
      expect(() => AppOverview.fromJson({'appId': 'a', 'refreshedAt': 'nope'}),
          throwsFormatException);
      final j = app().toJson();
      (j['apple'] as Map)['downloads'] = {'kind': 'bogus'};
      expect(() => AppOverview.fromJson(j), throwsFormatException);
    });
  });

  group('mergeOverview', () {
    const failed = Failed<int>(status: 500, message: 'x');

    test('Failed takes stale from the previous Value', () {
      final prev = app(apple: store(Store.apple, downloads: const Value(40)));
      final fresh = app(apple: store(Store.apple, downloads: failed));
      final m = mergeOverview(prev, fresh);
      final f = m.apple.downloads as Failed<int>;
      expect(f.stale, 40);
      expect(f.status, 500);
      expect(f.message, 'x');
    });

    test('Failed keeps the stale of a previous Failed', () {
      final prev = app(
          google: store(Store.google,
              downloads: const Failed(status: 503, message: 'a', stale: 9)));
      final fresh = app(google: store(Store.google, downloads: failed));
      final f = mergeOverview(prev, fresh).google.downloads as Failed<int>;
      expect(f.stale, 9);
      expect(f.message, 'x');
    });

    test('works for revenue, rating and published too', () {
      final prev = app(
        apple: store(Store.apple,
            revenue: const Value(Revenue(usd: 5, unconverted: {})),
            rating: const Value(Rating(average: 4)),
            published: const Value(true)),
      );
      final fresh = app(
        apple: store(Store.apple,
            revenue: const Failed(status: 0, message: 'r'),
            rating: const Failed(status: 0, message: 'q'),
            published: const Failed(status: 0, message: 'p')),
      );
      final m = mergeOverview(prev, fresh).apple;
      expect((m.revenue as Failed<Revenue>).stale!.usd, 5);
      expect((m.rating as Failed<Rating>).stale!.average, 4);
      expect((m.published as Failed<bool>).stale, isTrue);
    });

    test('non-failed fresh metrics and a null previous are unchanged', () {
      final prev = app(
          apple: store(Store.apple, downloads: const Value(40)),
          google: store(Store.google,
              downloads: const Unavailable(UnavailableReason.missingBucket)));
      final fresh = app(
          apple: store(Store.apple, downloads: const Value(50)),
          google: store(Store.google, downloads: failed));
      final m = mergeOverview(prev, fresh);
      expect((m.apple.downloads as Value<int>).value, 50);
      expect((m.google.downloads as Failed<int>).stale, isNull);
      final n = mergeOverview(null, fresh);
      expect((n.google.downloads as Failed<int>).stale, isNull);
      expect(n.refreshedAt, fresh.refreshedAt);
    });

    test('previous Unavailable gives no stale', () {
      final prev = app(
          apple: store(Store.apple,
              downloads: const Unavailable(UnavailableReason.missingVendor)));
      final fresh = app(apple: store(Store.apple, downloads: failed));
      expect((mergeOverview(prev, fresh).apple.downloads as Failed<int>).stale,
          isNull);
    });
  });

  // Ronda 2 de T001: hallazgos R1-R5 de la revisión.
  group('ronda 2', () {
    // Con desfase 0 (TZ=UTC) la fecha local y la UTC coinciden y la prueba no
    // distingue nada: se salta y lo dice. 0:30 cubre desfases positivos y
    // 23:30 los negativos.
    test('R1 window30 con fecha local acaba ese mismo día',
        skip: DateTime(2026, 12, 3).timeZoneOffset == Duration.zero
            ? 'necesita una zona horaria distinta de UTC'
            : false, () {
      for (final t in [
        DateTime(2026, 12, 3, 0, 30),
        DateTime(2026, 12, 3, 23, 30)
      ]) {
        final w = window30(t);
        expect(w.last, d(2026, 12, 3), reason: '$t');
        expect(w.first, d(2026, 11, 4), reason: '$t');
      }
    });

    test('R2 si descargas e ingresos fallan, se conserva la fecha previa', () {
      final prev = app(
          apple: store(Store.apple,
              downloads: const Value(40), dataUntil: d(2026, 12, 1)));
      final fresh = app(
          apple: store(Store.apple,
              downloads: const Failed(status: 500, message: 'x'),
              revenue: const Failed(status: 500, message: 'x')));
      expect(mergeOverview(prev, fresh).apple.dataUntil, d(2026, 12, 1));
    });

    test('R2 si alguna de las dos trae dato nuevo, manda la fecha nueva', () {
      final prev = app(apple: store(Store.apple, dataUntil: d(2026, 12, 1)));
      final fresh = app(
          apple: store(Store.apple,
              downloads: const Failed(status: 500, message: 'x'),
              dataUntil: d(2026, 12, 2)));
      expect(mergeOverview(prev, fresh).apple.dataUntil, d(2026, 12, 2));
    });

    test(
        'R2 ronda 3: fallo con la otra cifra no disponible conserva la fecha previa',
        () {
      final prev = app(
          google: store(Store.google,
              downloads: const Value(40), dataUntil: d(2026, 12, 1)));
      final fresh = app(
          google: store(Store.google,
              downloads: const Failed(status: 500, message: 'x'),
              revenue: const Unavailable(UnavailableReason.noPermission),
              dataUntil: d(2026, 12, 2)));
      expect(mergeOverview(prev, fresh).google.dataUntil, d(2026, 12, 1));
    });

    test('R2 ronda 3: las dos fallan sin foto previa, queda la fecha nueva',
        () {
      final fresh = app(
          apple: store(Store.apple,
              downloads: const Failed(status: 500, message: 'x'),
              revenue: const Failed(status: 500, message: 'x'),
              dataUntil: d(2026, 12, 2)));
      expect(mergeOverview(null, fresh).apple.dataUntil, d(2026, 12, 2));
    });

    test('R2 ronda 3: las dos no disponibles no heredan la fecha previa', () {
      final prev = app(apple: store(Store.apple, dataUntil: d(2026, 12, 1)));
      final fresh = app(
          apple: store(Store.apple,
              downloads: const Unavailable(UnavailableReason.missingVendor),
              revenue: const Unavailable(UnavailableReason.missingVendor)));
      expect(mergeOverview(prev, fresh).apple.dataUntil, isNull);
    });

    test('R3 un importe sin usd no se lee como 0', () {
      expect(() => Revenue.fromJson({'unconverted': {}}),
          throwsA(isA<FormatException>()));
    });

    test('R3 una cifra fallida sin estado hace saltar la foto', () {
      final json = app(
              apple: store(Store.apple,
                  downloads: const Failed(status: 500, message: 'x')))
          .toJson();
      void strip(Object? o) {
        if (o is Map) {
          if (o['kind'] == 'failed') o.remove('status');
          o.values.forEach(strip);
        } else if (o is List) {
          o.forEach(strip);
        }
      }

      final damaged = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
      strip(damaged);
      expect(
          () => AppOverview.fromJson(damaged), throwsA(isA<FormatException>()));
    });

    test('R4 un SKU vacío no atribuye ventas de otras apps', () {
      final rows = parseAppleSummary(tsv([
        appleRow('2', '1F', '3', '1.99', 'USD', '12/02/2026'),
      ]));
      expect(appleRevenue(rows, '1', '', window30(d(2026, 12, 3))), isEmpty);
    });

    test('R5 sumUsd usa la tasa de reserva si la tabla no trae la moneda', () {
      final empty = RateTableVersion(number: 1, date: DateTime.utc(2026));
      final r = sumUsd({'EUR': 10}, empty);
      expect(r.unconverted, isEmpty);
      expect(r.usd, greaterThan(0));
    });
  });
}
