import 'models.dart';

enum Appearance {
  system,
  light,
  dark;

  static Appearance fromJson(Object? value) => switch (value) {
        'light' => light,
        'dark' => dark,
        _ => system,
      };
}

/// Idioma de la interfaz. `system` sigue al de macOS.
enum AppLanguage {
  system,
  es,
  en;

  static AppLanguage fromJson(Object? value) => switch (value) {
        'es' => es,
        'en' => en,
        _ => system,
      };
}

/// Estado local persistido en `~/Library/Application Support/<app>/store_desk.json`.
/// Las claves NO se guardan aquí: van al llavero.
class LocalData {
  final List<LinkedApp> apps;
  final Map<String, double> plrOverrides; // ISO2 -> índice
  final Map<String, double> fxOverrides; // moneda -> unidades por USD
  final String googleRegionsVersion;
  final bool preserveCurrentSubscribers;
  final bool useStoreFx;
  final Appearance appearance;
  final AppLanguage language;
  final List<HistoryEntry> history;

  /// Descuentos de App Store creados por Store Desk y aún por retirar.
  final List<AppleDiscountRecord> appleDiscounts;

  /// Última app y último producto elegidos, para restaurarlos al abrir.
  final String? lastAppId;
  final String? lastProductKey;

  const LocalData({
    this.apps = const [],
    this.plrOverrides = const {},
    this.fxOverrides = const {},
    this.googleRegionsVersion = '2022/02',
    this.preserveCurrentSubscribers = true,
    this.useStoreFx = true,
    this.appearance = Appearance.system,
    this.language = AppLanguage.system,
    this.history = const [],
    this.appleDiscounts = const [],
    this.lastAppId,
    this.lastProductKey,
  });

  LocalData copyWith({
    List<LinkedApp>? apps,
    Map<String, double>? plrOverrides,
    Map<String, double>? fxOverrides,
    String? googleRegionsVersion,
    bool? preserveCurrentSubscribers,
    bool? useStoreFx,
    Appearance? appearance,
    AppLanguage? language,
    List<HistoryEntry>? history,
    List<AppleDiscountRecord>? appleDiscounts,
  }) =>
      LocalData(
        apps: apps ?? this.apps,
        plrOverrides: plrOverrides ?? this.plrOverrides,
        fxOverrides: fxOverrides ?? this.fxOverrides,
        googleRegionsVersion: googleRegionsVersion ?? this.googleRegionsVersion,
        preserveCurrentSubscribers:
            preserveCurrentSubscribers ?? this.preserveCurrentSubscribers,
        useStoreFx: useStoreFx ?? this.useStoreFx,
        appearance: appearance ?? this.appearance,
        language: language ?? this.language,
        history: history ?? this.history,
        appleDiscounts: appleDiscounts ?? this.appleDiscounts,
        lastAppId: lastAppId,
        lastProductKey: lastProductKey,
      );

  /// Cambia la selección recordada; admite null para olvidarla.
  LocalData withSelection(String? appId, String? productKey) => LocalData(
        apps: apps,
        plrOverrides: plrOverrides,
        fxOverrides: fxOverrides,
        googleRegionsVersion: googleRegionsVersion,
        preserveCurrentSubscribers: preserveCurrentSubscribers,
        useStoreFx: useStoreFx,
        appearance: appearance,
        language: language,
        history: history,
        appleDiscounts: appleDiscounts,
        lastAppId: appId,
        lastProductKey: productKey,
      );

  Map<String, dynamic> toJson() => {
        'version': 1,
        'apps': apps.map((a) => a.toJson()).toList(),
        'plrOverrides': plrOverrides,
        'fxOverrides': fxOverrides,
        'googleRegionsVersion': googleRegionsVersion,
        'preserveCurrentSubscribers': preserveCurrentSubscribers,
        'useStoreFx': useStoreFx,
        'appearance': appearance.name,
        'language': language.name,
        'history': history.map((h) => h.toJson()).toList(),
        'appleDiscounts': appleDiscounts.map((d) => d.toJson()).toList(),
        if (lastAppId != null) 'lastAppId': lastAppId,
        if (lastProductKey != null) 'lastProductKey': lastProductKey,
      };

  factory LocalData.fromJson(Map<String, dynamic> j) {
    Map<String, double> numMap(Object? o) => ((o as Map?) ?? const {})
        .map((k, v) => MapEntry(k as String, (v as num).toDouble()));
    return LocalData(
      apps: ((j['apps'] as List?) ?? const [])
          .map((e) => LinkedApp.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      plrOverrides: numMap(j['plrOverrides']),
      fxOverrides: numMap(j['fxOverrides']),
      googleRegionsVersion: j['googleRegionsVersion'] as String? ?? '2022/02',
      preserveCurrentSubscribers:
          j['preserveCurrentSubscribers'] as bool? ?? true,
      useStoreFx: j['useStoreFx'] as bool? ?? true,
      appearance: Appearance.fromJson(j['appearance']),
      language: AppLanguage.fromJson(j['language']),
      history: ((j['history'] as List?) ?? const [])
          .map((e) => HistoryEntry.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      appleDiscounts: ((j['appleDiscounts'] as List?) ?? const [])
          .map((e) =>
              AppleDiscountRecord.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      lastAppId: j['lastAppId'] as String?,
      lastProductKey: j['lastProductKey'] as String?,
    );
  }
}
