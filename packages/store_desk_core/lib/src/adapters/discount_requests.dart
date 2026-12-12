import '../core/google_offers.dart';
import '../core/models.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';
import '../ports/discount_writing.dart';

/// Las peticiones de descuento de App Store Connect.
class AscDiscountRequests implements AppleDiscountRequests {
  const AscDiscountRequests();

  @override
  WriteRequest schedule(
          String iapId, String baseIso3, List<AppleScheduleEntry> entries) =>
      AscClient.scheduleRequest(iapId, baseIso3, entries);
}

/// Las peticiones de descuento de la API de Google Play.
class PlayDiscountRequests implements GoogleDiscountRequests {
  const PlayDiscountRequests();

  @override
  String offerId(DateTime startDayUtcDate, int percent,
          {required Iterable<String> existingIds}) =>
      PlayClient.discountOfferId(startDayUtcDate, percent,
          existingIds: existingIds);

  @override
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
  }) =>
      PlayClient.offerUpsertRequest(
        pkg: pkg,
        productId: productId,
        purchaseOptionId: purchaseOptionId,
        offerId: offerId,
        startTime: startTime,
        endTime: endTime,
        regions: regions,
        regionsVersion: regionsVersion,
        existingIds: existingIds,
      );

  @override
  WriteRequest activateOffer({
    required String pkg,
    required String productId,
    required String purchaseOptionId,
    required String offerId,
  }) =>
      PlayClient.activateRequest(
          pkg: pkg,
          productId: productId,
          purchaseOptionId: purchaseOptionId,
          offerId: offerId);

  @override
  WriteRequest deactivateOffer({
    required String pkg,
    required String productId,
    required String purchaseOptionId,
    required String offerId,
  }) =>
      PlayClient.deactivateRequest(
          pkg: pkg,
          productId: productId,
          purchaseOptionId: purchaseOptionId,
          offerId: offerId);
}

/// Las peticiones de descuento de las tiendas que hay.
const kDiscountRequests = DiscountRequests(
  apple: AscDiscountRequests(),
  google: PlayDiscountRequests(),
);
