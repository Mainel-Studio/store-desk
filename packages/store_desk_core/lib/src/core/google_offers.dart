// Ofertas de descuento de Google Play, como las ve el dominio. El cliente
// de Google las lee y las escribe; aquí solo están los datos.

/// Oferta de un producto de pago único con `discountedOffer`.
class GoogleOffer {
  const GoogleOffer({
    required this.productId,
    required this.purchaseOptionId,
    required this.offerId,
    required this.state,
    this.isDiscount = true,
    this.startTime,
    this.endTime,
    this.relativeByRegion = const {},
    this.absoluteRegions = const {},
  });
  final String productId;
  final String purchaseOptionId;
  final String offerId;
  final String state;
  final bool isDiscount;
  final String? startTime;
  final String? endTime;
  final Map<String, double> relativeByRegion;
  final Set<String> absoluteRegions;
}

/// Una región de una oferta a crear: exactamente un descuento relativo, o
/// uno absoluto con su moneda.
class GoogleOfferRegion {
  const GoogleOfferRegion(this.regionCode,
      {this.relativeDiscount, this.absoluteDiscount, this.currency});
  final String regionCode;
  final double? relativeDiscount;
  final double? absoluteDiscount;
  final String? currency;
}
