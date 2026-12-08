import '../core/local_data.dart';
import '../core/models.dart';
import '../core/overview.dart';
import '../core/rate_tables.dart';
import '../data/api_exception.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';
import '../data/report_library.dart';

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
      this.revenuePartial = false,
      this.downloadsThrough,
      this.revenueThrough});
  final int? downloads;
  final Revenue? revenue;

  /// A day that should have a report failed: the figure misses it.
  final bool downloadsPartial;
  final bool revenuePartial;

  /// Last day with data when the newest days of the window are not
  /// published yet. Null when the data reaches the end of the window.
  final DateTime? downloadsThrough;
  final DateTime? revenueThrough;

  static DateTime? _earliest(DateTime? a, DateTime? b) =>
      a == null ? b : (b == null || a.isBefore(b) ? a : b);

  static PortfolioMetrics combine(Iterable<PortfolioMetrics> slices) {
    var downloadsPartial = false, revenuePartial = false;
    int? downloads;
    double? usd;
    DateTime? downloadsThrough, revenueThrough;
    final extra = <String, double>{};
    for (final m in slices) {
      downloadsPartial |= m.downloadsPartial || m.downloads == null;
      revenuePartial |= m.revenuePartial || m.revenue == null;
      downloadsThrough = _earliest(downloadsThrough, m.downloadsThrough);
      revenueThrough = _earliest(revenueThrough, m.revenueThrough);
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
        revenuePartial: revenuePartial,
        downloadsThrough: downloadsThrough,
        revenueThrough: revenueThrough);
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
  ReportLibrary? reports,
}) async {
  bool obsolete() => isObsolete?.call() ?? false;
  final library = reports ?? ReportLibrary(clock: () => now);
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
      _readApple(
          library, asc, vendor, apple.keys, window, table, period, obsolete),
    if (google.isNotEmpty &&
        play != null &&
        bucket != null &&
        bucket.isNotEmpty)
      _readGoogle(library, play, bucket, google.keys, window, table, obsolete,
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

/// Apple publishes a daily report the next day (around 8:00 PT) and answers
/// 404 or 5xx until then: today and the two previous days may be unpublished.
const _appleUnpublishedDays = 2;

Future<_StoreResults> _readApple(
    ReportLibrary library,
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
  final retries = <ApplePortfolioSlice>[];
  final unpublished = <DateTime>[];
  final dailyRetentionFloor =
      window.through.subtract(const Duration(days: 365));
  final unpublishedFrom =
      window.through.subtract(const Duration(days: _appleUnpublishedDays));
  var incomplete = period == PortfolioPeriod.all;
  var blocked = false;

  // [holes]: recent days re-read because a later day has data, so they
  // cannot be waiting to be published.
  Future<void> readSlices(List<ApplePortfolioSlice> slices,
      {required bool canFallback,
      bool retry = false,
      bool holes = false}) async {
    for (var i = 0; i < slices.length && !obsolete() && !blocked; i += 4) {
      await Future.wait(slices.skip(i).take(4).map((slice) async {
        final daily = slice.frequency == 'DAILY';
        final recent = daily && !slice.from.isBefore(unpublishedFrom);
        List<AppleSalesRow>? rows;
        ApiException? failure;
        var other = false;
        try {
          rows = await library.appleRows(
              client, vendor, slice.frequency, slice.from,
              retry: retry);
        } on ApiException catch (e) {
          failure = e;
          // Permission, authentication or rate limit: stop asking (8f8ec89).
          if (const {401, 403, 429}.contains(e.status)) blocked = true;
        } catch (_) {
          other = true;
        }
        if (rows != null) {
          final inSlice = rows.every((r) =>
              !r.date.isBefore(slice.from) && !r.date.isAfter(slice.through));
          if (inSlice && (daily || rows.isNotEmpty)) {
            items.addAll(rows);
            loaded.add((slice, rows));
            days.addAll(_dates(slice.from, slice.through));
            return;
          }
          if (daily) {
            incomplete = true;
            return;
          }
          // An empty or mismatched month or year: read its days instead.
          rows = null;
        }
        final notYet = failure == null || failure.status >= 500;
        if (recent && !holes && !other && notYet) {
          unpublished.add(slice.from);
          return;
        }
        final age = window.through.difference(slice.from).inDays;
        if (daily &&
            !other &&
            failure == null &&
            age >= kAppleNoSalesAfterDays &&
            age < kAppleDailyRetentionDays) {
          // A published day with no report: no sales that day.
          loaded.add((slice, const []));
          days.add(slice.from);
          return;
        }
        // Do not repeat permission or authentication errors.
        final mayRetry =
            failure == null || (failure.status != 401 && failure.status != 403);
        // Nor fan a rate-limited month out into its days.
        if (!daily &&
            canFallback &&
            mayRetry &&
            failure?.status != 429 &&
            !slice.through.isBefore(dailyRetentionFloor)) {
          final start = slice.from.isBefore(dailyRetentionFloor)
              ? dailyRetentionFloor
              : slice.from;
          if (start != slice.from) incomplete = true;
          fallbacks.addAll(_dates(start, slice.through)
              .map((day) => (from: day, through: day, frequency: 'DAILY')));
        } else if (daily && !retry && mayRetry && !other) {
          retries.add(slice);
        } else {
          incomplete = true;
        }
      }));
    }
  }

  await readSlices(reports, canFallback: true);
  await readSlices(fallbacks, canFallback: false);
  // A day that failed gets one more try before the figure is called partial.
  await readSlices(retries, canFallback: false, retry: true);
  // Only a tail of recent days can be unpublished: a gap before a day with
  // data failed, and gets the same one more try.
  final lastCovered =
      days.fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
  final gaps = [
    for (final day in unpublished)
      if (lastCovered != null && day.isBefore(lastCovered)) day,
  ];
  if (gaps.isNotEmpty) {
    unpublished.removeWhere(gaps.contains);
    await readSlices(
        [for (final d in gaps) (from: d, through: d, frequency: 'DAILY')],
        canFallback: false, retry: true, holes: true);
  }
  // Batches left unread after a block leave days out.
  if (blocked) incomplete = true;
  DateTime? through;
  if (unpublished.isNotEmpty) {
    final covered = days.where((d) => !d.isAfter(window.through));
    through =
        covered.isEmpty ? null : covered.reduce((a, b) => a.isAfter(b) ? a : b);
    // Data on the window's last day: nothing is waiting to be published.
    if (through == window.through) through = null;
  }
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
      downloadsThrough: days.isEmpty ? null : through,
      revenueThrough: days.isEmpty ? null : through,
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

/// Google posts reports within 3 to 7 days: missing days after the last one
/// with data, inside this tail, are unpublished rather than missing.
const _googleUnpublishedDays = 7;

/// The last day of data when only the newest [_googleUnpublishedDays] days of
/// the window lack it; null otherwise. [partial] says whether other days lack
/// it too.
({DateTime? through, bool partial}) _googleTail(
    Set<String> covered, List<DateTime> dates, PortfolioWindow window) {
  if (covered.isEmpty) return (through: null, partial: true);
  final last = covered.reduce((a, b) => a.compareTo(b) > 0 ? a : b);
  final missingBefore = dates
      .map(_isoDay)
      .any((d) => d.compareTo(last) < 0 && !covered.contains(d));
  final lastDay = _validDay(last)!;
  final tail = window.through.difference(lastDay).inDays;
  if (tail == 0) return (through: null, partial: missingBefore);
  if (tail <= _googleUnpublishedDays) {
    return (through: lastDay, partial: missingBefore);
  }
  return (through: null, partial: true);
}

Future<_StoreResults> _readGoogle(
    ReportLibrary library,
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

  // A finite range only reads its own months; "all" lists what exists.
  Future<List<String>> monthsFor(String prefix, RegExp pattern) async {
    if (!history) return monthKeys.toList()..sort();
    final names =
        await _available(() => client.listReports(bucket, prefix)) ?? const [];
    return {
      for (final n in names)
        if (pattern.firstMatch(n)?.group(1) case final m?)
          if (_inWindow(m, window)) m,
    }.toList()
      ..sort();
  }

  final soldByPackage = {for (final id in ids) id: <String, double>{}};
  final salesMonths = <String>{};
  final salesDays = <String>{};
  // A late charge may be present in the following month's ZIP. Do not
  // count an identical identified transaction twice across archives.
  final chargedIn = <GoogleChargeKey, String>{};
  for (final month in await monthsFor(
      'sales/salesreport_', RegExp(r'^sales/salesreport_(\d{6})[^/]*\.zip$'))) {
    if (obsolete()) break;
    final rows =
        (await _available(() => library.googleSales(client, bucket, month)))
            ?.where((r) => _validDay(r['Order Charged Date']) != null)
            .toList();
    if (rows == null || rows.isEmpty) continue;
    final inWindow = rows
        .map((r) => r['Order Charged Date']!)
        .where((d) => dateKeys.contains(d))
        .toSet();
    if (month == newestMonth && inWindow.isEmpty) continue;
    salesMonths.add(month);
    // The estimate's own dates say how far it reaches, not the month end.
    if (month == newestMonth) {
      salesDays.addAll(inWindow);
    } else {
      salesDays.addAll(dateKeys.where((d) =>
          d.startsWith('${month.substring(0, 4)}-${month.substring(4)}')));
    }
    historyDays.addAll(rows
        .where((r) => linkedIds.contains(r['Package ID']))
        .map((r) => _validDay(r['Order Charged Date'])!)
        .where((d) => !d.isBefore(window.from) && !d.isAfter(window.through)));
    final uniqueCharges = rows.where((row) {
      final day = row['Order Charged Date']!;
      return dateKeys.contains(day) &&
          linkedIds.contains(row['Package ID']) &&
          row['Financial Status']!.trim().toLowerCase() == 'charged' &&
          isFirstGoogleCharge(row, month, chargedIn);
    }).toList();
    for (final id in ids) {
      googleRevenue(uniqueCharges, id, dates).forEach((currency, amount) {
        soldByPackage[id]!
            .update(currency, (v) => v + amount, ifAbsent: () => amount);
      });
    }
  }
  final salesTail = history
      ? (through: null, partial: true)
      : _googleTail(salesDays, dates, window);
  final out = <(Store, String), PortfolioMetrics>{};
  for (final id in ids) {
    if (obsolete()) break;
    final months = await monthsFor('stats/installs/installs_${id}_',
        RegExp('^stats/installs/installs_${RegExp.escape(id)}_(\\d{6})_'));
    final rows = <Map<String, String>>[];
    final coveredDays = <String>{};
    for (final month in months) {
      if (obsolete()) break;
      final report = await _available(
          () => library.googleInstalls(client, bucket, id, month));
      if (report == null) continue;
      // The library keeps one row per day and segment (8f8ec89).
      for (final row in report) {
        final day = row['Date'];
        if (day == null ||
            !dateKeys.contains(day) ||
            _month(DateTime.parse(day)) != month ||
            row['Package Name'] != id ||
            int.tryParse(row['Daily User Installs']?.trim() ?? '') == null) {
          continue;
        }
        coveredDays.add(day);
        rows.add(row);
      }
    }
    historyDays.addAll(coveredDays
        .map(DateTime.parse)
        .map((d) => DateTime.utc(d.year, d.month, d.day)));
    final installs = googleInstalls(rows, dates);
    final installTail = history
        ? (through: null, partial: coveredDays.length < dates.length)
        : _googleTail(coveredDays, dates, window);
    out[(Store.google, id)] = PortfolioMetrics(
      downloads: coveredDays.isEmpty ? null : installs.installs,
      revenue: salesMonths.isEmpty ? null : sumUsd(soldByPackage[id]!, table),
      downloadsPartial: installTail.partial,
      revenuePartial: salesTail.partial,
      downloadsThrough: installTail.through,
      revenueThrough: salesMonths.isEmpty ? null : salesTail.through,
    );
  }
  return (metrics: out, coverage: _bounds(historyDays));
}
