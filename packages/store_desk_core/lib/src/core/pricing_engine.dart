import 'dart:math' as math;

import 'countries.dart';

/// Ajustes de cálculo. Se guardan por app.
class PricingSettings {
  final int intensity; // 0..100
  final double minFactor;
  final double maxFactor;
  final String ending; // auto | d99 | r
  final bool googleExtendedLimit;

  /// Tabla de índices y tipos de cambio elegida para la app. Null: la de
  /// Ajustes.
  final String? rateTableId;

  const PricingSettings({
    this.intensity = 60,
    this.minFactor = 0.30,
    this.maxFactor = 1.15,
    this.ending = 'auto',
    this.googleExtendedLimit = false,
    this.rateTableId,
  });

  PricingSettings copyWith({
    int? intensity,
    double? minFactor,
    double? maxFactor,
    String? ending,
    bool? googleExtendedLimit,
  }) =>
      PricingSettings(
        intensity: intensity ?? this.intensity,
        minFactor: minFactor ?? this.minFactor,
        maxFactor: maxFactor ?? this.maxFactor,
        ending: ending ?? this.ending,
        googleExtendedLimit: googleExtendedLimit ?? this.googleExtendedLimit,
        rateTableId: rateTableId,
      );

  /// Elige la tabla de la app; null vuelve a la de Ajustes.
  PricingSettings withRateTable(String? id) => PricingSettings(
        intensity: intensity,
        minFactor: minFactor,
        maxFactor: maxFactor,
        ending: ending,
        googleExtendedLimit: googleExtendedLimit,
        rateTableId: id,
      );

  Map<String, dynamic> toJson() => {
        'intensity': intensity,
        'minFactor': minFactor,
        'maxFactor': maxFactor,
        'ending': ending,
        'googleExtendedLimit': googleExtendedLimit,
        if (rateTableId != null) 'rateTableId': rateTableId,
      };

  factory PricingSettings.fromJson(Map<String, dynamic> j) => PricingSettings(
        intensity: (j['intensity'] as num?)?.toInt() ?? 60,
        minFactor: (j['minFactor'] as num?)?.toDouble() ?? 0.30,
        maxFactor: (j['maxFactor'] as num?)?.toDouble() ?? 1.15,
        ending: j['ending'] as String? ?? 'auto',
        googleExtendedLimit: j['googleExtendedLimit'] as bool? ?? false,
        rateTableId: j['rateTableId'] as String?,
      );
}

/// Precio calculado para una tienda y un país.
class LocalPrice {
  final double amount;
  final String currency;
  final int decimals;
  final bool atMinimum;
  const LocalPrice(this.amount, this.currency, this.decimals,
      {this.atMinimum = false});
}

class PricingEngine {
  /// Factor de ajuste por poder adquisitivo.
  static double factor(PricingSettings s, double plr, {bool isBase = false}) {
    if (isBase) return 1;
    final k = s.intensity / 100.0;
    final f = 1 - k + k * plr;
    return f.clamp(s.minFactor, s.maxFactor).toDouble();
  }

  /// Apple: elige el punto de precio real más cercano (en escala logarítmica).
  /// [points] son los precios de cliente disponibles en esa tienda.
  static double? nearestPoint(double target, Iterable<double> points) {
    double? best;
    var bestD = double.infinity;
    for (final p in points) {
      if (p <= 0) continue;
      final d = (math.log(p / target)).abs();
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    return best;
  }

  /// Google: admite cualquier precio dentro del rango; se redondea a una
  /// terminación natural para la moneda y se respeta el mínimo oficial.
  static LocalPrice googlePrice({
    required PricingSettings s,
    required double targetLocal,
    required String currency,
    required double fx,
    bool isKorea = false,
  }) {
    final style =
        s.ending == 'auto' ? (kEndingStyle[currency] ?? 'd99') : s.ending;
    final u = _unit(fx);
    final n = targetLocal / u;
    final maxUsd = isKorea ? 422.0 : (s.googleExtendedLimit ? 10000.0 : 999.99);
    final hi = maxUsd * fx / u * 1.0001;
    double best = _googleGrid.first;
    var bestD = double.infinity;
    for (final p in _googleGrid) {
      if (p > hi) break;
      final d = (math.log(p / n)).abs();
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    var v = _round2((best + 0.01) * u);
    if (style == 'd99') {
      v = v - 0.01;
    } else if (style == 'd90') {
      v = (v - 0.9).roundToDouble() + 0.9;
    } else if (style == 'n9' && u >= 100) {
      v = v - 1;
    }
    v = _round2(v);
    final decimals = (u >= 10 && (style == 'r' || style == 'n9')) ? 0 : 2;
    final min = kGoogleMin[currency];
    if (min != null && v < min) {
      return LocalPrice(
          min, currency, decimals == 0 && min % 1 != 0 ? 2 : decimals,
          atMinimum: true);
    }
    return LocalPrice(v, currency, decimals);
  }

  static double _unit(double fx) =>
      fx < 5 ? 1 : math.pow(10, (math.log(fx) / math.ln10).round()).toDouble();

  static double _round2(double v) => (v * 100).roundToDouble() / 100;

  static final List<double> _googleGrid = () {
    final g = <double>[];
    for (var k = 1; k <= 100; k++) {
      g.add(_round2(k / 10 - 0.01));
    }
    for (var v = 10.99; v < 100; v += 1) {
      g.add(_round2(v));
    }
    for (var v = 104.99; v < 1000; v += 5) {
      g.add(_round2(v));
    }
    for (var v = 1049.99; v < 10000; v += 50) {
      g.add(_round2(v));
    }
    return g;
  }();
}

/// Formato de importes para mostrar en pantalla.
String formatMoney(double v, String currency, {int? decimals}) {
  final d = decimals ?? (v == v.roundToDouble() && v >= 100 ? 0 : 2);
  final fixed = v.toStringAsFixed(d);
  final parts = fixed.split('.');
  final intPart = parts[0]
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  final out = parts.length > 1 ? '$intPart,${parts[1]}' : intPart;
  return '$out $currency';
}
