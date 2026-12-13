// Puertos: de dónde salen los tipos de cambio y los índices de nivel de
// precios que se descargan en Ajustes › PPP. El dominio solo conoce estos
// contratos; los adaptadores de `adapters/rates/` los cumplen con fuentes
// públicas y gratuitas, sin clave. Otra fuente sería otro adaptador.

/// Tipos de cambio descargados: unidades de cada moneda por 1 US$.
typedef FxDownload = ({
  Map<String, double> perUsd,

  /// Cuándo publicó la fuente estos valores.
  DateTime updated,
});

/// Índices de nivel de precios descargados, con EE. UU. = 1.
typedef PriceLevelDownload = ({
  /// ISO3 del país -> índice.
  Map<String, double> byIso3,

  /// ISO3 del país -> año del dato.
  Map<String, int> years,
});

/// Una fuente de tipos de cambio respecto al dólar.
abstract interface class ExchangeRateSource {
  /// Nombre que se enseña al usuario (y su atribución).
  String get name;

  Future<FxDownload> latestPerUsd();
}

/// Una fuente de índices de nivel de precios por país (PPP respecto al tipo
/// de cambio de mercado).
abstract interface class PriceLevelSource {
  String get name;

  /// El dato más reciente de cada país.
  Future<PriceLevelDownload> latestPriceLevels();
}
