import 'api_exception.dart';
import 'models.dart';

/// Every user-visible message the core produces. The Flutter app maps each
/// code to its own translated string; the CLI and MCP use [CoreText.es].
enum CoreCode {
  /// Text from outside the core (an error message, a store body): as is.
  raw,

  // Store errors.
  httpError,
  googleAutoReview,
  googleDailySaveQuota,
  googleDailyQueryQuota,
  appleNoBaseTerritory,
  appleScheduleCheckFailed,
  appleScheduleChanged,
  baseTerritoryMissingPrice,
  googleRepeatedAppsPage,
  googleLegacyApiFailed,
  googleOffersUnexpected,
  googleOffersMissingField,
  googleOffersRepeatedToken,
  notServiceAccount,
  adMobRelink,
  keychainSaveFailed,
  googleBundleMissing,
  googleBundleChanged,
  googleBundleUnreadable,

  // Product list issues.
  missingCredentials,
  storeUnavailable,

  // Price plan.
  planKeptDated,
  planNotSent,
  noApplePricePoint,
  datedPrice,
  noGoogleRegion,
  duplicateScheduleStart,
  appIsFree,
  appHasNoPrice,
  baseTerritoryNoPrice,
  missingAndroidPackage,
  missingAscKey,
  missingPlayAccount,

  // Apply progress.
  progressSending,
  progressSentOne,
  progressSentMany,
  progressFailedOne,
  progressFailedMany,
  progressDone,
  progressError,

  // Discounts.
  discountConsoleCreated,
  discountScheduledChange,
  discountStale,
  discountEnded,
  pricePeriodEnded,
  offerEnded,
  discountAppUnsupported,
  discountSubscriptionUnsupported,
  discountLegacyUnsupported,
  discountAppleNotApproved,
  discountAlreadyRunning,
  discountNoCountries,
  missingGooglePackage,
  noGooglePurchaseOption,
  missingGoogleOffer,
  discountBaseNoPrice,
  discountBadDates,
  discountEndBeforeStart,
  discountAlreadyDated,
  discountNoApplePoint,
  discountBaseNoNormal,
  discountGone,
  discountChangedOutside,

  // Sending discounts.
  storeError,
  offerCreatedNotActivated,
  appleUnknownOutcome,
  offerMaybeDeactivated,
  offerMaybeCreated,
  offerCreatedMaybeActivated,
  missingStoreKey,
  discountRecordSaveFailed,
  discountRecordDeleteFailed,
  notMicrosoftCredentials,

  // Modo consulta.
  viewOnly,
}

/// A user-visible message: a [code] and its [args]. [es] is the Spanish text
/// the core always produced; the app translates the code instead.
///
/// Args by code (in order):
/// - errors (`Object`) render with `'$e'` in Spanish;
/// - [Store] values render with their label;
/// - lists of ISO codes are joined with `, `.
class CoreText {
  final CoreCode code;
  final List<Object?> args;
  const CoreText(this.code, [this.args = const []]);

  /// Text from outside the core, shown as is in every language.
  CoreText.raw(String text) : this(CoreCode.raw, [text]);

  Object? operator [](int i) => args[i];

  String get es => _spanish(this);

  @override
  String toString() => es;

  @override
  bool operator ==(Object other) =>
      other is CoreText &&
      other.code == code &&
      other.args.length == args.length &&
      Iterable<int>.generate(args.length).every((i) => other[i] == this[i]);

  @override
  int get hashCode => Object.hash(code, Object.hashAll(args));
}

/// An error whose message the app can translate.
abstract interface class CodedError {
  CoreText? get text;
}

/// A [StateError] with a translatable message. Its `message` stays the
/// Spanish text, so the CLI, MCP and `on StateError` handlers see no change.
class CoreStateError extends StateError implements CodedError {
  @override
  final CoreText text;
  CoreStateError(this.text) : super(text.es);
}

/// A [FormatException] with a translatable message.
class CoreFormatException extends FormatException implements CodedError {
  @override
  final CoreText text;
  CoreFormatException(this.text) : super(text.es);
}

String _plural(int n, String one, String many) => n == 1 ? one : many;

String _spanish(CoreText t) {
  final a = t.args;
  String s(int i) => '${a[i]}';
  String store(int i) => (a[i] as Store).label;
  String list(int i) => (a[i] as List).join(', ');
  return switch (t.code) {
    CoreCode.raw => s(0),
    CoreCode.httpError => 'Error HTTP ${s(0)}',
    CoreCode.googleAutoReview =>
      'Google Play envía esta app a revisión automáticamente y no deja guardar '
          'los cambios sin enviarlos. No se ha aplicado nada. Revisa Play Console › '
          'Resumen de publicación.',
    CoreCode.googleDailySaveQuota =>
      'Google Play ha llegado al límite diario de cambios guardados de esta '
          'app. No se ha aplicado nada. Se renueva a medianoche de California '
          '(hacia las 9:00 en España).',
    CoreCode.googleDailyQueryQuota =>
      'Store Desk ha gastado las consultas diarias a Google Play. Se renuevan '
          'a medianoche de California (hacia las 9:00 en España).',
    CoreCode.appleNoBaseTerritory =>
      'Apple no devolvió el territorio base del producto.',
    CoreCode.appleScheduleCheckFailed =>
      'No se pudo comprobar el calendario de Apple. No se envió el cambio. ${s(0)}',
    CoreCode.appleScheduleChanged =>
      'El calendario de Apple cambió. Recarga el producto y revisa los precios.',
    CoreCode.baseTerritoryMissingPrice =>
      'Falta el precio del territorio base (${s(0)}).',
    CoreCode.googleRepeatedAppsPage =>
      'Google Play repitió una página al listar apps.',
    CoreCode.googleLegacyApiFailed =>
      '${(a[0] as ApiException).message} · API antiguo inappproducts: '
          '${(a[1] as ApiException).message}',
    CoreCode.googleOffersUnexpected =>
      'Respuesta inesperada de Google Play al leer ofertas: ${s(0)}',
    CoreCode.googleOffersMissingField =>
      'Respuesta inesperada de Google Play al leer ofertas: falta ${s(0)}',
    CoreCode.googleOffersRepeatedToken =>
      'Respuesta inesperada de Google Play al leer ofertas: nextPageToken repetido',
    CoreCode.notServiceAccount =>
      'El JSON no es de una cuenta de servicio (falta client_email o private_key).',
    CoreCode.adMobRelink =>
      'AdMob ya no acepta el enlace. Vuelve a enlazar AdMob.',
    CoreCode.keychainSaveFailed => 'No se pudo guardar en el llavero: ${s(0)}',
    CoreCode.missingCredentials => 'Faltan credenciales para ${store(0)}.',
    CoreCode.storeUnavailable => 'No se pudo consultar ${store(0)}'
        '${a[1] == null ? '' : ' (HTTP ${a[1]})'}.',
    CoreCode.planKeptDated =>
      'Se conservan los precios con fecha de ${(a[0] as List).length} '
          '${_plural((a[0] as List).length, 'territorio', 'territorios')}: ${list(0)}',
    CoreCode.planNotSent => 'No se enviarán:',
    CoreCode.noApplePricePoint => 'Sin punto de precio de Apple',
    CoreCode.datedPrice =>
      'Tiene un cambio de precio con fecha (temporal o programado)',
    CoreCode.noGoogleRegion => 'La región no está configurada en este producto',
    CoreCode.duplicateScheduleStart =>
      'El calendario tendría dos precios de ${s(0)} con el mismo inicio '
          '(${a[1] ?? 'ya vigente'}).',
    CoreCode.appIsFree =>
      'La app es gratuita: su precio no se edita desde Store Desk.',
    CoreCode.appHasNoPrice =>
      'La app no tiene precio en App Store: no se edita desde Store Desk.',
    CoreCode.baseTerritoryNoPrice =>
      'El territorio base (${s(0)}) no tiene precio. Selecciónalo también.',
    CoreCode.missingAndroidPackage => 'Falta el package de Android.',
    CoreCode.missingAscKey => 'Falta la clave de App Store Connect.',
    CoreCode.missingPlayAccount =>
      'Falta la cuenta de servicio de Google Play.',
    CoreCode.progressSending => 'Enviando ${s(0)} '
        '${_plural(a[0] as int, 'petición', 'peticiones')} a ${store(1)}…',
    CoreCode.progressSentOne => '✓ ${s(1)}',
    CoreCode.progressSentMany => '✓ ${s(0)} precios',
    CoreCode.progressFailedOne => '✗ ${s(1)}: ${s(2)}',
    CoreCode.progressFailedMany => '✗ ${s(0)} precios: ${s(1)}',
    CoreCode.progressDone => 'Hecho: ${s(0)} precios cambiados'
        '${(a[1] as int) > 0 ? ', ${s(1)} sin cambiar' : ''}.',
    CoreCode.progressError => 'Error: ${s(0)}',
    CoreCode.discountConsoleCreated =>
      'Creado fuera de Store Desk: retíralo desde App Store Connect.',
    CoreCode.discountScheduledChange =>
      'Cambio de precio programado fuera de Store Desk: Apple no admite un descuento mientras exista.',
    CoreCode.discountStale =>
      'Ya no está en App Store Connect: se creó con Store Desk y se cambió o retiró fuera.',
    CoreCode.discountEnded => 'Este descuento ya ha terminado.',
    CoreCode.pricePeriodEnded =>
      'Periodo de precio terminado. Apple no indica si fue un descuento.',
    CoreCode.offerEnded => 'Esta oferta ya ha terminado.',
    CoreCode.discountAppUnsupported =>
      'El precio de la app no admite descuentos en esta versión.',
    CoreCode.discountSubscriptionUnsupported =>
      'Las suscripciones no admiten descuentos en esta versión.',
    CoreCode.discountLegacyUnsupported =>
      'Producto de la API antigua de Google: sin soporte de descuentos.',
    CoreCode.discountAppleNotApproved =>
      'El IAP de Apple no está aprobado: los cambios de precio con fecha lo exigen.',
    CoreCode.discountAlreadyRunning =>
      'Ya hay un descuento programado o activo: retíralo o espera a que termine.',
    CoreCode.discountNoCountries =>
      'No hay países a los que aplicar el descuento.',
    CoreCode.missingGooglePackage => 'Falta el paquete de Google Play.',
    CoreCode.noGooglePurchaseOption =>
      'El producto no tiene opción de compra de Google.',
    CoreCode.missingGoogleOffer => 'Falta la oferta de Google.',
    CoreCode.discountBaseNoPrice =>
      'El territorio base (${s(0)}) no tendría precio en el calendario.',
    CoreCode.discountBadDates => 'Las fechas deben ser AAAA-MM-DD.',
    CoreCode.discountEndBeforeStart =>
      'El descuento debe acabar después de empezar.',
    CoreCode.discountAlreadyDated =>
      'El producto ya tiene un precio con fecha; retíralo antes de crear otro descuento.',
    CoreCode.discountNoApplePoint => '${s(0)}: sin punto de precio de Apple.',
    CoreCode.discountBaseNoNormal =>
      'El territorio base (${s(0)}) no tiene precio normal: al acabar el descuento se quedaría sin precio.',
    CoreCode.discountGone =>
      'Este descuento ya no está en App Store Connect tal como lo creó Store Desk.',
    CoreCode.discountChangedOutside =>
      'No se puede retirar: estos territorios cambiaron fuera de Store Desk: '
          '${list(0)}. Retíralo desde App Store Connect.',
    CoreCode.storeError => s(0),
    CoreCode.offerCreatedNotActivated =>
      'La oferta se creó pero no se activó: ${s(0)}',
    CoreCode.appleUnknownOutcome =>
      '${s(0)} No se sabe si App Store Connect aplicó el cambio: '
          'revisa los precios del producto.',
    CoreCode.offerMaybeDeactivated =>
      '${s(0)} Puede que la oferta se haya desactivado igualmente: '
          'revisa las ofertas del producto.',
    CoreCode.offerMaybeCreated =>
      '${s(0)} Puede que la oferta se haya creado igualmente: '
          'revisa las ofertas del producto.',
    CoreCode.offerCreatedMaybeActivated =>
      'La oferta se creó; no se sabe si se activó: ${s(0)} '
          'Revisa las ofertas del producto.',
    CoreCode.missingStoreKey => 'Falta la clave de ${store(0)}.',
    CoreCode.discountRecordSaveFailed =>
      'El descuento se aplicó en ${Store.apple.label} pero '
          'no se pudo guardar el registro local: ${s(0)}. Store Desk no podrá '
          'retirarlo; retíralo desde App Store Connect.',
    CoreCode.discountRecordDeleteFailed =>
      'Se retiró en ${Store.apple.label} pero no se pudo '
          'borrar el registro local: ${s(0)}.',
    CoreCode.notMicrosoftCredentials =>
      'Faltan datos de la credencial de Microsoft (ID de inquilino, ID de cliente o clave secreta).',
    CoreCode.viewOnly =>
      'El modo consulta está activado: no se envía nada a las tiendas.',
    CoreCode.googleBundleMissing =>
      'No se puede leer el .aab: ${s(0)}. Vuelve a elegirlo.',
    CoreCode.googleBundleChanged =>
      'El .aab ${s(0)} ha cambiado desde que lo elegiste. No se ha subido. '
          'Vuelve a elegirlo.',
    CoreCode.googleBundleUnreadable =>
      '${s(0)} no es un Android App Bundle (.aab) que Store Desk sepa leer.',
  };
}
