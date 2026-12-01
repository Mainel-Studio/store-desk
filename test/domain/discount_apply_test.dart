import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/core_text.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/discount_apply.dart';
import 'package:store_desk/src/domain/discount_service.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/domain/pricing_service.dart';
import 'package:store_desk/src/providers.dart';

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  int saves = 0;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {
    saves++;
    data = d;
  }
}

const _app = LinkedApp(id: 'a', name: 'Orbit Notes');
const _apple = StoreProduct(
    store: Store.apple,
    kind: ProductKind.iap,
    id: '123',
    productId: 'coins',
    name: 'Coins',
    state: 'APPROVED');
const _google = StoreProduct(
    store: Store.google,
    kind: ProductKind.iap,
    id: 'coins',
    productId: 'coins',
    name: 'Coins',
    state: 'ACTIVE');

const _w1 = WriteRequest('POST', 'https://x/1', {'a': 1});
const _w2 = WriteRequest('POST', 'https://x/2', {'b': 2});

WritePlan _plan(Store s, List<WriteRequest> ws) =>
    WritePlan(s, [for (final w in ws) PlannedWrite(w, const [])], const []);

AppleDiscountRecord _rec({String end = '2026-12-31'}) => AppleDiscountRecord(
    iapId: '123',
    startDate: '2026-12-01',
    endDate: end,
    percent: 20,
    discountedPointByIso3: const {'ESP': 'p1'},
    normalPointByIso3: const {'ESP': 'p0'},
    createdAt: DateTime.utc(2026, 11, 30, 10));

class _Spy {
  final sent = <WriteRequest>[];
  int? failAt;
  Object error = ApiException(422, 'precio inválido');
  Future<Map<String, dynamic>> call(WriteRequest w) async {
    final i = sent.length;
    sent.add(w);
    if (failAt == i) throw error;
    return {};
  }
}

void main() {
  group('sendDiscountPlan', () {
    test('Apple: envía una vez la misma instancia del plan', () async {
      final spy = _Spy();
      final r = await sendDiscountPlan(_plan(Store.apple, [_w1]), spy.call,
          action: 'create');
      expect(spy.sent.length, 1);
      expect(identical(spy.sent.single, _w1), isTrue);
      expect((r.store, r.ok, r.sent, r.total, r.error),
          (Store.apple, true, 1, 1, null));
    });

    test('Google: upsert y luego activación, en orden', () async {
      final spy = _Spy();
      final r = await sendDiscountPlan(
          _plan(Store.google, [_w1, _w2]), spy.call,
          action: 'create');
      expect(spy.sent, [_w1, _w2]);
      expect((r.ok, r.sent, r.total), (true, 2, 2));
    });

    test('Google: falla la activación → ok false, 1/2, aviso explícito',
        () async {
      final spy = _Spy()..failAt = 1;
      final r = await sendDiscountPlan(
          _plan(Store.google, [_w1, _w2]), spy.call,
          action: 'create');
      expect((r.ok, r.sent, r.total), (false, 1, 2));
      expect(r.error, startsWith('La oferta se creó pero no se activó: '));
      expect(r.error, contains('precio inválido'));
    });

    test('Google: falla la primera → mensaje de la tienda sin prefijo',
        () async {
      final spy = _Spy()..failAt = 0;
      final r = await sendDiscountPlan(
          _plan(Store.google, [_w1, _w2]), spy.call,
          action: 'create');
      expect((r.ok, r.sent), (false, 0));
      expect(spy.sent.length, 1);
      expect(r.error, '(422) precio inválido');
    });

    test('espera la pausa entre peticiones y para en el primer fallo',
        () async {
      final spy = _Spy()..failAt = 1;
      final plan = WritePlan(
          Store.apple,
          [
            for (final w in [_w1, _w2, _w1]) PlannedWrite(w, const [])
          ],
          const [],
          pause: const Duration(milliseconds: 40));
      final sw = Stopwatch()..start();
      final r = await sendDiscountPlan(plan, spy.call, action: 'create');
      expect(spy.sent.length, 2);
      expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(40));
      expect((r.ok, r.sent, r.total), (false, 1, 3));
    });
  });

  group('applyDiscountPlans (CA-9)', () {
    test('Apple 422 y Google ok → dos resultados independientes', () async {
      final a = _Spy()..failAt = 0;
      final g = _Spy();
      final rs = await applyDiscountPlans({
        Store.apple: _plan(Store.apple, [_w1]),
        Store.google: _plan(Store.google, [_w1, _w2]),
      }, {
        Store.apple: a.call,
        Store.google: g.call
      }, action: 'create');
      expect(rs.length, 2);
      final ra = rs.firstWhere((r) => r.store == Store.apple);
      final rg = rs.firstWhere((r) => r.store == Store.google);
      expect(ra.ok, isFalse);
      expect(ra.error, contains('precio inválido'));
      expect(rg.ok, isTrue);
      expect(g.sent, [_w1, _w2]);
    });

    test('Google falla y Apple sigue y queda aplicada', () async {
      final a = _Spy();
      final g = _Spy()..failAt = 0;
      final rs = await applyDiscountPlans({
        Store.google: _plan(Store.google, [_w1, _w2]),
        Store.apple: _plan(Store.apple, [_w1]),
      }, {
        Store.apple: a.call,
        Store.google: g.call
      }, action: 'create');
      expect(rs.firstWhere((r) => r.store == Store.apple).ok, isTrue);
      expect(a.sent.length, 1);
    });

    test('sin cliente: error con el nombre de la tienda y sin enviar',
        () async {
      final g = _Spy();
      final rs = await applyDiscountPlans({
        Store.apple: _plan(Store.apple, [_w1]),
        Store.google: _plan(Store.google, [_w1]),
      }, {
        Store.google: g.call
      }, action: 'create');
      final ra = rs.firstWhere((r) => r.store == Store.apple);
      expect((ra.ok, ra.sent, ra.error),
          (false, 0, 'Falta la clave de App Store.'));
      expect(rs.firstWhere((r) => r.store == Store.google).ok, isTrue);
    });
  });

  group('discountHistoryEntry', () {
    test('create correcto', () {
      final e = discountHistoryEntry(
        app: _app,
        product: _apple,
        action: 'create',
        percent: 20,
        startDay: '2026-12-01',
        endDay: '2026-12-31',
        result:
            DiscountSendResult(store: Store.apple, ok: true, sent: 1, total: 1),
        now: DateTime.utc(2026, 11, 30),
      );
      expect((e.changed, e.failed), (1, 0));
      expect(e.store, Store.apple);
      expect(e.appId, 'a');
      expect(e.productKey, _apple.key);
      expect(e.productName, 'Coins');
      expect(e.date, DateTime.utc(2026, 11, 30));
      expect(e.details, [
        {
          'type': 'discount',
          'action': 'create',
          'percent': 20,
          'start': '2026-12-01',
          'end': '2026-12-31',
          'offerId': null,
          'ok': true,
          'error': null,
        }
      ]);
    });

    test('remove fallido de Google con offerId', () {
      final e = discountHistoryEntry(
        app: _app,
        product: _google,
        action: 'remove',
        percent: null,
        startDay: null,
        endDay: null,
        offerId: 'sd-20261201',
        result: DiscountSendResult(
            store: Store.google,
            ok: false,
            sent: 0,
            total: 1,
            errorText: CoreText.raw('(403) no')),
      );
      expect((e.changed, e.failed), (0, 1));
      expect(e.details.single['action'], 'remove');
      expect(e.details.single['offerId'], 'sd-20261201');
      expect(e.details.single['ok'], false);
      expect(e.details.single['error'], '(403) no');
      expect(e.details.single.containsKey('body'), isFalse);
    });
  });

  group('registro de Apple', () {
    Future<(ProviderContainer, _MemoryStore)> open(LocalData d) async {
      final store = _MemoryStore(d);
      final c = ProviderContainer(
          overrides: [localStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      await c.read(localDataProvider.future);
      return (c, store);
    }

    test('addAppleDiscount persiste y sobrevive a recargar', () async {
      final (c, store) = await open(const LocalData());
      await c.read(localDataProvider.notifier).addAppleDiscount(_rec());
      expect(c.read(localDataProvider).value!.appleDiscounts.length, 1);
      expect(store.data.appleDiscounts.single.iapId, '123');
      final c2 = ProviderContainer(
          overrides: [localStoreProvider.overrideWithValue(store)]);
      addTearDown(c2.dispose);
      final back = await c2.read(localDataProvider.future);
      expect(back.appleDiscounts.single.endDate, '2026-12-31');
    });

    test('forgetAppleDiscount quita solo el registro que coincide', () async {
      final keep = _rec(end: '2027-01-31');
      final (c, store) = await open(LocalData(appleDiscounts: [_rec(), keep]));
      await c.read(localDataProvider.notifier).forgetAppleDiscount(_rec());
      expect(store.data.appleDiscounts.length, 1);
      expect(store.data.appleDiscounts.single.endDate, '2027-01-31');
    });

    test('crear: el registro se guarda solo si Apple aceptó', () async {
      final (c, store) = await open(const LocalData());
      final n = c.read(localDataProvider.notifier);
      final plan = DiscountCreatePlan(
          plans: {
            Store.apple: _plan(Store.apple, [_w1])
          },
          appleRecord: _rec(),
          rows: const {});

      final bad = _Spy()..failAt = 0;
      var rs = (await applyDiscountCreate(plan, {Store.apple: bad.call},
              record: n.addAppleDiscount))
          .results;
      expect(rs.single.ok, isFalse);
      expect(store.data.appleDiscounts, isEmpty);
      expect(store.saves, 0);

      final good = _Spy();
      rs = (await applyDiscountCreate(plan, {Store.apple: good.call},
              record: n.addAppleDiscount))
          .results;
      expect(rs.single.ok, isTrue);
      expect(store.data.appleDiscounts.length, 1);
    });

    test('crear: Google falla y Apple ok → el registro se guarda', () async {
      final (c, store) = await open(const LocalData());
      final n = c.read(localDataProvider.notifier);
      final plan = DiscountCreatePlan(
          plans: {
            Store.apple: _plan(Store.apple, [_w1]),
            Store.google: _plan(Store.google, [_w1, _w2]),
          },
          appleRecord: _rec(),
          rows: const {});
      final g = _Spy()..failAt = 0;
      final rs = (await applyDiscountCreate(
              plan, {Store.apple: _Spy().call, Store.google: g.call},
              record: n.addAppleDiscount))
          .results;
      expect(rs.length, 2);
      expect(store.data.appleDiscounts.length, 1);
    });

    test('retirar: se olvida solo tras una retirada correcta', () async {
      final r = _rec();
      final (c, store) = await open(LocalData(appleDiscounts: [r]));
      final n = c.read(localDataProvider.notifier);
      final plans = {
        Store.apple: _plan(Store.apple, [_w1])
      };

      final bad = _Spy()..failAt = 0;
      await applyDiscountRemove(plans, {Store.apple: bad.call},
          appleRecord: r, forget: n.forgetAppleDiscount);
      expect(store.data.appleDiscounts.length, 1);

      final rs = (await applyDiscountRemove(plans, {Store.apple: _Spy().call},
              appleRecord: r, forget: n.forgetAppleDiscount))
          .results;
      expect(rs.single.ok, isTrue);
      expect(store.data.appleDiscounts, isEmpty);
    });
  });

  group('review r1', () {
    test('create: el registro falla → resultados intactos y recordError',
        () async {
      final plan = DiscountCreatePlan(
          plans: {
            Store.apple: _plan(Store.apple, [_w1]),
            Store.google: _plan(Store.google, [_w1, _w2]),
          },
          appleRecord: _rec(),
          rows: const {});
      final out = await applyDiscountCreate(
          plan, {Store.apple: _Spy().call, Store.google: _Spy().call},
          record: (_) async => throw 'disk full');
      expect(out.results.length, 2);
      expect(out.results.every((r) => r.ok), isTrue);
      expect(
          out.recordError,
          'El descuento se aplicó en App Store pero no se pudo guardar el '
          'registro local: disk full. Store Desk no podrá retirarlo; '
          'retíralo desde App Store Connect.');
    });

    test('remove: el borrado falla → resultados intactos y recordError',
        () async {
      final out = await applyDiscountRemove({
        Store.apple: _plan(Store.apple, [_w1])
      }, {
        Store.apple: _Spy().call
      }, appleRecord: _rec(), forget: (_) async => throw 'disk full');
      expect(out.results.single.ok, isTrue);
      expect(
          out.recordError,
          'Se retiró en App Store pero no se pudo borrar el registro local: '
          'disk full.');
    });

    test('sin fallo del registro, recordError es null', () async {
      final out = await applyDiscountRemove({
        Store.apple: _plan(Store.apple, [_w1])
      }, {
        Store.apple: _Spy().call
      }, appleRecord: _rec(), forget: (_) async {});
      expect(out.recordError, isNull);
    });

    test('Google: la primera petición falla sin ApiException → aviso',
        () async {
      final spy = _Spy()
        ..failAt = 0
        ..error = TimeoutException('lento');
      final r = await sendDiscountPlan(
          _plan(Store.google, [_w1, _w2]), spy.call,
          action: 'create');
      expect(r.sent, 0);
      expect(
          r.error,
          endsWith(' Puede que la oferta se haya creado igualmente: '
              'revisa las ofertas del producto.'));
      expect(r.error, isNot(startsWith('La oferta se creó')));
    });

    test('Google: la primera falla con ApiException → sin aviso', () async {
      final spy = _Spy()..failAt = 0;
      final r = await sendDiscountPlan(
          _plan(Store.google, [_w1, _w2]), spy.call,
          action: 'create');
      expect(r.error, isNot(contains('Puede que')));
    });

    test('Apple falla sin ApiException → sin aviso de Google', () async {
      final spy = _Spy()
        ..failAt = 0
        ..error = TimeoutException('lento');
      final r = await sendDiscountPlan(_plan(Store.apple, [_w1]), spy.call,
          action: 'create');
      expect(r.error, isNot(contains('Puede que')));
    });

    test('Apple falla y Google ok → no se guarda registro', () async {
      final saved = <AppleDiscountRecord>[];
      final plan = DiscountCreatePlan(
          plans: {
            Store.apple: _plan(Store.apple, [_w1]),
            Store.google: _plan(Store.google, [_w1, _w2]),
          },
          appleRecord: _rec(),
          rows: const {});
      final out = await applyDiscountCreate(plan,
          {Store.apple: (_Spy()..failAt = 0).call, Store.google: _Spy().call},
          record: (r) async => saved.add(r));
      expect(saved, isEmpty);
      expect(out.recordError, isNull);
    });

    test('Apple de varias peticiones falla en la 2ª → sin prefijo de Google',
        () async {
      final spy = _Spy()..failAt = 1;
      final r = await sendDiscountPlan(_plan(Store.apple, [_w1, _w2]), spy.call,
          action: 'create');
      expect((r.sent, r.total), (1, 2));
      expect(r.error, isNot(contains('La oferta se creó')));
      expect(r.error, '(422) precio inválido');
    });

    test('forget: dos registros que solo difieren en createdAt', () async {
      final a = _rec();
      final b = AppleDiscountRecord(
          iapId: a.iapId,
          startDate: a.startDate,
          endDate: a.endDate,
          percent: a.percent,
          discountedPointByIso3: a.discountedPointByIso3,
          normalPointByIso3: a.normalPointByIso3,
          createdAt: DateTime.utc(2026, 11, 30, 11));
      final store = _MemoryStore(LocalData(appleDiscounts: [a, b]));
      final c = ProviderContainer(
          overrides: [localStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      await c.read(localDataProvider.future);
      await c.read(localDataProvider.notifier).forgetAppleDiscount(b);
      expect(store.data.appleDiscounts.single.createdAt, a.createdAt);
    });
  });

  group('review r2 · resultado incierto según la acción', () {
    final timeout = TimeoutException('lento');
    _Spy failing(int at, [Object? err]) => _Spy()
      ..failAt = at
      ..error = err ?? timeout;

    test('Google crear, 1ª petición', () async {
      final r = await sendDiscountPlan(
          _plan(Store.google, [_w1, _w2]), failing(0).call,
          action: 'create');
      expect(
          r.error,
          'TimeoutException: lento Puede que la oferta se haya creado '
          'igualmente: revisa las ofertas del producto.');
    });

    test('Google crear, 2ª petición (activar)', () async {
      final r = await sendDiscountPlan(
          _plan(Store.google, [_w1, _w2]), failing(1).call,
          action: 'create');
      expect((r.ok, r.sent, r.total), (false, 1, 2));
      expect(
          r.error,
          'La oferta se creó; no se sabe si se activó: '
          'TimeoutException: lento Revisa las ofertas del producto.');
    });

    test('Google crear, 2ª petición con ApiException: texto de siempre',
        () async {
      final r = await sendDiscountPlan(_plan(Store.google, [_w1, _w2]),
          failing(1, ApiException(500, 'x')).call,
          action: 'create');
      expect(r.error, 'La oferta se creó pero no se activó: (500) x');
    });

    test('Google retirar', () async {
      final r = await sendDiscountPlan(
          _plan(Store.google, [_w1]), failing(0).call,
          action: 'remove');
      expect(
          r.error,
          'TimeoutException: lento Puede que la oferta se haya desactivado '
          'igualmente: revisa las ofertas del producto.');
    });

    test('Google retirar con ApiException: el error tal cual', () async {
      final r = await sendDiscountPlan(
          _plan(Store.google, [_w1]), failing(0, ApiException(403, 'no')).call,
          action: 'remove');
      expect(r.error, '(403) no');
    });

    for (final action in ['create', 'remove']) {
      test('Apple $action', () async {
        final r = await sendDiscountPlan(
            _plan(Store.apple, [_w1]), failing(0).call,
            action: action);
        expect(
            r.error,
            'TimeoutException: lento No se sabe si App Store Connect aplicó '
            'el cambio: revisa los precios del producto.');
      });
    }

    test('Apple incierto al crear: no se guarda el registro', () async {
      final saved = <AppleDiscountRecord>[];
      final out = await applyDiscountCreate(
          DiscountCreatePlan(
              plans: {
                Store.apple: _plan(Store.apple, [_w1])
              },
              appleRecord: _rec(),
              rows: const {}),
          {Store.apple: failing(0).call},
          record: (r) async => saved.add(r));
      expect(out.results.single.ok, isFalse);
      expect(saved, isEmpty);
    });

    test('Apple incierto al retirar: no se olvida el registro', () async {
      final forgotten = <AppleDiscountRecord>[];
      await applyDiscountRemove({
        Store.apple: _plan(Store.apple, [_w1])
      }, {
        Store.apple: failing(0).call
      }, appleRecord: _rec(), forget: (r) async => forgotten.add(r));
      expect(forgotten, isEmpty);
    });

    test('retirar: Apple 422 y Google ok → forget NO se llama', () async {
      final forgotten = <AppleDiscountRecord>[];
      final out = await applyDiscountRemove({
        Store.apple: _plan(Store.apple, [_w1]),
        Store.google: _plan(Store.google, [_w1]),
      }, {
        Store.apple: (_Spy()..failAt = 0).call,
        Store.google: _Spy().call
      }, appleRecord: _rec(), forget: (r) async => forgotten.add(r));
      expect(forgotten, isEmpty);
      expect(out.results.firstWhere((r) => r.store == Store.google).ok, isTrue);
    });
  });

  group('review r3 · la acción llega hasta el texto del fallo', () {
    test('retirar Google por applyDiscountRemove: timeout → "desactivado"',
        () async {
      final out = await applyDiscountRemove({
        Store.google: _plan(Store.google, [_w1]),
      }, {
        Store.google: (_Spy()
              ..failAt = 0
              ..error = TimeoutException('lento'))
            .call,
      }, forget: (_) async {});
      expect(out.results.single.ok, isFalse);
      expect(out.results.single.error,
          contains('Puede que la oferta se haya desactivado igualmente'));
      expect(out.results.single.error, isNot(contains('creado')));
    });

    test('crear Google por applyDiscountCreate: timeout → "creado"', () async {
      final out = await applyDiscountCreate(
          DiscountCreatePlan(
              plans: {
                Store.google: _plan(Store.google, [_w1, _w2])
              },
              appleRecord: null,
              rows: const {}),
          {
            Store.google: (_Spy()
                  ..failAt = 0
                  ..error = TimeoutException('lento'))
                .call,
          },
          record: (_) async {});
      expect(out.results.single.ok, isFalse);
      expect(out.results.single.error,
          contains('Puede que la oferta se haya creado igualmente'));
    });
  });
}
