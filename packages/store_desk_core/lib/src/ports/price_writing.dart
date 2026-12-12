import '../core/local_data.dart';
import '../core/models.dart';
import '../domain/pricing_service.dart' show WritePlan;

// Puertos de la escritura de precios. El dominio decide qué filas se
// cambian; cada tienda sabe cómo se pide eso en su API y cómo se envía.

/// Construye el plan de escritura de precios de una tienda: las peticiones
/// exactas, sin enviar nada. Lo usan Simular y Aplicar.
abstract interface class PricePlanner {
  Store get store;

  /// Lanza un `CoreStateError` si falta algo para poder aplicar.
  WritePlan plan({
    required StoreProduct product,
    required ProductPricingData data,
    required List<PriceRow> selected,
    required LinkedApp app,
    required LocalData local,
  });
}

/// Los [PricePlanner] disponibles, uno por tienda.
class PricePlanners {
  const PricePlanners(this.all);
  final List<PricePlanner> all;

  /// Un fallo de montaje, no del usuario: toda tienda con precios tiene el
  /// suyo.
  PricePlanner of(Store store) => all.firstWhere((p) => p.store == store,
      orElse: () => throw StateError('No hay plan de precios para $store'));
}

/// Envía a la tienda una petición de precio ya construida.
abstract interface class PriceSender {
  /// [reviewed] es lo que se leyó al revisar: la tienda puede comprobar
  /// antes de escribir que no ha cambiado.
  Future<void> sendPrice(
    WriteRequest request, {
    required StoreProduct product,
    required ProductPricingData reviewed,
  });
}
