// Foto del Overview de una app y todo su cálculo puro: ventanas de 30 días,
// parseo de informes (TSV de Apple, CSV UTF-16 de Google Play, ZIP), sumas,
// conversión a US$ y fusión con la foto previa. Sin disco ni red.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'models.dart';
import 'period_change.dart';
import 'countries.dart' show kFallbackFx;
import 'rate_tables.dart';

// ---------------------------------------------------------------------------
// Modelo
// ---------------------------------------------------------------------------

/// Por qué una cifra se ve en gris.
enum UnavailableReason {
  notLinked,
  notPublished,
  missingVendor,
  missingBucket,
  noPermission,
  noRatings,
  noPeriodData,

  /// La app está enlazada a la tienda, pero la cuenta de la tienda no está
  /// conectada en Ajustes › Cuentas.
  noAccount,
}

/// Una cifra del Overview: un valor, un hueco en gris con su motivo, o un
/// error de la tienda (con el último valor bueno, si lo hay).
sealed class Metric<T> {
  const Metric();

  /// `encode` convierte el valor `T` a algo serializable en JSON.
  Map<String, dynamic> toJson(Object? Function(T) encode) => switch (this) {
        Value<T>(:final value) => {'kind': 'value', 'value': encode(value)},
        Unavailable<T>(:final reason) => {
            'kind': 'unavailable',
            'reason': reason.name,
          },
        Failed<T>(:final status, :final message, :final stale) => {
            'kind': 'failed',
            'status': status,
            'message': message,
            if (stale != null) 'stale': encode(stale as T),
          },
      };

  /// Lanza [FormatException] si el JSON no es una cifra válida.
  static Metric<T> fromJson<T>(Object? json, T Function(Object?) decode) {
    if (json is! Map) throw const FormatException('metric is not an object');
    switch (json['kind']) {
      case 'value':
        return Value<T>(decode(json['value']));
      case 'unavailable':
        final reason = UnavailableReason.values
            .where((r) => r.name == json['reason'])
            .firstOrNull;
        if (reason == null) {
          throw FormatException('unknown reason ${json['reason']}');
        }
        return Unavailable<T>(reason);
      case 'failed':
        final stale = json['stale'];
        return Failed<T>(
          status: switch (json['status']) {
            final num n => n.toInt(),
            _ => throw const FormatException('failed metric without status'),
          },
          message: json['message'] as String? ?? '',
          stale: stale == null ? null : decode(stale),
        );
    }
    throw FormatException('unknown metric kind ${json['kind']}');
  }
}

/// Dato bueno.
final class Value<T> extends Metric<T> {
  final T value;
  const Value(this.value);
}

/// Cifra en gris: no hay dato o no se puede saber.
final class Unavailable<T> extends Metric<T> {
  final UnavailableReason reason;
  const Unavailable(this.reason);
}

/// La tienda respondió con error. [stale] es el último valor bueno.
final class Failed<T> extends Metric<T> {
  final int status;
  final String message;
  final T? stale;
  const Failed({required this.status, required this.message, this.stale});
}

/// Ingresos brutos en US$ y lo que no se pudo convertir (moneda -> importe).
class Revenue {
  final double usd;
  final Map<String, double> unconverted;
  const Revenue({required this.usd, required this.unconverted});

  Map<String, dynamic> toJson() => {'usd': usd, 'unconverted': unconverted};

  factory Revenue.fromJson(Object? json) {
    final m = _asMap(json);
    return Revenue(
      usd: switch (m['usd']) {
        final num n => n.toDouble(),
        // Una foto dañada se salta; nunca se lee como 0 dólares.
        _ => throw const FormatException('revenue without usd'),
      },
      unconverted: {
        for (final e in ((m['unconverted'] as Map?) ?? const {}).entries)
          e.key as String: (e.value as num).toDouble(),
      },
    );
  }
}

/// Puntuación media; [count] es null si la tienda no da el número.
class Rating {
  final double average;
  final int? count;
  const Rating({required this.average, this.count});

  Map<String, dynamic> toJson() =>
      {'average': average, if (count != null) 'count': count};

  factory Rating.fromJson(Object? json) {
    final m = _asMap(json);
    final avg = m['average'];
    if (avg is! num) throw const FormatException('rating without average');
    return Rating(
      average: avg.toDouble(),
      count: (m['count'] as num?)?.toInt(),
    );
  }
}

/// Lo que se ve de una tienda en el Overview.
class StoreOverview {
  final Store store;
  final bool linked;
  final Metric<bool> published;
  final Metric<int> downloads;
  final Metric<Revenue> revenue;
  final Metric<Rating> rating;

  /// Último día con datos (descargas e ingresos).
  final DateTime? dataUntil;

  /// Descargas e ingresos de los 30 días anteriores a la ventana; null si no
  /// se pudieron saber. Solo sirven para comparar con la cifra actual.
  final int? previousDownloads;
  final Revenue? previousRevenue;

  const StoreOverview({
    required this.store,
    required this.linked,
    required this.published,
    required this.downloads,
    required this.revenue,
    required this.rating,
    this.dataUntil,
    this.previousDownloads,
    this.previousRevenue,
  });

  /// Cambio de las descargas frente a los 30 días anteriores; null si la
  /// cifra no está al día o no hay periodo anterior.
  PeriodChange? get downloadsChange => switch ((downloads, previousDownloads)) {
        (Value(:final value), final int before) =>
          PeriodChange.between(value, before),
        _ => null,
      };

  /// Cambio de los ingresos en US\$; null como [downloadsChange], y también
  /// si algún importe no se pudo convertir.
  PeriodChange? get revenueChange => switch ((revenue, previousRevenue)) {
        (Value(:final value), final Revenue before)
            when value.unconverted.isEmpty && before.unconverted.isEmpty =>
          PeriodChange.between(value.usd, before.usd),
        _ => null,
      };

  /// App enlazada a la tienda sin la cuenta conectada: la tarjeta se ve, con
  /// el aviso de conectar la cuenta.
  const StoreOverview.noAccount(this.store)
      : linked = true,
        published = const Unavailable(UnavailableReason.noAccount),
        downloads = const Unavailable(UnavailableReason.noAccount),
        revenue = const Unavailable(UnavailableReason.noAccount),
        rating = const Unavailable(UnavailableReason.noAccount),
        dataUntil = null,
        previousDownloads = null,
        previousRevenue = null;

  /// Tienda sin enlazar: todo en gris, sin fecha de datos.
  const StoreOverview.notLinked(this.store)
      : linked = false,
        published = const Unavailable(UnavailableReason.notLinked),
        downloads = const Unavailable(UnavailableReason.notLinked),
        revenue = const Unavailable(UnavailableReason.notLinked),
        rating = const Unavailable(UnavailableReason.notLinked),
        dataUntil = null,
        previousDownloads = null,
        previousRevenue = null;

  Map<String, dynamic> toJson() => {
        'store': store.name,
        'linked': linked,
        'published': published.toJson((v) => v),
        'downloads': downloads.toJson((v) => v),
        'revenue': revenue.toJson((v) => v.toJson()),
        'rating': rating.toJson((v) => v.toJson()),
        if (dataUntil != null) 'dataUntil': dataUntil!.toIso8601String(),
        if (previousDownloads != null) 'previousDownloads': previousDownloads,
        if (previousRevenue != null)
          'previousRevenue': previousRevenue!.toJson(),
      };

  /// Tolera campos ausentes (una cifra ausente queda en gris «no enlazada»).
  factory StoreOverview.fromJson(Object? json, Store fallback) {
    final m = _asMap(json);
    final storeName = m['store'];
    final store = storeName == null
        ? fallback
        : Store.values.where((s) => s.name == storeName).firstOrNull;
    if (store == null) throw FormatException('unknown store $storeName');
    Metric<T> metric<T>(String key, T Function(Object?) decode) =>
        m[key] == null
            ? Unavailable<T>(UnavailableReason.notLinked)
            : Metric.fromJson<T>(m[key], decode);
    final until = m['dataUntil'];
    // Una foto anterior a la comparación no trae estos campos: sin flecha.
    final previousDownloads = m['previousDownloads'];
    final previousRevenue = m['previousRevenue'];
    return StoreOverview(
      store: store,
      linked: m['linked'] == true,
      published: metric<bool>('published', (v) => v as bool),
      downloads: metric<int>('downloads', (v) => (v as num).toInt()),
      revenue: metric<Revenue>('revenue', Revenue.fromJson),
      rating: metric<Rating>('rating', Rating.fromJson),
      dataUntil: until == null ? null : _parseIsoUtc(until),
      previousDownloads:
          previousDownloads is num ? previousDownloads.toInt() : null,
      previousRevenue:
          previousRevenue == null ? null : Revenue.fromJson(previousRevenue),
    );
  }
}

/// La foto del Overview de una app.
class AppOverview {
  final String appId;
  final StoreOverview apple;
  final StoreOverview google;
  final StoreOverview microsoft;
  final DateTime refreshedAt;

  const AppOverview({
    required this.appId,
    required this.apple,
    required this.google,
    this.microsoft = const StoreOverview.notLinked(Store.microsoft),
    required this.refreshedAt,
  });

  /// Lo de esa tienda.
  StoreOverview of(Store store) => switch (store) {
        Store.apple => apple,
        Store.google => google,
        Store.microsoft => microsoft,
      };

  /// Todas las tiendas, en el orden de [Store.values].
  List<StoreOverview> get stores => [for (final s in Store.values) of(s)];

  /// Solo las tiendas enlazadas: el Resumen no enseña tarjetas vacías.
  List<StoreOverview> get linkedStores => [
        for (final s in stores)
          if (s.linked) s
      ];

  Map<String, dynamic> toJson() => {
        'appId': appId,
        'apple': apple.toJson(),
        'google': google.toJson(),
        'microsoft': microsoft.toJson(),
        'refreshedAt': refreshedAt.toIso8601String(),
      };

  /// Tolera campos ausentes en las tiendas. Un `appId` o `refreshedAt`
  /// inválido, o una cifra mal formada, lanza [FormatException] para que quien
  /// la lee salte la entrada.
  factory AppOverview.fromJson(Map<String, dynamic> json) {
    try {
      final id = json['appId'];
      if (id is! String || id.isEmpty) {
        throw const FormatException('overview without appId');
      }
      return AppOverview(
        appId: id,
        apple: StoreOverview.fromJson(json['apple'] ?? const {}, Store.apple),
        google:
            StoreOverview.fromJson(json['google'] ?? const {}, Store.google),
        microsoft: StoreOverview.fromJson(
            json['microsoft'] ?? const {}, Store.microsoft),
        refreshedAt: _parseIsoUtc(json['refreshedAt']),
      );
    } on FormatException {
      rethrow;
    } on TypeError catch (e) {
      throw FormatException('invalid overview: $e');
    }
  }
}

Map<dynamic, dynamic> _asMap(Object? json) {
  if (json is Map) return json;
  throw FormatException('expected an object, got ${json.runtimeType}');
}

DateTime _parseIsoUtc(Object? v) {
  final t = v is String ? DateTime.tryParse(v) : null;
  if (t == null) throw FormatException('invalid date: $v');
  return t.toUtc();
}

// ---------------------------------------------------------------------------
// Ventana y antigüedad
// ---------------------------------------------------------------------------

/// El día del calendario de [t] tal como lo ve quien lo creó (local o UTC),
/// a medianoche UTC. No se pasa a UTC antes: en UTC+1 correría un día.
DateTime _dayUtc(DateTime t) => DateTime.utc(t.year, t.month, t.day);

/// Los 30 días justo antes de [window30] de [lastDay]: el periodo con el que
/// se compara.
List<DateTime> previousWindow30(DateTime lastDay) {
  final last = _dayUtc(lastDay);
  return window30(DateTime.utc(last.year, last.month, last.day - 30));
}

/// Los 30 días que acaban en [lastDay] (incluido), en UTC a medianoche.
List<DateTime> window30(DateTime lastDay) {
  final last = _dayUtc(lastDay);
  return [
    for (var i = 29; i >= 0; i--)
      DateTime.utc(last.year, last.month, last.day - i),
  ];
}

/// La foto tiene más de 60 minutos.
bool isStale(DateTime refreshedAt, DateTime now) =>
    now.difference(refreshedAt) > const Duration(minutes: 60);

Set<int> _windowKeys(List<DateTime> window) =>
    {for (final w in window) _dayUtc(w).millisecondsSinceEpoch};

// ---------------------------------------------------------------------------
// App Store: informe resumen de ventas (TSV)
// ---------------------------------------------------------------------------

/// Una fila del informe resumen de ventas de Apple.
class AppleSalesRow {
  final String appleId;
  final String parentId;
  final String productType;
  final int units;
  final double customerPrice;
  final String currency;
  final DateTime date;

  /// Código ISO2 de la tienda (`Country Code`); vacío en copias antiguas.
  final String country;

  const AppleSalesRow({
    required this.appleId,
    required this.parentId,
    required this.productType,
    required this.units,
    required this.customerPrice,
    required this.currency,
    required this.date,
    this.country = '',
  });
}

DateTime? _parseUsDate(String s) {
  final p = s.trim().split('/');
  if (p.length != 3) return null;
  final m = int.tryParse(p[0]), d = int.tryParse(p[1]), y = int.tryParse(p[2]);
  if (m == null || d == null || y == null) return null;
  return DateTime.utc(y, m, d);
}

DateTime? _parseIsoDate(String? s) {
  final p = (s ?? '').trim().split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime.utc(y, m, d);
}

/// Parsea el TSV del informe resumen (con fila de cabecera; columnas por
/// nombre). Ignora líneas en blanco y filas ilegibles. Lanza [FormatException]
/// si la cabecera no tiene las columnas esperadas.
List<AppleSalesRow> parseAppleSummary(String tsv) {
  final lines = tsv.split('\n').map((l) => l.replaceAll('\r', ''));
  List<String>? header;
  final out = <AppleSalesRow>[];
  late int iApple, iParent, iType, iUnits, iPrice, iCur, iDate, iCountry;
  for (final line in lines) {
    if (line.trim().isEmpty) continue;
    final cols = line.split('\t');
    if (header == null) {
      header = cols.map((c) => c.trim()).toList();
      int idx(String name) {
        final i = header!.indexOf(name);
        if (i < 0) throw FormatException('missing column $name');
        return i;
      }

      iApple = idx('Apple Identifier');
      iParent = idx('Parent Identifier');
      iType = idx('Product Type Identifier');
      iUnits = idx('Units');
      iPrice = idx('Customer Price');
      iCur = idx('Customer Currency');
      iDate = idx('Begin Date');
      iCountry = header.indexOf('Country Code');
      continue;
    }
    String at(int i) => i >= 0 && i < cols.length ? cols[i].trim() : '';
    final units = int.tryParse(at(iUnits).replaceFirst(RegExp(r'\.0+$'), ''));
    final date = _parseUsDate(at(iDate));
    if (units == null || date == null) continue;
    out.add(AppleSalesRow(
      appleId: at(iApple),
      parentId: at(iParent),
      productType: at(iType),
      units: units,
      customerPrice: double.tryParse(at(iPrice)) ?? 0,
      currency: at(iCur),
      date: date,
      country: at(iCountry).toUpperCase(),
    ));
  }
  return out;
}

const _appleDownloadTypes = {'1', '1F', '1T', 'F1'};

/// Descargas: Σ `Units` de tipos 1, 1F, 1T, F1, con `Units` > 0, de la app y
/// dentro de la ventana.
int appleDownloads(
  List<AppleSalesRow> rows,
  String appId,
  List<DateTime> window,
) {
  final keys = _windowKeys(window);
  var total = 0;
  for (final r in rows) {
    if (r.units > 0 &&
        _appleDownloadTypes.contains(r.productType) &&
        r.appleId == appId &&
        keys.contains(r.date.millisecondsSinceEpoch)) {
      total += r.units;
    }
  }
  return total;
}

/// Ingresos por moneda, menos devoluciones: Σ `Units × Customer Price` de la
/// app o de sus compras (`Parent Identifier` = [sku]). Apple marca una
/// devolución con `Units` o `Customer Price` negativos: resta. Salta precios
/// a cero y las filas con 0 unidades (devoluciones parciales sin importe).
Map<String, double> appleRevenue(
  List<AppleSalesRow> rows,
  String appId,
  String? sku,
  List<DateTime> window,
) {
  final keys = _windowKeys(window);
  final out = <String, double>{};
  for (final r in rows) {
    // Un SKU vacío casaría con todas las filas sin padre (otras apps).
    final mine = r.appleId == appId ||
        (sku != null && sku.isNotEmpty && r.parentId == sku);
    if (r.units == 0 ||
        r.customerPrice == 0 ||
        r.currency.isEmpty ||
        !mine ||
        !keys.contains(r.date.millisecondsSinceEpoch)) {
      continue;
    }
    final amount = (r.units * r.customerPrice).abs();
    final refund = r.units < 0 || r.customerPrice < 0;
    out[r.currency] = (out[r.currency] ?? 0) + (refund ? -amount : amount);
  }
  return out;
}

// ---------------------------------------------------------------------------
// Google Play: informes CSV (UTF-16) y ZIP
// ---------------------------------------------------------------------------

/// Decodifica un CSV de Play Console: UTF-16 con BOM (LE o BE) o, sin BOM,
/// UTF-8. Separado por comas, con comillas dobles. La primera fila es la
/// cabecera; devuelve un mapa por fila.
List<Map<String, String>> decodeUtf16Csv(List<int> bytes) {
  final text = _decodeText(bytes);
  final records = _parseCsv(text);
  if (records.isEmpty) return const [];
  final header = records.first.map((h) => h.trim()).toList();
  return [
    for (final rec in records.skip(1))
      {
        for (var i = 0; i < header.length; i++)
          header[i]: i < rec.length ? rec[i] : '',
      },
  ];
}

String _decodeText(List<int> b) {
  if (b.length >= 2 &&
      ((b[0] == 0xFF && b[1] == 0xFE) || (b[0] == 0xFE && b[1] == 0xFF))) {
    final le = b[0] == 0xFF;
    final units = <int>[];
    for (var i = 2; i + 1 < b.length; i += 2) {
      units.add(le ? b[i] | (b[i + 1] << 8) : (b[i] << 8) | b[i + 1]);
    }
    return String.fromCharCodes(units);
  }
  final start =
      (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) ? 3 : 0;
  return utf8.decode(b.sublist(start), allowMalformed: true);
}

List<List<String>> _parseCsv(String text) {
  final records = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var touched = false;

  void endField() {
    row.add(field.toString());
    field.clear();
  }

  void endRow() {
    endField();
    final blank = row.length == 1 && row.first.trim().isEmpty && !touched;
    if (!blank) records.add(row);
    row = <String>[];
    touched = false;
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      inQuotes = true;
      touched = true;
    } else if (c == ',') {
      touched = true;
      endField();
    } else if (c == '\n') {
      endRow();
    } else if (c == '\r') {
      // CRLF: el \n cierra la fila.
    } else {
      field.write(c);
    }
  }
  if (field.isNotEmpty || row.isNotEmpty || touched) endRow();
  return records;
}

/// Prefer the account's unsegmented report; otherwise use one breakdown,
/// never sum multiple breakdown files for the same app and month.
String? preferredGoogleOverviewReport(Iterable<String> names) {
  final csv = names.where((name) => name.endsWith('.csv'));
  return csv.where((name) => name.endsWith('_overview.csv')).firstOrNull ??
      csv.firstOrNull;
}

/// Identity of one charge across Google sales archives.
typedef GoogleChargeKey = (
  String,
  String,
  String,
  String,
  String,
  String,
  String
);

/// A late charge may be present in the following month's ZIP too: false
/// when an identical identified charge was already counted from another
/// [archive]. Rows without an order number always count.
bool isFirstGoogleCharge(Map<String, String> row, String archive,
    Map<GoogleChargeKey, String> seen) {
  final order = row['Order Number']?.trim();
  if (order == null || order.isEmpty) return true;
  final key = (
    order,
    row['Package ID'] ?? '',
    row['SKU ID'] ?? '',
    row['Order Charged Date'] ?? '',
    (row['Currency of Sale'] ?? '').trim(),
    (row['Charged Amount'] ?? '').trim(),
    // Un cargo y su devolución comparten pedido: no son la misma fila.
    (row['Financial Status'] ?? '').trim().toLowerCase(),
  );
  return seen.putIfAbsent(key, () => archive) == archive;
}

/// Columna de las descargas de Google: todas las instalaciones («Eventos de
/// instalación» en Play Console), también reinstalaciones y segundos
/// dispositivos. `Daily Device Installs` solo cuenta dispositivos nuevos y
/// `Daily User Installs` la primera instalación de cada cuenta: las dos se
/// quedan cortas. `Total User Installs` viene a 0 en los informes actuales.
const kGoogleInstallsColumn = 'Install events';

/// Instalaciones: Σ [kGoogleInstallsColumn] de las filas cuya `Date` cae en la
/// ventana, y el último día presente en el informe.
({int installs, DateTime? lastDay}) googleInstalls(
  List<Map<String, String>> rows,
  List<DateTime> window,
) {
  final keys = _windowKeys(window);
  var total = 0;
  DateTime? last;
  for (final r in rows) {
    final date = _parseIsoDate(r['Date']);
    if (date == null) continue;
    if (last == null || date.isAfter(last)) last = date;
    if (keys.contains(date.millisecondsSinceEpoch)) {
      total += int.tryParse((r[kGoogleInstallsColumn] ?? '').trim()) ?? 0;
    }
  }
  return (installs: total, lastDay: last);
}

/// Puntuación: `Total Average Rating` de la última fila (por fecha) con valor.
/// Google no da el número de valoraciones.
Rating? googleRating(List<Map<String, String>> rows) {
  DateTime? bestDate;
  double? best;
  for (final r in rows) {
    final raw = (r['Total Average Rating'] ?? '').trim();
    final date = _parseIsoDate(r['Date']);
    final value = double.tryParse(raw.replaceAll(',', '.'));
    if (raw.isEmpty || date == null || value == null) continue;
    if (bestDate == null || !date.isBefore(bestDate)) {
      bestDate = date;
      best = value;
    }
  }
  return best == null ? null : Rating(average: best);
}

/// Importe de una fila de ventas de Google con signo: positivo si es un
/// cargo, negativo si es una devolución (total, parcial o contracargo). Null
/// en cualquier otro estado o sin importe válido.
double? googleSignedAmount(Map<String, String> row) {
  final status = row['Financial Status']?.trim().toLowerCase() ?? '';
  final amount = _googleMoney(row['Charged Amount']);
  if (amount == null) return null;
  if (status == 'charged') return amount.abs();
  if (status.contains('refund') || status.contains('chargeback')) {
    return -amount.abs();
  }
  return null;
}

/// Ingresos por moneda, menos devoluciones: Σ [googleSignedAmount] de las
/// filas del paquete con `Order Charged Date` en la ventana. Una devolución
/// cuenta en el día del cargo que devuelve.
Map<String, double> googleRevenue(
  List<Map<String, String>> rows,
  String pkg,
  List<DateTime> window,
) {
  final keys = _windowKeys(window);
  final out = <String, double>{};
  for (final r in rows) {
    if (r['Package ID'] != pkg) continue;
    final date = _parseIsoDate(r['Order Charged Date']);
    final amount = googleSignedAmount(r);
    final cur = (r['Currency of Sale'] ?? '').trim();
    if (date == null ||
        amount == null ||
        cur.isEmpty ||
        !keys.contains(date.millisecondsSinceEpoch)) {
      continue;
    }
    out[cur] = (out[cur] ?? 0) + amount;
  }
  return out;
}

// Estimated Sales CSV uses an English decimal point and may group thousands.
final _googleMoneyPattern =
    RegExp(r'^[+-]?(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d+)?$');

double? _googleMoney(String? raw) {
  final value = raw?.trim();
  if (value == null || !_googleMoneyPattern.hasMatch(value)) return null;
  final amount = double.tryParse(value.replaceAll(',', ''));
  return amount != null && amount.isFinite ? amount : null;
}

/// Lee un ZIP por su directorio central. Soporta método 0 (sin comprimir) y 8
/// (deflate); cualquier otro lanza [FormatException].
Map<String, List<int>> unzipEntries(
  List<int> bytes, {
  bool Function(String name)? include,
  int? maxDecodedBytes,
}) {
  if (maxDecodedBytes != null && bytes.length > maxDecodedBytes) {
    throw const FormatException('report ZIP is too large');
  }
  final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final bd = ByteData.sublistView(data);
  int u16(int o) => bd.getUint16(o, Endian.little);
  int u32(int o) => bd.getUint32(o, Endian.little);

  var eocd = -1;
  for (var i = data.length - 22; i >= 0; i--) {
    if (u32(i) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) throw const FormatException('not a zip: no end record');

  try {
    final count = u16(eocd + 10);
    var p = u32(eocd + 16);
    final out = <String, List<int>>{};
    var decodedBytes = 0;
    for (var n = 0; n < count; n++) {
      if (u32(p) != 0x02014b50) {
        throw const FormatException('bad central directory');
      }
      final method = u16(p + 10);
      final compSize = u32(p + 20);
      final decodedSize = u32(p + 24);
      final nameLen = u16(p + 28);
      final extraLen = u16(p + 30);
      final commentLen = u16(p + 32);
      final local = u32(p + 42);
      final name = utf8.decode(data.sublist(p + 46, p + 46 + nameLen),
          allowMalformed: true);
      p += 46 + nameLen + extraLen + commentLen;

      if (name.endsWith('/') || (include != null && !include(name))) continue;
      if (maxDecodedBytes != null &&
          decodedBytes + decodedSize > maxDecodedBytes) {
        throw const FormatException('report ZIP exceeds decoded limit');
      }
      if (u32(local) != 0x04034b50) {
        throw const FormatException('bad local header');
      }
      final start = local + 30 + u16(local + 26) + u16(local + 28);
      final raw = data.sublist(start, start + compSize);
      switch (method) {
        case 0:
          out[name] = raw;
        case 8:
          if (maxDecodedBytes == null) {
            out[name] = ZLibDecoder(raw: true).convert(raw);
          } else {
            final sink = _ZipByteLimit(maxDecodedBytes - decodedBytes);
            final decoder = ZLibDecoder(raw: true).startChunkedConversion(sink);
            const chunkSize = 8192;
            for (var offset = 0; offset < raw.length; offset += chunkSize) {
              final end = offset + chunkSize < raw.length
                  ? offset + chunkSize
                  : raw.length;
              decoder.add(raw.sublist(offset, end));
            }
            decoder.close();
            out[name] = sink.bytes.takeBytes();
          }
        default:
          throw FormatException('unsupported zip method $method in $name');
      }
      decodedBytes += out[name]!.length;
      if (maxDecodedBytes != null && decodedBytes > maxDecodedBytes) {
        throw const FormatException('report ZIP exceeds decoded limit');
      }
    }
    return out;
  } on RangeError catch (e) {
    throw FormatException('truncated zip: $e');
  } on FileSystemException catch (e) {
    throw FormatException('corrupt zip entry: ${e.message}');
  }
}

// ---------------------------------------------------------------------------
class _ZipByteLimit implements Sink<List<int>> {
  _ZipByteLimit(this.limit);
  final int limit;
  final bytes = BytesBuilder();
  @override
  void add(List<int> data) {
    if (bytes.length + data.length > limit) {
      throw const FormatException('report ZIP exceeds decoded limit');
    }
    bytes.add(data);
  }

  @override
  void close() {}
}

// Conversión y fusión
// ---------------------------------------------------------------------------

/// Suma importes en US$: USD directo; el resto `importe / fx`. Una moneda sin
/// tipo (o con tipo no positivo) va aparte, sin sumar.
Revenue sumUsd(Map<String, double> amounts, RateTableVersion table) {
  var usd = 0.0;
  final unconverted = <String, double>{};
  for (final e in amounts.entries) {
    if (e.key == 'USD') {
      usd += e.value;
      continue;
    }
    final fx = table.fx[e.key] ?? kFallbackFx[e.key];
    if (fx == null || fx <= 0) {
      unconverted[e.key] = e.value;
    } else {
      usd += e.value / fx;
    }
  }
  return Revenue(usd: usd, unconverted: unconverted);
}

Metric<T> _mergeMetric<T>(Metric<T>? previous, Metric<T> fresh) {
  if (fresh is! Failed<T>) return fresh;
  final T? stale = switch (previous) {
    Value<T>(:final value) => value,
    Failed<T>(:final stale) => stale,
    _ => null,
  };
  if (stale == null) return fresh;
  return Failed<T>(status: fresh.status, message: fresh.message, stale: stale);
}

StoreOverview _mergeStore(StoreOverview? p, StoreOverview f) => StoreOverview(
      store: f.store,
      linked: f.linked,
      published: _mergeMetric(p?.published, f.published),
      downloads: _mergeMetric(p?.downloads, f.downloads),
      revenue: _mergeMetric(p?.revenue, f.revenue),
      rating: _mergeMetric(p?.rating, f.rating),
      // Si ni descargas ni ingresos traen dato nuevo y alguna falló, la cifra
      // que se ve es la previa: su fecha también. Si alguna trae dato, manda
      // la nueva.
      dataUntil: f.downloads is! Value &&
              f.revenue is! Value &&
              (f.downloads is Failed || f.revenue is Failed)
          ? (p?.dataUntil ?? f.dataUntil)
          : f.dataUntil,
      // Solo se compara una cifra al día: un valor antiguo no lleva flecha.
      previousDownloads: f.previousDownloads,
      previousRevenue: f.previousRevenue,
    );

/// Fusiona la foto nueva con la previa: una cifra que falló conserva como
/// `stale` el último valor bueno.
AppOverview mergeOverview(AppOverview? previous, AppOverview fresh) =>
    AppOverview(
      appId: fresh.appId,
      apple: _mergeStore(previous?.apple, fresh.apple),
      google: _mergeStore(previous?.google, fresh.google),
      microsoft: _mergeStore(previous?.microsoft, fresh.microsoft),
      refreshedAt: fresh.refreshedAt,
    );
