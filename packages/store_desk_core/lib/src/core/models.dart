import 'dart:convert';

import 'pricing_engine.dart';

/// Avance de una carga larga: elementos hechos y total.
typedef ProgressCallback = void Function(int done, int total);

/// Las tiendas con las que trabaja Store Desk. El orden es el de la interfaz.
enum Store { apple, google, microsoft }

/// Tipo de producto. `app`: el precio de la propia app (solo App Store).
enum ProductKind { app, iap, subscription }

extension ProductKindLabel on ProductKind {
  /// Nombre en singular para la cabecera de un producto.
  String get label => switch (this) {
        ProductKind.app => 'App',
        ProductKind.iap => 'Producto',
        ProductKind.subscription => 'Suscripción',
      };
}

extension StoreLabel on Store {
  String get label => switch (this) {
        Store.apple => 'App Store',
        Store.google => 'Google Play',
        Store.microsoft => 'Microsoft Store',
      };
}

class AppleCredentials {
  final String issuerId;
  final String keyId;
  final String privateKeyPem;
  const AppleCredentials(this.issuerId, this.keyId, this.privateKeyPem);
}

class GoogleCredentials {
  final String clientEmail;
  final String privateKeyPem;
  final String tokenUri;
  const GoogleCredentials(this.clientEmail, this.privateKeyPem, this.tokenUri);
}

/// App tal como la devuelve App Store Connect.
class AppleApp {
  final String id;
  final String name;
  final String bundleId;
  const AppleApp(this.id, this.name, this.bundleId);
}

/// App tal como la devuelve el servicio de informes de Google Play.
class GoogleApp {
  final String packageName;

  /// Título en Play Console; vacío si la tienda no lo da.
  final String displayName;
  const GoogleApp(this.packageName, this.displayName);
}

/// Producto de una tienda: la app (precio de la app), un IAP o una suscripción.
class StoreProduct {
  final Store store;
  final ProductKind kind;

  /// Apple: id del recurso. Google: productId.
  final String id;

  /// Identificador de producto visible (SKU / productId).
  final String productId;
  final String name;
  final String state;

  /// Google: plan base (suscripciones) u opción de compra (productos únicos).
  final String? googleSubId;

  /// Google: 'onetime' (API nueva) o 'legacy' (inappproducts).
  final String? googleSource;

  /// Apple: periodo de la suscripción (ONE_MONTH, ONE_YEAR...).
  final String? period;

  /// Apple, precio de la app: id del calendario de precios (`appPriceSchedules`).
  final String? appleScheduleId;

  const StoreProduct({
    required this.store,
    required this.kind,
    required this.id,
    required this.productId,
    required this.name,
    required this.state,
    this.googleSubId,
    this.googleSource,
    this.period,
    this.appleScheduleId,
  });

  /// Estados del precio de la app (`kind == ProductKind.app`).
  static const appPaid = 'PAID';
  static const appFree = 'FREE';
  static const appNoPrice = 'NO_PRICE';

  /// Apple, IAP o precio de la app: precios en un calendario que se sustituye
  /// entero, con territorio base, precios manuales y automáticos.
  bool get usesAppleSchedule =>
      store == Store.apple &&
      (kind == ProductKind.iap || kind == ProductKind.app);

  /// Se puede editar el precio: todo salvo una app gratuita o sin precio.
  bool get editable => kind != ProductKind.app || state == appPaid;

  String get key =>
      '${store.name}:${kind.name}:$id${googleSubId == null ? '' : ':$googleSubId'}';

  String get subtitle {
    final parts = <String>[productId];
    if (googleSubId != null) parts.add(googleSubId!);
    if (period != null) parts.add(period!);
    return parts.join(' · ');
  }
}

/// Precio actual en un territorio.
class CurrentPrice {
  final double amount;
  final String currency;

  /// Apple: id del punto de precio actual.
  final String? applePointId;

  /// Apple IAP: punto del precio manual vigente (`manualPrices`), si lo hay.
  /// Es el que se conserva al reenviar el calendario. Sin él, Apple calcula
  /// el precio desde el territorio base (`automaticPrices`).
  final String? appleManualPointId;
  const CurrentPrice(this.amount, this.currency,
      {this.applePointId, this.appleManualPointId});

  bool get appleManual => appleManualPointId != null;
}

/// Una entrada del calendario de precios de un IAP de Apple (manual o
/// automática), con sus fechas `AAAA-MM-DD` (`endDate` exclusivo).
class AppleScheduleEntry {
  final String iso3;
  final String pointId;
  final String? startDate;

  /// Inicio original para interpretar el historial, incluso si ya empezó.
  final String? originalStartDate;
  final String? endDate;
  final bool manual;
  final double price;
  const AppleScheduleEntry({
    required this.iso3,
    required this.pointId,
    this.startDate,
    this.originalStartDate,
    this.endDate,
    required this.manual,
    required this.price,
  });

  bool get dated => startDate != null || endDate != null;
}

/// Punto de precio de Apple disponible en un territorio.
class ApplePricePoint {
  final String id;
  final double customerPrice;
  const ApplePricePoint(this.id, this.customerPrice);
}

/// Todo lo necesario para calcular y aplicar precios de un producto.
class ProductPricingData {
  /// Clave: ISO2.
  final Map<String, CurrentPrice> current;

  /// Apple: ISO3 -> puntos disponibles.
  final Map<String, List<ApplePricePoint>> applePoints;

  /// Moneda de cada territorio (ISO2).
  final Map<String, String> currencies;

  /// Unidades locales por 1 USD según la propia tienda (ISO2).
  final Map<String, double> storeFx;

  /// Apple: territorio base del calendario de precios (ISO3).
  final String? appleBaseTerritory;

  /// Apple IAP: entradas del calendario no terminadas (manuales vigentes y
  /// futuras, y automáticas). Vacío en el resto de productos.
  final List<AppleScheduleEntry> appleSchedule;

  /// Apple IAP: entradas manuales vencidas, solo para mostrar historial.
  final List<AppleScheduleEntry> appleExpiredSchedule;

  /// Google: objeto original del producto, necesario para el PATCH.
  final Map<String, dynamic>? googleRaw;

  /// Google: versión de regiones que devolvió `convertRegionPrices`, si la dio.
  final String? googleRegionsVersion;

  const ProductPricingData({
    required this.current,
    required this.currencies,
    required this.storeFx,
    this.applePoints = const {},
    this.appleBaseTerritory,
    this.appleSchedule = const [],
    this.appleExpiredSchedule = const [],
    this.googleRaw,
    this.googleRegionsVersion,
  });
}

/// Una petición de escritura a una tienda, construida pero no enviada.
/// No lleva cabeceras: el token lo añade el cliente al enviarla, así que
/// mostrarla o copiarla nunca expone un secreto.
class WriteRequest {
  final String method;
  final String url;
  final Map<String, dynamic> body;
  const WriteRequest(this.method, this.url, this.body);

  /// Método y URL en una línea, y debajo el cuerpo JSON con sangría.
  String toText() =>
      '$method $url\n${const JsonEncoder.withIndent('  ').convert(body)}';
}

/// Fila de la tabla de precios.
class PriceRow {
  final String iso2;
  final String iso3;
  final String country;
  final String region;
  final double plr;
  final double factor;
  final CurrentPrice? current;
  final LocalPrice? proposed;
  final String? proposedApplePointId;
  final double? proposedUsd;

  const PriceRow({
    required this.iso2,
    required this.iso3,
    required this.country,
    required this.region,
    required this.plr,
    required this.factor,
    this.current,
    this.proposed,
    this.proposedApplePointId,
    this.proposedUsd,
  });

  bool get changes =>
      proposed != null &&
      (current == null || (current!.amount - proposed!.amount).abs() > 0.0001);
}

/// Registro local de una app (une App Store, Google Play y Microsoft Store).
class LinkedApp {
  final String id;
  final String name;
  final String? appleAppId;
  final String? bundleId;
  final String? googlePackage;

  /// Microsoft Store: el Store ID de la app en Partner Center (9N…).
  final String? microsoftStoreId;

  /// Google Play: el ID de proyecto de Play Games Services (solo números).
  /// Va con el enlace a Google.
  final String? playGamesId;

  /// Marcada a mano como juego: enseña «Juegos» aunque la ficha pública no
  /// diga que usa Game Center.
  final bool isGame;
  final PricingSettings settings;

  /// Precio base en USD por clave de producto.
  final Map<String, double> basePrices;

  /// Tienda de la que sale el icono, elegida cuando las dos tienen uno
  /// distinto. Null: el de App Store si hay, si no el de Google Play.
  final Store? iconStore;

  const LinkedApp({
    required this.id,
    required this.name,
    this.appleAppId,
    this.bundleId,
    this.googlePackage,
    this.microsoftStoreId,
    this.playGamesId,
    this.isGame = false,
    this.settings = const PricingSettings(),
    this.basePrices = const {},
    this.iconStore,
  });

  /// El identificador de la app en esa tienda; null si no está enlazada.
  String? idIn(Store store) => switch (store) {
        Store.apple => appleAppId,
        Store.google => googlePackage,
        Store.microsoft => microsoftStoreId,
      };

  /// Está enlazada a esa tienda.
  bool linkedTo(Store store) => (idIn(store) ?? '').isNotEmpty;

  /// Las tiendas enlazadas, en el orden de [Store.values].
  List<Store> get linkedStores => [
        for (final s in Store.values)
          if (linkedTo(s)) s
      ];

  /// Copia con el enlace a [store] tomado de [from] (sus identificadores,
  /// o ninguno si [from] no está en esa tienda). Unir y separar apps solo
  /// pasan por aquí y por [withoutStore], así que una tienda nueva solo
  /// toca estos dos métodos e [idIn].
  LinkedApp withStoreFrom(Store store, LinkedApp from) => switch (store) {
        Store.apple => from.linkedTo(store)
            ? copyWith(appleAppId: from.appleAppId, bundleId: from.bundleId)
            : withoutStore(store),
        Store.google => from.linkedTo(store)
            ? withoutStore(store).copyWith(
                googlePackage: from.googlePackage,
                playGamesId: from.playGamesId)
            : withoutStore(store),
        Store.microsoft => from.linkedTo(store)
            ? copyWith(microsoftStoreId: from.microsoftStoreId)
            : withoutStore(store),
      };

  /// Copia sin el enlace a [store].
  LinkedApp withoutStore(Store store) => copyWith(
        clearApple: store == Store.apple,
        clearGoogle: store == Store.google,
        clearMicrosoft: store == Store.microsoft,
      );

  LinkedApp copyWith({
    String? name,
    String? appleAppId,
    String? bundleId,
    String? googlePackage,
    String? microsoftStoreId,
    String? playGamesId,
    bool? isGame,
    PricingSettings? settings,
    Map<String, double>? basePrices,
    Store? iconStore,
    bool clearApple = false,
    bool clearGoogle = false,
    bool clearMicrosoft = false,
    bool clearIconStore = false,
  }) =>
      LinkedApp(
        id: id,
        name: name ?? this.name,
        appleAppId: clearApple ? null : (appleAppId ?? this.appleAppId),
        bundleId: clearApple ? null : (bundleId ?? this.bundleId),
        googlePackage:
            clearGoogle ? null : (googlePackage ?? this.googlePackage),
        microsoftStoreId:
            clearMicrosoft ? null : (microsoftStoreId ?? this.microsoftStoreId),
        playGamesId: clearGoogle ? null : (playGamesId ?? this.playGamesId),
        isGame: isGame ?? this.isGame,
        settings: settings ?? this.settings,
        basePrices: basePrices ?? this.basePrices,
        iconStore: clearIconStore ? null : (iconStore ?? this.iconStore),
      );

  /// Copia sin el ID de Play Games.
  LinkedApp withoutPlayGames() => LinkedApp(
        id: id,
        name: name,
        appleAppId: appleAppId,
        bundleId: bundleId,
        googlePackage: googlePackage,
        microsoftStoreId: microsoftStoreId,
        isGame: isGame,
        settings: settings,
        basePrices: basePrices,
        iconStore: iconStore,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'appleAppId': appleAppId,
        'bundleId': bundleId,
        'googlePackage': googlePackage,
        if (microsoftStoreId != null) 'microsoftStoreId': microsoftStoreId,
        if (playGamesId != null) 'playGamesId': playGamesId,
        if (isGame) 'isGame': true,
        'settings': settings.toJson(),
        'basePrices': basePrices,
        if (iconStore != null) 'iconStore': iconStore!.name,
      };

  factory LinkedApp.fromJson(Map<String, dynamic> j) => LinkedApp(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Sin nombre',
        appleAppId: j['appleAppId'] as String?,
        bundleId: j['bundleId'] as String?,
        googlePackage: j['googlePackage'] as String?,
        microsoftStoreId: j['microsoftStoreId'] as String?,
        playGamesId: j['playGamesId'] as String?,
        isGame: j['isGame'] == true,
        settings: PricingSettings.fromJson(
            (j['settings'] as Map?)?.cast<String, dynamic>() ?? const {}),
        basePrices: ((j['basePrices'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k as String, (v as num).toDouble())),
        iconStore:
            Store.values.where((s) => s.name == j['iconStore']).firstOrNull,
      );
}

/// Entrada del historial de cambios aplicados.
class HistoryEntry {
  final DateTime date;
  final String appId;
  final String productKey;
  final String productName;
  final Store store;
  final int changed;
  final int failed;
  final List<Map<String, dynamic>> details;

  /// Tabla y versión con las que se calcularon los precios, guardadas como
  /// texto al aplicar. Null en entradas antiguas y en descuentos.
  final String? rateTableName;
  final int? rateTableVersion;

  /// Tipo de entrada: `'texts'` para cambios de textos de ficha; null es el
  /// comportamiento de siempre (precios y descuentos).
  final String? kind;

  const HistoryEntry({
    required this.date,
    required this.appId,
    required this.productKey,
    required this.productName,
    required this.store,
    required this.changed,
    required this.failed,
    required this.details,
    this.rateTableName,
    this.rateTableVersion,
    this.kind,
  });

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'appId': appId,
        'productKey': productKey,
        'productName': productName,
        'store': store.name,
        'changed': changed,
        'failed': failed,
        'details': details,
        if (rateTableName != null) 'rateTableName': rateTableName,
        if (rateTableVersion != null) 'rateTableVersion': rateTableVersion,
        if (kind != null) 'kind': kind,
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
        appId: j['appId'] as String? ?? '',
        productKey: j['productKey'] as String? ?? '',
        productName: j['productName'] as String? ?? '',
        store: Store.values.where((s) => s.name == j['store']).firstOrNull ??
            Store.apple,
        changed: (j['changed'] as num?)?.toInt() ?? 0,
        failed: (j['failed'] as num?)?.toInt() ?? 0,
        details: ((j['details'] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList(),
        rateTableName: j['rateTableName'] as String?,
        rateTableVersion: (j['rateTableVersion'] as num?)?.toInt(),
        kind: j['kind'] as String?,
      );
}

/// Descuento de App Store creado por Store Desk. Solo estos se retiran
/// automáticamente: un precio con fecha de la consola tiene la misma forma que
/// un cambio de precio programado y no se puede distinguir (CA-6, CA-7).
class AppleDiscountRecord {
  final String iapId;
  final String startDate;
  final String endDate;
  final int percent;

  /// ISO3 -> punto rebajado.
  final Map<String, String> discountedPointByIso3;

  /// ISO3 -> punto normal que había (null: el territorio era automático). Una
  /// clave ausente significa «desconocido» y la retirada se niega.
  final Map<String, String?> normalPointByIso3;
  final DateTime createdAt;
  const AppleDiscountRecord({
    required this.iapId,
    required this.startDate,
    required this.endDate,
    required this.percent,
    required this.discountedPointByIso3,
    required this.normalPointByIso3,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'iapId': iapId,
        'startDate': startDate,
        'endDate': endDate,
        'percent': percent,
        'discountedPointByIso3': discountedPointByIso3,
        'normalPointByIso3': normalPointByIso3,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  factory AppleDiscountRecord.fromJson(Map<String, dynamic> j) =>
      AppleDiscountRecord(
        iapId: j['iapId'] as String? ?? '',
        startDate: j['startDate'] as String? ?? '',
        endDate: j['endDate'] as String? ?? '',
        percent: (j['percent'] as num?)?.toInt() ?? 0,
        discountedPointByIso3:
            ((j['discountedPointByIso3'] as Map?) ?? const {})
                .map((k, v) => MapEntry(k as String, v as String)),
        normalPointByIso3: ((j['normalPointByIso3'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k as String, v as String?)),
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}
