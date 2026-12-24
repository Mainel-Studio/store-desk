import '../core/install_estimate.dart';
import '../core/metrics_history.dart';
import '../core/models.dart';
import '../ports/first_opens_source.dart';

/// Las tiendas que se estiman: Firebase no mide apps de Microsoft Store.
const kEstimatedStores = [Store.apple, Store.google];

/// Cómo se llama [app] en Google Analytics; null si no está en [store].
StoreApp? _inAnalytics(LinkedApp app, Store store) {
  final id = switch (store) {
    Store.apple => app.appleAppId == null ? null : app.bundleId,
    Store.google => app.googlePackage,
    Store.microsoft => null,
  };
  return id == null || id.isEmpty ? null : (store, id);
}

/// Si [opens] tiene primeras aperturas de [app] en [store].
bool hasFirstOpens(FirstOpens? opens, LinkedApp app, Store store) =>
    opens?.opens.containsKey(_inAnalytics(app, store)) ?? false;

/// Cada cuánto se vuelven a buscar las apps en Google Analytics sin que nadie
/// lo pida: cambian muy poco.
const kAnalyticsAppsLife = Duration(hours: 24);

/// Lee de [source] las primeras aperturas de [apps]. Una propiedad que
/// falla conserva lo que ya se sabía de ella en [previous] y su fallo va en
/// `error`; si no se pudo leer ni la lista de propiedades, lanza.
Future<({FirstOpens data, Object? error})> syncFirstOpens({
  required FirstOpensSource source,
  required Iterable<LinkedApp> apps,
  required DateTime now,
  FirstOpens? previous,
  bool force = false,
}) async {
  final before = previous ?? const FirstOpens();
  Object? error;
  final wanted = {
    for (final a in apps)
      for (final store in kEstimatedStores)
        if (_inAnalytics(a, store) case final id?) id,
  };
  var streamed = before.apps;
  var readAt = before.appsReadAt;
  if (force || readAt == null || now.difference(readAt) > kAnalyticsAppsLife) {
    final found = <AnalyticsApp>[];
    for (final property in await source.properties()) {
      try {
        found.addAll(await source.apps(property));
      } catch (e) {
        error ??= e;
        found.addAll(before.apps.where((a) => a.property == property));
      }
    }
    streamed = found;
    readAt = now;
  }
  final byProperty = <String, List<AnalyticsApp>>{};
  for (final a in streamed) {
    if (wanted.contains(a.app)) {
      (byProperty[a.property] ??= []).add(a);
    }
  }
  final opens = <StoreApp, Map<DateTime, int>>{};
  int total(Map<DateTime, int> days) => days.values.fold(0, addCounts);
  // La misma app en dos proyectos de Firebase está medida dos veces:
  // vale la medida con más aperturas.
  void keep(StoreApp app, Map<DateTime, int> days) {
    final other = opens[app];
    if (other == null || total(days) > total(other)) opens[app] = days;
  }

  for (final MapEntry(key: property, value: streams) in byProperty.entries) {
    try {
      final counts = await source.firstOpens(
          property, {for (final a in streams) a.streamId}, kFirstOpenDays);
      for (final a in streams) {
        if (counts[a.streamId] case final days?) keep(a.app, days);
      }
    } catch (e) {
      error ??= e;
      for (final a in streams) {
        if (before.opens[a.app] case final days?) {
          keep(a.app, days);
        }
      }
    }
  }
  return (
    data: FirstOpens(
        apps: streamed, opens: opens, appsReadAt: readAt, syncedAt: now),
    error: error
  );
}

/// Las descargas estimadas de un periodo, para sumarlas a las publicadas y
/// decir cuántas son.
class EstimatedDownloads {
  const EstimatedDownloads({
    required this.value,
    required this.from,
    required this.through,
    required this.apps,
    required this.of,
  });
  final int value;
  final DateTime from;
  final DateTime through;

  /// Cuántas apps de la tienda tienen estimación, de [of].
  final int apps;
  final int of;
}

/// Las descargas estimadas por ficha y día. La ficha es la del histórico: el
/// id de Apple o el package de Google.
Map<StoreApp, Map<DateTime, double>> estimatesByProduct(
    Iterable<MetricsHistory> histories,
    FirstOpens? opens,
    Iterable<LinkedApp> apps) {
  final out = <StoreApp, Map<DateTime, double>>{};
  if (opens == null) return out;
  for (final history in histories) {
    for (final app in apps) {
      final id = app.idIn(history.store);
      final product = history.products[id];
      final days = opens.opens[_inAnalytics(app, history.store)];
      if (id == null || product == null || days == null) continue;
      out[(history.store, id)] = estimateInstalls(product.downloads, days);
    }
  }
  return out;
}

/// Suma las estimaciones de [apps] en [store] dentro de [window]; null si no
/// hay.
EstimatedDownloads? sumEstimates(Iterable<LinkedApp> apps, Store store,
    Map<StoreApp, Map<DateTime, double>> estimates, DayWindow window) {
  final ids = {
    for (final a in apps)
      if (a.idIn(store) case final id? when id.isNotEmpty) id,
  };
  var total = 0, counted = 0;
  DateTime? from, through;
  for (final id in ids) {
    var any = false;
    var own = 0.0;
    for (final MapEntry(key: day, value: n)
        in (estimates[(store, id)] ?? const <DateTime, double>{}).entries) {
      if (day.isBefore(window.from) || day.isAfter(window.through)) continue;
      any = true;
      own += n;
      if (from == null || day.isBefore(from)) from = day;
      if (through == null || day.isAfter(through)) through = day;
    }
    if (any) counted++;
    // Redondeada por app: el total es la suma de lo que se ve en cada una.
    total += own.round();
  }
  if (from == null || through == null) return null;
  return EstimatedDownloads(
      value: total,
      from: from,
      through: through,
      apps: counted,
      of: ids.length);
}
