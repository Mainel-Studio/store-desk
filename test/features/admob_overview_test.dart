import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/features/overview/admob_overview.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Los anuncios se convierten a US$ con la misma tabla de cambio que las
// ventas (FTD admob-ignorar-apps, decisión de Manel del 2026-12-10). Una
// moneda sin tipo queda aparte, sin sumar, igual que en las ventas.

DateTime _d(int day) => DateTime.utc(2026, 12, day);

const _apps = [
  LinkedApp(id: 'L1', name: 'Uno', appleAppId: '111', googlePackage: 'com.uno'),
];

final _table = RateTableVersion(
    number: 1, date: _d(1), fx: const {'EUR': 0.8, 'GBP': 0.5});

AdHistory _history(Map<String, double> now, Map<String, double> before) =>
    AdHistory(publisherId: 'p', syncedAt: _d(30), apps: {
      'ios-1': AdApp(
          name: 'Uno iOS',
          platform: AdPlatform.ios,
          storeId: '111',
          earnings: MetricSeries(spans: [
            Span(_d(10), _d(10), now),
            Span(_d(2), _d(2), before),
          ])),
    });

final AdsWindow _window = (
  current: (from: _d(5), through: _d(20)),
  previous: (from: _d(1), through: _d(4)),
);

void main() {
  test('convierte con el tipo de la tabla: 80 EUR a 0,8 son 100 US\$', () {
    final f = adsForStoreIn(_history({'EUR': 80}, {'GBP': 25}), _apps, 'L1',
        AdPlatform.ios, _window, _table)!;
    expect(f.usd, closeTo(100, 1e-9));
    expect(f.unconverted, isEmpty);
    // El periodo anterior también se convierte: 25 GBP a 0,5 son 50 US\$.
    expect(f.previousUsd, closeTo(50, 1e-9));
  });

  test('una moneda sin tipo queda aparte y no suma', () {
    final f = adsForStoreIn(_history({'USD': 10, 'XYZ': 7}, {'USD': 5}), _apps,
        'L1', AdPlatform.ios, _window, _table)!;
    expect(f.usd, closeTo(10, 1e-9));
    expect(f.unconverted, {'XYZ': 7.0});
  });

  test('el total de todas las apps también convierte', () {
    final f = adsPortfolioTotal(
        _history({'EUR': 40}, {'EUR': 8}), _apps, _window, _table)!;
    expect(f.usd, closeTo(50, 1e-9));
    expect(f.previousUsd, closeTo(10, 1e-9));
  });
}
