// Tablas de índices de nivel de precios y tipos de cambio, con versiones.
// Lógica pura: sin disco ni red. La tabla integrada son los valores de fábrica
// de countries.dart; cada tabla del usuario guarda solo lo que cambia.

import 'countries.dart';

/// La tabla integrada «Por defecto»: los valores de fábrica. No se edita.
const kBuiltInRateTableId = 'builtin';

/// La tabla en la que se guardan los valores que había en Ajustes antes de
/// que existieran las tablas.
const kCustomRateTableId = 'custom';

/// Monedas que una tabla acepta: las de fábrica y las de Google Play.
final Set<String> kKnownCurrencies = {
  ...kFallbackFx.keys,
  for (final c in kCountries)
    if (c.googleCurrency.isNotEmpty) c.googleCurrency,
};

/// Una versión de una tabla. Solo se añaden; nunca se modifican.
class RateTableVersion {
  final int number;
  final DateTime date;

  /// ISO2 -> índice (EE. UU. = 1). Solo lo que difiere de fábrica.
  final Map<String, double> plr;

  /// Moneda -> unidades por 1 US$. Solo lo que difiere de fábrica.
  final Map<String, double> fx;

  const RateTableVersion({
    required this.number,
    required this.date,
    this.plr = const {},
    this.fx = const {},
  });

  bool sameValues(Map<String, double> otherPlr, Map<String, double> otherFx) =>
      _sameMap(plr, otherPlr) && _sameMap(fx, otherFx);

  Map<String, dynamic> toJson() => {
        'number': number,
        'date': date.toIso8601String(),
        'plr': plr,
        'fx': fx,
      };

  factory RateTableVersion.fromJson(Map<String, dynamic> j) => RateTableVersion(
        number: (j['number'] as num?)?.toInt() ?? 1,
        date: DateTime.tryParse(j['date'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        plr: numMap(j['plr']),
        fx: numMap(j['fx']),
      );
}

/// Una tabla con nombre y sus versiones, de la más antigua a la más reciente.
class RateTable {
  final String id;
  final String name;
  final String source;
  final List<RateTableVersion> versions;

  const RateTable({
    required this.id,
    required this.name,
    this.source = '',
    required this.versions,
  });

  RateTableVersion get latest => versions.last;

  RateTable copyWith({
    String? name,
    String? source,
    List<RateTableVersion>? versions,
  }) =>
      RateTable(
        id: id,
        name: name ?? this.name,
        source: source ?? this.source,
        versions: versions ?? this.versions,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'source': source,
        'versions': versions.map((v) => v.toJson()).toList(),
      };

  factory RateTable.fromJson(Map<String, dynamic> j) => RateTable(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        source: j['source'] as String? ?? '',
        versions: ((j['versions'] as List?) ?? const [])
            .map((e) =>
                RateTableVersion.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
      );
}

/// Los valores con los que se calcula: una versión de una tabla resuelta
/// sobre los de fábrica.
class RateSet {
  final String tableId;

  /// Nombre de la tabla; vacío para la integrada (la UI lo traduce).
  final String tableName;

  /// 0 para la integrada.
  final int version;
  final Map<String, double> plr;
  final Map<String, double> fx;

  const RateSet({
    required this.tableId,
    required this.tableName,
    required this.version,
    this.plr = const {},
    this.fx = const {},
  });

  static const builtIn =
      RateSet(tableId: kBuiltInRateTableId, tableName: '', version: 0);

  bool get isBuiltIn => tableId == kBuiltInRateTableId;

  double plrFor(Country c) => plr[c.iso2] ?? c.plr;

  /// Unidades por US$: la tabla, si no la de fábrica. Null si ninguna la da.
  double? fxFor(String currency) => fx[currency] ?? kFallbackFx[currency];

  /// La tabla da su propio valor para esta moneda (no el de fábrica).
  bool hasOwnFx(String currency) => fx.containsKey(currency);

  /// Todos los índices efectivos, por ISO2.
  Map<String, double> get effectivePlr =>
      {for (final c in kCountries) c.iso2: plrFor(c)};

  /// Todos los tipos de cambio efectivos, por moneda.
  Map<String, double> get effectiveFx => {...kFallbackFx, ...fx};
}

/// Quita los valores que coinciden con los de fábrica.
({Map<String, double> plr, Map<String, double> fx}) factoryDiff(
    Map<String, double> plr, Map<String, double> fx) {
  final byIso2 = {for (final c in kCountries) c.iso2: c.plr};
  return (
    plr: {
      for (final e in plr.entries)
        if (byIso2[e.key] == null || !_same(byIso2[e.key]!, e.value))
          e.key: e.value,
    },
    fx: {
      for (final e in fx.entries)
        if (kFallbackFx[e.key] == null || !_same(kFallbackFx[e.key]!, e.value))
          e.key: e.value,
    },
  );
}

/// Un valor de una tabla muy alejado del de fábrica.
typedef FarValue = ({String code, double value, double factory});

/// Valores que se alejan del de fábrica más de [plrRatio] veces (índices) o
/// [fxRatio] veces (tipos de cambio), hacia arriba o hacia abajo. Suelen ser
/// un error al teclear o una relación invertida. Los códigos sin valor de
/// fábrica no se comparan.
List<FarValue> farFromFactory(Map<String, double> plr, Map<String, double> fx,
    {double plrRatio = 2, double fxRatio = 3}) {
  final byIso2 = {for (final c in kCountries) c.iso2: c.plr};
  // Un margen mínimo: justo en el límite (p. ej. 0.7 × 3) no avisa por
  // redondeo de coma flotante.
  bool far(double value, double factory, double ratio) =>
      value > factory * ratio * (1 + 1e-9) ||
      value < factory / ratio * (1 - 1e-9);
  return [
    for (final e in plr.entries)
      if (byIso2[e.key] case final f? when far(e.value, f, plrRatio))
        (code: e.key, value: e.value, factory: f),
    for (final e in fx.entries)
      if (kFallbackFx[e.key] case final f? when far(e.value, f, fxRatio))
        (code: e.key, value: e.value, factory: f),
  ];
}

/// Lee líneas `CÓDIGO;valor` (admite coma decimal). Las vacías no cuentan;
/// el resto que no se entiende (código desconocido, valor no numérico o ≤ 0)
/// se ignora y se cuenta. NaN e infinito no son números válidos.
({Map<String, double> values, int ignored}) parseRateLines(String text,
    {required Set<String> validCodes}) {
  final values = <String, double>{};
  var ignored = 0;
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final parts = line.split(';');
    final code = parts.first.trim().toUpperCase();
    final value = parts.length < 2
        ? null
        : double.tryParse(parts[1].trim().replaceAll(',', '.'));
    if (!validCodes.contains(code) || value == null || !_valid(value)) {
      ignored++;
      continue;
    }
    values[code] = value;
  }
  return (values: values, ignored: ignored);
}

/// Mezcla un CSV importado sobre el texto que se está editando: los códigos
/// del archivo sustituyen a los mismos códigos; el resto se queda (CA-12).
({String text, int imported, int ignored}) mergeRateLines(
    String editing, String csv,
    {required Set<String> validCodes}) {
  final current = parseRateLines(editing, validCodes: validCodes).values;
  final incoming = parseRateLines(csv, validCodes: validCodes);
  final merged = {...current, ...incoming.values};
  return (
    text: merged.entries.map((e) => '${e.key};${e.value}').join('\n'),
    imported: incoming.values.length,
    ignored: incoming.ignored,
  );
}

/// Lee un mapa de valores. Descarta lo que no es un número finito y positivo,
/// para que un JSON editado a mano no llegue al cálculo.
Map<String, double> numMap(Object? o) => {
      for (final e in ((o is Map) ? o : const {}).entries)
        if (e.key is String &&
            e.value is num &&
            _valid((e.value as num).toDouble()))
          e.key as String: (e.value as num).toDouble(),
    };

bool _valid(double v) => v.isFinite && v > 0;

bool _same(double a, double b) => (a - b).abs() < 1e-9;

bool _sameMap(Map<String, double> a, Map<String, double> b) =>
    a.length == b.length &&
    a.entries.every((e) => b[e.key] != null && _same(b[e.key]!, e.value));
