import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../core/overview_test.dart' show appleRow, tsv, utf16, zipOf;
import '../support/fake_store.dart';

// Refresco del histórico local (spec historico-local-metricas): al enlazar se
// descarga todo; después solo lo que puede cambiar; el botón Actualizar
// vuelve a pedir lo provisional; los periodos no piden nada.

const _vendor = '85012345';
const _bucket = 'pubsite_prod_x';
const _pkg = 'com.x';
final _now = DateTime(2026, 12, 8, 10);

String _us(DateTime d) => '${d.month.toString().padLeft(2, '0')}/'
    '${d.day.toString().padLeft(2, '0')}/${d.year}';

late TestKeys keys;

/// Apple: la app 1 vende 2 descargas cada día con informe diario (hasta el
/// 6 de diciembre); los meses y años antiguos traen 100 descargas.
class _Apple {
  _Apple({this.expiredBefore});

  /// Los años anteriores a este responden 410, como hace Apple con los
  /// informes que ya no guarda.
  final int? expiredBefore;
  final sales = <String>[];
  var lookups = 0;

  late final AscClient client = AscClient(
      AppleCredentials('issuer', 'KEY123', keys.ecPem),
      retryDelay: (_) async {}, httpClient: MockClient((r) async {
    if (r.url.host == 'itunes.apple.com') {
      lookups++;
      return http.Response(
          jsonEncode({
            'results': [
              {'averageUserRating': 4.6, 'userRatingCount': 42}
            ]
          }),
          200);
    }
    if (r.url.path == '/v1/apps/1') {
      return http.Response('{"data":{"attributes":{"sku":"sku1"}}}', 200);
    }
    final date = r.url.queryParameters['filter[reportDate]']!;
    final frequency = r.url.queryParameters['filter[frequency]']!;
    sales.add('$frequency:$date');
    final d = DateTime.parse(date.length == 7 ? '$date-01' : date);
    if (frequency == 'DAILY') {
      if (!d.isBefore(DateTime(2026, 12, 7))) return http.Response('{}', 404);
      return http.Response(
          tsv([appleRow('1', '1', '2', '1', 'USD', _us(d))]), 200);
    }
    if (frequency == 'YEARLY' && d.year < (expiredBefore ?? 0)) {
      return http.Response(
          '{"errors":[{"status":"410","detail":"Report is no longer available."}]}',
          410);
    }
    if (frequency == 'YEARLY' && d.year < 2024) {
      return http.Response('{}', 404);
    }
    return http.Response(
        tsv([appleRow('1', '1', '100', '1', 'USD', _us(d))]), 200);
  }));
}

void main() {
  setUpAll(() async => keys = await TestKeys.generate());

  group('Apple', () {
    test(
        'la primera vez descarga todo el histórico; la segunda no pide los '
        'días definitivos', () async {
      final apple = _Apple();
      final library =
          ReportLibrary(store: MemoryReportCacheStore(), clock: () => _now);
      final first = await syncAppleHistory(
          library: library,
          asc: apple.client,
          vendor: _vendor,
          appIds: ['1'],
          now: _now);
      expect(first.error, isNull);
      final product = first.history.products['1']!;
      // Un día por cada día que Apple aún da día a día.
      final dailyFrom = appleDailyFrom(DateTime.utc(2026, 12, 8));
      expect(
          product.downloads.spans
              .where((s) => s.singleDay && !s.from.isBefore(dailyFrom)),
          hasLength(DateTime.utc(2026, 12, 7).difference(dailyFrom).inDays));
      expect(product.downloads.pending,
          {DateTime.utc(2026, 12, 7), DateTime.utc(2026, 12, 8)});
      expect(product.downloads.failed, isEmpty);
      expect(product.ratings.single.rating.count, 42);
      expect(apple.sales, contains('YEARLY:2024-01-01'));

      // Más tarde, con el histórico guardado: solo lo que aún no es
      // definitivo (los últimos días) vuelve a la tienda.
      apple.sales.clear();
      final later = _now.add(const Duration(hours: 2));
      final second = await syncAppleHistory(
          library: library,
          asc: apple.client,
          vendor: _vendor,
          appIds: ['1'],
          now: later,
          previous: first.history);
      expect(apple.sales.where((h) => !h.startsWith('DAILY:2026-12')), isEmpty);
      expect(apple.sales.toSet(), hasLength(lessThanOrEqualTo(5)));
      expect(second.history.products['1']!.downloads.spans.length,
          product.downloads.spans.length);
    });

    test('Actualizar vuelve a pedir lo provisional aunque sea reciente',
        () async {
      final apple = _Apple();
      final library =
          ReportLibrary(store: MemoryReportCacheStore(), clock: () => _now);
      final first = await syncAppleHistory(
          library: library,
          asc: apple.client,
          vendor: _vendor,
          appIds: ['1'],
          now: _now);
      apple.sales.clear();
      await syncAppleHistory(
          library: library,
          asc: apple.client,
          vendor: _vendor,
          appIds: ['1'],
          now: _now,
          previous: first.history);
      // Sin forzar y al momento: nada.
      expect(
          apple.sales.where((h) => h.startsWith('DAILY:2026-12-0')), isEmpty);
      await syncAppleHistory(
          library: library,
          asc: apple.client,
          vendor: _vendor,
          appIds: ['1'],
          now: _now,
          previous: first.history,
          force: true);
      // Los informes de menos de tres días aún pueden cambiar.
      expect(apple.sales, contains('DAILY:2026-12-06'));
      // Lo definitivo sigue sin pedirse.
      expect(apple.sales, isNot(contains('DAILY:2026-12-04')));
      expect(apple.sales, isNot(contains('DAILY:2026-11-01')));
    });

    test('los días guardados que Apple ya no da se conservan', () async {
      final apple = _Apple();
      final library = ReportLibrary(clock: () => _now);
      // Un día de hace casi dos años, guardado en su momento. Está en el
      // borde del resto del año, así que no queda dentro de su tramo.
      final old = DateTime.utc(2025, 1, 1);
      final previous = MetricsHistory(store: Store.apple, products: {
        '1': ProductHistory(
            downloads: MetricSeries(spans: [Span(old, old, 7)]),
            revenue: MetricSeries(spans: [
              Span(old, old, const {'USD': 7})
            ])),
      });
      final result = await syncAppleHistory(
          library: library,
          asc: apple.client,
          vendor: _vendor,
          appIds: ['1'],
          now: _now,
          previous: previous);
      final downloads = result.history.products['1']!.downloads;
      // El día guardado se conserva tal cual.
      final day = filterSeries(downloads, (from: old, through: old), addCounts);
      expect(day.value, 7);
      // El año 2025 suma lo que da el informe anual: el resto descuenta el
      // día guardado y los diarios.
      final year = filterSeries(
          downloads,
          (from: DateTime.utc(2025), through: DateTime.utc(2025, 12, 31)),
          addCounts);
      expect(year.value, 100);
      expect(year.partial, false);
      expect(apple.sales, contains('YEARLY:2025-01-01'));
      expect(apple.sales.where((h) => h.startsWith('MONTHLY')), isEmpty);
    });

    test('un informe que Apple ya no guarda (410) no es un error', () async {
      final apple = _Apple(expiredBefore: 2016);
      final result = await syncAppleHistory(
          library: ReportLibrary(clock: () => _now),
          asc: apple.client,
          vendor: _vendor,
          appIds: ['1'],
          now: _now);
      expect(apple.sales, contains('YEARLY:2008-01-01'));
      expect(result.error, isNull);
      final downloads = result.history.products['1']!.downloads;
      expect(downloads.failed, isEmpty);
      final all = filterSeries(
          downloads,
          (from: DateTime.utc(2008), through: DateTime.utc(2026, 12, 7)),
          addCounts);
      expect(all.partial, false);
    });

    test('un fallo deja sus días como fallidos y conserva lo guardado',
        () async {
      final library = ReportLibrary(clock: () => _now);
      final apple = _Apple();
      final first = await syncAppleHistory(
          library: library,
          asc: apple.client,
          vendor: _vendor,
          appIds: ['1'],
          now: _now);
      final broken = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
          retryDelay: (_) async {},
          httpClient: MockClient((r) async => http.Response('{}', 401)));
      final second = await syncAppleHistory(
          library: ReportLibrary(clock: () => _now),
          asc: broken,
          vendor: _vendor,
          appIds: ['1'],
          now: _now,
          previous: first.history,
          force: true);
      expect(second.error, isA<ApiException>());
      final month = filterSeries(
          second.history.products['1']!.downloads,
          (from: DateTime.utc(2026, 11), through: DateTime.utc(2026, 11, 30)),
          addCounts);
      expect(month.value, 60);
      expect(month.partial, false);
      // La puntuación guardada sigue.
      expect(second.history.products['1']!.ratings, isNotEmpty);
    });
  });

  group('Apple ratings by country', () {
    AppleSalesRow row(String country, int units, {String id = '1'}) =>
        AppleSalesRow(
            appleId: id,
            parentId: '',
            productType: '1',
            units: units,
            customerPrice: 0,
            currency: 'EUR',
            date: DateTime.utc(2026, 12, 1),
            country: country);

    test('countries with downloads of the app, most first, always the US', () {
      expect(
          appleSalesCountries([
            row('ES', 2),
            row('MX', 5),
            row('ES', 4),
            row('FR', 0),
            row('DE', 9, id: '2'),
            row('', 3),
          ], '1'),
          ['es', 'mx', 'us']);
    });

    AscClient lookups(Map<String, (double, int)?> byCountry,
            {Set<String> failing = const {}}) =>
        AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
            retryDelay: (_) async {}, httpClient: MockClient((r) async {
          final c = r.url.queryParameters['country']!;
          if (failing.contains(c)) return http.Response('', 503);
          final v = byCountry[c];
          return http.Response(
              jsonEncode({
                'results': [
                  if (v != null)
                    {'averageUserRating': v.$1, 'userRatingCount': v.$2}
                ]
              }),
              200);
        }));

    test('adds the star ratings of every country, average by weight', () async {
      final r = await appleRatingAcross(
          lookups({'es': (5.0, 30), 'us': (4.0, 10), 'mx': null}),
          '1',
          ['es', 'mx', 'us']);
      expect(r!.count, 40);
      expect(r.average, closeTo(4.75, 1e-9));
    });

    test('a failed country gives no rating, not a short sum', () async {
      final r = await appleRatingAcross(
          lookups({'es': (5.0, 30), 'us': (4.0, 10)}, failing: {'us'}),
          '1',
          ['es', 'us']);
      expect(r, isNull);
    });
  });

  group('Google', () {
    String installs(Map<String, int> byDay) =>
        'Date,Package name,Install events\n'
        '${byDay.entries.map((e) => '${e.key},$_pkg,${e.value}').join('\n')}\n';
    String ratings(Map<String, String> byDay) =>
        'Date,Package Name,Daily Average Rating,Total Average Rating\n'
        '${byDay.entries.map((e) => '${e.key},$_pkg,5,${e.value}').join('\n')}\n';
    String sales(List<(String, String)> rows) =>
        'Order Charged Date,Financial Status,Package ID,Charged Amount,Currency of Sale\n'
        '${rows.map((r) => '${r.$1},Charged,$_pkg,${r.$2},USD').join('\n')}\n';

    final objects = <String, List<int>>{
      'stats/installs/installs_${_pkg}_202410_overview.csv':
          utf16(installs({'2024-10-01': 3, '2024-10-02': 4}), le: true),
      'stats/installs/installs_${_pkg}_202612_overview.csv':
          utf16(installs({'2026-12-01': 5, '2026-12-02': 6}), le: true),
      'stats/ratings/ratings_${_pkg}_202612_overview.csv':
          utf16(ratings({'2026-12-01': '4.1', '2026-12-02': '4.2'}), le: true),
      'sales/salesreport_202410.zip': zipOf({
        'salesreport_202410.csv': utf8.encode(sales([('2024-10-01', '9')])),
      }, stored: {}),
      'sales/salesreport_202612.zip': zipOf({
        'salesreport_202612.csv': utf8.encode(sales([('2026-12-02', '1.5')])),
      }, stored: {}),
    };

    PlayClient play(List<String> asked, {bool salesDenied = false}) =>
        PlayClient(
            GoogleCredentials('svc@example.invalid', keys.rsaPem,
                'https://oauth2.test/token'), httpClient: MockClient((r) async {
          if (r.url.host == 'oauth2.test') {
            return http.Response(
                jsonEncode({'access_token': 'tok', 'expires_in': 3600}), 200,
                headers: {'content-type': 'application/json'});
          }
          final p = r.url.path;
          if (p == '/storage/v1/b/$_bucket/o') {
            final prefix = r.url.queryParameters['prefix'] ?? '';
            asked.add('list:$prefix');
            return http.Response(
                jsonEncode({
                  'items': [
                    for (final n in objects.keys)
                      if (n.startsWith(prefix)) {'name': n}
                  ]
                }),
                200,
                headers: {'content-type': 'application/json'});
          }
          final name = Uri.decodeComponent(
              p.substring('/storage/v1/b/$_bucket/o/'.length));
          asked.add('get:$name');
          if (salesDenied && name.startsWith('sales/')) {
            return http.Response(
                jsonEncode({
                  'error': {
                    'code': 403,
                    'message': 'svc does not have storage.objects.get access'
                  }
                }),
                403,
                headers: {'content-type': 'application/json'});
          }
          final bytes = objects[name];
          return bytes == null
              ? http.Response('', 404)
              : http.Response.bytes(bytes, 200);
        }));

    test('todo el histórico del bucket, por día, con valoraciones', () async {
      final asked = <String>[];
      final result = await syncGoogleHistory(
          library: ReportLibrary(clock: () => _now),
          play: play(asked),
          bucket: _bucket,
          packages: [_pkg],
          now: _now);
      expect(result.error, isNull);
      final p = result.history.products[_pkg]!;
      PeriodFigure<int> downloads(DayWindow w) =>
          filterSeries(p.downloads, w, addCounts);
      // Octubre de 2024 también: todo lo que hay en el bucket.
      expect(
          downloads((
            from: DateTime.utc(2008),
            through: DateTime.utc(2026, 12, 8)
          )).value,
          18);
      final week =
          (from: DateTime.utc(2026, 12, 1), through: DateTime.utc(2026, 12, 8));
      expect(downloads(week).value, 11);
      // Google publica con retraso: «datos hasta el 2», no parcial.
      expect(downloads(week).through, DateTime.utc(2026, 12, 2));
      expect(downloads(week).partial, false);
      final revenue = filterSeries(p.revenue, week, addAmounts);
      expect(revenue.value, {'USD': 1.5});
      expect(ratingAt(p.ratings, week)?.average, 4.2);
      expect(
          ratingAt(p.ratings, (
            from: DateTime.utc(2026, 12, 1),
            through: DateTime.utc(2026, 12, 1)
          ))?.average,
          4.1);
    });

    test('los ingresos del histórico restan las devoluciones', () async {
      final asked = <String>[];
      final saved = objects['sales/salesreport_202612.zip']!;
      objects['sales/salesreport_202612.zip'] = zipOf({
        'salesreport_202612.csv': utf8.encode(
            'Order Charged Date,Financial Status,Package ID,Charged Amount,'
            'Currency of Sale\n'
            '2026-12-02,Charged,$_pkg,1.5,USD\n'
            '2026-12-02,Charged,$_pkg,4,USD\n'
            '2026-12-02,Refund,$_pkg,-1.5,USD\n'),
      }, stored: {});
      addTearDown(() => objects['sales/salesreport_202612.zip'] = saved);
      final result = await syncGoogleHistory(
          library: ReportLibrary(clock: () => _now),
          play: play(asked),
          bucket: _bucket,
          packages: [_pkg],
          now: _now);
      final revenue = filterSeries(
          result.history.products[_pkg]!.revenue,
          (from: DateTime.utc(2026, 12, 1), through: DateTime.utc(2026, 12, 8)),
          addAmounts);
      expect(revenue.value, {'USD': 4});
    });

    test(
        'sin permiso para las ventas, las instalaciones siguen y no se '
        'insiste mes a mes', () async {
      final asked = <String>[];
      final result = await syncGoogleHistory(
          library: ReportLibrary(clock: () => _now),
          play: play(asked, salesDenied: true),
          bucket: _bucket,
          packages: [_pkg],
          now: _now);
      expect(result.error, isA<ApiException>());
      expect((result.error! as ApiException).status, 403);
      expect(asked.where((a) => a.startsWith('get:sales/')), hasLength(1));
      final p = result.history.products[_pkg]!;
      final all =
          (from: DateTime.utc(2008), through: DateTime.utc(2026, 12, 8));
      expect(filterSeries(p.downloads, all, addCounts).value, 18);
      expect(filterSeries(p.revenue, all, addAmounts).partial, true);
    });

    test(
        'un paquete sin informe de instalaciones cuenta cero los días ya '
        'publicados de la cuenta', () async {
      const other = 'com.y';
      final result = await syncGoogleHistory(
          library: ReportLibrary(clock: () => _now),
          play: play(<String>[]),
          bucket: _bucket,
          packages: [_pkg, other],
          now: _now);
      final p = result.history.products[other]!;
      final week =
          (from: DateTime.utc(2026, 12, 1), through: DateTime.utc(2026, 12, 8));
      final downloads = filterSeries(p.downloads, week, addCounts);
      expect(downloads.value, 0);
      expect(downloads.partial, false);
      expect(filterSeries(p.revenue, week, addAmounts).value, isEmpty);
      // El paquete con informe no cambia.
      expect(
          filterSeries(
                  result.history.products[_pkg]!.downloads, week, addCounts)
              .value,
          11);
    });

    test('sin archivos de ventas, los ingresos de los días publicados son cero',
        () async {
      final saved = {
        for (final k in objects.keys.where((k) => k.startsWith('sales/')))
          k: objects[k]!,
      };
      objects.removeWhere((k, _) => k.startsWith('sales/'));
      addTearDown(() => objects.addAll(saved));
      final result = await syncGoogleHistory(
          library: ReportLibrary(clock: () => _now),
          play: play(<String>[]),
          bucket: _bucket,
          packages: [_pkg],
          now: _now);
      final revenue = filterSeries(
          result.history.products[_pkg]!.revenue,
          (from: DateTime.utc(2026, 12, 1), through: DateTime.utc(2026, 12, 8)),
          addAmounts);
      expect(revenue.value, isEmpty);
      expect(revenue.partial, false);
    });

    test('los meses cerrados se piden una vez; Actualizar repite los abiertos',
        () async {
      final asked = <String>[];
      final library =
          ReportLibrary(store: MemoryReportCacheStore(), clock: () => _now);
      final first = await syncGoogleHistory(
          library: library,
          play: play(asked),
          bucket: _bucket,
          packages: [_pkg],
          now: _now);
      asked.clear();
      await syncGoogleHistory(
          library: library,
          play: play(asked),
          bucket: _bucket,
          packages: [_pkg],
          now: _now,
          previous: first.history,
          force: true);
      final gets = asked.where((a) => a.startsWith('get:')).toList();
      expect(gets, isNot(contains(contains('202410'))));
      expect(gets, contains(contains('installs_${_pkg}_202612')));
    });
  });
}
