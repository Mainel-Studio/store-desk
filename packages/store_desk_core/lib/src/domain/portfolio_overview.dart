import '../core/local_data.dart';
import '../core/metrics_history.dart';
import '../core/models.dart';
import '../core/overview.dart';
import '../core/period_change.dart';
import '../core/rate_tables.dart';
import 'report_library.dart';
import '../ports/store_readers.dart';
import 'metrics_sync.dart';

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

/// The period a figure is compared with: as many days as [window] has up to
/// [through] (the last day with data; the window's end when null), ending
/// the day before the window starts. Null for [PortfolioPeriod.all].
PortfolioWindow? previousPortfolioWindow(
    PortfolioPeriod period, PortfolioWindow window,
    {DateTime? through}) {
  if (period == PortfolioPeriod.all) return null;
  final end = through == null || through.isAfter(window.through)
      ? window.through
      : through;
  if (end.isBefore(window.from)) return null;
  final days = end.difference(window.from).inDays;
  final last =
      DateTime.utc(window.from.year, window.from.month, window.from.day - 1);
  return (
    from: DateTime.utc(last.year, last.month, last.day - days),
    through: last,
  );
}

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
      this.rating,
      this.downloadsPartial = false,
      this.revenuePartial = false,
      this.downloadsThrough,
      this.revenueThrough,
      this.previous});
  final int? downloads;
  final Revenue? revenue;

  /// The same figures for the period before, as many days long as the ones
  /// with data here; null when there is nothing to compare with.
  final PortfolioMetrics? previous;

  /// Change of [downloads] against [previous]; null when either side misses
  /// days or the comparison would not be fair.
  PeriodChange? get downloadsChange {
    final before = previous;
    final now = downloads, then = before?.downloads;
    if (before == null || now == null || then == null) return null;
    if (downloadsPartial || before.downloadsPartial) return null;
    if (before.downloadsThrough != null) return null;
    return PeriodChange.between(now, then);
  }

  /// Change of [revenue] in US\$ against [previous]; null as
  /// [downloadsChange], and also when an amount could not be converted.
  PeriodChange? get revenueChange {
    final before = previous;
    final now = revenue, then = before?.revenue;
    if (before == null || now == null || then == null) return null;
    if (revenuePartial || before.revenuePartial) return null;
    if (before.revenueThrough != null) return null;
    if (now.unconverted.isNotEmpty || then.unconverted.isNotEmpty) return null;
    return PeriodChange.between(now.usd, then.usd);
  }

  /// La puntuación al final del periodo, del histórico local. No se suma en
  /// los totales.
  final Rating? rating;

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
    final all = slices.toList();
    // A total compares only when every part has its previous period.
    final previous = all.isEmpty || all.any((m) => m.previous == null)
        ? null
        : _combine(all.map((m) => m.previous!));
    final current = _combine(all);
    return PortfolioMetrics(
        downloads: current.downloads,
        revenue: current.revenue,
        downloadsPartial: current.downloadsPartial,
        revenuePartial: current.revenuePartial,
        downloadsThrough: current.downloadsThrough,
        revenueThrough: current.revenueThrough,
        previous: previous);
  }

  static PortfolioMetrics _combine(Iterable<PortfolioMetrics> slices) {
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

/// Las cifras de [period] para cada app de [data], calculadas solo con los
/// históricos locales [apple] y [google]: no pide nada a la red (spec
/// historico-local-metricas).
PortfolioOverview summarizePortfolio({
  required LocalData data,
  required MetricsHistory? apple,
  required MetricsHistory? google,
  MetricsHistory? microsoft,
  required PortfolioPeriod period,
  required DateTime now,
}) {
  final window = portfolioWindow(period, now);
  final rates = data.ratesFor(null);
  final table = RateTableVersion(
      number: rates.version, date: now, plr: rates.plr, fx: rates.fx);
  final apps = <String, Map<Store, PortfolioMetrics>>{};
  final linked = <ProductHistory>[];
  // Dos apps con la misma ficha de tienda: la cifra va solo a la primera,
  // para no contarla dos veces en el total.
  final seen = <(Store, String)>{};
  for (final app in data.apps) {
    final figures = apps[app.id] = <Store, PortfolioMetrics>{};
    for (final (store, id, history) in [
      (Store.apple, app.appleAppId, apple),
      (Store.google, app.googlePackage, google),
      (Store.microsoft, app.microsoftStoreId, microsoft),
    ]) {
      if (id == null || id.isEmpty || !seen.add((store, id))) continue;
      final product = history?.products[id];
      if (product == null) {
        figures[store] = const PortfolioMetrics();
        continue;
      }
      linked.add(product);
      figures[store] = metricsFor(product, window, table, period: period);
    }
  }
  return PortfolioOverview(window, apps,
      availableWindow: activityBounds(linked));
}

/// Las cifras de una app en una tienda dentro de [window]. Con [period],
/// también las del periodo anterior para comparar (FTD
/// cambio-frente-periodo-anterior), del mismo histórico y sin red.
PortfolioMetrics metricsFor(
    ProductHistory product, PortfolioWindow window, RateTableVersion table,
    {PortfolioPeriod? period}) {
  final downloads = filterSeries(product.downloads, window, addCounts);
  final revenue = filterSeries(product.revenue, window, addAmounts);
  PortfolioMetrics? previous;
  if (period != null) {
    // Tantos días como los que tienen dato ahora; un día sin guardar en el
    // periodo anterior no se lee como cero: esa cifra no se compara.
    final d =
        previousPortfolioWindow(period, window, through: downloads.through);
    final r = previousPortfolioWindow(period, window, through: revenue.through);
    final pd = d == null ? null : filterSeries(product.downloads, d, addCounts);
    final pr = r == null ? null : filterSeries(product.revenue, r, addAmounts);
    if (pd != null || pr != null) {
      previous = PortfolioMetrics(
        downloads: pd?.value,
        downloadsPartial: pd == null ||
            pd.partial ||
            !product.downloads.covers(d!.from, d.through),
        downloadsThrough: pd?.through,
        revenue: pr?.value == null ? null : sumUsd(pr!.value!, table),
        revenuePartial: pr == null ||
            pr.partial ||
            product.revenueUnattributed ||
            !product.revenue.covers(r!.from, r.through),
        revenueThrough: pr?.through,
      );
    }
  }
  return PortfolioMetrics(
    downloads: downloads.value,
    revenue: revenue.value == null ? null : sumUsd(revenue.value!, table),
    rating: ratingAt(product.ratings, window),
    downloadsPartial: downloads.partial,
    revenuePartial: revenue.partial ||
        (revenue.value != null && product.revenueUnattributed),
    downloadsThrough: downloads.through,
    revenueThrough: revenue.through,
    previous: previous,
  );
}

/// Lee de las tiendas el periodo [period] y lo resume: lo mismo que un
/// refresco del histórico limitado a esas fechas seguido de
/// [summarizePortfolio]. La app usa el histórico guardado; esto queda para
/// las pruebas y para quien no guarda nada.
Future<PortfolioOverview> readPortfolioOverview({
  required LocalData data,
  required AppleReportsSource? asc,
  required GoogleReportsSource? play,
  MicrosoftReportsSource? microsoft,
  required PortfolioPeriod period,
  required DateTime now,
  bool Function()? isObsolete,
  ReportLibrary? reports,
}) async {
  final library = reports ?? ReportLibrary(clock: () => now);
  final window = portfolioWindow(period, now);
  final range = period == PortfolioPeriod.all ? null : window;
  final histories = await syncPortfolioHistories(
      library: library,
      data: data,
      asc: asc,
      play: play,
      microsoft: microsoft,
      now: now,
      range: range,
      isObsolete: isObsolete);
  if (isObsolete?.call() ?? false) return PortfolioOverview(window, {});
  return summarizePortfolio(
      data: data,
      apple: histories.apple?.history,
      google: histories.google?.history,
      microsoft: histories.microsoft?.history,
      period: period,
      now: now);
}

/// Refresca los históricos de las dos cuentas de [data] a la vez, para todas
/// sus apps enlazadas. Una tienda sin cliente o sin cuenta de informes queda
/// en null. Nunca lanza.
Future<({MetricsSync? apple, MetricsSync? google, MetricsSync? microsoft})>
    syncPortfolioHistories({
  required ReportLibrary library,
  required LocalData data,
  required AppleReportsSource? asc,
  required GoogleReportsSource? play,
  MicrosoftReportsSource? microsoft,
  required DateTime now,
  MetricsHistory? apple,
  MetricsHistory? google,
  MetricsHistory? microsoftHistory,
  PortfolioWindow? range,
  bool force = false,
  bool Function()? isObsolete,
}) async {
  final appleIds = {
    for (final a in data.apps)
      if (a.appleAppId case final id?) id
  };
  final packages = {
    for (final a in data.apps)
      if (a.googlePackage case final id?) id
  };
  final storeIds = {
    for (final a in data.apps)
      if (a.microsoftStoreId case final id? when id.isNotEmpty) id
  };
  final vendor = data.appleVendorNumber;
  final bucket = data.googleReportsBucket;
  final results = await Future.wait([
    appleIds.isNotEmpty && asc != null && vendor != null && vendor.isNotEmpty
        ? syncAppleHistory(
            library: library,
            asc: asc,
            vendor: vendor,
            appIds: appleIds,
            now: now,
            previous: apple,
            range: range,
            force: force,
            isObsolete: isObsolete)
        : Future<MetricsSync?>.value(),
    packages.isNotEmpty && play != null && bucket != null && bucket.isNotEmpty
        ? syncGoogleHistory(
            library: library,
            play: play,
            bucket: bucket,
            packages: packages,
            now: now,
            previous: google,
            range: range,
            force: force,
            isObsolete: isObsolete)
        : Future<MetricsSync?>.value(),
    storeIds.isNotEmpty && microsoft != null
        ? syncMicrosoftHistory(
            source: microsoft,
            storeIds: storeIds,
            now: now,
            previous: microsoftHistory,
            range: range,
            isObsolete: isObsolete)
        : Future<MetricsSync?>.value(),
  ]);
  return (apple: results[0], google: results[1], microsoft: results[2]);
}
