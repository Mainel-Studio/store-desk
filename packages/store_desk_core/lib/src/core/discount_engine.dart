import 'dart:math' as math;

import 'countries.dart';
import 'pricing_engine.dart';

/// Borrador de un descuento: porcentaje y periodo en días completos.
class DiscountDraft {
  final int percent;
  final DateTime startDay;
  final DateTime endDay;
  const DiscountDraft({
    required this.percent,
    required this.startDay,
    required this.endDay,
  });
}

enum DraftError {
  percentOutOfRange,
  endBeforeStart,
  startInPast,
  tooLong,
  startTooFar,
  alreadyHasDiscount,
  startTooSoon,
}

class DiscountPoint {
  final String id;
  final double price;
  const DiscountPoint(this.id, this.price);
}

class DiscountNormal {
  final String iso2;
  final String iso3;
  final double amount;
  final String currency;
  final List<DiscountPoint> applePoints;
  const DiscountNormal({
    required this.iso2,
    required this.iso3,
    required this.amount,
    required this.currency,
    this.applePoints = const [],
  });
}

class DiscountRow {
  final String iso2;
  final String iso3;
  final LocalPrice normal;
  final LocalPrice discounted;
  final String? applePointId;
  final double realPercent;
  final bool flagged;
  final bool atMinimum;
  const DiscountRow({
    required this.iso2,
    required this.iso3,
    required this.normal,
    required this.discounted,
    required this.applePointId,
    required this.realPercent,
    required this.flagged,
    required this.atMinimum,
  });
}

/// Zona horaria en la que Apple aplica las fechas de un descuento.
const String kDiscountTimeZone = 'America/Los_Angeles';

/// Etiqueta corta de [kDiscountTimeZone] para la interfaz.
const String kDiscountTimeZoneLabel = 'hora del Pacífico (EE. UU.)';

class DiscountEngine {
  /// Tolerancia (en puntos) entre el descuento pedido y el real.
  static const double flagTolerance = 5;

  // Fuente: convención ISO 4217 de decimales por moneda. Provisional: Google
  // calcula el precio final desde `relativeDiscount`; esto es solo vista previa.
  static const Set<String> _zeroDecimal = {
    'JPY', 'KRW', 'CLP', 'VND', 'PYG', 'UGX', 'XAF', 'XOF', 'IDR', 'HUF', //
    'KZT', 'UZS', 'TZS', 'IQD', 'MMK', 'MNT',
  };
  static const Set<String> _threeDecimal = {'JOD', 'KWD', 'BHD', 'OMR', 'TND'};

  static int _decimals(String currency) => _zeroDecimal.contains(currency)
      ? 0
      : _threeDecimal.contains(currency)
          ? 3
          : 2;

  static bool _validInput(double amount, int percent) =>
      amount.isFinite && amount > 0 && percent >= 1 && percent <= 99;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static List<DraftError> validate(
    DiscountDraft d, {
    required DateTime today,
    bool hasExistingDiscount = false,
    bool requireFutureStart = false,
  }) {
    final start = _day(d.startDay);
    final end = _day(d.endDay);
    final now = _day(today);
    final errors = <DraftError>[];
    if (d.percent < 1 || d.percent > 99) {
      errors.add(DraftError.percentOutOfRange);
    }
    if (end.isBefore(start)) errors.add(DraftError.endBeforeStart);
    if (start.isBefore(now)) errors.add(DraftError.startInPast);
    // App Store no admite empezar hoy: como pronto, mañana (CA-2).
    if (requireFutureStart && !start.isAfter(now)) {
      errors.add(DraftError.startTooSoon);
    }
    // Último día de un periodo de un año: inicio + 1 año - 1 día.
    final lastAllowed = DateTime(start.year + 1, start.month, start.day - 1);
    if (end.isAfter(lastAllowed)) errors.add(DraftError.tooLong);
    if (start.isAfter(DateTime(now.year + 1, 12, 31))) {
      errors.add(DraftError.startTooFar);
    }
    if (hasExistingDiscount) errors.add(DraftError.alreadyHasDiscount);
    return errors;
  }

  static List<DiscountRow> rowsApple(
      List<DiscountNormal> normals, int percent) {
    final rows = <DiscountRow>[];
    for (final n in normals) {
      if (!_validInput(n.amount, percent)) continue;
      final below = n.applePoints
          .where((p) => p.price.isFinite && p.price > 0 && p.price < n.amount)
          .toList();
      if (below.isEmpty) continue;
      final target = n.amount * (100 - percent) / 100;
      final best =
          PricingEngine.nearestPoint(target, below.map((p) => p.price));
      if (best == null) continue;
      final point = below.firstWhere((p) => p.price == best);
      rows.add(_row(n, percent, best, point.id, false));
    }
    return rows;
  }

  static List<DiscountRow> rowsGoogle(
      List<DiscountNormal> normals, int percent) {
    final rows = <DiscountRow>[];
    for (final n in normals) {
      if (!_validInput(n.amount, percent)) continue;
      final d = _decimals(n.currency);
      final scale = math.pow(10, d).toInt();
      // Aritmética en unidades menores enteras; redondeo half-up exacto.
      final normalMinor = (n.amount * scale).round();
      var minor = (normalMinor * (100 - percent) + 50) ~/ 100;
      var atMin = false;
      final min = kGoogleMin[n.currency];
      if (min != null && minor < (min * scale).round()) {
        minor = (min * scale).round();
        atMin = true;
      }
      if (minor <= 0 || minor >= normalMinor) continue;
      rows.add(_row(n, percent, minor / scale, null, atMin));
    }
    return rows;
  }

  static DiscountRow _row(DiscountNormal n, int percent, double discounted,
      String? pointId, bool atMinimum) {
    final decimals = _decimals(n.currency);
    // Se redondea a 9 decimales para que 25 y 35 exactos no se desvíen por
    // ruido de coma flotante.
    final real =
        ((n.amount - discounted) * 100 / n.amount * 1e9).roundToDouble() / 1e9;
    return DiscountRow(
      iso2: n.iso2,
      iso3: n.iso3,
      normal: LocalPrice(n.amount, n.currency, decimals),
      discounted:
          LocalPrice(discounted, n.currency, decimals, atMinimum: atMinimum),
      applePointId: pointId,
      realPercent: real,
      flagged: atMinimum || (real - percent).abs() > flagTolerance,
      atMinimum: atMinimum,
    );
  }

  /// Fechas de cada tienda para un descuento en días completos.
  ///
  /// Solo cuenta la parte de fecha de `startDay` y `endDay` (inclusivos).
  /// Apple: `endDate` exclusivo (día siguiente al último). Google: instantes
  /// UTC de la medianoche del Pacífico, alineados con Apple.
  static ({
    String appleStart,
    String appleEnd,
    String googleStart,
    String googleEnd
  }) storeDates(DiscountDraft d) {
    final start =
        DateTime.utc(d.startDay.year, d.startDay.month, d.startDay.day);
    final end = DateTime.utc(d.endDay.year, d.endDay.month, d.endDay.day + 1);
    return (
      appleStart: _ymd(start),
      appleEnd: _ymd(end),
      googleStart: _pacificMidnightUtc(start),
      googleEnd: _pacificMidnightUtc(end),
    );
  }

  /// Fecha actual (solo día) en [kDiscountTimeZone].
  static DateTime todayInDiscountZone(DateTime nowUtc) {
    final utc = nowUtc.toUtc();
    final dstStart =
        DateTime.utc(utc.year, 3, _nthSunday(utc.year, 3, 2), 10); // 02:00 PST
    final dstEnd =
        DateTime.utc(utc.year, 11, _nthSunday(utc.year, 11, 1), 9); // 02:00 PDT
    final inDst = !utc.isBefore(dstStart) && utc.isBefore(dstEnd);
    final local = utc.add(Duration(hours: inDst ? -7 : -8));
    return DateTime(local.year, local.month, local.day);
  }

  /// Día del mes del `n`-ésimo domingo de `month` en `year`.
  static int _nthSunday(int year, int month, int n) {
    final first =
        DateTime.utc(year, month, 1).weekday; // 1 = lunes … 7 = domingo
    final firstSunday = 1 + (DateTime.sunday - first) % 7;
    return firstSunday + 7 * (n - 1);
  }

  /// Medianoche local del Pacífico de [day] (UTC, solo fecha) como instante UTC.
  /// El horario de verano de EE. UU. empieza el 2.º domingo de marzo a las 02:00
  /// y acaba el 1.º de noviembre a las 02:00, así que a medianoche del domingo
  /// de cambio aún rige el desplazamiento anterior.
  static String _pacificMidnightUtc(DateTime day) {
    final marchSunday = DateTime.utc(day.year, 3, _nthSunday(day.year, 3, 2));
    final novSunday = DateTime.utc(day.year, 11, _nthSunday(day.year, 11, 1));
    final pdt = day.isAfter(marchSunday) && !day.isAfter(novSunday);
    return '${_ymd(day)}T${pdt ? '07' : '08'}:00:00Z';
  }

  static String _ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
