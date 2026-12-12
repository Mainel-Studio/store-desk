import '../core/ad_history.dart';

// Puerto: de dónde salen los ingresos por anuncios. El dominio solo conoce
// este contrato; AdMob es el primer adaptador que lo cumple
// (`adapters/admob/`). Otra red de anuncios sería otro adaptador.

/// Una fila del informe: lo que ganó una app un día, en una moneda.
typedef AdEarningRow = ({
  String appId,
  String? appName,
  DateTime day,
  String currency,
  double amount,
});

/// Lo que el refresco de anuncios necesita de una red de anuncios.
abstract interface class AdRevenueSource {
  /// Las apps de la cuenta, por su id en la red.
  Future<Map<String, AdApp>> listApps();

  /// Ganancias por app y día entre [from] y [through], ambos incluidos.
  Future<List<AdEarningRow>> networkReport(DateTime from, DateTime through);
}
