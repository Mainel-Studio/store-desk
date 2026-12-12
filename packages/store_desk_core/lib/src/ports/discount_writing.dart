import '../core/google_offers.dart';
import '../core/models.dart';

// Puertos de la escritura de descuentos. El dominio decide qué queda en el
// calendario de App Store o en la oferta de Google Play; cada tienda sabe
// cómo se pide eso en su API. Aquí solo se construyen peticiones: enviarlas
// es cosa de quien aplica.

/// Las peticiones de descuento de App Store.
abstract interface class AppleDiscountRequests {
  /// Sustituye el calendario de precios del IAP por [entries]. El territorio
  /// base debe tener al menos una entrada.
  WriteRequest schedule(
      String iapId, String baseIso3, List<AppleScheduleEntry> entries);
}

/// Las peticiones de descuento de Google Play.
abstract interface class GoogleDiscountRequests {
  /// Id de una oferta nueva de Store Desk que no repite ninguno de
  /// [existingIds].
  String offerId(DateTime startDayUtcDate, int percent,
      {required Iterable<String> existingIds});

  /// Crea la oferta con sus regiones.
  WriteRequest upsertOffer({
    required String pkg,
    required String productId,
    required String purchaseOptionId,
    required String offerId,
    required String startTime,
    required String endTime,
    required List<GoogleOfferRegion> regions,
    required String regionsVersion,
    required Iterable<String> existingIds,
  });

  WriteRequest activateOffer({
    required String pkg,
    required String productId,
    required String purchaseOptionId,
    required String offerId,
  });

  WriteRequest deactivateOffer({
    required String pkg,
    required String productId,
    required String purchaseOptionId,
    required String offerId,
  });
}

/// Las peticiones de descuento de cada tienda.
class DiscountRequests {
  const DiscountRequests({required this.apple, required this.google});
  final AppleDiscountRequests apple;
  final GoogleDiscountRequests google;
}
