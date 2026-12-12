import '../../core/core_text.dart';
import '../../core/local_data.dart';
import '../../core/models.dart';
import '../../data/google/play_client.dart';
import '../../domain/pricing_service.dart';
import '../../ports/price_writing.dart';

const _noGoogleRegion = CoreText(CoreCode.noGoogleRegion);

/// El plan de precios de Google Play: traduce las filas elegidas a la
/// petición de la API, sin enviar nada.
class GooglePricePlanner implements PricePlanner {
  const GooglePricePlanner();

  @override
  Store get store => Store.google;

  @override
  WritePlan plan({
    required StoreProduct product,
    required ProductPricingData data,
    required List<PriceRow> selected,
    required LinkedApp app,
    required LocalData local,
  }) {
    // Google Play
    final pkg = app.googlePackage;
    if (pkg == null || data.googleRaw == null) {
      throw CoreStateError(const CoreText(CoreCode.missingAndroidPackage));
    }
    final prices = {
      for (final r in selected)
        if (r.proposed != null) r.iso2: r.proposed!.amount
    };
    final built = PlayClient.pricesRequest(
      pkg: pkg,
      p: product,
      raw: data.googleRaw!,
      prices: prices,
      regionsVersion: data.googleRegionsVersion ?? local.googleRegionsVersion,
    );
    final applied = built.applied.toSet();
    return WritePlan(
      Store.google,
      [
        if (built.request != null)
          PlannedWrite(built.request!,
              selected.where((r) => applied.contains(r.iso2)).toList())
      ],
      [
        for (final r in selected)
          if (!applied.contains(r.iso2)) (r, _noGoogleRegion)
      ],
    );
  }
}
