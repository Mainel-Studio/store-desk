import '../core/local_data.dart';
import '../core/models.dart';
import '../core/overview.dart';
import '../core/rate_tables.dart';
import '../data/api_exception.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';

enum PortfolioPeriod { week, month, quarter, year, all }

typedef PortfolioWindow = ({DateTime from, DateTime through});

PortfolioWindow portfolioWindow(PortfolioPeriod period, DateTime now) {
  // Report rows are labelled by calendar date. Use UTC day values to
  // represent local date labels without DST shifts or timezone conversion.
  final through = DateTime.utc(now.year, now.month, now.day);
  final previousYear = DateTime.utc(through.year - 1, through.month + 1, 0);
  final from = switch (period) {
    PortfolioPeriod.week => through.subtract(const Duration(days: 7)),
    PortfolioPeriod.month => through.subtract(const Duration(days: 30)),
    PortfolioPeriod.quarter => through.subtract(const Duration(days: 90)),
    PortfolioPeriod.year => DateTime.utc(through.year - 1, through.month,
        through.day <= previousYear.day ? through.day : previousYear.day),
    // Internal search floor, never displayed as historical coverage.
    PortfolioPeriod.all => DateTime.utc(2008),
  };
  return (from: from, through: through);
}

List<DateTime> _dates(DateTime from, DateTime through) => [
      for (var day = from;
          !day.isAfter(through);
          day = day.add(const Duration(days: 1)))
        day,
    ];

typedef ApplePortfolioSlice = ({
  DateTime from,
  DateTime through,
  String frequency,
});

/// Disjoint slices: the newest days are daily until the monthly report is
/// expected, while whole older years can use the longer-retained yearly file.
List<ApplePortfolioSlice> applePortfolioSlices(PortfolioWindow window,
    {required bool history}) {
  final through = window.through;
  // Probe the oldest boundary archive as well: the exact ten-year expiry
  // is on Apple's publication clock, not the device's local midnight.
  final floor = DateTime.utc(through.year - 11);
  var day = history && window.from.isBefore(floor) ? floor : window.from;
  final out = <ApplePortfolioSlice>[];
  while (!day.isAfter(through)) {
    final nextMonth = DateTime.utc(day.year, day.month + 1);
    final nextYear = DateTime.utc(day.year + 1);
    final yearReady = !through.isBefore(nextYear.add(const Duration(days: 5)));
    final monthReady =
        !through.isBefore(nextMonth.add(const Duration(days: 4)));
    final (next, frequency) = switch ((day.month, day.day)) {
      (1, 1) when history && yearReady => (nextYear, 'YEARLY'),
      (_, 1) when monthReady => (nextMonth, 'MONTHLY'),
      _ => (day.add(const Duration(days: 1)), 'DAILY'),
    };
    out.add((
      from: day,
      through: next.subtract(const Duration(days: 1)),
      frequency: frequency
    ));
    day = next;
  }
  return out;
}

class PortfolioMetrics {
  const PortfolioMetrics(
      {this.downloads,
      this.revenue,
      this.downloadsPartial = false,
      this.revenuePartial = false});
  final int? downloads;
  final Revenue? revenue;
  final bool downloadsPartial;
  final bool revenuePartial;

  static PortfolioMetrics combine(Iterable<PortfolioMetrics> slices) {
    var downloadsPartial = false, revenuePartial = false;
    int? downloads;
    double? usd;
    final extra = <String, double>{};
    for (final m in slices) {
      downloadsPartial |= m.downloadsPartial || m.downloads == null;
      revenuePartial |= m.revenuePartial || m.revenue == null;
      if (m.downloads case final count?) downloads = (downloads ?? 0) + count;
      if (m.revenue case final value?) {
        usd = (usd ?? 0) + value.usd;
        value.unconverted.forEach((key, value) {
          extra.update(key, (v) => v + value, ifAbsent: () => value);
        });
      }
    }
    return PortfolioMetrics(
        downloads: downloads,
        revenue: usd == null ? null : Revenue(usd: usd, unconverted: extra),
        downloadsPartial: downloadsPartial,
        revenuePartial: revenuePartial);
  }
}

class PortfolioOverview {
  PortfolioOverview(this.window, this.apps, {this.availableWindow});
  final PortfolioWindow window;

  /// Outer bounds of readable reports. A gap inside is still partial.
  final PortfolioWindow? availableWindow;
  final Map<String, Map<Store, PortfolioMetrics>> apps;
  late final total =
      PortfolioMetrics.combine(apps.values.expand((a) => a.values));
}

Future<PortfolioOverview> readPortfolioOverview({
  required LocalData data,
  required AscClient? asc,
  required PlayClient? play,
  required PortfolioPeriod period,
  required DateTime now,
  bool Function()? isObsolete,
}) async {
  bool obsolete() => isObsolete?.call() ?? false;
  final window = portfolioWindow(period, now);
  final rates = data.ratesFor(null);
  final table = RateTableVersion(
      number: rates.version, date: now, plr: rates.plr, fx: rates.fx);
  final apps = {for (final a in data.apps) a.id: <Store, PortfolioMetrics>{}};
  final apple = <String, String>{};
  final google = <String, String>{};
  for (final app in data.apps) {
    if (app.appleAppId case final id?) apple.putIfAbsent(id, () => app.id);
    if (app.googlePackage case final id?) google.putIfAbsent(id, () => app.id);
  }
  final vendor = data.appleVendorNumber;
  final bucket = data.googleReportsBucket;
  if (obsolete()) return PortfolioOverview(window, {});
  final results = await Future.wait([
    if (apple.isNotEmpty && asc != null && vendor != null && vendor.isNotEmpty)
      _readApple(asc, vendor, apple.keys, window, table, period, obsolete),
    if (google.isNotEmpty &&
        play != null &&
        bucket != null &&
        bucket.isNotEmpty)
      _readGoogle(play, bucket, google.keys, window, table, obsolete,
          history: period == PortfolioPeriod.all),
  ]);
  for (final (store, ids) in [(Store.apple, apple), (Store.google, google)]) {
    for (final entry in ids.entries) {
      apps[entry.value]![store] = results
              .map((result) => result.metrics[(store, entry.key)])
              .whereType<PortfolioMetrics>()
              .firstOrNull ??
          const PortfolioMetrics();
    }
  }
  return PortfolioOverview(window, apps,
      availableWindow: _bounds([
        for (final result in results)
          if (result.coverage case final coverage?) ...[
            coverage.from,
            coverage.through,
          ],
      ]));
}

typedef _StoreResults = ({
  Map<(Store, String), PortfolioMetrics> metrics,
  PortfolioWindow? coverage,
});

PortfolioWindow? _bounds(Iterable<DateTime> days) {
  DateTime? from, through;
  for (final day in days) {
    if (from == null || day.isBefore(from)) from = day;
    if (through == null || day.isAfter(through)) through = day;
  }
  return from == null || through == null
      ? null
      : (from: from, through: through);
}

Future<T?> _available<T>(Future<T?> Function() load) async {
  try {
    return await load();
  } catch (_) {
    // An unavailable report is not negative evidence of zero activity.
    return null;
  }
}

Future<_StoreResults> _readApple(
    AscClient client,
    String vendor,
    Iterable<String> ids,
    PortfolioWindow window,
    RateTableVersion table,
    PortfolioPeriod period,
    bool Function() obsolete) async {
  final reports =
      applePortfolioSlices(window, history: period == PortfolioPeriod.all);
  final items = <AppleSalesRow>[];
  final days = <DateTime>[];
  final loaded = <(ApplePortfolioSlice, List<AppleSalesRow>)>[];
  final fallbacks = <ApplePortfolioSlice>[];
  final dailyRetentionFloor =
      window.through.subtract(const Duration(days: 365));
  var incomplete = period == PortfolioPeriod.all;
  var blocked = false;

  Future<void> readSlices(List<ApplePortfolioSlice> slices,
      {required bool canFallback}) async {
    for (var i = 0; i < slices.length && !obsolete() && !blocked; i += 4) {
      await Future.wait(slices.skip(i).take(4).map((slice) async {
        var mayRetry = true;
        final rows = await _available(() async {
          String? report;
          try {
            report = await client.portfolioSalesSummary(
                vendor, slice.from, slice.frequency);
          } on ApiException catch (e) {
            // Do not fan out permission, authentication or rate-limit errors.
            mayRetry = e.status != 401 && e.status != 403 && e.status != 429;
            if (!mayRetry) blocked = true;
            rethrow;
          }
          if (report == null) return null;
          final rows = parseAppleSummary(report);
          return rows.isNotEmpty &&
                  rows.every((r) =>
                      !r.date.isBefore(slice.from) &&
                      !r.date.isAfter(slice.through))
              ? rows
              : null;
        });
        if (rows != null) {
          items.addAll(rows);
          loaded.add((slice, rows));
          days.addAll(_dates(slice.from, slice.through));
        } else if (canFallback &&
            mayRetry &&
            slice.frequency != 'DAILY' &&
            !slice.through.isBefore(dailyRetentionFloor)) {
          final start = slice.from.isBefore(dailyRetentionFloor)
              ? dailyRetentionFloor
              : slice.from;
          if (start != slice.from) incomplete = true;
          fallbacks.addAll(_dates(start, slice.through)
              .map((day) => (from: day, through: day, frequency: 'DAILY')));
        } else {
          incomplete = true;
        }
      }));
    }
  }

  await readSlices(reports, canFallback: true);
  await readSlices(fallbacks, canFallback: false);
  final out = <(Store, String), PortfolioMetrics>{};
  final linkedIds = ids.toSet();
  final linkedSkus = <String>{};
  for (final id in ids) {
    if (obsolete()) break;
    final sku = days.isEmpty || blocked
        ? null
        : await _available(() => client.appSku(id));
    if (sku != null && sku.isNotEmpty) linkedSkus.add(sku);
    out[(Store.apple, id)] = PortfolioMetrics(
      downloads: days.isEmpty ? null : appleDownloads(items, id, days),
      revenue: days.isEmpty
          ? null
          : sumUsd(appleRevenue(items, id, sku, days), table),
      downloadsPartial: incomplete,
      revenuePartial: incomplete || sku == null || sku.isEmpty,
    );
  }
  // Do not infer an app portfolio's history from unrelated apps' transactions.
  final coverage = _bounds([
    for (final (slice, rows) in loaded)
      if (rows.any((r) =>
          linkedIds.contains(r.appleId) ||
          linkedSkus.contains(r.parentId))) ...[slice.from, slice.through],
  ]);
  return (metrics: out, coverage: coverage);
}

String _month(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}';

String _isoDay(DateTime date) => date.toIso8601String().substring(0, 10);

DateTime? _validDay(String? raw) {
  if (raw == null || raw.length != 10) return null;
  final date = DateTime.tryParse(raw);
  return date != null && _isoDay(date) == raw
      ? DateTime.utc(date.year, date.month, date.day)
      : null;
}

bool _inWindow(String month, PortfolioWindow window) =>
    month.compareTo(_month(window.from)) >= 0 &&
    month.compareTo(_month(window.through)) <= 0;

Future<_StoreResults> _readGoogle(
    PlayClient client,
    String bucket,
    Iterable<String> ids,
    PortfolioWindow window,
    RateTableVersion table,
    bool Function() obsolete,
    {required bool history}) async {
  final dates = _dates(window.from, window.through);
  final monthKeys = dates.map(_month).toSet();
  final dateKeys = dates.map(_isoDay).toSet();
  final newestMonth = _month(window.through);
  final historyDays = <DateTime>{};
  final linkedIds = ids.toSet();
  // For a finite range, do not even list object names outside the window.
  Future<List<String>> namesFor(String prefix) async {
    final names = <String>{};
    for (final key in history ? const [''] : monthKeys) {
      if (obsolete()) break;
      final page =
          await _available(() => client.listReports(bucket, '$prefix$key'));
      if (page != null) names.addAll(page);
    }
    return names.toList();
  }

  final soldByPackage = {for (final id in ids) id: <String, double>{}};
  final sales = await namesFor('sales/salesreport_');
  final archives = <String, String>{};
  final salesPattern = RegExp(r'^sales/salesreport_(\d{6})[^/]*\.zip$');
  for (final file in [...sales]..sort()) {
    final month = salesPattern.firstMatch(file)?.group(1);
    if (month != null && _inWindow(month, window)) {
      archives.putIfAbsent(month, () => file);
    }
  }
  // A late charge may be present in the following month's ZIP. Do not
  // count an identical identified transaction twice across archives.
  final chargedIn =
      <(String, String, String, String, String, String), String>{};
  var salesCount = 0;
  var recentSalesIncomplete = false;
  for (final MapEntry(key: month, value: file) in archives.entries) {
    if (obsolete()) break;
    final rows = await _available(() async {
      final entries = unzipEntries(await client.downloadReport(bucket, file),
          include: (name) => name.endsWith('.csv'),
          maxDecodedBytes: 64 * 1024 * 1024);
      final csv = entries.entries.where((e) => e.key.endsWith('.csv')).toList();
      if (csv.isEmpty) return null;
      final rows = [for (final e in csv) ...decodeUtf16Csv(e.value)];
      return rows.where((row) {
        final day = _validDay(row['Order Charged Date']);
        return day != null &&
            row.containsKey('Package ID') &&
            row.containsKey('Financial Status') &&
            row.containsKey('Currency of Sale') &&
            row.containsKey('Charged Amount');
      }).toList();
    });
    if (rows == null || rows.isEmpty) continue;
    if (month == newestMonth) {
      // A current estimate's latest transaction is not proof that Google
      // has finished publishing the rest of the selected interval.
      final last = rows
          .map((r) => r['Order Charged Date']!)
          .reduce((a, b) => a.compareTo(b) > 0 ? a : b);
      if (last.compareTo(_isoDay(window.from)) < 0) continue;
      recentSalesIncomplete = last.compareTo(_isoDay(window.through)) < 0;
    }
    salesCount++;
    // Use observed transaction dates for recent material, not the filename's
    // theoretical month end. Installations supply exact dates independently.
    historyDays.addAll(rows
        .where((r) => linkedIds.contains(r['Package ID']))
        .map((r) => _validDay(r['Order Charged Date'])!)
        .where((d) => !d.isBefore(window.from) && !d.isAfter(window.through)));
    final uniqueCharges = rows.where((row) {
      final day = row['Order Charged Date']!;
      final id = row['Package ID']!;
      if (!dateKeys.contains(day) ||
          !linkedIds.contains(id) ||
          row['Financial Status']!.trim().toLowerCase() != 'charged') {
        return false;
      }
      final order = row['Order Number']?.trim();
      if (order == null || order.isEmpty) return true;
      final key = (
        order,
        id,
        row['SKU ID'] ?? '',
        day,
        row['Currency of Sale']!.trim(),
        row['Charged Amount']!.trim()
      );
      return chargedIn.putIfAbsent(key, () => month) == month;
    }).toList();
    for (final id in ids) {
      googleRevenue(uniqueCharges, id, dates).forEach((currency, amount) {
        soldByPackage[id]!
            .update(currency, (v) => v + amount, ifAbsent: () => amount);
      });
    }
  }
  final out = <(Store, String), PortfolioMetrics>{};
  for (final id in ids) {
    if (obsolete()) break;
    final prefix = 'stats/installs/installs_${id}_';
    final names = await namesFor(prefix);
    final namesByMonth = <String, List<String>>{};
    final filename =
        RegExp('^${RegExp.escape(prefix)}(\\d{6})_([^/]+)\\.csv\$');
    for (final file in names) {
      final month = filename.firstMatch(file)?.group(1);
      if (month != null && _inWindow(month, window)) {
        namesByMonth.putIfAbsent(month, () => []).add(file);
      }
    }
    final rows = <Map<String, String>>[];
    final coveredDays = <String>{};
    for (final MapEntry(key: month, value: candidates)
        in namesByMonth.entries) {
      if (obsolete()) break;
      final file = preferredGoogleOverviewReport(candidates)!;
      final dimension = filename.firstMatch(file)!.group(2)!;
      final dimensionColumn = switch (dimension) {
        'country' => 'Country',
        'device' => 'Device',
        'app_version' => 'App Version Code',
        'carrier' => 'Carrier',
        'language' => 'Language',
        'os_version' => 'Android OS Version',
        _ => null,
      };
      final report = await _available(() async =>
          decodeUtf16Csv(await client.downloadReport(bucket, file)));
      if (report == null) continue;
      final seen = <(String, String)>{};
      for (final row in report) {
        final day = row['Date'];
        if (day == null ||
            !dateKeys.contains(day) ||
            _month(DateTime.parse(day)) != month ||
            row['Package Name'] != id ||
            int.tryParse(row['Daily User Installs']?.trim() ?? '') == null) {
          continue;
        }
        final group =
            dimension == 'overview' ? '' : row[dimensionColumn]?.trim();
        if (group != null && !seen.add((day, group))) continue;
        coveredDays.add(day);
        rows.add(row);
      }
    }
    historyDays.addAll(coveredDays
        .map(DateTime.parse)
        .map((d) => DateTime.utc(d.year, d.month, d.day)));
    final installs = googleInstalls(rows, dates);
    out[(Store.google, id)] = PortfolioMetrics(
      downloads: coveredDays.isEmpty ? null : installs.installs,
      revenue: salesCount == 0 ? null : sumUsd(soldByPackage[id]!, table),
      downloadsPartial: coveredDays.length < dates.length,
      revenuePartial: salesCount < monthKeys.length || recentSalesIncomplete,
    );
  }
  return (metrics: out, coverage: _bounds(historyDays));
}
