import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Resumen e histórico local de Microsoft Store con una fuente falsa: las
// cuentas de 30 días, la comparación, la puntuación y los estados en gris.

class _FakeMs implements MicrosoftReportsSource {
  _FakeMs({
    this.published = true,
    this.days = const [],
    this.freshness,
    this.ratingDays = const [],
    this.failAcquisitions = false,
  });
  final bool published;
  final List<MicrosoftDay> days;
  final DateTime? freshness;
  final List<MicrosoftRatingDay> ratingDays;
  final bool failAcquisitions;
  final asked = <(String, DateTime, DateTime)>[];

  @override
  Future<MicrosoftApp> app(String storeId) async =>
      MicrosoftApp(id: storeId, name: 'X', published: published);

  @override
  Future<MicrosoftFigures> acquisitions(
      String storeId, DateTime from, DateTime through) async {
    asked.add((storeId, from, through));
    if (failAcquisitions) throw ApiException(500, 'boom');
    return MicrosoftFigures([
      for (final d in days)
        if (!d.day.isBefore(from) && !d.day.isAfter(through)) d
    ], freshness: freshness);
  }

  @override
  Future<List<MicrosoftRatingDay>> ratings(
          String storeId, DateTime from, DateTime through) async =>
      ratingDays;
}

final _now = DateTime(2026, 12, 18, 10);
const _app = LinkedApp(id: 'sd', name: 'Store Desk', microsoftStoreId: '9NA');

DateTime _d(int m, int d) => DateTime.utc(2026, m, d);

void main() {
  group('Resumen', () {
    test('30 días hasta el último completo, comparados con los 30 anteriores',
        () async {
      final ms = _FakeMs(
        freshness: DateTime(2026, 12, 17, 8),
        days: [
          MicrosoftDay(_d(12, 16), downloads: 4, usd: 2),
          MicrosoftDay(_d(11, 17), downloads: 6, usd: 3),
          // Fuera de la ventana: el día de la frescura aún está a medias.
          MicrosoftDay(_d(12, 17), downloads: 100, usd: 100),
          // Periodo anterior.
          MicrosoftDay(_d(11, 16), downloads: 5, usd: 1),
        ],
        ratingDays: [
          MicrosoftRatingDay(_d(12, 1), const [0, 0, 0, 0, 2]),
          MicrosoftRatingDay(_d(12, 2), const [0, 0, 1, 0, 0]),
        ],
      );
      final o = await refreshOverview(
          app: _app,
          data: const LocalData(),
          asc: null,
          play: null,
          microsoft: ms,
          now: _now);
      final s = o.microsoft;
      expect(s.linked, isTrue);
      expect(s.dataUntil, _d(12, 16));
      expect((s.downloads as Value<int>).value, 10);
      expect((s.revenue as Value<Revenue>).value.usd, 5);
      expect(s.previousDownloads, 5);
      expect(s.downloadsChange, isNotNull);
      final r = (s.rating as Value<Rating>).value;
      expect(r.count, 3);
      expect(r.average, closeTo(13 / 3, 1e-9));
      // Apple y Google no están enlazadas: solo sale Microsoft.
      expect(o.linkedStores.map((x) => x.store), [Store.microsoft]);
    });

    test('sin publicar: cifras en gris y no pide adquisiciones', () async {
      final ms = _FakeMs(published: false);
      final o = await refreshOverview(
          app: _app,
          data: const LocalData(),
          asc: null,
          play: null,
          microsoft: ms,
          now: _now);
      expect(
          o.microsoft.downloads,
          isA<Unavailable>()
              .having((u) => u.reason, 'r', UnavailableReason.notPublished));
      expect(ms.asked, isEmpty);
    });

    test('sin cuenta: tarjeta con el aviso; sin Store ID: sin tarjeta',
        () async {
      final o = await refreshOverview(
          app: _app, data: const LocalData(), asc: null, play: null, now: _now);
      expect(o.microsoft.linked, isTrue);
      expect(
          o.microsoft.downloads,
          isA<Unavailable>()
              .having((u) => u.reason, 'r', UnavailableReason.noAccount));
      final none = await refreshOverview(
          app: const LinkedApp(id: 'x', name: 'X'),
          data: const LocalData(),
          asc: null,
          play: null,
          microsoft: _FakeMs(),
          now: _now);
      expect(none.microsoft.linked, isFalse);
      expect(none.linkedStores, isEmpty);
    });

    test('un fallo queda en su cifra y la puntuación sigue', () async {
      final o = await refreshOverview(
          app: _app,
          data: const LocalData(),
          asc: null,
          play: null,
          microsoft: _FakeMs(failAcquisitions: true, ratingDays: [
            MicrosoftRatingDay(_d(12, 1), const [0, 0, 0, 1, 0])
          ]),
          now: _now);
      expect(o.microsoft.downloads, isA<Failed<int>>());
      expect(o.microsoft.rating, isA<Value<Rating>>());
    });

    test('la foto guarda y lee Microsoft', () {
      final shot = AppOverview(
        appId: 'sd',
        apple: const StoreOverview.notLinked(Store.apple),
        google: const StoreOverview.notLinked(Store.google),
        microsoft: const StoreOverview.noAccount(Store.microsoft),
        refreshedAt: _epoch,
      );
      final back = AppOverview.fromJson(shot.toJson());
      expect(back.microsoft.linked, isTrue);
      expect(back.linkedStores.single.store, Store.microsoft);
      // Una foto anterior a Microsoft no lo trae: queda sin enlazar.
      final old = shot.toJson()..remove('microsoft');
      expect(AppOverview.fromJson(old).microsoft.linked, isFalse);
    });
  });

  group('histórico local', () {
    test('días sin filas son cero; tras el último completo, pendientes',
        () async {
      final ms = _FakeMs(
        freshness: DateTime(2026, 12, 17, 8),
        days: [
          MicrosoftDay(_d(12, 10), downloads: 2, usd: 1.5),
          MicrosoftDay(_d(12, 12), downloads: 1),
        ],
        ratingDays: [
          MicrosoftRatingDay(_d(12, 11), const [0, 0, 0, 0, 1]),
        ],
      );
      final sync = await syncMicrosoftHistory(
          source: ms, storeIds: const ['9NA'], now: _now);
      expect(sync.error, isNull);
      final h = sync.history;
      expect(h.store, Store.microsoft);
      final p = h.products['9NA']!;
      expect(p.downloads.spans.first.from, _d(12, 10));
      expect(p.downloads.spans.map((s) => s.value), [2, 0, 1, 0, 0, 0, 0]);
      expect(p.downloads.covers(_d(12, 10), _d(12, 16)), isTrue);
      expect(p.downloads.pending, {_d(12, 17), _d(12, 18)});
      expect(p.revenue.spans.first.value, {'USD': 1.5});
      expect(p.ratings.single.rating.count, 1);

      // Y el resumen de un periodo lo suma sin red.
      final portfolio = summarizePortfolio(
          data: const LocalData(apps: [_app]),
          apple: null,
          google: null,
          microsoft: h,
          period: PortfolioPeriod.week,
          now: _now);
      final m = portfolio.apps['sd']![Store.microsoft]!;
      expect(m.downloads, 1);
    });

    test('sin adquisiciones, el periodo es cero, no un guion', () async {
      final sync = await syncMicrosoftHistory(
          source: _FakeMs(), storeIds: const ['9NA'], now: _now);
      expect(sync.error, isNull);
      final p = sync.history.products['9NA']!;
      // Sin filas ni frescura, los datos llegan hasta ayer.
      expect(p.downloads.spans.last.from, _d(12, 17));
      expect(p.downloads.pending, {_d(12, 18)});
      final portfolio = summarizePortfolio(
          data: const LocalData(apps: [_app]),
          apple: null,
          google: null,
          microsoft: sync.history,
          period: PortfolioPeriod.month,
          now: _now);
      final m = portfolio.apps['sd']![Store.microsoft]!;
      expect(m.downloads, 0);
      expect(m.revenue?.usd, 0);
    });

    test('un fallo deja el error y no borra lo guardado', () async {
      final before = MetricsHistory(store: Store.microsoft, products: {
        '9NA': ProductHistory(
            downloads: MetricSeries(spans: [Span(_d(12, 1), _d(12, 1), 3)]))
      });
      final sync = await syncMicrosoftHistory(
          source: _FakeMs(failAcquisitions: true),
          storeIds: const ['9NA'],
          now: _now,
          previous: before);
      expect(sync.error, isA<ApiException>());
      expect(sync.history.products['9NA']!.downloads.spans.single.value, 3);
    });
  });
}

final _epoch = DateTime.utc(2026, 12, 18);
