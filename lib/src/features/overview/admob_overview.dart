import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../providers.dart';
import '../accounts/admob_association.dart';

// Ingresos por anuncios en el Resumen (spec admob-ciclo2, CA2; FTD
// admob-ignorar-apps): cada tarjeta de tienda lleva los anuncios de su
// plataforma: en el Resumen de una app, en los 30 días de la tienda; en el de
// todas las apps, en el periodo elegido. Solo lee lo guardado en el histórico de AdMob; sin cuenta
// enlazada, no hay cifra.

/// Lo que AdMob dice de una app en US\$, convertido con la tabla de cambio
/// (y las monedas sin tipo aparte, igual que las ventas).
class AdsFigure {
  const AdsFigure({
    this.usd,
    this.unconverted = const {},
    this.previousUsd,
    this.estimated = false,
  });

  /// Null si no hay ningún dato de anuncios en el periodo.
  final double? usd;
  final Map<String, double> unconverted;

  /// Lo mismo en el periodo anterior; null si no hay datos.
  final double? previousUsd;

  /// Algún día del periodo aún puede cambiar.
  final bool estimated;
}

DateTime _back(DateTime through, int days) =>
    DateTime.utc(through.year, through.month, through.day - days);

/// Los anuncios de [appId] de la plataforma [platform] en los 30 días que
/// acaban en [through] (y en los 30 anteriores). Null si la app no tiene una
/// app de AdMob de esa plataforma enlazada.
AdsFigure? adsForStore(AdHistory history, List<LinkedApp> apps, String appId,
    AdPlatform platform, DateTime through, RateTableVersion table) {
  final day = DateTime.utc(through.year, through.month, through.day);
  final current = (from: _back(day, 29), through: day);
  final previous = (from: _back(day, 59), through: _back(day, 30));
  final now = adRevenueByAppPlatform(history, apps, current)[appId]?[platform];
  if (now == null) return null;
  final before =
      adRevenueByAppPlatform(history, apps, previous)[appId]?[platform];
  return _figure([now], before == null ? const [] : [before], table);
}

/// Un periodo del Resumen de todas las apps y el anterior, para comparar.
typedef AdsWindow = ({DayWindow current, DayWindow? previous});

/// Los anuncios de [appId] de la plataforma [platform] en [window] (y en su
/// periodo anterior, si lo hay). Null si la app no tiene una app de AdMob de
/// esa plataforma con datos en el periodo.
AdsFigure? adsForStoreIn(AdHistory history, List<LinkedApp> apps, String appId,
    AdPlatform platform, AdsWindow window, RateTableVersion table) {
  final now =
      adRevenueByAppPlatform(history, apps, window.current)[appId]?[platform];
  if (now == null) return null;
  final previous = window.previous;
  final before = previous == null
      ? null
      : adRevenueByAppPlatform(history, apps, previous)[appId]?[platform];
  return _figure([now], before == null ? const [] : [before], table);
}

/// Los anuncios de iOS y Android de todas las [apps] en [window], para el
/// total de todas las apps. Null si ninguna tiene datos de AdMob en el
/// periodo.
AdsFigure? adsPortfolioTotal(AdHistory history, List<LinkedApp> apps,
    AdsWindow window, RateTableVersion table) {
  List<AdFigure> figures(DayWindow w) => [
        for (final byPlatform
            in adRevenueByAppPlatform(history, apps, w).values)
          for (final p in const [AdPlatform.ios, AdPlatform.android])
            if (byPlatform[p] case final f?) f,
      ];
  final now = figures(window.current);
  if (now.isEmpty) return null;
  final previous = window.previous;
  return _figure(now, previous == null ? const [] : figures(previous), table);
}

/// Suma las cifras de [parts] (y las de [before], para el periodo anterior)
/// y las pasa a US\$ con [table], como las ventas: una moneda sin tipo va
/// aparte. Sin [parts] no hay cifra; sin [before], no hay periodo anterior.
AdsFigure _figure(
    List<AdFigure> parts, List<AdFigure> before, RateTableVersion table) {
  Map<String, double>? now;
  for (final p in parts) {
    now = _add(now, p.figure.value);
  }
  Map<String, double>? then;
  for (final p in before) {
    then = _add(then, p.figure.value);
  }
  final current = now == null ? null : sumUsd(now, table);
  return AdsFigure(
    usd: current?.usd,
    unconverted: current?.unconverted ?? const {},
    previousUsd: then == null ? null : sumUsd(then, table).usd,
    estimated: parts.any((p) => p.estimated),
  );
}

/// La tabla de cambio de [data]: la de [tableId], o la predeterminada.
RateTableVersion adsRateTable(LocalData data, [String? tableId]) {
  final rates = data.ratesFor(tableId);
  return RateTableVersion(
      number: rates.version,
      date: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      plr: rates.plr,
      fx: rates.fx);
}

Map<String, double>? _add(Map<String, double>? total, Map<String, double>? v) {
  if (v == null) return total;
  final out = {...?total};
  v.forEach((c, a) => out[c] = (out[c] ?? 0) + a);
  return out;
}

/// Anuncios de una tienda de una app para el Resumen de una app. [through]
/// es el último día con datos de la tienda. Null sin cuenta de AdMob o sin
/// app enlazada de esa plataforma.
final adsForStoreProvider =
    Provider.family<AdsFigure?, (String, AdPlatform, DateTime)>((ref, key) {
  final history = ref.watch(admobHistoryProvider).value;
  if (history == null) return null;
  final data = ref.watch(localDataProvider).value;
  if (data == null) return null;
  // La tabla de la app, la misma con la que se convierten sus ventas.
  final app = data.apps.where((a) => a.id == key.$1).firstOrNull;
  return adsForStore(history, data.apps, key.$1, key.$2, key.$3,
      adsRateTable(data, app?.settings.rateTableId));
});

/// Anuncios de una tienda de una app en un periodo del Resumen de todas las
/// apps. Null sin cuenta de AdMob o sin app enlazada de esa plataforma.
final adsForStoreInProvider =
    Provider.family<AdsFigure?, (String, AdPlatform, AdsWindow)>((ref, key) {
  final history = ref.watch(admobHistoryProvider).value;
  if (history == null) return null;
  final data = ref.watch(localDataProvider).value;
  if (data == null) return null;
  // La tabla predeterminada, la misma del Resumen de todas las apps.
  return adsForStoreIn(
      history, data.apps, key.$1, key.$2, key.$3, adsRateTable(data));
});

/// Anuncios de todas las apps en un periodo del Resumen de todas las apps.
final adsPortfolioTotalProvider =
    Provider.family<AdsFigure?, AdsWindow>((ref, window) {
  final history = ref.watch(admobHistoryProvider).value;
  if (history == null) return null;
  final data = ref.watch(localDataProvider).value;
  if (data == null) return null;
  return adsPortfolioTotal(history, data.apps, window, adsRateTable(data));
});

/// Anuncios de una app (iOS y Android) en un periodo, con su tabla.
final adsAppTotalProvider =
    Provider.family<AdsFigure?, (String, AdsWindow)>((ref, key) {
  final history = ref.watch(admobHistoryProvider).value;
  final data = ref.watch(localDataProvider).value;
  final app = data?.apps.where((a) => a.id == key.$1).firstOrNull;
  if (history == null || data == null || app == null) return null;
  return adsPortfolioTotal(
      history, [app], key.$2, adsRateTable(data, app.settings.rateTableId));
});
