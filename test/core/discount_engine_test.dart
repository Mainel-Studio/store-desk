import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/discount_engine.dart';

DiscountDraft draft({
  int percent = 30,
  DateTime? start,
  DateTime? end,
}) =>
    DiscountDraft(
      percent: percent,
      startDay: start ?? DateTime(2026, 12, 1),
      endDay: end ?? DateTime(2026, 12, 10),
    );

final today = DateTime(2026, 11, 29);

List<DraftError> errs(DiscountDraft d, {bool existing = false}) =>
    DiscountEngine.validate(d, today: today, hasExistingDiscount: existing);

DiscountNormal appleNormal(double amount, List<double> points,
        {String iso2 = 'ES', String currency = 'EUR'}) =>
    DiscountNormal(
      iso2: iso2,
      iso3: 'XXX',
      amount: amount,
      currency: currency,
      applePoints: [
        for (var i = 0; i < points.length; i++) DiscountPoint('p$i', points[i]),
      ],
    );

DiscountNormal googleNormal(double amount, String currency) =>
    DiscountNormal(iso2: 'XX', iso3: 'XXX', amount: amount, currency: currency);

void main() {
  group('validate', () {
    test('borrador válido no da errores', () {
      expect(errs(draft()), isEmpty);
    });

    test('percentOutOfRange: 0, 100 y negativo', () {
      expect(errs(draft(percent: 0)), [DraftError.percentOutOfRange]);
      expect(errs(draft(percent: 100)), [DraftError.percentOutOfRange]);
      expect(errs(draft(percent: -5)), [DraftError.percentOutOfRange]);
      expect(errs(draft(percent: 1)), isEmpty);
      expect(errs(draft(percent: 99)), isEmpty);
    });

    test('endBeforeStart; mismo día es válido', () {
      expect(
          errs(draft(start: DateTime(2026, 12, 5), end: DateTime(2026, 12, 4))),
          [DraftError.endBeforeStart]);
      expect(
          errs(draft(start: DateTime(2026, 12, 5), end: DateTime(2026, 12, 5))),
          isEmpty);
    });

    test('startInPast; hoy es válido', () {
      expect(
          errs(
              draft(start: DateTime(2026, 11, 28), end: DateTime(2026, 12, 2))),
          [DraftError.startInPast]);
      expect(
          errs(
              draft(start: DateTime(2026, 11, 29), end: DateTime(2026, 12, 2))),
          isEmpty);
    });

    test('startTooSoon: hoy solo se rechaza con requireFutureStart', () {
      final d =
          draft(start: DateTime(2026, 11, 29), end: DateTime(2026, 12, 2));
      expect(DiscountEngine.validate(d, today: today), isEmpty);
      expect(DiscountEngine.validate(d, today: today, requireFutureStart: true),
          [DraftError.startTooSoon]);
      final tomorrow =
          draft(start: DateTime(2026, 11, 30), end: DateTime(2026, 12, 2));
      expect(
          DiscountEngine.validate(tomorrow,
              today: today, requireFutureStart: true),
          isEmpty);
    });

    test('startInPast ignora la hora del día', () {
      final d = DiscountDraft(
          percent: 30,
          startDay: DateTime(2026, 11, 29, 3),
          endDay: DateTime(2026, 12, 2));
      final r = DiscountEngine.validate(d, today: DateTime(2026, 11, 29, 22));
      expect(r, isEmpty);
    });

    test('tooLong: más de un año inclusivo', () {
      // 1 dic 2026 .. 30 nov 2027 = exactamente un año: válido
      expect(
          errs(
              draft(start: DateTime(2026, 12, 1), end: DateTime(2027, 11, 30))),
          isEmpty);
      expect(
          errs(draft(start: DateTime(2026, 12, 1), end: DateTime(2027, 12, 1))),
          [DraftError.tooLong]);
    });

    test('startTooFar: después del 31 dic del año siguiente', () {
      expect(
          errs(draft(
              start: DateTime(2027, 12, 31), end: DateTime(2027, 12, 31))),
          isEmpty);
      expect(
          errs(draft(start: DateTime(2028, 1, 1), end: DateTime(2028, 1, 2))),
          [DraftError.startTooFar]);
    });

    test('alreadyHasDiscount', () {
      expect(errs(draft(), existing: true), [DraftError.alreadyHasDiscount]);
    });

    test('acumula varios errores', () {
      final r = errs(
          draft(
              percent: 0,
              start: DateTime(2026, 11, 1),
              end: DateTime(2026, 10, 1)),
          existing: true);
      expect(
          r,
          containsAll([
            DraftError.percentOutOfRange,
            DraftError.endBeforeStart,
            DraftError.startInPast,
            DraftError.alreadyHasDiscount,
          ]));
    });
  });

  group('flagged (percent 30, normal 100)', () {
    bool flaggedFor(double discountedPrice) {
      final rows = DiscountEngine.rowsApple([
        appleNormal(100, [discountedPrice, 100])
      ], 30);
      expect(rows, hasLength(1));
      return rows.single.flagged;
    }

    test('real 24.9 marcado', () {
      final rows = DiscountEngine.rowsApple([
        appleNormal(100, [75.1, 100])
      ], 30);
      expect(rows.single.realPercent, closeTo(24.9, 1e-9));
      expect(rows.single.flagged, isTrue);
    });
    test('real 25.0 no marcado', () => expect(flaggedFor(75), isFalse));
    test('real 35.0 no marcado', () => expect(flaggedFor(65), isFalse));
    test('real 35.1 marcado', () => expect(flaggedFor(64.9), isTrue));
  });

  group('rowsApple', () {
    test('elige el punto más cercano estrictamente por debajo', () {
      // objetivo 70; el más cercano global sería 70.5 o 100 no; 99 queda lejos
      final rows = DiscountEngine.rowsApple([
        appleNormal(100, [50, 69, 72, 99, 100, 120])
      ], 30);
      final r = rows.single;
      expect(r.discounted.amount, 69);
      expect(r.applePointId, 'p1');
      expect(r.normal.amount, 100);
      expect(r.atMinimum, isFalse);
      expect(r.realPercent, closeTo(31, 1e-9));
      expect(r.flagged, isFalse);
    });

    test('nunca elige el precio normal aunque sea el más cercano', () {
      // 1%: objetivo 99; el más cercano es 100 (no válido), se toma 98
      final rows = DiscountEngine.rowsApple([
        appleNormal(100, [90, 98, 100, 101])
      ], 1);
      expect(rows.single.discounted.amount, 98);
    });

    test('omite el territorio sin punto inferior', () {
      final rows = DiscountEngine.rowsApple([
        appleNormal(100, [100, 110], iso2: 'AA'),
        appleNormal(100, [60, 100], iso2: 'BB'),
      ], 30);
      expect(rows.map((r) => r.iso2), ['BB']);
    });
  });

  group('rowsGoogle', () {
    test('redondea a 2 decimales (EUR)', () {
      final r =
          DiscountEngine.rowsGoogle([googleNormal(4.99, 'EUR')], 30).single;
      expect(r.discounted.amount, 3.49); // 3.493
      expect(r.discounted.decimals, 2);
      expect(r.discounted.currency, 'EUR');
      expect(r.atMinimum, isFalse);
      expect(r.applePointId, isNull);
    });

    test('redondea a entero en moneda sin decimales (JPY)', () {
      final r =
          DiscountEngine.rowsGoogle([googleNormal(1000, 'JPY')], 33).single;
      expect(r.discounted.amount, 670);
      final r2 =
          DiscountEngine.rowsGoogle([googleNormal(999, 'JPY')], 33).single;
      expect(r2.discounted.amount, 669); // 669.33
      expect(r2.discounted.decimals, 0);
      expect(r2.discounted.amount, r2.discounted.amount.roundToDouble());
    });

    test('redondea a entero en KRW', () {
      final r =
          DiscountEngine.rowsGoogle([googleNormal(1250, 'KRW')], 33).single;
      expect(r.discounted.amount, 838); // 837.5 -> 838
      expect(r.discounted.decimals, 0);
    });

    test('bajo el mínimo regional usa el mínimo y marca atMinimum', () {
      // JPY mínimo 7; 10 * 0.1 = 1
      final r = DiscountEngine.rowsGoogle([googleNormal(10, 'JPY')], 90).single;
      expect(r.discounted.amount, 7);
      expect(r.atMinimum, isTrue);
      expect(r.discounted.atMinimum, isTrue);
      expect(r.realPercent, closeTo(30, 1e-9));
      expect(r.flagged, isTrue);
    });

    test('mínimo con decimales (EUR 0.05)', () {
      final r =
          DiscountEngine.rowsGoogle([googleNormal(0.06, 'EUR')], 50).single;
      expect(r.discounted.amount, 0.05);
      expect(r.atMinimum, isTrue);
    });
  });

  group('validate (review r1)', () {
    test('tooLong a través de un año bisiesto', () {
      expect(
          errs(draft(start: DateTime(2027, 3, 1), end: DateTime(2028, 2, 29))),
          isEmpty);
      expect(
          errs(draft(start: DateTime(2027, 3, 1), end: DateTime(2028, 3, 1))),
          [DraftError.tooLong]);
    });

    test('startDay con hora se trata como fecha', () {
      final d = DiscountDraft(
          percent: 30,
          startDay: DateTime(2027, 12, 31, 10),
          endDay: DateTime(2027, 12, 31, 8));
      expect(errs(d), isEmpty);
    });
  });

  group('float boundaries (CA-1b)', () {
    DiscountRow apple(double normal, double point) => DiscountEngine.rowsApple([
          appleNormal(normal, [point, normal])
        ], 30)
            .single;

    test('1.20 con punto 0.90 es exactamente 25 y no se marca', () {
      final r = apple(1.20, 0.90);
      expect(r.realPercent, closeTo(25, 1e-9));
      expect(r.flagged, isFalse);
    });

    test('2.20 con punto 1.43 es exactamente 35 y no se marca', () {
      final r = apple(2.20, 1.43);
      expect(r.realPercent, closeTo(35, 1e-9));
      expect(r.flagged, isFalse);
    });

    test('24.95 se marca (punto 75.05 sobre 100)', () {
      expect(apple(100, 75.05).flagged, isTrue);
    });

    test('Google: medio céntimo sube (1.15 al 50% -> 0.58)', () {
      final r =
          DiscountEngine.rowsGoogle([googleNormal(1.15, 'EUR')], 50).single;
      expect(r.discounted.amount, 0.58);
    });

    test('Google: medio céntimo sube (1.05 al 50% -> 0.53)', () {
      final r =
          DiscountEngine.rowsGoogle([googleNormal(1.05, 'EUR')], 50).single;
      expect(r.discounted.amount, 0.53);
    });
  });

  group('invariantes de fila', () {
    test('Google devuelve una fila por país (EUR + JPY), con iso3', () {
      final rows = DiscountEngine.rowsGoogle([
        const DiscountNormal(
            iso2: 'ES', iso3: 'ESP', amount: 4.99, currency: 'EUR'),
        const DiscountNormal(
            iso2: 'JP', iso3: 'JPN', amount: 1000, currency: 'JPY'),
      ], 30);
      expect(rows.map((r) => r.iso2), ['ES', 'JP']);
      expect(rows.map((r) => r.iso3), ['ESP', 'JPN']);
    });

    test('Apple conserva iso3', () {
      final rows = DiscountEngine.rowsApple([
        const DiscountNormal(
            iso2: 'ES',
            iso3: 'ESP',
            amount: 100,
            currency: 'EUR',
            applePoints: [DiscountPoint('a', 70), DiscountPoint('b', 100)])
      ], 30);
      expect(rows.single.iso3, 'ESP');
    });

    test('decimales del precio normal: JPY 0, EUR 2, JOD 3', () {
      final rows = DiscountEngine.rowsGoogle([
        googleNormal(1000, 'JPY'),
        googleNormal(4.99, 'EUR'),
        googleNormal(3.5, 'JOD'),
      ], 30);
      expect(rows.map((r) => r.normal.decimals), [0, 2, 3]);
      expect(rows.map((r) => r.discounted.decimals), [0, 2, 3]);
    });

    test('JOD redondea a 3 decimales', () {
      final r =
          DiscountEngine.rowsGoogle([googleNormal(3.333, 'JOD')], 33).single;
      expect(r.discounted.amount, 2.233); // 2.23311
    });

    test('Apple: decimales del normal por moneda', () {
      final r = DiscountEngine.rowsApple([
        appleNormal(1000, [700, 1000], currency: 'JPY')
      ], 30)
          .single;
      expect(r.normal.decimals, 0);
      expect(r.discounted.decimals, 0);
    });

    test('precio igual al mínimo no marca atMinimum', () {
      // JPY mínimo 7; 10 al 30% = 7 exacto
      final r = DiscountEngine.rowsGoogle([googleNormal(10, 'JPY')], 30).single;
      expect(r.discounted.amount, 7);
      expect(r.atMinimum, isFalse);
      expect(r.flagged, isFalse);
    });

    test('suelo al mínimo marca la fila aunque el real esté en tolerancia', () {
      // JPY mínimo 7; 100 al 95% = 5 -> mínimo 7; real 93 (a 2 pts de 95).
      final r =
          DiscountEngine.rowsGoogle([googleNormal(100, 'JPY')], 95).single;
      expect(r.discounted.amount, 7);
      expect(r.atMinimum, isTrue);
      expect(r.realPercent, closeTo(93, 1e-9));
      expect(r.flagged, isTrue);
    });

    test('mínimo con real fuera de tolerancia también marca', () {
      final r =
          DiscountEngine.rowsGoogle([googleNormal(0.13, 'CAD')], 30).single;
      expect(r.discounted.amount, 0.10); // CAD mínimo 0.10; 0.091 -> 0.09
      expect(r.atMinimum, isTrue);
      expect(r.flagged, isTrue);
    });

    test('Google omite la fila si tras redondeo/mínimo no baja (JPY 10 al 1%)',
        () {
      expect(DiscountEngine.rowsGoogle([googleNormal(10, 'JPY')], 1), isEmpty);
    });

    test('Google omite la fila si el mínimo es >= normal', () {
      // JPY mínimo 7; normal 7 al 50% -> 4 -> mínimo 7 == normal
      expect(DiscountEngine.rowsGoogle([googleNormal(7, 'JPY')], 50), isEmpty);
      expect(DiscountEngine.rowsGoogle([googleNormal(5, 'JPY')], 50), isEmpty);
    });

    test('normal 0, negativo, NaN o infinito se omite', () {
      for (final bad in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
            DiscountEngine.rowsGoogle([googleNormal(bad, 'EUR')], 30), isEmpty,
            reason: 'google $bad');
        expect(
            DiscountEngine.rowsApple([
              appleNormal(bad, [0.5, 1])
            ], 30),
            isEmpty,
            reason: 'apple $bad');
      }
    });

    test('porcentaje fuera de 1..99 no devuelve filas', () {
      for (final p in [0, 100, 150, -1]) {
        expect(DiscountEngine.rowsGoogle([googleNormal(10, 'EUR')], p), isEmpty,
            reason: 'google $p');
        expect(
            DiscountEngine.rowsApple([
              appleNormal(100, [50, 100])
            ], p),
            isEmpty,
            reason: 'apple $p');
      }
    });

    test('Apple con puntos cercanos [68, 71] al 30% elige 71', () {
      final r = DiscountEngine.rowsApple([
        appleNormal(100, [68, 71, 100])
      ], 30)
          .single;
      expect(r.discounted.amount, 71);
    });
  });

  group('storeDates', () {
    ({String appleStart, String appleEnd, String googleStart, String googleEnd})
        dates(DateTime start, DateTime end) => DiscountEngine.storeDates(
              DiscountDraft(percent: 30, startDay: start, endDay: end),
            );

    test('1 to 8 December 2026 (PST)', () {
      final r = dates(DateTime(2026, 12, 1), DateTime(2026, 12, 8));
      expect(r.appleStart, '2026-12-01');
      expect(r.appleEnd, '2026-12-09');
      expect(r.googleStart, '2026-12-01T08:00:00Z');
      expect(r.googleEnd, '2026-12-09T08:00:00Z');
    });

    test('one-day discount ends the next day', () {
      final r = dates(DateTime(2026, 12, 5), DateTime(2026, 12, 5));
      expect(r.appleStart, '2026-12-05');
      expect(r.appleEnd, '2026-12-06');
      expect(r.googleStart, '2026-12-05T08:00:00Z');
      expect(r.googleEnd, '2026-12-06T08:00:00Z');
    });

    test('summer period uses PDT (07:00Z)', () {
      final r = dates(DateTime(2027, 7, 1), DateTime(2027, 7, 10));
      expect(r.appleEnd, '2027-07-11');
      expect(r.googleStart, '2027-07-01T07:00:00Z');
      expect(r.googleEnd, '2027-07-11T07:00:00Z');
    });

    test('crossing the March DST start', () {
      final r = dates(DateTime(2027, 3, 13), DateTime(2027, 3, 15));
      expect(r.appleEnd, '2027-03-16');
      expect(r.googleStart, '2027-03-13T08:00:00Z');
      expect(r.googleEnd, '2027-03-16T07:00:00Z');
    });

    test('crossing the November DST end', () {
      final r = dates(DateTime(2026, 10, 31), DateTime(2026, 11, 1));
      expect(r.appleEnd, '2026-11-02');
      expect(r.googleStart, '2026-10-31T07:00:00Z');
      expect(r.googleEnd, '2026-11-02T08:00:00Z');
    });

    test('month and year rollover', () {
      final r = dates(DateTime(2026, 12, 31), DateTime(2026, 12, 31));
      expect(r.appleEnd, '2027-01-01');
      expect(r.googleEnd, '2027-01-01T08:00:00Z');
      final m = dates(DateTime(2027, 2, 27), DateTime(2027, 2, 28));
      expect(m.appleEnd, '2027-03-01');
    });

    test('DST boundary Sundays (midnight local, 2026-2028)', () {
      // Midnight of the change Sunday still has the old offset.
      String g(int y, int m, int d) =>
          dates(DateTime(y, m, d), DateTime(y, m, d)).googleStart;
      final cases = <(int, int, int, String)>[
        (2026, 3, 7, '08:00'),
        (2026, 3, 8, '08:00'),
        (2026, 3, 9, '07:00'),
        (2026, 10, 31, '07:00'),
        (2026, 11, 1, '07:00'),
        (2026, 11, 2, '08:00'),
        (2027, 3, 13, '08:00'),
        (2027, 3, 14, '08:00'),
        (2027, 3, 15, '07:00'),
        (2027, 11, 6, '07:00'),
        (2027, 11, 7, '07:00'),
        (2027, 11, 8, '08:00'),
        (2028, 3, 11, '08:00'),
        (2028, 3, 12, '08:00'),
        (2028, 3, 13, '07:00'),
        (2028, 11, 4, '07:00'),
        (2028, 11, 5, '07:00'),
        (2028, 11, 6, '08:00'),
      ];
      for (final (y, m, d, hh) in cases) {
        final day = '$y-${m.toString().padLeft(2, '0')}-'
            '${d.toString().padLeft(2, '0')}';
        expect(g(y, m, d), '${day}T$hh:00Z', reason: day);
      }
    });

    test('time component of the days is ignored', () {
      final r = dates(
        DateTime(2026, 12, 1, 23, 59, 30),
        DateTime(2026, 12, 8, 17, 15),
      );
      expect(r.appleStart, '2026-12-01');
      expect(r.appleEnd, '2026-12-09');
      expect(r.googleStart, '2026-12-01T08:00:00Z');
      expect(r.googleEnd, '2026-12-09T08:00:00Z');
    });
  });

  group('todayInDiscountZone', () {
    DateTime t(String iso) =>
        DiscountEngine.todayInDiscountZone(DateTime.parse(iso));

    test('winter (PST) boundary at 08:00Z', () {
      expect(t('2026-12-01T07:59:00Z'), DateTime(2026, 11, 30));
      expect(t('2026-12-01T08:00:00Z'), DateTime(2026, 12, 1));
    });

    test('summer (PDT) boundary at 07:00Z', () {
      expect(t('2027-07-01T06:59:00Z'), DateTime(2027, 6, 30));
      expect(t('2027-07-01T07:00:00Z'), DateTime(2027, 7, 1));
    });

    test('DST transitions by instant', () {
      // 2027-03-14 02:00 PST = 10:00Z; after it the offset is -7.
      expect(t('2027-03-14T09:59:00Z'), DateTime(2027, 3, 14)); // 01:59 PST
      expect(t('2027-03-14T10:00:00Z'), DateTime(2027, 3, 14)); // 03:00 PDT
      expect(t('2027-03-15T06:59:00Z'), DateTime(2027, 3, 14)); // 23:59 PDT
      expect(t('2027-03-15T07:00:00Z'), DateTime(2027, 3, 15));
      // 2026-11-01 02:00 PDT = 09:00Z; after it the offset is -8.
      expect(t('2026-11-01T06:59:00Z'), DateTime(2026, 10, 31));
      expect(t('2026-11-01T07:00:00Z'), DateTime(2026, 11, 1));
      expect(t('2026-11-02T07:59:00Z'), DateTime(2026, 11, 1));
      expect(t('2026-11-02T08:00:00Z'), DateTime(2026, 11, 2));
    });

    test('returns a date-only value', () {
      final r = t('2026-12-01T15:30:45Z');
      expect(r, DateTime(r.year, r.month, r.day));
    });
  });
}
