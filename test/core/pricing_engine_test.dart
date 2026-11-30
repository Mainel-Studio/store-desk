import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/pricing_engine.dart';

// Los valores esperados se calcularon a mano a partir de las reglas, no
// copiando la salida del código.
void main() {
  const s = PricingSettings(); // intensidad 60, mínimo 0,30, máximo 1,15

  group('PricingEngine.factor', () {
    test('intensidad 0: siempre 1, sea cual sea el índice', () {
      const s0 = PricingSettings(intensity: 0);
      for (final plr in [0.1, 0.5, 1.0, 2.0]) {
        expect(PricingEngine.factor(s0, plr), 1.0, reason: 'plr $plr');
      }
    });

    test('intensidad 100: el factor es el índice', () {
      const s100 = PricingSettings(intensity: 100);
      expect(PricingEngine.factor(s100, 0.5), closeTo(0.5, 1e-12));
      expect(PricingEngine.factor(s100, 0.8), closeTo(0.8, 1e-12));
    });

    test('intensidad intermedia: 1 - k + k·plr', () {
      // 1 - 0,6 + 0,6 × 0,5 = 0,7
      expect(PricingEngine.factor(s, 0.5), closeTo(0.7, 1e-12));
    });

    test('se limita al mínimo y al máximo', () {
      const s100 = PricingSettings(intensity: 100);
      expect(PricingEngine.factor(s100, 0.1), 0.30);
      expect(PricingEngine.factor(s100, 2.0), 1.15);
      const custom =
          PricingSettings(intensity: 100, minFactor: 0.5, maxFactor: 1.0);
      expect(PricingEngine.factor(custom, 0.2), 0.5);
      expect(PricingEngine.factor(custom, 1.4), 1.0);
    });

    test('EE. UU. (base) siempre 1', () {
      const s100 = PricingSettings(intensity: 100);
      expect(PricingEngine.factor(s100, 0.1, isBase: true), 1.0);
      expect(PricingEngine.factor(s100, 3.0, isBase: true), 1.0);
    });
  });

  group('PricingEngine.nearestPoint', () {
    test('elige el punto más cercano', () {
      expect(PricingEngine.nearestPoint(10, [5, 9.99, 10.99]), 9.99);
    });

    test('la distancia es logarítmica, no lineal', () {
      // Lineal: |2-1| = 1 < |3,5-2| = 1,5 → ganaría 1.
      // Log: ln(2/1) = 0,693 > ln(3,5/2) = 0,560 → gana 3,5.
      expect(PricingEngine.nearestPoint(2, [1, 3.5]), 3.5);
    });

    test('ignora puntos ≤ 0 y devuelve null si no queda ninguno', () {
      expect(PricingEngine.nearestPoint(1, [0, -2, 0.99]), 0.99);
      expect(PricingEngine.nearestPoint(1, [0, -1]), isNull);
      expect(PricingEngine.nearestPoint(1, const []), isNull);
    });
  });

  group('PricingEngine.googlePrice', () {
    LocalPrice g(double target, String cur, double fx,
            {PricingSettings settings = s, bool korea = false}) =>
        PricingEngine.googlePrice(
            s: settings,
            targetLocal: target,
            currency: cur,
            fx: fx,
            isKorea: korea);

    test('d99 (USD, por defecto): x,99 con 2 decimales', () {
      final p = g(4.99, 'USD', 1);
      expect(p.amount, closeTo(4.99, 1e-9));
      expect(p.decimals, 2);
      expect(p.atMinimum, isFalse);
      // EUR no tiene estilo propio: también d99. 3,00 → 2,99.
      expect(g(3.0, 'EUR', 0.87).amount, closeTo(2.99, 1e-9));
    });

    test('d90 (BRL): x,90', () {
      // fx 5 → unidad 10; 25 / 10 = 2,5 → rejilla 2,49 → 25,00 → 24,90.
      final p = g(25, 'BRL', 5);
      expect(p.amount, closeTo(24.90, 1e-9));
      expect(p.decimals, 2);
    });

    test('n9 (INR): entero acabado en 9 cuando la unidad es ≥ 100', () {
      // fx 84 → unidad 100; 250 → 2,49 → 250 → 249, sin decimales.
      final p = g(250, 'INR', 84);
      expect(p.amount, 249);
      expect(p.decimals, 0);
    });

    test('n9 con unidad < 100 (MXN): redondo, sin restar 1', () {
      // fx 18 → unidad 10; 50 → 4,99 → 50.
      final p = g(50, 'MXN', 18);
      expect(p.amount, 50);
      expect(p.decimals, 0);
    });

    test('r (JPY): redondo, sin decimales', () {
      // fx 152 → unidad 100; 500 → 4,99 → 500.
      final p = g(500, 'JPY', 152);
      expect(p.amount, 500);
      expect(p.decimals, 0);
    });

    test('el ajuste manual de terminación manda sobre el de la moneda', () {
      // JPY es 'r' por defecto; con d99 forzado: 500 → 499,99.
      final p = g(500, 'JPY', 152, settings: s.copyWith(ending: 'd99'));
      expect(p.amount, closeTo(499.99, 1e-9));
    });

    test('mínimo oficial: ARS 74,75 con 2 decimales', () {
      // fx 300 → unidad 100; lo más bajo de la rejilla da 10 < 74,75.
      final p = g(1, 'ARS', 300);
      expect(p.amount, 74.75);
      expect(p.atMinimum, isTrue);
      expect(p.decimals, 2, reason: 'el mínimo tiene céntimos');
    });

    test('mínimo oficial entero: COP 221 sin decimales', () {
      // fx 2900 → unidad 1000; lo más bajo da 100 < 221.
      final p = g(1, 'COP', 2900);
      expect(p.amount, 221);
      expect(p.atMinimum, isTrue);
      expect(p.decimals, 0);
    });

    test('tope de Corea: 422 US\$', () {
      // fx 1400 → unidad 1000; tope 422 × 1400 / 1000 = 590,8 → 589,99 → 590.000.
      // El objetivo (10⁸ KRW) supera ambos límites, así que manda el límite.
      final kr = g(1e8, 'KRW', 1400, korea: true);
      expect(kr.amount, 590000);
      expect(kr.amount / 1400, lessThanOrEqualTo(422));
      // Sin el tope de Corea, el límite general (999,99 US\$ → 1399,99) deja 1.400.000.
      expect(g(1e8, 'KRW', 1400).amount, 1400000);
    });

    test('límite general 999,99 US\$ y límite ampliado 10.000 US\$', () {
      expect(g(5000, 'USD', 1).amount, closeTo(999.99, 1e-9));
      final ext =
          g(5000, 'USD', 1, settings: s.copyWith(googleExtendedLimit: true));
      expect(ext.amount, closeTo(4999.99, 1e-9));
    });
  });
}
