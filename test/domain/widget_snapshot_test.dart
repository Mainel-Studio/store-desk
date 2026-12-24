import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/features/overview/admob_overview.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Resumen para los widgets (spec widgets-metricas): totales por día de todas
// las apps, sacados solo del histórico local.

DateTime _d(int m, int d, [int y = 2026]) => DateTime.utc(y, m, d);

void main() {
  final now = DateTime(2026, 12, 8, 9);

  final apple = MetricsHistory(
    store: Store.apple,
    syncedAt: DateTime.utc(2026, 12, 8, 7),
    products: {
      '1': ProductHistory(
        downloads: MetricSeries(
          spans: [
            Span(_d(9, 1), _d(9, 30), 300), // un mes de Apple
            Span(_d(12, 6), _d(12, 6), 4),
            Span(_d(12, 7), _d(12, 7), 6),
            Span(_d(1, 1, 2025), _d(1, 1, 2025), 99), // fuera del resumen
          ],
          failed: {_d(12, 5)},
        ),
        revenue: MetricSeries(spans: [
          Span(_d(12, 6), _d(12, 6), const {'USD': 10, 'XXX': 3}),
          // Ingresos netos: un día con más devoluciones que ventas.
          Span(_d(12, 7), _d(12, 7), const {'USD': -2.5}),
        ]),
      ),
    },
  );
  final google = MetricsHistory(
    store: Store.google,
    syncedAt: DateTime.utc(2026, 12, 8, 6),
    products: {
      'com.a': ProductHistory(
        downloads: MetricSeries(spans: [Span(_d(12, 7), _d(12, 7), 5)]),
      ),
    },
  );
  const data = LocalData(apps: [
    LinkedApp(id: 'a', name: 'A', appleAppId: '1', googlePackage: 'com.a'),
    // La misma ficha de Apple en otra app: no cuenta dos veces.
    LinkedApp(id: 'b', name: 'B', appleAppId: '1'),
  ]);

  test('las estimadas van aparte, por ficha y solo dentro del resumen', () {
    final plain =
        buildWidgetSnapshot(data: data, apple: apple, google: google, now: now);
    expect(plain.toJson().containsKey('estimates'), isFalse);
    final s = buildWidgetSnapshot(
        data: data,
        apple: apple,
        google: google,
        now: now,
        estimates: {
          (Store.google, 'com.a'): {_d(12, 8): 4.4, _d(1, 1, 2025): 9.0},
          (Store.apple, '1'): {_d(12, 8): 2.4},
          (Store.apple, '2'): const {},
        });
    expect(s.toJson()['estimates'], [
      {'2026-12-08': 4.4},
      {'2026-12-08': 2.4},
    ]);
    expect(s.toJson()['spans'], plain.toJson()['spans']);
  });

  test('suma las dos tiendas por día y deja fuera lo antiguo', () {
    final s =
        buildWidgetSnapshot(data: data, apple: apple, google: google, now: now);
    final byFrom = {for (final x in s.spans) x.from: x};
    expect(byFrom.keys, [_d(9, 1), _d(12, 6), _d(12, 7)]);
    expect(byFrom[_d(9, 1)]!.through, _d(9, 30));
    expect(byFrom[_d(9, 1)]!.downloads, 300);
    expect(byFrom[_d(12, 6)]!.downloads, 4);
    expect(byFrom[_d(12, 7)]!.downloads, 11);
    expect(byFrom[_d(12, 7)]!.revenue, -2.5);
    expect(byFrom[_d(9, 1)]!.revenue, isNull);
    expect(s.failed, {_d(12, 5)});
    expect(s.revenueUnconverted, true);
    expect(s.syncedAt, DateTime.utc(2026, 12, 8, 6));
  });

  test('Google sin ingresos se avisa, no se cuenta como 0', () {
    final s =
        buildWidgetSnapshot(data: data, apple: apple, google: google, now: now);
    expect(s.revenueMissing, {Store.google});
    final json = s.toJson();
    expect(json['revenueMissing'], ['google']);
    final spans = json['spans']! as List;
    expect(spans.first,
        {'from': '2026-09-01', 'through': '2026-09-30', 'downloads': 300});
  });

  test('sin histórico: resumen vacío', () {
    final s =
        buildWidgetSnapshot(data: data, apple: null, google: null, now: now);
    expect(s.isEmpty, true);
    expect(s.syncedAt, isNull);
    expect(s.revenueMissing, isEmpty);
  });

  group('anuncios (spec widgets-anuncios)', () {
    AdApp adApp(String name, AdPlatform platform, String? store,
            Map<DateTime, Map<String, double>> days) =>
        AdApp(
          name: name,
          platform: platform,
          storeId: store,
          earnings: MetricSeries(spans: [
            for (final e in days.entries) Span(e.key, e.key, e.value),
          ]),
        );

    test('sin AdMob el resumen no lleva anuncios (CA4)', () {
      final s = buildWidgetSnapshot(
          data: data, apple: apple, google: google, now: now);
      final json = s.toJson();
      expect(json.containsKey('ads'), isFalse);
      expect(json.containsKey('adsUnconverted'), isFalse);
      for (final span in json['spans']! as List) {
        expect((span as Map).containsKey('ads'), isFalse);
      }
    });

    test('con AdMob: anuncios por día en US\$ y ads: true', () {
      final h = AdHistory(publisherId: 'p', apps: {
        'ios-1': adApp('Uno iOS', AdPlatform.ios, '1', {
          _d(12, 6): {'USD': 3},
          _d(12, 7): {'USD': 5},
        }),
      });
      final s = buildWidgetSnapshot(
          data: data, apple: null, google: null, adHistory: h, now: now);
      expect(s.toJson()['ads'], true);
      final byFrom = {for (final x in s.spans) x.from: x};
      expect(byFrom[_d(12, 6)]!.ads, 3);
      expect(byFrom[_d(12, 7)]!.ads, 5);
      expect(byFrom[_d(12, 6)]!.downloads, isNull);
    });

    test('CA1: los anuncios de un periodo cuadran con el total del Resumen',
        () {
      final h = AdHistory(
          publisherId: 'p',
          syncedAt: DateTime.utc(2026, 12, 8),
          apps: {
            'ios-1': adApp('Uno iOS', AdPlatform.ios, '1', {
              _d(12, 2): {'USD': 4},
              _d(12, 5): {'USD': 1.5, 'EUR': 10},
              _d(12, 8): {'USD': 2},
              _d(11, 20): {'USD': 99}, // fuera del periodo
            }),
            'and-a': adApp('Uno Android', AdPlatform.android, 'com.a', {
              _d(12, 3): {'USD': 6},
              _d(12, 4): {'EUR': 20},
            }),
            'ios-2': adApp('Dos', AdPlatform.ios, '2', {
              _d(12, 5): {'USD': 7}
            }),
            // Ignorada, sin asignar y de otra plataforma: no cuentan.
            'ign': adApp('Ignorada', AdPlatform.ios, '1', {
              _d(12, 5): {'USD': 1000}
            }),
            'loose': adApp('Suelta', AdPlatform.ios, null, {
              _d(12, 5): {'USD': 500}
            }),
            'other': adApp('Otra', AdPlatform.other, '1', {
              _d(12, 5): {'USD': 300}
            }),
          }).withIgnored('ign', true);
      final window = (from: _d(12, 2), through: _d(12, 8));
      final s = buildWidgetSnapshot(
          data: data, apple: null, google: null, adHistory: h, now: now);
      var widgetSum = 0.0;
      for (final x in s.spans) {
        if (x.from.isBefore(window.from) || x.through.isAfter(window.through)) {
          continue;
        }
        widgetSum += x.ads ?? 0;
      }
      final app = adsPortfolioTotal(
          h, data.apps, (current: window, previous: null), adsRateTable(data));
      expect(app!.usd, isNotNull);
      expect(widgetSum, closeTo(app.usd!, 1e-9));
    });

    test('moneda sin tipo no suma y avisa; la convertible sí (CA3)', () {
      final h = AdHistory(publisherId: 'p', apps: {
        'ios-1': adApp('Uno iOS', AdPlatform.ios, '1', {
          _d(12, 6): {'EUR': 80, 'XXX': 5},
        }),
      });
      final s = buildWidgetSnapshot(
          data: data, apple: null, google: null, adHistory: h, now: now);
      final expected = sumUsd({'EUR': 80}, adsRateTable(data)).usd;
      expect(s.spans.single.ads, closeTo(expected, 1e-9));
      expect(s.adsUnconverted, isTrue);
      expect(s.toJson()['adsUnconverted'], true);
    });

    test('AdMob sin anuncios en el periodo: ads true y sin cifra (CA6)', () {
      final h = AdHistory(publisherId: 'p', apps: {
        'ios-1': adApp('Uno iOS', AdPlatform.ios, '1', {
          _d(11, 1): {'USD': 9},
        }),
      });
      final s = buildWidgetSnapshot(
          data: data, apple: null, google: null, adHistory: h, now: now);
      expect(s.toJson()['ads'], true);
      final inPeriod = s.spans.where((x) => !x.from.isBefore(_d(12, 2)));
      expect(inPeriod, isEmpty);
    });
  });

  group('borradores por aplicar (rediseño, fase 9)', () {
    final draft = ListingDraft().withEdit(
        const DraftKey(
            store: Store.apple,
            locale: 'es-ES',
            field: ListingField.appleDescription),
        'x',
        'y');

    test('sin borradores el resumen no lleva la clave', () {
      final s = buildWidgetSnapshot(
          data: data, apple: apple, google: google, now: now);
      expect(s.pendingDraftCount, 0);
      expect(s.toJson().containsKey('pendingDrafts'), isFalse);
    });

    test('cuenta los borradores de todas las apps', () {
      final withDrafts = LocalData(
        apps: data.apps,
        listingDrafts: {'a': draft, 'b': draft},
        releaseDrafts: {
          'a': ReleaseDraft(versionString: '2.4.0', applePlatform: 'IOS'),
        },
      );
      final s = buildWidgetSnapshot(
          data: withDrafts, apple: apple, google: google, now: now);
      expect(s.pendingDraftCount, 3);
      expect(s.toJson()['pendingDrafts'], 3);
    });

    test('los borradores de una app que ya no está no cuentan', () {
      final orphan = LocalData(apps: data.apps, listingDrafts: {'z': draft});
      final s = buildWidgetSnapshot(
          data: orphan, apple: null, google: null, now: now);
      expect(s.toJson().containsKey('pendingDrafts'), isFalse);
    });
  });
}
