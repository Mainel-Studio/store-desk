import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/google/play_client.dart';

void main() {
  group('PlayClient.money', () {
    test('2 decimales (USD): unidades y nanos', () {
      expect(PlayClient.money(0.99, 'USD'),
          {'currencyCode': 'USD', 'units': '0', 'nanos': 990000000});
      expect(PlayClient.money(4.99, 'USD'),
          {'currencyCode': 'USD', 'units': '4', 'nanos': 990000000});
    });

    test('0 decimales (JPY): nanos a 0', () {
      expect(PlayClient.money(1500, 'JPY'),
          {'currencyCode': 'JPY', 'units': '1500', 'nanos': 0});
    });

    test('3 decimales (JOD): conserva las milésimas', () {
      expect(PlayClient.money(1.234, 'JOD'),
          {'currencyCode': 'JOD', 'units': '1', 'nanos': 234000000});
    });

    test('las unidades van como texto, como pide la API', () {
      expect(PlayClient.money(12.5, 'EUR')['units'], isA<String>());
    });
  });

  group('PlayClient.moneyToDouble', () {
    test('lee unidades como texto o como número, y nanos ausentes', () {
      expect(PlayClient.moneyToDouble({'units': '4', 'nanos': 990000000}),
          closeTo(4.99, 1e-9));
      expect(PlayClient.moneyToDouble({'units': 7}), 7.0);
      expect(PlayClient.moneyToDouble({'nanos': 500000000}), 0.5);
      expect(PlayClient.moneyToDouble(const {}), 0.0);
    });

    test('ida y vuelta con 0, 2 y 3 decimales', () {
      const cases = <(double, String)>[
        (0, 'USD'),
        (1500, 'JPY'),
        (0.99, 'USD'),
        (24.90, 'BRL'),
        (999.99, 'USD'),
        (1.234, 'JOD'),
        (0.005, 'JOD'),
        (12.345, 'JOD'),
      ];
      for (final (v, cur) in cases) {
        expect(PlayClient.moneyToDouble(PlayClient.money(v, cur)),
            closeTo(v, 1e-9),
            reason: '$v $cur');
      }
    });
  });
}
