import 'models.dart';
import 'rate_tables.dart';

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

  /// Tablas de índices y tipos de cambio del usuario. La integrada no está
  /// aquí: es virtual ([kBuiltInRateTableId]).
  final List<RateTable> rateTables;

  /// Tabla que usan las apps sin tabla elegida.
  final String defaultRateTableId;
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
    this.rateTables = const [],
    this.defaultRateTableId = kBuiltInRateTableId,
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
    List<RateTable>? rateTables,
    String? defaultRateTableId,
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
        rateTables: rateTables ?? this.rateTables,
        defaultRateTableId: defaultRateTableId ?? this.defaultRateTableId,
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
        rateTables: rateTables,
        defaultRateTableId: defaultRateTableId,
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

  // ------------------------------------------------------ Tablas de valores

  RateTable? rateTable(String id) =>
      rateTables.where((t) => t.id == id).firstOrNull;

  /// Valores con los que calcula una app: su tabla si existe, si no la de
  /// por defecto, si no la integrada. Siempre la última versión.
  RateSet ratesFor(String? appTableId) {
    // La integrada es virtual: elegirla expresamente da los de fábrica.
    if (appTableId == kBuiltInRateTableId) return RateSet.builtIn;
    final table = (appTableId == null ? null : rateTable(appTableId)) ??
        rateTable(defaultRateTableId);
    if (table == null || table.versions.isEmpty) return RateSet.builtIn;
    final v = table.latest;
    return RateSet(
        tableId: table.id,
        tableName: table.name,
        version: v.number,
        plr: v.plr,
        fx: v.fx);
  }

  /// Valores de una versión concreta de una tabla (null: la última).
  RateSet ratesOfVersion(String tableId, int? number) {
    final table = rateTable(tableId);
    if (table == null || table.versions.isEmpty) return RateSet.builtIn;
    final v = table.versions.where((v) => v.number == number).firstOrNull ??
        table.latest;
    return RateSet(
        tableId: table.id,
        tableName: table.name,
        version: v.number,
        plr: v.plr,
        fx: v.fx);
  }

  /// Apps que eligieron esta tabla expresamente.
  List<LinkedApp> appsUsingTable(String id) =>
      apps.where((a) => a.settings.rateTableId == id).toList();

  /// Crea una tabla con su versión 1. Solo guarda lo que difiere de fábrica.
  LocalData createRateTable({
    required String id,
    required String name,
    required String source,
    required Map<String, double> plr,
    required Map<String, double> fx,
    required DateTime now,
  }) {
    if (id == kBuiltInRateTableId || rateTable(id) != null) {
      throw StateError('Ya existe una tabla con id $id.');
    }
    final diff = factoryDiff(plr, fx);
    return copyWith(rateTables: [
      ...rateTables,
      RateTable(id: id, name: name, source: source, versions: [
        RateTableVersion(number: 1, date: now, plr: diff.plr, fx: diff.fx),
      ]),
    ]);
  }

  /// Añade una versión si los valores cambian respecto a la última.
  LocalData saveRateVersion(String id,
      {required Map<String, double> plr,
      required Map<String, double> fx,
      required DateTime now}) {
    final table = rateTable(id);
    if (table == null) {
      throw StateError('La tabla $id no se puede editar.');
    }
    final diff = factoryDiff(plr, fx);
    if (table.versions.isNotEmpty &&
        table.latest.sameValues(diff.plr, diff.fx)) {
      return this;
    }
    final next = RateTableVersion(
        number: table.versions.isEmpty ? 1 : table.latest.number + 1,
        date: now,
        plr: diff.plr,
        fx: diff.fx);
    return _replaceTable(table.copyWith(versions: [...table.versions, next]));
  }

  /// Cambia nombre y origen de una tabla del usuario.
  LocalData renameRateTable(String id, {String? name, String? source}) {
    final table = rateTable(id);
    if (table == null) throw StateError('La tabla $id no se puede editar.');
    return _replaceTable(table.copyWith(name: name, source: source));
  }

  LocalData setDefaultRateTable(String id) {
    if (id != kBuiltInRateTableId && rateTable(id) == null) {
      throw StateError('No existe la tabla $id.');
    }
    return copyWith(defaultRateTableId: id);
  }

  /// Borra una tabla del usuario. Las apps que la usaban vuelven a la de
  /// Ajustes. La de por defecto no se borra.
  LocalData deleteRateTable(String id) {
    if (id == kBuiltInRateTableId || id == defaultRateTableId) {
      throw StateError('La tabla $id no se puede borrar.');
    }
    return copyWith(
      rateTables: rateTables.where((t) => t.id != id).toList(),
      apps: [
        for (final a in apps)
          a.settings.rateTableId == id
              ? a.copyWith(settings: a.settings.withRateTable(null))
              : a,
      ],
    );
  }

  LocalData _replaceTable(RateTable table) => copyWith(rateTables: [
        for (final t in rateTables) t.id == table.id ? table : t,
      ]);

  Map<String, dynamic> toJson() {
    final defaults = ratesFor(null);
    return {
      'version': 1,
      'apps': apps.map((a) => a.toJson()).toList(),
      'rateTables': rateTables.map((t) => t.toJson()).toList(),
      'defaultRateTableId': defaultRateTableId,
      // Claves de antes de las tablas, con la tabla por defecto: así una
      // versión anterior de Store Desk sigue leyendo los mismos valores.
      'plrOverrides': defaults.plr,
      'fxOverrides': defaults.fx,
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
  }

  factory LocalData.fromJson(Map<String, dynamic> j) {
    var tables = ((j['rateTables'] as List?) ?? const [])
        .map((e) => RateTable.fromJson((e as Map).cast<String, dynamic>()))
        .where((t) =>
            t.id.isNotEmpty &&
            t.id != kBuiltInRateTableId &&
            t.versions.isNotEmpty)
        .toList();
    // Un id repetido se queda con la primera tabla.
    final seen = <String>{};
    tables = [
      for (final t in tables)
        if (seen.add(t.id)) t
    ];
    var defaultId = j['defaultRateTableId'] as String? ?? kBuiltInRateTableId;
    if (!j.containsKey('rateTables')) {
      // Datos de antes de las tablas: lo editado en Ajustes pasa a una tabla.
      final legacy =
          factoryDiff(numMap(j['plrOverrides']), numMap(j['fxOverrides']));
      if (legacy.plr.isNotEmpty || legacy.fx.isNotEmpty) {
        tables = [
          RateTable(
            id: kCustomRateTableId,
            name: 'Personalizada',
            source: 'Ajustes anteriores',
            versions: [
              RateTableVersion(
                  number: 1,
                  date: DateTime.now(),
                  plr: legacy.plr,
                  fx: legacy.fx),
            ],
          ),
        ];
        defaultId = kCustomRateTableId;
      }
    }
    if (defaultId != kBuiltInRateTableId &&
        !tables.any((t) => t.id == defaultId)) {
      defaultId = kBuiltInRateTableId;
    }
    return LocalData(
      apps: ((j['apps'] as List?) ?? const [])
          .map((e) => LinkedApp.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      rateTables: tables,
      defaultRateTableId: defaultId,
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
