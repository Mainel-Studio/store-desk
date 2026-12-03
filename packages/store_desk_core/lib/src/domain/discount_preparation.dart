import '../core/core_text.dart';
import '../core/models.dart';
import '../data/google/play_client.dart';
import 'desk_queries.dart';
import 'discount_service.dart';

/// El mismo IAP en la otra tienda, en el orden en que se leyeron los productos.
List<StoreProduct> matchingDiscountProducts(
        StoreProduct current, List<StoreProduct> products) =>
    [
      if (current.kind == ProductKind.iap)
        for (final product in products)
          if (product.store != current.store &&
              product.kind == ProductKind.iap &&
              product.productId == current.productId)
            product,
    ];

/// Motivo por el que el producto no admite un descuento nuevo.
CoreText? discountBlockReason(StoreProduct product, List<Discount> existing) {
  final unsupported = unsupportedText(product);
  if (unsupported != null) return unsupported;
  if (product.store == Store.apple && product.state != 'APPROVED') {
    return const CoreText(CoreCode.discountAppleNotApproved);
  }
  if (hasBlockingDiscount(existing)) {
    return const CoreText(CoreCode.discountAlreadyRunning);
  }
  return null;
}

typedef DiscountPreparation = ({
  ProductPricingData data,
  List<GoogleOffer> offers,
  List<Discount> existing,
  CoreText? blockReason,
});

/// Lee precios y ofertas. Consulta los registros locales después de las
/// lecturas para incluir los cambios guardados mientras tanto.
Future<DiscountPreparation> prepareDiscountTarget({
  required PricingReader reader,
  required LinkedApp app,
  required StoreProduct product,
  required List<AppleDiscountRecord> Function() records,
  required DateTime Function() now,
}) async {
  final store = product.store;
  final package = app.googlePackage;
  if (!reader.canRead(store) ||
      (store == Store.google && (package == null || package.isEmpty))) {
    throw MissingCredentials(store);
  }

  final data = await reader.loadPricing(app, product);
  final offers = store == Store.google
      ? await reader.play!.listOffers(package!, product)
      : const <GoogleOffer>[];
  final existing = readDiscounts(
    product: product,
    data: data,
    records: records(),
    offers: offers,
    nowUtc: now().toUtc(),
  );
  return (
    data: data,
    offers: offers,
    existing: existing,
    blockReason: discountBlockReason(product, existing),
  );
}

/// Una oferta con el mismo ID o un descuento activo/programado invalida
/// la creación de la oferta revisada, incluso si el ID coincide con un borrador.
bool googleDiscountOffersChanged({
  required StoreProduct product,
  required ProductPricingData data,
  required List<GoogleOffer> offers,
  required String? plannedOfferId,
  required DateTime now,
}) {
  final existing = readDiscounts(
    product: product,
    data: data,
    records: const [],
    offers: offers,
    nowUtc: now.toUtc(),
  );
  return offers.any((offer) => offer.offerId == plannedOfferId) ||
      hasBlockingDiscount(existing);
}
