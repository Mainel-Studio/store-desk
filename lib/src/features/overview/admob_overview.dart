import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../providers.dart';
import '../accounts/admob_association.dart';

// Ingresos por anuncios de una app en los 30 días de su Resumen (spec
// admob-ciclo2, CA2). Solo lee lo guardado en el histórico de AdMob; sin
// cuenta enlazada, no hay cifra.

/// Lo que AdMob dice de una app en 30 días, en US$ (y otras monedas sin
/// convertir, igual que las ventas).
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

  /// Lo mismo en los 30 días anteriores; null si no hay datos.
  final double? previousUsd;

  /// Algún día del periodo aún puede cambiar.
  final bool estimated;
}

DateTime _back(DateTime through, int days) =>
    DateTime.utc(through.year, through.month, through.day - days);

/// La cifra de anuncios de [appId] en los 30 días que acaban en [through]
/// (y en los 30 anteriores). Null si la app no tiene anuncios enlazados.
AdsFigure? adsFigureFor(
    AdHistory history, List<LinkedApp> apps, String appId, DateTime through) {
  final current = (from: _back(through, 29), through: through);
  final previous = (from: _back(through, 59), through: _back(through, 30));
  final now = adRevenueByApp(history, apps, current).byApp[appId];
  if (now == null) return null;
  final amounts = now.figure.value;
  final before =
      adRevenueByApp(history, apps, previous).byApp[appId]?.figure.value;
  return AdsFigure(
    usd: amounts == null ? null : (amounts['USD'] ?? 0),
    unconverted: {
      for (final e in (amounts ?? const {}).entries)
        if (e.key != 'USD') e.key: e.value,
    },
    previousUsd: before == null ? null : (before['USD'] ?? 0),
    estimated: now.estimated,
  );
}

/// Anuncios de una app para el Resumen que acaba en un día. Null sin cuenta
/// de AdMob o sin app enlazada.
final adsForAppProvider =
    Provider.family<AdsFigure?, (String, DateTime)>((ref, key) {
  final history = ref.watch(admobHistoryProvider).valueOrNull;
  if (history == null) return null;
  final apps = ref.watch(localDataProvider).valueOrNull?.apps ?? const [];
  return adsFigureFor(history, apps, key.$1, key.$2);
});
