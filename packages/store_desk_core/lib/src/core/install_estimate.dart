// Estimación de las descargas de Google Play que Google aún no ha publicado
// (spec estimacion-firebase), con las primeras aperturas que cuenta Firebase.
// Nunca se mezcla con el histórico real.
//
// Lógica pura: sin disco ni red.

import 'metrics_history.dart';

/// Formato de lo guardado. Otro formato se descarta y se pide de nuevo.
const kInstallEstimateVersion = 1;

/// Días de Firebase que se piden: los que Google puede tardar y las semanas
/// con las que se comparan las dos cifras.
const kFirstOpenDays = 42;

/// Días publicados con los que se ajusta la estimación.
const kEstimateFitDays = 28;

/// Con menos días o menos aperturas, la proporción sería ruido.
const kEstimateMinFitDays = 7;
const kEstimateMinFitOpens = 20;

/// Una app de Android en una propiedad de Google Analytics.
class AnalyticsApp {
  const AnalyticsApp(
      {required this.property,
      required this.streamId,
      required this.packageName});

  /// `properties/1234`.
  final String property;
  final String streamId;
  final String packageName;

  Map<String, Object?> toJson() =>
      {'property': property, 'stream': streamId, 'package': packageName};

  static AnalyticsApp fromJson(Object? json) {
    final m = json! as Map;
    return AnalyticsApp(
        property: m['property']! as String,
        streamId: m['stream']! as String,
        packageName: m['package']! as String);
  }
}

/// Lo leído de Google Analytics con una cuenta de servicio.
class FirstOpens {
  const FirstOpens({
    this.apps = const [],
    this.opens = const {},
    this.appsReadAt,
    this.syncedAt,
  });

  /// Las apps de Android de las propiedades que ve la cuenta.
  final List<AnalyticsApp> apps;

  /// Primeras aperturas por paquete y día. Un día sin ellas dentro de lo
  /// leído es 0; uno que falta aún no está procesado.
  final Map<String, Map<DateTime, int>> opens;

  final DateTime? appsReadAt;
  final DateTime? syncedAt;

  Map<String, Object?> toJson() => {
        'v': kInstallEstimateVersion,
        if (appsReadAt case final at?)
          'appsReadAt': at.toUtc().toIso8601String(),
        if (syncedAt case final at?) 'syncedAt': at.toUtc().toIso8601String(),
        'apps': [for (final a in apps) a.toJson()],
        'opens': {
          for (final MapEntry(key: pkg, value: days) in opens.entries)
            pkg: {
              for (final MapEntry(key: day, value: n) in days.entries)
                day.toIso8601String().substring(0, 10): n,
            },
        },
      };

  /// Lanza [FormatException] si no es de esta versión o está dañado.
  static FirstOpens fromJson(Object? json) {
    try {
      final m = json! as Map;
      if (m['v'] != kInstallEstimateVersion) {
        throw const FormatException('install estimate version');
      }
      DateTime? at(String key) =>
          m[key] == null ? null : DateTime.parse(m[key] as String);
      return FirstOpens(
        appsReadAt: at('appsReadAt'),
        syncedAt: at('syncedAt'),
        apps: [for (final a in m['apps']! as List) AnalyticsApp.fromJson(a)],
        opens: {
          for (final MapEntry(key: pkg, value: days)
              in (m['opens']! as Map).entries)
            pkg as String: {
              for (final MapEntry(key: day, value: n) in (days as Map).entries)
                DateTime.parse('${day}T00:00:00Z'): (n as num).toInt(),
            },
        },
      );
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('invalid install estimate: $e');
    }
  }
}

/// Las descargas estimadas de los días posteriores al último que ha publicado
/// Google en [published], a partir de las primeras aperturas [opens].
///
/// Una apertura no es una descarga: se multiplica por la proporción entre las
/// dos cifras en los últimos [kEstimateFitDays] días publicados. Sin bastantes
/// días o aperturas para calcularla, queda en 1. Vacío si Google no ha
/// publicado nada todavía: no habría a qué añadirla.
Map<DateTime, double> estimateInstalls(
    MetricSeries<int> published, Map<DateTime, int> opens) {
  if (published.spans.isEmpty || opens.isEmpty) return const {};
  final last = published.spans
      .map((s) => s.through)
      .reduce((a, b) => a.isAfter(b) ? a : b);
  final active = [
    for (final MapEntry(key: day, value: n) in opens.entries)
      if (n > 0) day,
  ];
  if (active.isEmpty) return const {};
  // Antes de su primera apertura la app aún no llevaba Firebase.
  final since = active.reduce((a, b) => a.isBefore(b) ? a : b);
  final floor =
      DateTime.utc(last.year, last.month, last.day - kEstimateFitDays);
  var days = 0, real = 0, seen = 0;
  for (final s in published.spans) {
    final n = opens[s.from];
    if (!s.singleDay || n == null) continue;
    if (!s.from.isAfter(floor) || s.from.isBefore(since)) continue;
    days++;
    real += s.value;
    seen += n;
  }
  final ratio =
      days >= kEstimateMinFitDays && seen >= kEstimateMinFitOpens && real > 0
          ? real / seen
          : 1.0;
  return {
    for (final day in opens.keys.toList()..sort())
      if (day.isAfter(last)) day: opens[day]! * ratio,
  };
}
