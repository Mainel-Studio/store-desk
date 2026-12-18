import 'dart:convert';

import 'core_text.dart';
import 'metrics_history.dart';
import 'overview.dart';

// Microsoft Store: credenciales, apps de la cuenta y las cifras de la API de
// análisis (Microsoft Store services), ya leídas y sin red.
//
// Fuentes (verificadas el 2026-12-18):
// - https://learn.microsoft.com/windows/uwp/monetize/get-app-acquisitions
// - https://learn.microsoft.com/windows/uwp/monetize/get-in-app-acquisitions
// - https://learn.microsoft.com/windows/uwp/monetize/get-app-ratings
// - https://learn.microsoft.com/windows/uwp/monetize/get-all-apps

/// Credencial de Partner Center: una aplicación de Microsoft Entra ID
/// asociada a la cuenta con el rol Manager. Se guarda en el llavero como un
/// único JSON (cuenta `microsoft.credentials`).
class MicrosoftCredentials {
  const MicrosoftCredentials(this.tenantId, this.clientId, this.clientSecret);

  /// ID del inquilino (directorio) de Entra ID.
  final String tenantId;

  /// ID de cliente (aplicación) de Entra ID.
  final String clientId;

  /// Valor de la clave secreta del cliente.
  final String clientSecret;

  /// Lee el JSON guardado. Lanza [CoreFormatException] si falta algo.
  static MicrosoftCredentials parse(String json) {
    Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      throw CoreFormatException(
          const CoreText(CoreCode.notMicrosoftCredentials));
    }
    if (decoded is! Map) {
      throw CoreFormatException(
          const CoreText(CoreCode.notMicrosoftCredentials));
    }
    String field(String k) =>
        '${decoded is Map ? decoded[k] ?? '' : ''}'.trim();
    final c = MicrosoftCredentials(
        field('tenantId'), field('clientId'), field('clientSecret'));
    if (!c.complete) {
      throw CoreFormatException(
          const CoreText(CoreCode.notMicrosoftCredentials));
    }
    return c;
  }

  bool get complete =>
      tenantId.isNotEmpty && clientId.isNotEmpty && clientSecret.isNotEmpty;

  String toJson() => jsonEncode({
        'tenantId': tenantId,
        'clientId': clientId,
        'clientSecret': clientSecret
      });
}

/// Una app de la cuenta de Partner Center.
class MicrosoftApp {
  const MicrosoftApp({
    required this.id,
    required this.name,
    this.packageIdentityName,
    this.published = false,
    this.pendingSubmissionId,
    this.publishedSubmissionId,
  });

  /// Store ID (9N…).
  final String id;
  final String name;

  /// Nombre de identidad del paquete (`Package/Identity/Name`).
  final String? packageIdentityName;

  /// Tiene al menos un envío publicado.
  final bool published;

  /// Envío en curso (sin publicar), si lo hay.
  final String? pendingSubmissionId;

  /// Último envío publicado, si lo hay.
  final String? publishedSubmissionId;

  factory MicrosoftApp.fromJson(Map<String, dynamic> j) => MicrosoftApp(
        id: '${j['id'] ?? ''}',
        name: '${j['primaryName'] ?? ''}',
        packageIdentityName: j['packageIdentityName'] as String?,
        published: j['lastPublishedApplicationSubmission'] is Map,
        pendingSubmissionId:
            (j['pendingApplicationSubmission'] as Map?)?['id']?.toString(),
        publishedSubmissionId:
            (j['lastPublishedApplicationSubmission'] as Map?)?['id']
                ?.toString(),
      );
}

/// Las cifras de un día de una app en Microsoft Store.
class MicrosoftDay {
  const MicrosoftDay(this.day, {this.downloads = 0, this.usd = 0});

  /// Día UTC a medianoche.
  final DateTime day;

  /// Adquisiciones de la app (gratis, de pago, de prueba…).
  final int downloads;

  /// Lo que pagaron los clientes por la app y sus complementos, en US$, sin
  /// impuestos.
  final double usd;
}

/// Lo que devuelve la API de adquisiciones: filas por día y la marca de
/// frescura de los datos.
class MicrosoftFigures {
  const MicrosoftFigures(this.days, {this.freshness});
  final List<MicrosoftDay> days;

  /// `DataFreshnessTimestamp`: hasta cuándo están procesados los datos.
  final DateTime? freshness;

  /// Último día completo: el anterior al de la frescura. Sin frescura, el
  /// último día con filas; null si no hay nada.
  DateTime? get lastDay {
    final f = freshness;
    if (f != null) return DateTime.utc(f.year, f.month, f.day - 1);
    if (days.isEmpty) return null;
    return days.map((d) => d.day).reduce((a, b) => a.isAfter(b) ? a : b);
  }
}

/// Valoraciones de un día: cuántas de cada número de estrellas.
class MicrosoftRatingDay {
  const MicrosoftRatingDay(this.day, this.stars);
  final DateTime day;

  /// `stars[0]` son las de 1 estrella … `stars[4]` las de 5.
  final List<int> stars;

  int get count => stars.fold(0, (a, b) => a + b);
}

DateTime? _day(Object? raw) {
  if (raw is! String) return null;
  final d = DateTime.tryParse(raw);
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

double _num(Object? v) => v is num ? v.toDouble() : 0;

/// Filas de `appacquisitions` o `inappacquisitions` agrupadas por día. Para
/// la app cuentan adquisiciones e importe; para los complementos, solo el
/// importe ([countDownloads] falso). El importe es `purchasePriceUSDAmount`
/// menos `purchaseTaxUSDAmount`: el precio pagado incluye el impuesto.
List<MicrosoftDay> microsoftDaysFrom(List<Map<String, dynamic>> rows,
    {required bool countDownloads}) {
  final byDay = <DateTime, ({int n, double usd})>{};
  for (final r in rows) {
    final day = _day(r['date']);
    if (day == null) continue;
    final n = countDownloads ? _num(r['acquisitionQuantity']).round() : 0;
    final usd =
        _num(r['purchasePriceUSDAmount']) - _num(r['purchaseTaxUSDAmount']);
    final before = byDay[day] ?? (n: 0, usd: 0.0);
    byDay[day] = (n: before.n + n, usd: before.usd + usd);
  }
  final days = byDay.keys.toList()..sort();
  return [
    for (final d in days)
      MicrosoftDay(d, downloads: byDay[d]!.n, usd: byDay[d]!.usd),
  ];
}

/// Suma dos listas de días (app y complementos) en una.
List<MicrosoftDay> mergeMicrosoftDays(
    List<MicrosoftDay> a, List<MicrosoftDay> b) {
  final byDay = <DateTime, MicrosoftDay>{};
  for (final d in [...a, ...b]) {
    final before = byDay[d.day];
    byDay[d.day] = before == null
        ? d
        : MicrosoftDay(d.day,
            downloads: before.downloads + d.downloads, usd: before.usd + d.usd);
  }
  final days = byDay.keys.toList()..sort();
  return [for (final d in days) byDay[d]!];
}

/// Filas de `ratings` agrupadas por día.
List<MicrosoftRatingDay> microsoftRatingDaysFrom(
    List<Map<String, dynamic>> rows) {
  const keys = ['oneStar', 'twoStars', 'threeStars', 'fourStars', 'fiveStars'];
  final byDay = <DateTime, List<int>>{};
  for (final r in rows) {
    final day = _day(r['date']);
    if (day == null) continue;
    final stars = byDay[day] ??= List.filled(5, 0);
    for (final (i, k) in keys.indexed) {
      stars[i] += _num(r[k]).round();
    }
  }
  final days = byDay.keys.toList()..sort();
  return [for (final d in days) MicrosoftRatingDay(d, byDay[d]!)];
}

/// Media y número de valoraciones de todos los [days]; null sin ninguna.
Rating? microsoftRating(Iterable<MicrosoftRatingDay> days) {
  var count = 0, sum = 0;
  for (final d in days) {
    for (var i = 0; i < 5; i++) {
      count += d.stars[i];
      sum += d.stars[i] * (i + 1);
    }
  }
  if (count == 0) return null;
  return Rating(average: sum / count, count: count);
}

/// La puntuación acumulada al final de cada día con valoraciones: lo que el
/// histórico local guarda para que un periodo enseñe la del último día.
List<RatingPoint> microsoftRatingPoints(List<MicrosoftRatingDay> days) {
  final out = <RatingPoint>[];
  var count = 0, sum = 0;
  for (final d in days) {
    for (var i = 0; i < 5; i++) {
      count += d.stars[i];
      sum += d.stars[i] * (i + 1);
    }
    if (count > 0) {
      out.add(RatingPoint(d.day, Rating(average: sum / count, count: count)));
    }
  }
  return out;
}
