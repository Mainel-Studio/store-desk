// Ingresos por anuncios (spec ingresos-admob): refresco del histórico de
// AdMob y cifras por app enlazada. El refresco es lo único que pide algo a
// la red; las cifras solo filtran lo guardado.

import '../core/ad_history.dart';
import '../core/metrics_history.dart';
import '../core/models.dart';
import '../ports/ad_revenue_source.dart';

/// Años de histórico que se piden la primera vez.
const kAdMobHistoryYears = 3;

/// Lo que dejó un refresco: el histórico, ya combinado con el guardado, y el
/// fallo si lo hubo (entonces el histórico es el guardado, sin tocar).
typedef AdSync = ({AdHistory history, Object? error});

DateTime _utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Trae de [source] los días que faltan o aún pueden cambiar y los combina
/// con [saved]. La primera vez, [kAdMobHistoryYears] años.
Future<AdSync> syncAds(AdRevenueSource source, AdHistory? saved,
    {required String publisherId, required DateTime now}) async {
  // AdMob cuenta los días en la zona de la cuenta (a menudo, hora del
  // Pacífico): con 12 horas de margen nunca se pide un día que allí aún no
  // ha empezado.
  final today = _utcDay(now.toUtc().subtract(const Duration(hours: 12)));
  final base = saved != null && saved.publisherId == publisherId ? saved : null;
  final from = base?.estimatedFrom ??
      DateTime.utc(today.year - kAdMobHistoryYears, today.month, today.day);
  final start = from.isAfter(today) ? today : from;
  try {
    final apps = await source.listApps();
    final rows = await source.networkReport(start, today);
    final byApp = <String, Map<DateTime, Map<String, double>>>{};
    final names = <String, String>{};
    for (final r in rows) {
      final days = byApp.putIfAbsent(r.appId, () => {});
      final amounts = days.putIfAbsent(r.day, () => {});
      amounts.update(r.currency, (v) => v + r.amount, ifAbsent: () => r.amount);
      if (r.appName case final n? when n.isNotEmpty) names[r.appId] = n;
    }
    final ids = {...apps.keys, ...byApp.keys};
    final fresh = <String, AdApp>{};
    for (final id in ids) {
      final info = apps[id] ?? base?.apps[id];
      final days = byApp[id] ?? const {};
      fresh[id] = AdApp(
        name: info?.name.isNotEmpty == true ? info!.name : (names[id] ?? id),
        platform: info?.platform ?? AdPlatform.other,
        storeId: info?.storeId,
        earnings: MetricSeries(spans: [
          // AdMob no da filas de los días sin ganancias: son 0, no «sin dato».
          for (var d = start;
              !d.isAfter(today);
              d = DateTime.utc(d.year, d.month, d.day + 1))
            Span(d, d, days[d] ?? const <String, double>{}),
        ]),
      );
    }
    final update =
        AdHistory(publisherId: publisherId, apps: fresh, syncedAt: now);
    return (history: base?.merge(update) ?? update, error: null);
  } catch (e) {
    return (history: base ?? AdHistory(publisherId: publisherId), error: e);
  }
}

/// La cifra de anuncios de una app enlazada en un periodo.
class AdFigure {
  const AdFigure(this.figure,
      {this.estimated = false, this.sources = const []});

  /// Importes por moneda, sin convertir.
  final PeriodFigure<Map<String, double>> figure;

  /// Algún día del periodo aún puede cambiar.
  final bool estimated;

  /// Apps de AdMob que suman en esta cifra.
  final List<String> sources;
}

typedef AdRevenue = ({
  Map<String, AdFigure> byApp,
  Map<String, AdApp> unassigned,
});

/// La app enlazada de cada app de AdMob: la asociación a mano si apunta a
/// una app que existe; si no, la que tiene su id de tienda.
String? linkedAppFor(
    String adAppId, AdApp app, AdHistory history, List<LinkedApp> apps) {
  final manual = history.links[adAppId];
  if (manual != null) {
    return apps.any((a) => a.id == manual) ? manual : null;
  }
  final store = app.storeId;
  if (store == null || store.isEmpty) return null;
  for (final a in apps) {
    final match = switch (app.platform) {
      AdPlatform.android => a.googlePackage == store,
      AdPlatform.ios => a.appleAppId == store,
      AdPlatform.other => a.googlePackage == store || a.appleAppId == store,
    };
    if (match) return a.id;
  }
  return null;
}

/// Ingresos por anuncios de cada app enlazada en [window], y las apps de
/// AdMob que no se han podido asociar.
AdRevenue adRevenueByApp(
    AdHistory history, List<LinkedApp> apps, DayWindow window) {
  final groups = <String, List<String>>{};
  final unassigned = <String, AdApp>{};
  for (final MapEntry(:key, :value) in history.apps.entries) {
    if (history.ignored.contains(key)) continue;
    final linked = linkedAppFor(key, value, history, apps);
    if (linked == null) {
      unassigned[key] = value;
    } else {
      groups.putIfAbsent(linked, () => []).add(key);
    }
  }
  final estimated = history.isEstimated(window);
  return (
    byApp: {
      for (final MapEntry(:key, :value) in groups.entries)
        key: _combine(value, history, window, estimated),
    },
    unassigned: unassigned,
  );
}

/// Ingresos por anuncios de cada app enlazada en [window], separados por la
/// plataforma de AdMob de cada app de AdMob (iOS, Android u otra). Las
/// ignoradas y las sin asociar no entran. Solo tiene entrada la plataforma que
/// tiene alguna app de AdMob enlazada.
Map<String, Map<AdPlatform, AdFigure>> adRevenueByAppPlatform(
    AdHistory history, List<LinkedApp> apps, DayWindow window) {
  final groups = <String, Map<AdPlatform, List<String>>>{};
  for (final MapEntry(:key, :value) in history.apps.entries) {
    if (history.ignored.contains(key)) continue;
    final linked = linkedAppFor(key, value, history, apps);
    if (linked == null) continue;
    groups
        .putIfAbsent(linked, () => {})
        .putIfAbsent(value.platform, () => [])
        .add(key);
  }
  final estimated = history.isEstimated(window);
  return {
    for (final MapEntry(key: app, value: byPlatform) in groups.entries)
      app: {
        for (final MapEntry(key: platform, value: ids) in byPlatform.entries)
          platform: _combine(ids, history, window, estimated),
      },
  };
}

/// Anuncios del portafolio por tramo de días (el resumen de los widgets): la
/// suma, en su moneda, de las apps de AdMob enlazadas de iOS y Android. Las
/// mismas reglas que [adRevenueByAppPlatform]: sin ignoradas, sin asignar ni
/// otras plataformas. Un tramo sin ganancias es 0, no un tramo ausente.
Map<(DateTime, DateTime), Map<String, double>> adEarningsBySpan(
    AdHistory history, List<LinkedApp> apps) {
  final out = <(DateTime, DateTime), Map<String, double>>{};
  for (final MapEntry(:key, :value) in history.apps.entries) {
    if (history.ignored.contains(key)) continue;
    if (value.platform == AdPlatform.other) continue;
    if (linkedAppFor(key, value, history, apps) == null) continue;
    for (final s in value.earnings.spans) {
      out.update((s.from, s.through), (v) => addAmounts(v, s.value),
          ifAbsent: () => s.value);
    }
  }
  return out;
}

AdFigure _combine(
    List<String> ids, AdHistory history, DayWindow window, bool estimated) {
  Map<String, double>? total;
  var partial = false;
  DateTime? through;
  for (final id in ids) {
    final f = filterSeries(history.apps[id]!.earnings, window, addAmounts);
    if (f.value case final v?) total = total == null ? v : addAmounts(total, v);
    partial |= f.partial;
    if (f.through case final t? when through == null || t.isBefore(through)) {
      through = t;
    }
  }
  return AdFigure(
    PeriodFigure(value: total, partial: partial, through: through),
    estimated: estimated,
    sources: ids,
  );
}
