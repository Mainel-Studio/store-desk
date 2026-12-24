import '../core/install_estimate.dart';

/// Puerto: de dónde salen las primeras aperturas de las apps de Android. Lo
/// cumple Google Analytics (`adapters/firebase/`).
abstract interface class FirstOpensSource {
  /// Las propiedades que ve la cuenta (`properties/1234`).
  Future<List<String>> properties();

  /// Las apps de Android de una propiedad.
  Future<List<AnalyticsApp>> androidApps(String property);

  /// Primeras aperturas por id de flujo y día de los últimos [days] días
  /// completos de la propiedad. Un flujo llega hasta su último día procesado;
  /// los días intermedios sin aperturas son 0.
  Future<Map<String, Map<DateTime, int>>> firstOpens(
      String property, Set<String> streamIds, int days);
}
