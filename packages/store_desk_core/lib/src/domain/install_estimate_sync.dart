import '../core/install_estimate.dart';
import '../core/metrics_history.dart';
import '../core/models.dart';
import '../ports/first_opens_source.dart';

/// Cada cuánto se vuelven a buscar las apps en Google Analytics sin que nadie
/// lo pida: cambian muy poco.
const kAnalyticsAppsLife = Duration(hours: 24);

/// Lee de [source] las primeras aperturas de [packages]. Una propiedad que
/// falla conserva lo que ya se sabía de ella en [previous] y su fallo va en
/// `error`; si no se pudo leer ni la lista de propiedades, lanza.
Future<({FirstOpens data, Object? error})> syncFirstOpens({
  required FirstOpensSource source,
  required Set<String> packages,
  required DateTime now,
  FirstOpens? previous,
  bool force = false,
}) async {
  final before = previous ?? const FirstOpens();
  Object? error;
  var apps = before.apps;
  var readAt = before.appsReadAt;
  if (force || readAt == null || now.difference(readAt) > kAnalyticsAppsLife) {
    final found = <AnalyticsApp>[];
    for (final property in await source.properties()) {
      try {
        found.addAll(await source.androidApps(property));
      } catch (e) {
        error ??= e;
        found.addAll(before.apps.where((a) => a.property == property));
      }
    }
    apps = found;
    readAt = now;
  }
  final byProperty = <String, List<AnalyticsApp>>{};
  for (final a in apps) {
    if (packages.contains(a.packageName)) {
      (byProperty[a.property] ??= []).add(a);
    }
  }
  final opens = <String, Map<DateTime, int>>{};
  int total(Map<DateTime, int> days) => days.values.fold(0, addCounts);
  // El mismo paquete en dos proyectos de Firebase es la misma app medida dos
  // veces: vale la medida con más aperturas.
  void keep(String pkg, Map<DateTime, int> days) {
    final other = opens[pkg];
    if (other == null || total(days) > total(other)) opens[pkg] = days;
  }

  for (final MapEntry(key: property, value: streams) in byProperty.entries) {
    try {
      final counts = await source.firstOpens(
          property, {for (final a in streams) a.streamId}, kFirstOpenDays);
      for (final a in streams) {
        if (counts[a.streamId] case final days?) keep(a.packageName, days);
      }
    } catch (e) {
      error ??= e;
      for (final a in streams) {
        if (before.opens[a.packageName] case final days?) {
          keep(a.packageName, days);
        }
      }
    }
  }
  return (
    data:
        FirstOpens(apps: apps, opens: opens, appsReadAt: readAt, syncedAt: now),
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

  /// Cuántas apps de Google Play tienen estimación, de [of].
  final int apps;
  final int of;
}

/// Las descargas estimadas por paquete y día.
Map<String, Map<DateTime, double>> estimatesByPackage(
        MetricsHistory? google, FirstOpens? opens) =>
    {
      if (google != null && opens != null)
        for (final MapEntry(key: pkg, value: days) in opens.opens.entries)
          if (google.products[pkg] case final product?)
            pkg: estimateInstalls(product.downloads, days),
    };

/// Suma las estimaciones de [apps] dentro de [window]; null si no hay.
EstimatedDownloads? sumEstimates(Iterable<LinkedApp> apps,
    Map<String, Map<DateTime, double>> estimates, DayWindow window) {
  final packages = {
    for (final a in apps)
      if (a.googlePackage case final pkg? when pkg.isNotEmpty) pkg,
  };
  var total = 0, counted = 0;
  DateTime? from, through;
  for (final pkg in packages) {
    var any = false;
    var own = 0.0;
    for (final MapEntry(key: day, value: n)
        in (estimates[pkg] ?? const <DateTime, double>{}).entries) {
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
      of: packages.length);
}
