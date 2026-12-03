import '../core/local_data.dart';
import '../core/models.dart';
import '../core/overview.dart';
import '../core/rate_tables.dart';
import '../data/api_exception.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';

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
  required AscClient? asc,
  required PlayClient? play,
  required DateTime now,
  AppOverview? previous,
}) async {
  final rates = data.ratesFor(app.settings.rateTableId);
  final table = RateTableVersion(
      number: rates.version, date: now, plr: rates.plr, fx: rates.fx);
  final appleId = app.appleAppId;
  final pkg = app.googlePackage;
  final results = await Future.wait([
    appleId == null || asc == null
        ? Future.value(const StoreOverview.notLinked(Store.apple))
        : _apple(asc, appleId, data.appleVendorNumber, table, now),
    pkg == null || play == null
        ? Future.value(const StoreOverview.notLinked(Store.google))
        : _google(play, pkg, data.googleReportsBucket, table, now),
  ]);
  return mergeOverview(
    previous,
    AppOverview(
      appId: app.id,
      apple: results[0],
      google: results[1],
      refreshedAt: now,
    ),
  );
}

/// Ayer, como día UTC con los campos de la fecha local.
DateTime _yesterday(DateTime now) =>
    DateTime.utc(now.year, now.month, now.day - 1);

/// Convierte un fallo en su cifra: 401/403 = sin permiso (gris); el resto,
/// error visible con el estado y el mensaje.
Metric<T> _failure<T>(Object e) {
  if (e is ApiException) {
    if (e.status == 401 || e.status == 403) {
      return Unavailable<T>(UnavailableReason.noPermission);
    }
    return Failed<T>(status: e.status, message: e.message);
  }
  return Failed<T>(status: 0, message: e.toString());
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

Future<StoreOverview> _apple(AscClient asc, String appId, String? vendor,
    RateTableVersion table, DateTime now) async {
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
  if (vendor == null || vendor.isEmpty) {
    downloads = const Unavailable(UnavailableReason.missingVendor);
    revenue = const Unavailable(UnavailableReason.missingVendor);
  } else {
    try {
      final sales = await _appleSales(asc, appId, vendor, table, now);
      downloads = Value(sales.downloads);
      revenue = Value(sales.revenue);
      dataUntil = sales.lastDay;
    } catch (e) {
      downloads = _failure<int>(e);
      revenue = _failure<Revenue>(e);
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
  );
}

Future<({int downloads, Revenue revenue, DateTime? lastDay})> _appleSales(
    AscClient asc,
    String appId,
    String vendor,
    RateTableVersion table,
    DateTime now) async {
  // El último día con informe de la cuenta, de ayer hacia atrás.
  DateTime? lastDay;
  String? lastReport;
  final yesterday = _yesterday(now);
  for (var i = 0; i < kAppleReportLookback; i++) {
    final day =
        DateTime.utc(yesterday.year, yesterday.month, yesterday.day - i);
    final report = await asc.salesSummary(vendor, day);
    if (report != null) {
      lastDay = day;
      lastReport = report;
      break;
    }
  }
  if (lastDay == null) {
    return (
      downloads: 0,
      revenue: const Revenue(usd: 0, unconverted: {}),
      lastDay: null,
    );
  }
  final window = window30(lastDay);
  final rest = window.where((d) => d != lastDay).toList();
  final reports = <String>[lastReport!];
  for (var i = 0; i < rest.length; i += _appleConcurrency) {
    final batch = rest.skip(i).take(_appleConcurrency);
    final got =
        await Future.wait(batch.map((d) => asc.salesSummary(vendor, d)));
    reports.addAll(got.whereType<String>());
  }
  final rows = [for (final r in reports) ...parseAppleSummary(r)];
  final sku = await asc.appSku(appId);
  return (
    downloads: appleDownloads(rows, appId, window),
    revenue: sumUsd(appleRevenue(rows, appId, sku, window), table),
    lastDay: lastDay,
  );
}

// -------------------------------------------------------------- Google Play

String _yyyymm(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}';

/// Meses (`yyyyMM`) que toca la ventana, del más reciente al más antiguo.
List<String> _months(List<DateTime> window) =>
    {for (final d in window.reversed) _yyyymm(d)}.toList();

/// El informe de [kind] de un mes: prefiere el `_overview`, si no el primero.
Future<String?> _findReport(PlayClient play, String bucket, String kind,
    String pkg, String month) async {
  final names =
      await play.listReports(bucket, 'stats/$kind/${kind}_${pkg}_${month}_');
  if (names.isEmpty) return null;
  return names.firstWhere((n) => n.endsWith('_overview.csv'),
      orElse: () => names.first);
}

Future<StoreOverview> _google(PlayClient play, String pkg, String? bucket,
    RateTableVersion table, DateTime now) async {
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

  // Instalaciones: el mes de ayer y los dos anteriores (los informes llegan
  // con días de retraso y la ventana puede abarcar dos meses).
  Metric<int> downloads;
  DateTime? lastDay;
  try {
    final y = _yesterday(now);
    final rows = <Map<String, String>>[];
    for (var back = 0; back < 3; back++) {
      final month = _yyyymm(DateTime.utc(y.year, y.month - back));
      final name = await _findReport(play, bucket, 'installs', pkg, month);
      if (name == null) continue;
      rows.addAll(decodeUtf16Csv(await play.downloadReport(bucket, name)));
    }
    lastDay = googleInstalls(rows, const []).lastDay;
    downloads = Value(googleInstalls(rows, window30(lastDay ?? y)).installs);
  } catch (e) {
    downloads = _failure<int>(e);
  }
  final window = window30(lastDay ?? _yesterday(now));

  final revenue = await _metric<Revenue>(() async {
    final amounts = <String, double>{};
    for (final month in _months(window)) {
      final names = await play.listReports(bucket, 'sales/salesreport_$month');
      final zip = names.where((n) => n.endsWith('.zip')).firstOrNull;
      if (zip == null) continue;
      final entries = unzipEntries(await play.downloadReport(bucket, zip));
      for (final e in entries.entries) {
        if (!e.key.endsWith('.csv')) continue;
        googleRevenue(decodeUtf16Csv(e.value), pkg, window).forEach((cur, v) {
          amounts[cur] = (amounts[cur] ?? 0) + v;
        });
      }
    }
    return Value(sumUsd(amounts, table));
  });

  final rating = await _metric<Rating>(() async {
    final y = _yesterday(now);
    for (var back = 0; back < 2; back++) {
      final month = _yyyymm(DateTime.utc(y.year, y.month - back));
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
    dataUntil: downloads is Value ? lastDay : null,
  );
}
