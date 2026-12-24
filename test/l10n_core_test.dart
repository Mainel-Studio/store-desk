import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import 'support/open_section.dart';

/// A store error the core wrote, so it translates too.
final _coded =
    ApiException.coded(0, const CoreText(CoreCode.appleScheduleChanged));

/// One message per code, with arguments like the real ones. The switch is
/// exhaustive: a new code fails to compile here until it gets a sample.
CoreText _sample(CoreCode code) => CoreText(
    code,
    switch (code) {
      CoreCode.raw => ['texto ajeno'],
      CoreCode.httpError => [502],
      CoreCode.appleScheduleCheckFailed => [_coded],
      CoreCode.baseTerritoryMissingPrice ||
      CoreCode.baseTerritoryNoPrice ||
      CoreCode.discountBaseNoPrice ||
      CoreCode.discountNoApplePoint ||
      CoreCode.discountBaseNoNormal =>
        ['USA'],
      CoreCode.googleLegacyApiFailed => [
          ApiException(403, 'new API off'),
          ApiException.coded(404, const CoreText(CoreCode.httpError, [404])),
        ],
      CoreCode.googleOffersUnexpected || CoreCode.googleOffersMissingField => [
          'offers'
        ],
      CoreCode.keychainSaveFailed => ['security: -25300'],
      CoreCode.googleBundleMissing => ['/Users/x/app-release.aab'],
      CoreCode.googleBundleChanged || CoreCode.googleBundleUnreadable => [
          'app-release.aab'
        ],
      CoreCode.missingCredentials || CoreCode.missingStoreKey => [Store.google],
      CoreCode.storeUnavailable => [Store.apple, 503],
      CoreCode.planKeptDated => [
          ['ESP', 'FRA']
        ],
      CoreCode.duplicateScheduleStart => ['ESP', null],
      CoreCode.progressSending => [3, Store.apple],
      CoreCode.progressSentOne => ['ES', 'España'],
      CoreCode.progressSentMany => [4],
      CoreCode.progressFailedOne => ['ES', 'España', _coded],
      CoreCode.progressFailedMany => [4, _coded],
      CoreCode.progressDone => [2, 1],
      CoreCode.progressError ||
      CoreCode.storeError ||
      CoreCode.offerCreatedNotActivated ||
      CoreCode.appleUnknownOutcome ||
      CoreCode.offerMaybeDeactivated ||
      CoreCode.offerMaybeCreated ||
      CoreCode.offerCreatedMaybeActivated ||
      CoreCode.discountRecordSaveFailed ||
      CoreCode.discountRecordDeleteFailed =>
        [_coded],
      CoreCode.discountChangedOutside => [
          ['ESP', 'JPN']
        ],
      CoreCode.appleNoBaseTerritory ||
      CoreCode.googleAutoReview ||
      CoreCode.googleDailySaveQuota ||
      CoreCode.googleDailyQueryQuota ||
      CoreCode.appleScheduleChanged ||
      CoreCode.googleRepeatedAppsPage ||
      CoreCode.googleOffersRepeatedToken ||
      CoreCode.notMicrosoftCredentials ||
      CoreCode.viewOnly ||
      CoreCode.notServiceAccount ||
      CoreCode.adMobRelink ||
      CoreCode.planNotSent ||
      CoreCode.noApplePricePoint ||
      CoreCode.datedPrice ||
      CoreCode.noGoogleRegion ||
      CoreCode.appIsFree ||
      CoreCode.appHasNoPrice ||
      CoreCode.missingAndroidPackage ||
      CoreCode.missingAscKey ||
      CoreCode.missingPlayAccount ||
      CoreCode.discountConsoleCreated ||
      CoreCode.discountScheduledChange ||
      CoreCode.discountStale ||
      CoreCode.discountEnded ||
      CoreCode.pricePeriodEnded ||
      CoreCode.offerEnded ||
      CoreCode.discountAppUnsupported ||
      CoreCode.discountSubscriptionUnsupported ||
      CoreCode.discountLegacyUnsupported ||
      CoreCode.discountAppleNotApproved ||
      CoreCode.discountAlreadyRunning ||
      CoreCode.discountNoCountries ||
      CoreCode.missingGooglePackage ||
      CoreCode.noGooglePurchaseOption ||
      CoreCode.missingGoogleOffer ||
      CoreCode.discountBadDates ||
      CoreCode.discountEndBeforeStart ||
      CoreCode.discountAlreadyDated ||
      CoreCode.discountGone =>
        const [],
    });

/// What the CLI and MCP printed for each [_sample] before the core had codes
/// (cross-checked fragment by fragment against the core at 3b700e3). A change
/// here changes CLI/MCP output: CA-1 and CA-5.
const _cliSpanish = <CoreCode, String>{
  CoreCode.raw: 'texto ajeno',
  CoreCode.httpError: 'Error HTTP 502',
  CoreCode.googleAutoReview:
      'Google Play envía esta app a revisión automáticamente y no deja guardar '
          'los cambios sin enviarlos. No se ha aplicado nada. Revisa Play Console › '
          'Resumen de publicación.',
  CoreCode.googleDailySaveQuota:
      'Google Play ha llegado al límite diario de cambios guardados de esta '
          'app. No se ha aplicado nada. Se renueva a medianoche de California '
          '(hacia las 9:00 en España).',
  CoreCode.googleDailyQueryQuota:
      'Store Desk ha gastado las consultas diarias a Google Play. Se renuevan '
          'a medianoche de California (hacia las 9:00 en España).',
  CoreCode.appleNoBaseTerritory:
      'Apple no devolvió el territorio base del producto.',
  CoreCode.appleScheduleCheckFailed:
      'No se pudo comprobar el calendario de Apple. No se envió el cambio. El calendario de Apple cambió. Recarga el producto y revisa los precios.',
  CoreCode.appleScheduleChanged:
      'El calendario de Apple cambió. Recarga el producto y revisa los precios.',
  CoreCode.baseTerritoryMissingPrice:
      'Falta el precio del territorio base (USA).',
  CoreCode.googleRepeatedAppsPage:
      'Google Play repitió una página al listar apps.',
  CoreCode.googleLegacyApiFailed:
      'new API off · API antiguo inappproducts: Error HTTP 404',
  CoreCode.googleOffersUnexpected:
      'Respuesta inesperada de Google Play al leer ofertas: offers',
  CoreCode.googleOffersMissingField:
      'Respuesta inesperada de Google Play al leer ofertas: falta offers',
  CoreCode.googleOffersRepeatedToken:
      'Respuesta inesperada de Google Play al leer ofertas: nextPageToken repetido',
  CoreCode.notServiceAccount:
      'El JSON no es de una cuenta de servicio (falta client_email o private_key).',
  CoreCode.adMobRelink: 'AdMob ya no acepta el enlace. Vuelve a enlazar AdMob.',
  CoreCode.keychainSaveFailed:
      'No se pudo guardar en el llavero: security: -25300',
  CoreCode.missingCredentials: 'Faltan credenciales para Google Play.',
  CoreCode.storeUnavailable: 'No se pudo consultar App Store (HTTP 503).',
  CoreCode.planKeptDated:
      'Se conservan los precios con fecha de 2 territorios: ESP, FRA',
  CoreCode.planNotSent: 'No se enviarán:',
  CoreCode.noApplePricePoint: 'Sin punto de precio de Apple',
  CoreCode.datedPrice:
      'Tiene un cambio de precio con fecha (temporal o programado)',
  CoreCode.noGoogleRegion: 'La región no está configurada en este producto',
  CoreCode.duplicateScheduleStart:
      'El calendario tendría dos precios de ESP con el mismo inicio (ya vigente).',
  CoreCode.appIsFree:
      'La app es gratuita: su precio no se edita desde Store Desk.',
  CoreCode.appHasNoPrice:
      'La app no tiene precio en App Store: no se edita desde Store Desk.',
  CoreCode.baseTerritoryNoPrice:
      'El territorio base (USA) no tiene precio. Selecciónalo también.',
  CoreCode.missingAndroidPackage: 'Falta el package de Android.',
  CoreCode.missingAscKey: 'Falta la clave de App Store Connect.',
  CoreCode.missingPlayAccount: 'Falta la cuenta de servicio de Google Play.',
  CoreCode.progressSending: 'Enviando 3 peticiones a App Store…',
  CoreCode.progressSentOne: '✓ España',
  CoreCode.progressSentMany: '✓ 4 precios',
  CoreCode.progressFailedOne:
      '✗ España: El calendario de Apple cambió. Recarga el producto y revisa los precios.',
  CoreCode.progressFailedMany:
      '✗ 4 precios: El calendario de Apple cambió. Recarga el producto y revisa los precios.',
  CoreCode.progressDone: 'Hecho: 2 precios cambiados, 1 sin cambiar.',
  CoreCode.progressError:
      'Error: El calendario de Apple cambió. Recarga el producto y revisa los precios.',
  CoreCode.discountConsoleCreated:
      'Creado fuera de Store Desk: retíralo desde App Store Connect.',
  CoreCode.discountScheduledChange:
      'Cambio de precio programado fuera de Store Desk: Apple no admite un descuento mientras exista.',
  CoreCode.discountStale:
      'Ya no está en App Store Connect: se creó con Store Desk y se cambió o retiró fuera.',
  CoreCode.discountEnded: 'Este descuento ya ha terminado.',
  CoreCode.pricePeriodEnded:
      'Periodo de precio terminado. Apple no indica si fue un descuento.',
  CoreCode.offerEnded: 'Esta oferta ya ha terminado.',
  CoreCode.discountAppUnsupported:
      'El precio de la app no admite descuentos en esta versión.',
  CoreCode.discountSubscriptionUnsupported:
      'Las suscripciones no admiten descuentos en esta versión.',
  CoreCode.discountLegacyUnsupported:
      'Producto de la API antigua de Google: sin soporte de descuentos.',
  CoreCode.discountAppleNotApproved:
      'El IAP de Apple no está aprobado: los cambios de precio con fecha lo exigen.',
  CoreCode.discountAlreadyRunning:
      'Ya hay un descuento programado o activo: retíralo o espera a que termine.',
  CoreCode.discountNoCountries: 'No hay países a los que aplicar el descuento.',
  CoreCode.missingGooglePackage: 'Falta el paquete de Google Play.',
  CoreCode.noGooglePurchaseOption:
      'El producto no tiene opción de compra de Google.',
  CoreCode.missingGoogleOffer: 'Falta la oferta de Google.',
  CoreCode.discountBaseNoPrice:
      'El territorio base (USA) no tendría precio en el calendario.',
  CoreCode.discountBadDates: 'Las fechas deben ser AAAA-MM-DD.',
  CoreCode.discountEndBeforeStart:
      'El descuento debe acabar después de empezar.',
  CoreCode.discountAlreadyDated:
      'El producto ya tiene un precio con fecha; retíralo antes de crear otro descuento.',
  CoreCode.discountNoApplePoint: 'USA: sin punto de precio de Apple.',
  CoreCode.discountBaseNoNormal:
      'El territorio base (USA) no tiene precio normal: al acabar el descuento se quedaría sin precio.',
  CoreCode.discountGone:
      'Este descuento ya no está en App Store Connect tal como lo creó Store Desk.',
  CoreCode.discountChangedOutside:
      'No se puede retirar: estos territorios cambiaron fuera de Store Desk: ESP, JPN. Retíralo desde App Store Connect.',
  CoreCode.storeError:
      'El calendario de Apple cambió. Recarga el producto y revisa los precios.',
  CoreCode.offerCreatedNotActivated:
      'La oferta se creó pero no se activó: El calendario de Apple cambió. Recarga el producto y revisa los precios.',
  CoreCode.appleUnknownOutcome:
      'El calendario de Apple cambió. Recarga el producto y revisa los precios. No se sabe si App Store Connect aplicó el cambio: revisa los precios del producto.',
  CoreCode.offerMaybeDeactivated:
      'El calendario de Apple cambió. Recarga el producto y revisa los precios. Puede que la oferta se haya desactivado igualmente: revisa las ofertas del producto.',
  CoreCode.offerMaybeCreated:
      'El calendario de Apple cambió. Recarga el producto y revisa los precios. Puede que la oferta se haya creado igualmente: revisa las ofertas del producto.',
  CoreCode.offerCreatedMaybeActivated:
      'La oferta se creó; no se sabe si se activó: El calendario de Apple cambió. Recarga el producto y revisa los precios. Revisa las ofertas del producto.',
  CoreCode.missingStoreKey: 'Falta la clave de Google Play.',
  CoreCode.discountRecordSaveFailed:
      'El descuento se aplicó en App Store pero no se pudo guardar el registro local: El calendario de Apple cambió. Recarga el producto y revisa los precios.. Store Desk no podrá retirarlo; retíralo desde App Store Connect.',
  CoreCode.discountRecordDeleteFailed:
      'Se retiró en App Store pero no se pudo borrar el registro local: El calendario de Apple cambió. Recarga el producto y revisa los precios..',
  CoreCode.viewOnly:
      'El modo consulta está activado: no se envía nada a las tiendas.',
  CoreCode.notMicrosoftCredentials:
      "Faltan datos de la credencial de Microsoft (ID de inquilino, ID de cliente o clave secreta).",
  CoreCode.googleBundleMissing:
      'No se puede leer el .aab: /Users/x/app-release.aab. Vuelve a elegirlo.',
  CoreCode.googleBundleChanged:
      'El .aab app-release.aab ha cambiado desde que lo elegiste. No se ha subido. Vuelve a elegirlo.',
  CoreCode.googleBundleUnreadable:
      'app-release.aab no es un Android App Bundle (.aab) que Store Desk sepa leer.',
};

/// Spanish accents and punctuation that must not reach the English UI.
final _spanishLetters = RegExp(r'[áéíóúñ¿¡]', caseSensitive: false);

/// Lower-case words (letters only) of a text.
Set<String> _words(String text) => {
      for (final m
          in RegExp(r'[a-záéíóúñü]+', caseSensitive: false).allMatches(text))
        m[0]!.toLowerCase()
    };

/// Words both languages use in the core messages: brands, placeholders, ICU
/// syntax and true cognates. Fixed on purpose: computing it from the English
/// file would let Spanish leaked into that file whitelist itself.
const _sharedWords = {
  'aab',
  'bundle',
  'admob',
  'a',
  'android',
  'api',
  'app',
  'apple',
  'apps',
  'base',
  'client',
  'connect',
  'count',
  'country',
  'dd',
  'desk',
  'email',
  'error',
  'failed',
  'field',
  'google',
  'http',
  'inappproducts',
  'json',
  'key',
  'legacyerror',
  'list',
  'local',
  'microsoft',
  'id',
  'mm',
  'nextpagetoken',
  'no',
  'ok',
  'other',
  'package',
  'play',
  'plural',
  'private',
  'start',
  'status',
  'store',
  'territory',
};

/// Every word of the Spanish `core*` texts that English does not share.
Set<String> _spanishOnlyWords() {
  final es = jsonDecode(File('lib/l10n/app_es.arb').readAsStringSync())
      as Map<String, dynamic>;
  return {
    for (final e in es.entries)
      if (e.key.startsWith('core')) ..._words(e.value as String)
  }.difference(_sharedWords);
}

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  final LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {}
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

void main() {
  final es = lookupAppLocalizations(const Locale('es'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('the core keeps the Spanish text the CLI and MCP printed', () {
    expect(_cliSpanish.keys.toSet(), CoreCode.values.toSet());
    for (final code in CoreCode.values) {
      expect(_sample(code).es, _cliSpanish[code], reason: code.name);
    }
  });

  test('Spanish UI shows exactly what the CLI and MCP print', () {
    for (final code in CoreCode.values) {
      expect(coreText(es, _sample(code)), _cliSpanish[code], reason: code.name);
    }
  });

  test('every core message has English text with no Spanish in it', () {
    final spanishOnly = _spanishOnlyWords();
    // The guard is only as good as its vocabulary.
    expect(spanishOnly,
        containsAll(['configurada', 'este', 'producto', 'precio', 'oferta']));
    for (final code in CoreCode.values) {
      if (code == CoreCode.raw) continue;
      final t = _sample(code);
      final text = coreText(en, t);
      expect(text, isNot(t.es), reason: code.name);
      expect(_spanishLetters.hasMatch(text), isFalse,
          reason: '${code.name}: $text');
      expect(_words(text).intersection(spanishOnly), isEmpty,
          reason: '${code.name}: $text');
    }
  });

  test('English messages carry their arguments', () {
    String e(CoreCode c, List<Object?> a) => coreText(en, CoreText(c, a));
    expect(e(CoreCode.missingCredentials, [Store.google]),
        'Missing credentials for Google Play.');
    expect(e(CoreCode.storeUnavailable, [Store.apple, null]),
        'Could not query App Store.');
    expect(e(CoreCode.storeUnavailable, [Store.apple, 503]),
        'Could not query App Store (HTTP 503).');
    expect(e(CoreCode.progressSending, [1, Store.apple]),
        'Sending 1 request to App Store…');
    expect(e(CoreCode.progressSentOne, ['ES', 'España']), '✓ Spain');
    expect(e(CoreCode.progressDone, [1, 0]), 'Done: 1 price changed.');
    expect(e(CoreCode.progressDone, [3, 2]),
        'Done: 3 prices changed, 2 unchanged.');
    expect(e(CoreCode.duplicateScheduleStart, ['ESP', null]),
        'The schedule would have two prices for ESP with the same start (already in effect).');
    expect(
        e(CoreCode.discountChangedOutside, [
          ['ESP', 'JPN']
        ]),
        'Cannot remove: these regions changed outside Store Desk: ESP, JPN. Remove it from App Store Connect.');
  });

  test('a store message stays as the store sent it', () {
    expect(errorText(en, ApiException(422, 'precio inválido')),
        '(422) precio inválido');
    expect(
        errorText(en,
            ApiException.coded(500, const CoreText(CoreCode.httpError, [500]))),
        '(500) HTTP error 500');
    expect(
        errorText(en, CoreStateError(const CoreText(CoreCode.missingAscKey))),
        'The App Store Connect key is missing.');
    expect(
        errorText(
            en,
            KeychainException.coded(
                const CoreText(CoreCode.keychainSaveFailed, ['denied']))),
        'Could not save to the keychain: denied');
    expect(errorText(en, StateError('disco lleno')), 'Bad state: disco lleno');
  });

  test('the CLI and MCP keep the Spanish text', () {
    expect(missingCredentials(Store.apple).message,
        'Faltan credenciales para App Store.');
    expect(storeIssue(Store.google, ApiException(503, 'x')).message,
        'No se pudo consultar Google Play (HTTP 503).');
    expect(storeIssue(Store.google, StateError('x')).toJson(), {
      'code': 'store_unavailable',
      'message': 'No se pudo consultar Google Play.',
      'store': 'google',
    });
  });

  testWidgets('pricing screen shows core messages in English', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const app = LinkedApp(
        id: 'a1', name: 'Demo App', appleAppId: '111', googlePackage: 'p');
    const product = StoreProduct(
        store: Store.apple,
        kind: ProductKind.iap,
        id: 'iap1',
        productId: 'coins',
        name: 'Coins',
        state: 'APPROVED');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(_MemoryStore(LocalData(
            apps: const [app],
            lastAppId: app.id,
            lastProductKey: product.key,
            language: AppLanguage.en))),
        credentialsProvider.overrideWith(_NoCredentials.new),
        productsProvider.overrideWith((ref) async => ProductsResult(
              const [product],
              googleIssues: <QueryIssue>[
                storeIssue(Store.google, ApiException(503, 'x'))
              ],
            )),
      ],
      child: const StoreDeskApp(),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await openSection(tester, 'Pricing');

    expect(find.text('Google Play: Could not query Google Play (HTTP 503).'),
        findsOneWidget);
    expect(find.textContaining('Missing credentials for App Store.'),
        findsOneWidget);
    expect(find.textContaining('No se pudo'), findsNothing);
    expect(find.textContaining('Faltan'), findsNothing);
  });
}
