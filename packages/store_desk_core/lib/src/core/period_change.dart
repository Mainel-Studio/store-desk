// Cambio de una cifra frente al periodo anterior: sube, baja o estable.
// Cálculo puro, sin disco ni red.

/// Hacia dónde fue una cifra respecto al periodo anterior.
enum ChangeTrend { up, down, stable }

/// El cambio de una cifra frente al periodo anterior.
///
/// [percent] es el cambio en porcentaje redondeado a entero, sin signo; null
/// cuando el periodo anterior es 0 y no hay porcentaje posible: entonces vale
/// [difference], la diferencia absoluta sin signo.
class PeriodChange {
  const PeriodChange._(this.trend, this.percent, this.difference);

  final ChangeTrend trend;
  final int? percent;
  final num difference;

  /// Compara [current] con [previous]. Estable si el porcentaje redondea a 0,
  /// o si los dos son 0. Null si alguna cifra no es finita o es negativa.
  static PeriodChange? between(num current, num previous) {
    if (!current.isFinite || !previous.isFinite) return null;
    if (current < 0 || previous < 0) return null;
    final difference = current - previous;
    if (previous == 0) {
      return current == 0
          ? const PeriodChange._(ChangeTrend.stable, 0, 0)
          : PeriodChange._(ChangeTrend.up, null, difference);
    }
    final percent = (difference.abs() / previous * 100).round();
    if (percent == 0) return PeriodChange._(ChangeTrend.stable, 0, 0);
    return PeriodChange._(difference > 0 ? ChangeTrend.up : ChangeTrend.down,
        percent, difference.abs());
  }

  @override
  bool operator ==(Object other) =>
      other is PeriodChange &&
      other.trend == trend &&
      other.percent == percent &&
      other.difference == difference;

  @override
  int get hashCode => Object.hash(trend, percent, difference);

  @override
  String toString() => 'PeriodChange($trend, $percent%, $difference)';
}
