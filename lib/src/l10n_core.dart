import 'package:store_desk_core/store_desk_core.dart';

import '../l10n/app_localizations.dart';
import 'l10n_places.dart';

/// A message from `store_desk_core` in the UI language. The core keeps the
/// Spanish text for the CLI and MCP; the app translates the code instead.
String coreText(AppLocalizations l, CoreText t) {
  final a = t.args;
  String err(int i) => errorText(l, a[i]!);
  String store(int i) => (a[i] as Store).label;
  String list(int i) => (a[i] as List).join(', ');
  String country(int i) => countryNameIn(_language(l), a[i] as String);
  int n(int i) => a[i] as int;
  String s(int i) => '${a[i]}';
  return switch (t.code) {
    CoreCode.raw => s(0),
    CoreCode.httpError => l.coreHttpError(n(0)),
    CoreCode.googleAutoReview => l.coreGoogleAutoReview,
    CoreCode.googleDailySaveQuota => l.coreGoogleDailySaveQuota,
    CoreCode.googleDailyQueryQuota => l.coreGoogleDailyQueryQuota,
    CoreCode.appleNoBaseTerritory => l.coreAppleNoBaseTerritory,
    CoreCode.appleScheduleCheckFailed => l.coreAppleScheduleCheckFailed(err(0)),
    CoreCode.appleScheduleChanged => l.coreAppleScheduleChanged,
    CoreCode.baseTerritoryMissingPrice => l.coreBaseTerritoryMissingPrice(s(0)),
    CoreCode.googleRepeatedAppsPage => l.coreGoogleRepeatedAppsPage,
    CoreCode.googleLegacyApiFailed => l.coreGoogleLegacyApiFailed(
        apiMessage(l, a[0] as ApiException),
        apiMessage(l, a[1] as ApiException)),
    CoreCode.googleOffersUnexpected => l.coreGoogleOffersUnexpected(s(0)),
    CoreCode.googleOffersMissingField => l.coreGoogleOffersMissingField(s(0)),
    CoreCode.googleOffersRepeatedToken => l.coreGoogleOffersRepeatedToken,
    CoreCode.notServiceAccount => l.coreNotServiceAccount,
    CoreCode.adMobRelink => l.coreAdMobRelink,
    CoreCode.keychainSaveFailed => l.coreKeychainSaveFailed(s(0)),
    CoreCode.missingCredentials => l.coreMissingCredentials(store(0)),
    CoreCode.storeUnavailable => a[1] == null
        ? l.coreStoreUnavailable(store(0))
        : l.coreStoreUnavailableHttp(store(0), n(1)),
    CoreCode.planKeptDated =>
      l.corePlanKeptDated((a[0] as List).length, list(0)),
    CoreCode.planNotSent => l.corePlanNotSent,
    CoreCode.noApplePricePoint => l.coreNoApplePricePoint,
    CoreCode.datedPrice => l.coreDatedPrice,
    CoreCode.noGoogleRegion => l.coreNoGoogleRegion,
    CoreCode.duplicateScheduleStart => l.coreDuplicateScheduleStart(
        s(0), a[1] == null ? l.coreAlreadyInEffect : s(1)),
    CoreCode.appIsFree => l.coreAppIsFree,
    CoreCode.appHasNoPrice => l.coreAppHasNoPrice,
    CoreCode.baseTerritoryNoPrice => l.coreBaseTerritoryNoPrice(s(0)),
    CoreCode.missingAndroidPackage => l.coreMissingAndroidPackage,
    CoreCode.missingAscKey => l.coreMissingAscKey,
    CoreCode.missingPlayAccount => l.coreMissingPlayAccount,
    CoreCode.progressSending => l.coreProgressSending(n(0), store(1)),
    CoreCode.progressSentOne => l.coreProgressSentOne(country(0)),
    CoreCode.progressSentMany => l.coreProgressSentMany(n(0)),
    CoreCode.progressFailedOne => l.coreProgressFailedOne(country(0), err(2)),
    CoreCode.progressFailedMany => l.coreProgressFailedMany(n(0), err(1)),
    CoreCode.progressDone => n(1) > 0
        ? l.coreProgressDoneWithFailures(n(0), n(1))
        : l.coreProgressDone(n(0)),
    CoreCode.progressError => l.coreProgressError(err(0)),
    CoreCode.discountConsoleCreated => l.coreDiscountConsoleCreated,
    CoreCode.discountScheduledChange => l.coreDiscountScheduledChange,
    CoreCode.discountStale => l.coreDiscountStale,
    CoreCode.discountEnded => l.coreDiscountEnded,
    CoreCode.pricePeriodEnded => l.corePricePeriodEnded,
    CoreCode.offerEnded => l.coreOfferEnded,
    CoreCode.discountAppUnsupported => l.coreDiscountAppUnsupported,
    CoreCode.discountSubscriptionUnsupported =>
      l.coreDiscountSubscriptionUnsupported,
    CoreCode.discountLegacyUnsupported => l.coreDiscountLegacyUnsupported,
    CoreCode.discountAppleNotApproved => l.appleIapNotApproved,
    CoreCode.discountAlreadyRunning => l.discountAlreadyRunning,
    CoreCode.discountNoCountries => l.coreDiscountNoCountries,
    CoreCode.missingGooglePackage => l.coreMissingGooglePackage,
    CoreCode.noGooglePurchaseOption => l.coreNoGooglePurchaseOption,
    CoreCode.missingGoogleOffer => l.coreMissingGoogleOffer,
    CoreCode.discountBaseNoPrice => l.coreDiscountBaseNoPrice(s(0)),
    CoreCode.discountBadDates => l.coreDiscountBadDates,
    CoreCode.discountEndBeforeStart => l.coreDiscountEndBeforeStart,
    CoreCode.discountAlreadyDated => l.coreDiscountAlreadyDated,
    CoreCode.discountNoApplePoint => l.coreDiscountNoApplePoint(s(0)),
    CoreCode.discountBaseNoNormal => l.coreDiscountBaseNoNormal(s(0)),
    CoreCode.discountGone => l.coreDiscountGone,
    CoreCode.discountChangedOutside => l.coreDiscountChangedOutside(list(0)),
    CoreCode.storeError => err(0),
    CoreCode.offerCreatedNotActivated => l.coreOfferCreatedNotActivated(err(0)),
    CoreCode.appleUnknownOutcome => l.coreAppleUnknownOutcome(err(0)),
    CoreCode.offerMaybeDeactivated => l.coreOfferMaybeDeactivated(err(0)),
    CoreCode.offerMaybeCreated => l.coreOfferMaybeCreated(err(0)),
    CoreCode.offerCreatedMaybeActivated =>
      l.coreOfferCreatedMaybeActivated(err(0)),
    CoreCode.missingStoreKey => l.coreMissingStoreKey(store(0)),
    CoreCode.discountRecordSaveFailed =>
      l.coreDiscountRecordSaveFailed(Store.apple.label, err(0)),
    CoreCode.discountRecordDeleteFailed =>
      l.coreDiscountRecordDeleteFailed(Store.apple.label, err(0)),
    CoreCode.notMicrosoftCredentials => l.coreNotMicrosoftCredentials,
    CoreCode.viewOnly => l.coreViewOnly,
    CoreCode.googleBundleMissing => l.coreGoogleBundleMissing(s(0)),
    CoreCode.googleBundleChanged => l.coreGoogleBundleChanged(s(0)),
    CoreCode.googleBundleUnreadable => l.coreGoogleBundleUnreadable(s(0)),
  };
}

/// [coreText] for an optional message.
String? coreTextOrNull(AppLocalizations l, CoreText? t) =>
    t == null ? null : coreText(l, t);

/// An error in the UI language when the core wrote its message; anything else
/// (a store's own message, a system error) stays as it came.
String errorText(AppLocalizations l, Object e) {
  if (e is CoreText) return coreText(l, e);
  if (e is ApiException) {
    final m = apiMessage(l, e);
    return e.status > 0 ? '(${e.status}) $m' : m;
  }
  if (e is CodedError) {
    final t = e.text;
    if (t != null) return coreText(l, t);
  }
  return '$e';
}

/// The message of an [ApiException], without its status.
String apiMessage(AppLocalizations l, ApiException e) =>
    e.text == null ? e.message : coreText(l, e.text!);

String _language(AppLocalizations l) => l.localeName.split('_').first;
