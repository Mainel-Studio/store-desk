import '../core/local_data.dart';
import '../core/microsoft_reports.dart';
import '../core/models.dart';
import '../core/overview.dart';
import '../core/rate_tables.dart';
import '../core/api_exception.dart';
import 'report_library.dart';
import '../ports/store_readers.dart';

/// Días hacia atrás, desde ayer, en los que se busca el último informe de
/// ventas de Apple.
const kAppleReportLookback = 7;

/// Peticiones simultáneas de informes diarios a Apple.
const _appleConcurrency = 4;

const _applePublished = {'READY_FOR_DISTRIBUTION', 'READY_FOR_SALE'};
const _googlePublished = {'completed', 'inProgress'};

/// Lee el Resumen de una app en las dos tiendas y lo fusiona con la foto
/// previa. Nunca lanza: cada fallo queda dentro de su cifra (CA-10).
Future<AppOverview> refreshOverview({
  required LinkedApp app,
  required LocalData data,
  required AppleReportsSource? asc,
  required GoogleReportsSource? play,
  MicrosoftReportsSource? microsoft,
  required DateTime now,
  AppOverview? previous,
  ReportLibrary? reports,
}) async {
  final library = reports ?? ReportLibrary(clock: () => now);
  final rates = data.ratesFor(app.settings.rateTableId);
  final table = RateTableVersion(
      number: rates.version, date: now, plr: rates.plr, fx: rates.fx);
  final appleId = app.appleAppId;
  final pkg = app.googlePackage;
  final storeId = app.microsoftStoreId;
  // Sin id, la app no está en esa tienda; con id y sin cuenta, la tarjeta
  // se ve con el aviso de conectar la cuenta.
  final results = await Future.wait([
    appleId == null
        ? Future.value(const StoreOverview.notLinked(Store.apple))
        : asc == null
            ? Future.value(const StoreOverview.noAccount(Store.apple))
            : _apple(library, asc, appleId, data.appleVendorNumber, table, now),
    pkg == null
        ? Future.value(const StoreOverview.notLinked(Store.google))
        : play == null
            ? Future.value(const StoreOverview.noAccount(Store.google))
            : _google(library, play, pkg, data.googleReportsBucket, table, now),
    storeId == null || storeId.isEmpty
        ? Future.value(const StoreOverview.notLinked(Store.microsoft))
        : microsoft == null
            ? Future.value(const StoreOverview.noAccount(Store.microsoft))
            : _microsoft(microsoft, storeId, now),
  ]);
  return mergeOverview(
    previous,
    AppOverview(
      appId: app.id,
      apple: results[0],
      google: results[1],
      microsoft: results[2],
      refreshedAt: now,
    ),
  );
}

/// Ayer, como día UTC con los campos de la fecha local.
DateTime _yesterday(DateTime now) =>
    DateTime.utc(now.year, now.month, now.day - 1);

/// Largo máximo del mensaje de error que se guarda en la foto.
const kMaxFailureMessage = 300;

/// Convierte un fallo en su cifra: 401/403 = sin permiso (gris); el resto,
/// error visible con el estado y el mensaje.
Metric<T> _failure<T>(Object e) {
  if (e is ApiException) {
    if (e.status == 401 || e.status == 403) {
      return Unavailable<T>(UnavailableReason.noPermission);
    }
    return Failed<T>(status: e.status, message: _short(e.message));
  }
  return Failed<T>(status: 0, message: _short(e.toString()));
}

/// El mensaje tal cual si es corto; si no, su principio con «…» (una página
/// HTML de un proxy no se guarda entera en la foto).
String _short(String m) {
  if (m.length <= kMaxFailureMessage) return m;
  var end = kMaxFailureMessage;
  // No partir un carácter de dos unidades (p. ej. un emoji).
  final u = m.codeUnitAt(end - 1);
  if (u >= 0xD800 && u <= 0xDBFF) end--;
  return '${m.substring(0, end)}…';
}

/// Ejecuta [read] y devuelve su cifra, o el fallo convertido.
Future<Metric<T>> _metric<T>(Future<Metric<T>> Function() read) async {
  try {
    return await read();
  } catch (e) {
    return _failure<T>(e);
  }
}

// ---------------------------------------------------------------- App Store

Future<StoreOverview> _apple(ReportLibrary library, AppleReportsSource asc,
    String appId, String? vendor, RateTableVersion table, DateTime now) async {
  final published = await _metric<bool>(() async {
    final states = await asc.appVersionStates(appId);
    return Value(states.any(_applePublished.contains));
  });
  if (published case Value(value: false)) {
    return StoreOverview(
      store: Store.apple,
      linked: true,
      published: published,
      downloads: const Unavailable(UnavailableReason.notPublished),
      revenue: const Unavailable(UnavailableReason.notPublished),
      rating: const Unavailable(UnavailableReason.notPublished),
    );
  }
  final rating = _metric<Rating>(() async {
    final r = await asc.lookupRating(appId);
    if (r == null || r.count == 0) {
      return const Unavailable(UnavailableReason.noRatings);
    }
    return Value(Rating(average: r.average, count: r.count));
  });

  Metric<int> downloads;
  Metric<Revenue> revenue;
  DateTime? dataUntil;
  int? previousDownloads;
  Revenue? previousRevenue;
  if (vendor == null || vendor.isEmpty) {
    downloads = const Unavailable(UnavailableReason.missingVendor);
    revenue = const Unavailable(UnavailableReason.missingVendor);
  } else {
    try {
      final sales = await _appleSales(library, asc, vendor, now);
      dataUntil = sales.lastDay;
      downloads = Value(appleDownloads(sales.rows, appId, sales.window));
      final earlier = sales.previous;
      if (earlier != null) {
        previousDownloads = appleDownloads(earlier.rows, appId, earlier.window);
      }
      // El SKU solo hace falta para los ingresos: si falla, las descargas
      // siguen en pie.
      revenue = await _metric<Revenue>(() async {
        // Sin informes no hay ventas que atribuir: no hace falta el SKU.
        if (sales.lastDay == null) {
          return const Value(Revenue(usd: 0, unconverted: {}));
        }
        final sku = await asc.appSku(appId);
        if (earlier != null) {
          previousRevenue = sumUsd(
              appleRevenue(earlier.rows, appId, sku, earlier.window), table);
        }
        return Value(
            sumUsd(appleRevenue(sales.rows, appId, sku, sales.window), table));
      });
    } catch (e) {
      downloads = _failure<int>(e);
      revenue = _failure<Revenue>(e);
      previousDownloads = null;
      previousRevenue = null;
    }
  }
  return StoreOverview(
    store: Store.apple,
    linked: true,
    published: published,
    downloads: downloads,
    revenue: revenue,
    rating: await rating,
    dataUntil: dataUntil,
    previousDownloads: previousDownloads,
    previousRevenue: previousRevenue,
  );
}

/// El último resumen diario de la cuenta, de ayer hacia atrás, en
/// [kAppleReportLookback] días; null si ninguno existe. Apple responde con un
/// error de servidor (5xx), no con 404, por un día que aún no ha publicado:
/// ese día se salta. Si ningún día sale y alguno dio 5xx, llega ese error.
/// Otros errores (400, 401, 403…) llegan en el acto.
Future<({DateTime day, T report})?> _latestAppleReport<T extends Object>(
    Future<T?> Function(DateTime day) fetch, DateTime now) async {
  final yesterday = _yesterday(now);
  ApiException? serverError;
  for (var i = 0; i < kAppleReportLookback; i++) {
    final day =
        DateTime.utc(yesterday.year, yesterday.month, yesterday.day - i);
    try {
      final report = await fetch(day);
      if (report != null) return (day: day, report: report);
    } on ApiException catch (e) {
      if (e.status < 500) rethrow;
      serverError ??= e;
    }
  }
  if (serverError != null) throw serverError;
  return null;
}

typedef _AppleWindowRows = ({List<AppleSalesRow> rows, List<DateTime> window});

/// Filas de ventas de los 30 días que acaban en el último día con informe de
/// la cuenta. Sin informe en [kAppleReportLookback] días: sin filas ni fecha.
/// [previous] son las de los 30 días anteriores, para comparar; null si
/// alguno de esos días no se pudo leer (la cifra actual no depende de ellos).
Future<
        ({
          List<AppleSalesRow> rows,
          List<DateTime> window,
          DateTime? lastDay,
          _AppleWindowRows? previous,
        })>
    _appleSales(ReportLibrary library, AppleReportsSource asc, String vendor,
        DateTime now) async {
  final latest = await _latestAppleReport(
      (day) => library.appleRows(asc, vendor, 'DAILY', day), now);
  final lastDay = latest?.day;
  final lastReport = latest?.report;
  if (lastDay == null) {
    return (
      rows: const <AppleSalesRow>[],
      window: const <DateTime>[],
      lastDay: null,
      previous: null,
    );
  }
  Future<List<AppleSalesRow>> readDays(List<DateTime> days) async {
    final rows = <AppleSalesRow>[];
    for (var i = 0; i < days.length; i += _appleConcurrency) {
      final batch = days.skip(i).take(_appleConcurrency);
      final got = await Future.wait(
          batch.map((d) => library.appleRows(asc, vendor, 'DAILY', d)));
      for (final day in got) {
        if (day != null) rows.addAll(day);
      }
    }
    return rows;
  }

  final window = window30(lastDay);
  final rows = <AppleSalesRow>[
    ...lastReport!,
    ...await readDays(window.where((d) => d != lastDay).toList()),
  ];
  _AppleWindowRows? previous;
  try {
    final earlier = previousWindow30(lastDay);
    previous = (rows: await readDays(earlier), window: earlier);
  } catch (_) {
    // Sin periodo anterior no hay flecha; la cifra actual sigue en pie.
  }
  return (rows: rows, window: window, lastDay: lastDay, previous: previous);
}

// -------------------------------------------------------------- Google Play

String _isoDay(DateTime d) => d.toIso8601String().substring(0, 10);

String _yyyymm(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}';

/// Meses (`yyyyMM`) que toca la ventana, del más reciente al más antiguo.
List<String> _months(List<DateTime> window) =>
    {for (final d in window.reversed) _yyyymm(d)}.toList();

/// El informe de [kind] de un mes: prefiere el `_overview`, si no el primero.
/// Solo para valoraciones, que no pasan por la copia local de informes.
Future<String?> _findReport(GoogleReportsSource play, String bucket,
    String kind, String pkg, String month) async {
  final names =
      await play.listReports(bucket, 'stats/$kind/${kind}_${pkg}_${month}_');
  return preferredGoogleOverviewReport(names);
}

Future<StoreOverview> _google(ReportLibrary library, GoogleReportsSource play,
    String pkg, String? bucket, RateTableVersion table, DateTime now) async {
  final published = await _metric<bool>(() async {
    final statuses = await play.productionReleaseStatuses(pkg);
    return Value(statuses.any(_googlePublished.contains));
  });
  if (published case Value(value: false)) {
    return StoreOverview(
      store: Store.google,
      linked: true,
      published: published,
      downloads: const Unavailable(UnavailableReason.notPublished),
      revenue: const Unavailable(UnavailableReason.notPublished),
      rating: const Unavailable(UnavailableReason.notPublished),
    );
  }
  if (bucket == null || bucket.isEmpty) {
    return StoreOverview(
      store: Store.google,
      linked: true,
      published: published,
      downloads: const Unavailable(UnavailableReason.missingBucket),
      revenue: const Unavailable(UnavailableReason.missingBucket),
      rating: const Unavailable(UnavailableReason.missingBucket),
    );
  }

  // Instalaciones: el mes de ayer y el anterior dan el último día con datos
  // (los informes llegan con días de retraso); luego se leen los meses de la
  // ventana que falten.
  final yesterday = _yesterday(now);
  Metric<int> downloads;
  DateTime? lastDay;
  int? previousDownloads;
  try {
    final rows = <Map<String, String>>[];
    final read = <String>{};
    Future<void> readMonth(String month) async {
      if (!read.add(month)) return;
      final report = await library.googleInstalls(play, bucket, pkg, month);
      if (report != null) rows.addAll(report);
    }

    await readMonth(_yyyymm(yesterday));
    await readMonth(_yyyymm(DateTime.utc(yesterday.year, yesterday.month - 1)));
    lastDay = googleInstalls(rows, const []).lastDay;
    final window = window30(lastDay ?? yesterday);
    for (final month in _months(window)) {
      await readMonth(month);
    }
    downloads = Value(googleInstalls(rows, window).installs);
    // Periodo anterior: solo si el informe cubre sus 30 días (una app nueva
    // o un mes que falta no se leen como cero descargas).
    try {
      final earlier = previousWindow30(lastDay ?? yesterday);
      for (final month in _months(earlier)) {
        await readMonth(month);
      }
      final keys = {for (final d in earlier) _isoDay(d)};
      final covered = {
        for (final r in rows)
          if (keys.contains(r['Date']?.trim())) r['Date']!.trim(),
      };
      if (covered.length == keys.length) {
        previousDownloads = googleInstalls(rows, earlier).installs;
      }
    } catch (_) {
      // Sin periodo anterior no hay flecha.
    }
  } catch (e) {
    downloads = _failure<int>(e);
  }
  final window = window30(lastDay ?? yesterday);

  Future<Revenue> sales(List<DateTime> window) async {
    final amounts = <String, double>{};
    final charged = <GoogleChargeKey, String>{};
    // A late charge of the window's last month may sit in the next month's
    // archive; that archive is read too, unless it lies in the future.
    final last = window.reduce((a, b) => a.isAfter(b) ? a : b);
    final next = DateTime.utc(last.year, last.month + 1);
    final months = [
      if (!next.isAfter(DateTime.utc(now.year, now.month))) _yyyymm(next),
      ..._months(window),
    ];
    for (final month in months) {
      final rows = (await library.googleSales(play, bucket, month))
          // Charges and refunds, each once: the status is part of the
          // identity, so a refund never hides its charge in another archive.
          ?.where((r) =>
              googleSignedAmount(r) != null &&
              isFirstGoogleCharge(r, month, charged))
          .toList();
      if (rows == null) continue;
      googleRevenue(rows, pkg, window).forEach((cur, v) {
        amounts[cur] = (amounts[cur] ?? 0) + v;
      });
    }
    return sumUsd(amounts, table);
  }

  final revenue =
      await _metric<Revenue>(() async => Value(await sales(window)));
  Revenue? previousRevenue;
  if (revenue is Value) {
    try {
      previousRevenue = await sales(previousWindow30(window.last));
    } catch (_) {
      // Sin periodo anterior no hay flecha.
    }
  }

  final rating = await _metric<Rating>(() async {
    for (var back = 0; back < 2; back++) {
      final month =
          _yyyymm(DateTime.utc(yesterday.year, yesterday.month - back));
      final name = await _findReport(play, bucket, 'ratings', pkg, month);
      if (name == null) continue;
      final r =
          googleRating(decodeUtf16Csv(await play.downloadReport(bucket, name)));
      if (r != null) return Value(r);
    }
    return const Unavailable(UnavailableReason.noRatings);
  });

  return StoreOverview(
    store: Store.google,
    linked: true,
    published: published,
    downloads: downloads,
    revenue: revenue,
    rating: rating,
    // La fecha de la cifra que se ve: la del informe de instalaciones; si
    // solo hay ingresos, el último día de su ventana.
    dataUntil:
        downloads is Value ? lastDay : (revenue is Value ? window.last : null),
    previousDownloads: previousDownloads,
    previousRevenue: previousRevenue,
  );
}

// ------------------------------------------------- Ajustes › Cuentas (CA-12)

/// Resultado de «Comprobar» un acceso a informes. Un fallo de la tienda que
/// no sea de permisos llega como [ApiException] con su mensaje.
enum ReportAccess { ok, noRecentReports, noPermission }

/// Deja solo el nombre del bucket: admite lo que copia Play Console
/// (`gs://pubsite_prod_…/stats/…`). Vacío → null.
String? normalizeReportsBucket(String raw) {
  var s = _clean(raw);
  if (s.toLowerCase().startsWith('gs://')) s = s.substring(5);
  final slash = s.indexOf('/');
  if (slash >= 0) s = s.substring(0, slash);
  return s.isEmpty ? null : s;
}

/// Quita espacios y caracteres invisibles que se cuelan al pegar.
String _clean(String raw) =>
    raw.replaceAll(RegExp(r'\p{Cf}', unicode: true), '').trim();

/// Número de vendedor limpio; vacío → null.
String? normalizeVendorNumber(String raw) {
  final s = _clean(raw);
  return s.isEmpty ? null : s;
}

final _bucketPattern = RegExp(r'^pubsite_prod_[A-Za-z0-9_]+$');
final _vendorPattern = RegExp(r'^[0-9]+$');

/// Si [bucket] tiene la forma de un bucket de Play Console.
bool isValidReportsBucket(String bucket) => _bucketPattern.hasMatch(bucket);

/// Si [vendor] tiene la forma de un número de vendedor de Apple (solo
/// dígitos).
bool isValidVendorNumber(String vendor) => _vendorPattern.hasMatch(vendor);

/// Apple: correcto si algún resumen de ventas de los 7 días anteriores
/// existe; si ninguno, aviso (el número podría estar mal); 401/403, sin
/// permiso.
Future<ReportAccess> checkAppleSalesAccess(
    AppleReportsSource asc, String vendor, DateTime now) async {
  try {
    // Una comprobación de acceso pregunta a la tienda y no lee el informe.
    return await _latestAppleReport(
                (day) => asc.salesSummary(vendor, day), now) !=
            null
        ? ReportAccess.ok
        : ReportAccess.noRecentReports;
  } on ApiException catch (e) {
    if (e.status == 401 || e.status == 403) return ReportAccess.noPermission;
    rethrow;
  }
}

/// Google: lista los informes de estadísticas del bucket; 401/403, sin
/// permiso.
Future<ReportAccess> checkGoogleReportsAccess(
    GoogleReportsSource play, String bucket) async {
  try {
    await play.listReports(bucket, 'stats/installs/');
    return ReportAccess.ok;
  } on ApiException catch (e) {
    if (e.status == 401 || e.status == 403) return ReportAccess.noPermission;
    rethrow;
  }
}

// ----------------------------------------------------------- Microsoft Store

/// Desde cuándo se piden las valoraciones: Microsoft solo da recuentos por
/// día, así que la media sale de todas las que hay desde el principio.
final kMicrosoftRatingsFrom = DateTime.utc(2012, 1, 1);

/// Días de adquisiciones que se piden: los 30 de la ventana, los 30
/// anteriores para comparar y unos de margen por el retraso de los datos.
const _microsoftLookbackDays = 70;

Future<StoreOverview> _microsoft(
    MicrosoftReportsSource ms, String storeId, DateTime now) async {
  final published = await _metric<bool>(() async {
    final app = await ms.app(storeId);
    return Value(app.published);
  });
  if (published case Value(value: false)) {
    return StoreOverview(
      store: Store.microsoft,
      linked: true,
      published: published,
      downloads: const Unavailable(UnavailableReason.notPublished),
      revenue: const Unavailable(UnavailableReason.notPublished),
      rating: const Unavailable(UnavailableReason.notPublished),
    );
  }
  final today = DateTime.utc(now.year, now.month, now.day);
  final rating = _metric<Rating>(() async {
    final days = await ms.ratings(storeId, kMicrosoftRatingsFrom, today);
    final r = microsoftRating(days);
    return r == null
        ? const Unavailable(UnavailableReason.noRatings)
        : Value(r);
  });
  Metric<int> downloads;
  Metric<Revenue> revenue;
  DateTime? dataUntil;
  int? previousDownloads;
  Revenue? previousRevenue;
  try {
    final figures = await ms.acquisitions(
        storeId,
        DateTime.utc(
            today.year, today.month, today.day - _microsoftLookbackDays),
        today);
    final last = figures.lastDay ?? _yesterday(now);
    dataUntil = last;
    ({int n, double usd}) sum(List<DateTime> window) {
      final keys = {for (final d in window) d};
      var n = 0;
      var usd = 0.0;
      for (final d in figures.days) {
        if (!keys.contains(d.day)) continue;
        n += d.downloads;
        usd += d.usd;
      }
      return (n: n, usd: usd);
    }

    final current = sum(window30(last));
    final before = sum(previousWindow30(last));
    downloads = Value(current.n);
    revenue = Value(Revenue(usd: current.usd, unconverted: const {}));
    previousDownloads = before.n;
    previousRevenue = Revenue(usd: before.usd, unconverted: const {});
  } catch (e) {
    downloads = _failure<int>(e);
    revenue = _failure<Revenue>(e);
  }
  return StoreOverview(
    store: Store.microsoft,
    linked: true,
    published: published,
    downloads: downloads,
    revenue: revenue,
    rating: await rating,
    dataUntil: dataUntil,
    previousDownloads: previousDownloads,
    previousRevenue: previousRevenue,
  );
}
