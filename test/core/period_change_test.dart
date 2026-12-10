import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// FTD cambio-frente-periodo-anterior: sube, baja o estable frente al periodo
// anterior, y cuándo no hay comparación.

Revenue usd(double v, [Map<String, double> other = const {}]) =>
    Revenue(usd: v, unconverted: other);

void main() {
  group('PeriodChange.between', () {
    test('sube y baja con el porcentaje redondeado', () {
      expect(PeriodChange.between(112, 100)?.trend, ChangeTrend.up);
      expect(PeriodChange.between(112, 100)?.percent, 12);
      expect(PeriodChange.between(90, 100)?.trend, ChangeTrend.down);
      expect(PeriodChange.between(90, 100)?.percent, 10);
      expect(PeriodChange.between(90, 100)?.difference, 10);
      expect(PeriodChange.between(101.5, 100)?.percent, 2);
    });

    test('estable si el porcentaje redondea a 0, o los dos son 0', () {
      expect(PeriodChange.between(1004, 1000)?.trend, ChangeTrend.stable);
      expect(PeriodChange.between(996, 1000)?.trend, ChangeTrend.stable);
      expect(PeriodChange.between(1005, 1000)?.trend, ChangeTrend.up);
      expect(PeriodChange.between(0, 0)?.trend, ChangeTrend.stable);
      expect(PeriodChange.between(5, 5)?.trend, ChangeTrend.stable);
    });

    test('antes 0: sube con la diferencia, sin porcentaje', () {
      final c = PeriodChange.between(12, 0)!;
      expect(c.trend, ChangeTrend.up);
      expect(c.percent, isNull);
      expect(c.difference, 12);
    });

    test('caer a 0 es bajar un 100 %', () {
      expect(PeriodChange.between(0, 40)?.trend, ChangeTrend.down);
      expect(PeriodChange.between(0, 40)?.percent, 100);
    });

    test('sin comparación con cifras no finitas o negativas', () {
      expect(PeriodChange.between(double.nan, 1), isNull);
      expect(PeriodChange.between(1, double.infinity), isNull);
      expect(PeriodChange.between(-1, 1), isNull);
      expect(PeriodChange.between(1, -1), isNull);
    });
  });

  group('previousPortfolioWindow', () {
    final now = DateTime(2026, 12, 7);

    test('misma duración, justo antes; «Todo» no tiene anterior', () {
      for (final p in PortfolioPeriod.values) {
        final w = portfolioWindow(p, now);
        final before = previousPortfolioWindow(p, w);
        if (p == PortfolioPeriod.all) {
          expect(before, isNull);
          continue;
        }
        expect(before!.through, w.from.subtract(const Duration(days: 1)));
        expect(before.through.difference(before.from),
            w.through.difference(w.from));
      }
    });

    test('con los últimos días sin publicar, tantos días como hay datos', () {
      final w = portfolioWindow(PortfolioPeriod.week, now);
      final before = previousPortfolioWindow(PortfolioPeriod.week, w,
          through: DateTime.utc(2026, 12, 5));
      // 30 nov..5 dic tiene 6 días: 24..29 nov.
      expect(before, (
        from: DateTime.utc(2026, 11, 24),
        through: DateTime.utc(2026, 11, 29)
      ));
    });

    test('un último día fuera de la ventana no la alarga ni la invierte', () {
      final w = portfolioWindow(PortfolioPeriod.week, now);
      expect(
          previousPortfolioWindow(PortfolioPeriod.week, w,
              through: DateTime.utc(2027)),
          previousPortfolioWindow(PortfolioPeriod.week, w));
      expect(
          previousPortfolioWindow(PortfolioPeriod.week, w,
              through: DateTime.utc(2026, 11, 1)),
          isNull);
    });
  });

  group('PortfolioMetrics: cambio', () {
    const before = PortfolioMetrics(
        downloads: 100, revenue: Revenue(usd: 50, unconverted: {}));

    test('compara descargas e ingresos en US\$', () {
      final m =
          PortfolioMetrics(downloads: 80, revenue: usd(60), previous: before);
      expect(m.downloadsChange, PeriodChange.between(80, 100));
      expect(m.revenueChange, PeriodChange.between(60, 50));
    });

    test('sin flecha cuando la comparación engañaría', () {
      expect(const PortfolioMetrics(downloads: 1).downloadsChange, isNull);
      expect(
          PortfolioMetrics(
                  downloads: 1, downloadsPartial: true, previous: before)
              .downloadsChange,
          isNull);
      expect(
          const PortfolioMetrics(
                  downloads: 1,
                  previous:
                      PortfolioMetrics(downloads: 1, downloadsPartial: true))
              .downloadsChange,
          isNull);
      expect(
          PortfolioMetrics(
                  downloads: 1,
                  previous: PortfolioMetrics(
                      downloads: 1,
                      downloadsThrough: DateTime.utc(2026, 11, 1)))
              .downloadsChange,
          isNull);
      expect(
          PortfolioMetrics(revenue: usd(1, {'XTS': 3}), previous: before)
              .revenueChange,
          isNull);
      expect(
          PortfolioMetrics(
                  revenue: usd(1), revenuePartial: true, previous: before)
              .revenueChange,
          isNull);
    });

    test('el total compara solo si todas las partes tienen anterior', () {
      final total = PortfolioMetrics.combine([
        PortfolioMetrics(downloads: 10, revenue: usd(1), previous: before),
        PortfolioMetrics(downloads: 20, revenue: usd(2), previous: before),
      ]);
      expect(total.previous?.downloads, 200);
      expect(total.previous?.revenue?.usd, 100);
      expect(total.downloadsChange?.trend, ChangeTrend.down);
      final missing = PortfolioMetrics.combine([
        PortfolioMetrics(downloads: 10, previous: before),
        const PortfolioMetrics(downloads: 20),
      ]);
      expect(missing.previous, isNull);
      expect(missing.downloadsChange, isNull);
    });
  });

  group('StoreOverview: periodo anterior', () {
    StoreOverview shot(Metric<int> downloads) => StoreOverview(
          store: Store.apple,
          linked: true,
          published: const Value(true),
          downloads: downloads,
          revenue: Value(usd(30)),
          rating: const Unavailable(UnavailableReason.noRatings),
          previousDownloads: 50,
          previousRevenue: usd(20),
        );

    test('viaja en el JSON y una foto vieja sin él no tiene flecha', () {
      final back =
          StoreOverview.fromJson(shot(const Value(60)).toJson(), Store.apple);
      expect(back.previousDownloads, 50);
      expect(back.previousRevenue?.usd, 20);
      expect(back.downloadsChange?.percent, 20);
      expect(back.revenueChange?.percent, 50);
      final old = shot(const Value(60)).toJson()
        ..remove('previousDownloads')
        ..remove('previousRevenue');
      final legacy = StoreOverview.fromJson(old, Store.apple);
      expect(legacy.downloadsChange, isNull);
      expect(legacy.revenueChange, isNull);
    });

    test('un valor antiguo (error de la tienda) no lleva flecha', () {
      expect(
          shot(const Failed(status: 500, message: 'x', stale: 60))
              .downloadsChange,
          isNull);
    });

    test('al fusionar con la foto previa manda el periodo anterior nuevo', () {
      final previous = AppOverview(
          appId: 'a',
          apple: shot(const Value(60)),
          google: const StoreOverview.notLinked(Store.google),
          refreshedAt: DateTime.utc(2026));
      final fresh = AppOverview(
          appId: 'a',
          apple: StoreOverview(
              store: Store.apple,
              linked: true,
              published: const Value(true),
              downloads: const Failed(status: 500, message: 'x'),
              revenue: const Failed(status: 500, message: 'x'),
              rating: const Unavailable(UnavailableReason.noRatings)),
          google: const StoreOverview.notLinked(Store.google),
          refreshedAt: DateTime.utc(2026, 1, 2));
      final merged = mergeOverview(previous, fresh);
      expect(merged.apple.previousDownloads, isNull);
      expect(merged.apple.downloadsChange, isNull);
    });
  });

  group('summarizePortfolio: periodo anterior desde el histórico', () {
    DateTime d(int m, int day) => DateTime.utc(2026, m, day);
    Span<int> one(int m, int day, int v) => Span(d(m, day), d(m, day), v);
    Span<Map<String, double>> usdDay(int m, int day, double v) =>
        Span(d(m, day), d(m, day), {'USD': v});
    const data =
        LocalData(apps: [LinkedApp(id: 'a', name: 'A', appleAppId: '1')]);
    final now = DateTime(2026, 12, 7, 12);
    // Semana: 30 nov..7 dic (8 días); la anterior, 22..29 nov.
    PortfolioMetrics week(ProductHistory p) => summarizePortfolio(
            data: data,
            apple: MetricsHistory(store: Store.apple, products: {'1': p}),
            google: null,
            period: PortfolioPeriod.week,
            now: now)
        .apps['a']![Store.apple]!;

    test('compara con los mismos días justo antes, sin red', () {
      final m = week(ProductHistory(
        downloads: MetricSeries(spans: [
          for (var day = 22; day <= 29; day++) one(11, day, 10),
          one(11, 30, 12),
          for (var day = 1; day <= 7; day++) one(12, day, 12),
        ]),
        revenue: MetricSeries(spans: [
          for (var day = 22; day <= 29; day++) usdDay(11, day, 5),
          usdDay(11, 30, 5),
          for (var day = 1; day <= 7; day++) usdDay(12, day, 5),
        ]),
      ));
      expect(m.previous?.downloads, 80);
      expect(m.downloadsChange?.trend, ChangeTrend.up);
      expect(m.downloadsChange?.percent, 20);
      expect(m.revenueChange?.trend, ChangeTrend.stable);
    });

    test('con los últimos días sin publicar, el anterior se acorta', () {
      final m = week(ProductHistory(
        downloads: MetricSeries(spans: [
          for (var day = 22; day <= 29; day++) one(11, day, 1),
          one(11, 30, 2),
          for (var day = 1; day <= 5; day++) one(12, day, 2),
        ], pending: {
          d(12, 6),
          d(12, 7)
        }),
      ));
      expect(m.downloadsThrough, d(12, 5));
      // 30 nov..5 dic son 6 días: el anterior, 24..29 nov.
      expect(m.previous?.downloads, 6);
      expect(m.downloadsChange?.percent, 100);
    });

    test('un día sin guardar en el anterior no se lee como 0: sin flecha', () {
      final m = week(ProductHistory(
        downloads: MetricSeries(spans: [
          for (var day = 25; day <= 29; day++) one(11, day, 1),
          one(11, 30, 2),
          for (var day = 1; day <= 7; day++) one(12, day, 2),
        ]),
      ));
      expect(m.downloads, 16);
      expect(m.previous?.downloadsPartial, true);
      expect(m.downloadsChange, isNull);
    });

    test('«Todo» no tiene periodo anterior', () {
      final m = summarizePortfolio(
              data: data,
              apple: MetricsHistory(store: Store.apple, products: {
                '1': ProductHistory(
                    downloads: MetricSeries(spans: [one(12, 1, 3)])),
              }),
              google: null,
              period: PortfolioPeriod.all,
              now: now)
          .apps['a']![Store.apple]!;
      expect(m.previous, isNull);
      expect(m.downloadsChange, isNull);
    });
  });
}
