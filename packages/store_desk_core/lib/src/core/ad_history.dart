// Histórico de ingresos por anuncios (spec ingresos-admob): lo que dijo
// AdMob de cada app, por día y por moneda, guardado en el dispositivo. Los
// filtros de fechas solo filtran este histórico; nunca piden nada a la red.
//
// Lógica pura: sin disco ni red.

import 'metrics_history.dart';

/// Formato del histórico de anuncios guardado. Otro formato se descarga de
/// nuevo.
const kAdHistoryVersion = 1;

/// AdMob sigue ajustando las ganancias de los últimos días: estos días se
/// enseñan como «estimado» y se vuelven a pedir en cada refresco.
const kAdMobEstimatedDays = 3;

enum AdPlatform { android, ios, other }

/// Una app de la cuenta de AdMob.
class AdApp {
  const AdApp({
    required this.name,
    this.platform = AdPlatform.other,
    this.storeId,
    this.earnings = const MetricSeries(),
  });

  final String name;
  final AdPlatform platform;

  /// Identificador en la tienda que AdMob tiene enlazado: el paquete en
  /// Android o el Apple ID en iOS. Null si la app no está enlazada en AdMob.
  final String? storeId;

  /// Ganancias estimadas por moneda, sin convertir.
  final MetricSeries<Map<String, double>> earnings;

  AdApp merge(AdApp fresh) => AdApp(
        name: fresh.name,
        platform: fresh.platform,
        storeId: fresh.storeId ?? storeId,
        earnings: earnings.merge(fresh.earnings),
      );
}

/// El histórico de una cuenta de AdMob.
class AdHistory {
  const AdHistory({
    required this.publisherId,
    this.apps = const {},
    this.links = const {},
    this.ignored = const {},
    this.syncedAt,
  });

  final String publisherId;

  /// Por identificador de app de AdMob (`ca-app-pub-…~…`).
  final Map<String, AdApp> apps;

  /// Asociaciones hechas a mano: app de AdMob → id de app enlazada.
  final Map<String, String> links;

  /// Apps de AdMob que el usuario ignora (p. ej. ocultas en AdMob): no
  /// cuentan para nada.
  final Set<String> ignored;

  /// Último refresco que terminó, o null si nunca se ha leído.
  final DateTime? syncedAt;

  /// Primer día que aún puede cambiar, o null si nunca se ha leído.
  DateTime? get estimatedFrom {
    final at = syncedAt;
    if (at == null) return null;
    return DateTime.utc(at.year, at.month, at.day - kAdMobEstimatedDays);
  }

  /// Si algún día de [window] aún puede cambiar.
  bool isEstimated(DayWindow window) {
    final from = estimatedFrom;
    return from != null && !window.through.isBefore(from);
  }

  /// Asocia [adAppId] a mano con [linkedAppId] (null quita la asociación).
  /// Asociar a una app deja de ignorarla.
  AdHistory withLink(String adAppId, String? linkedAppId) => AdHistory(
        publisherId: publisherId,
        apps: apps,
        links: {
          for (final e in links.entries)
            if (e.key != adAppId) e.key: e.value,
          if (linkedAppId != null) adAppId: linkedAppId,
        },
        ignored: linkedAppId == null
            ? ignored
            : {
                for (final id in ignored)
                  if (id != adAppId) id
              },
        syncedAt: syncedAt,
      );

  /// Ignora [adAppId] o deja de ignorarla. Ignorar quita su asociación a mano.
  AdHistory withIgnored(String adAppId, bool ignore) => AdHistory(
        publisherId: publisherId,
        apps: apps,
        links: {
          for (final e in links.entries)
            if (!ignore || e.key != adAppId) e.key: e.value,
        },
        ignored: {
          for (final id in ignored)
            if (id != adAppId) id,
          if (ignore) adAppId,
        },
        syncedAt: syncedAt,
      );

  /// Lo guardado con el refresco [fresh] encima. Los enlaces a mano se
  /// conservan siempre.
  AdHistory merge(AdHistory fresh) => AdHistory(
        publisherId: fresh.publisherId,
        apps: {
          ...apps,
          for (final e in fresh.apps.entries)
            e.key: apps[e.key]?.merge(e.value) ?? e.value,
        },
        links: {...links, ...fresh.links},
        ignored: {...ignored, ...fresh.ignored},
        syncedAt: fresh.syncedAt ?? syncedAt,
      );

  // ------------------------------------------------------------------ JSON

  Map<String, Object?> toJson() => {
        'v': kAdHistoryVersion,
        'publisher': publisherId,
        if (syncedAt case final at?) 'syncedAt': at.toUtc().toIso8601String(),
        'apps': {
          for (final MapEntry(:key, :value) in apps.entries)
            key: {
              'name': value.name,
              'platform': value.platform.name,
              if (value.storeId case final id?) 'storeId': id,
              'earnings': amountSeriesToJson(value.earnings),
            },
        },
        if (links.isNotEmpty) 'links': links,
        if (ignored.isNotEmpty) 'ignored': (ignored.toList()..sort()),
      };

  /// Lanza [FormatException] si no es un histórico de esta versión.
  static AdHistory fromJson(Object? json) {
    try {
      final m = json! as Map;
      if (m['v'] != kAdHistoryVersion) {
        throw const FormatException('ad history version');
      }
      final at = m['syncedAt'];
      return AdHistory(
        publisherId: m['publisher']! as String,
        syncedAt: at == null ? null : DateTime.parse(at as String),
        apps: {
          for (final MapEntry(:key, :value) in (m['apps']! as Map).entries)
            key as String: AdApp(
              name: (value as Map)['name'] as String? ?? '',
              platform: AdPlatform.values
                      .where((p) => p.name == value['platform'])
                      .firstOrNull ??
                  AdPlatform.other,
              storeId: value['storeId'] as String?,
              earnings: amountSeriesFromJson(value['earnings']),
            ),
        },
        links: {
          for (final MapEntry(:key, :value)
              in ((m['links'] as Map?) ?? const {}).entries)
            key as String: value as String,
        },
        ignored: {
          for (final id in (m['ignored'] as List?) ?? const []) id as String,
        },
      );
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('invalid ad history: $e');
    }
  }
}
