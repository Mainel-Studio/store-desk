import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/pricing_engine.dart';

// Bordes que la primera versión de la suite no fijaba (revisión de mutantes).
// Valores calculados a mano desde las reglas.
void main() {
  const s = PricingSettings();

  LocalPrice g(double target, String cur, double fx,
          {PricingSettings settings = s, bool korea = false}) =>
      PricingEngine.googlePrice(
          s: settings,
          targetLocal: target,
          currency: cur,
          fx: fx,
          isKorea: korea);

  group('googlePrice · rejilla y distancia', () {
    test('distancia logarítmica también en Google', () {
      // 11,49: ln(10,99/11,49) = -0,0445; ln(11,99/11,49) = +0,0426 → 11,99.
      // Con distancia lineal ganaría 10,99 (0,50 frente a 0,50+): no.
      expect(g(11.49, 'USD', 1).amount, closeTo(11.99, 1e-9));
    });

    test('la rejilla tiene todos los x,99 entre 10,99 y 99,99', () {
      expect(g(11.9, 'USD', 1).amount, closeTo(11.99, 1e-9));
      expect(g(12.9, 'USD', 1).amount, closeTo(12.99, 1e-9));
      expect(g(57.0, 'USD', 1).amount, closeTo(56.99, 1e-9));
    });

    test('el último punto de la primera tramo es 9,99', () {
      expect(g(9.99, 'USD', 1).amount, closeTo(9.99, 1e-9));
    });
  });

  group('googlePrice · d90', () {
    test('redondea a la terminación ,90 más cercana', () {
      // fx 4 → unidad 1; 2,5 → 2,49 → 2,50. Candidatos: 1,90 (a 0,60) y
      // 2,90 (a 0,40) → 2,90.
      expect(g(2.5, 'BRL', 4).amount, closeTo(2.90, 1e-9));
      // 2,0 → 1,99 → 2,00. Candidatos 1,90 (a 0,10) y 2,90 (a 0,90) → 1,90.
      expect(g(2.0, 'BRL', 4).amount, closeTo(1.90, 1e-9));
    });
  });

  group('googlePrice · unidad según el tipo de cambio', () {
    test('fx < 5 usa unidad 1; fx 5 ya usa unidad 10', () {
      // JPY es 'r': con unidad ≥ 10 va sin decimales; con unidad 1, con 2.
      expect(g(500, 'JPY', 5).decimals, 0);
      expect(g(500, 'JPY', 4.99).decimals, 2);
    });
  });

  group('googlePrice · límites exactos', () {
    test('tope de Corea: exactamente 422 US\$', () {
      // fx 2 → unidad 1; tope 422 × 2 = 844 → 839,99 (844,99 se pasa) → 840.
      // Con un tope de 423 (846) entraría 844,99 → 845.
      final kr = g(1e9, 'KRW', 2, korea: true);
      expect(kr.amount, 840);
    });

    test('límite ampliado: exactamente 10.000 US\$', () {
      final ext =
          g(1e7, 'USD', 1, settings: s.copyWith(googleExtendedLimit: true));
      expect(ext.amount, closeTo(9999.99, 1e-9));
    });
  });
}
