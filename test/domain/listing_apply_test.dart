import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// T009 (CA-5, CA-7, CA-9, CA-10, CA-11, CA-15, CA-17): ejecutar el plan con
// marcadores, relectura, parciales y limpieza de Google. Sin red: clientes
// falsos que registran lo que reciben.

const _app = LinkedApp(
    id: 'a1', name: 'App', appleAppId: '555', googlePackage: 'com.example.app');
const _pending = PendingVersion(platform: 'IOS', versionString: '2.0');

DraftKey _a(ListingField f, [String locale = 'en-US']) =>
    DraftKey(store: Store.apple, platform: 'IOS', locale: locale, field: f);
DraftKey _g(ListingField f, [String locale = 'en-US']) =>
    DraftKey(store: Store.google, locale: locale, field: f);

AppleLocaleTexts _loc(Map<ListingField, String> v, {String? i, String? v2}) =>
    AppleLocaleTexts(values: v, infoLocId: i, versionLocId: v2);

const _enValues = {
  ListingField.appleName: 'Old',
  ListingField.appleDescription: 'Desc',
};

AppleListingSnapshot _snap({bool info = true}) => AppleListingSnapshot(
      editableInfo: AppleInfoRef(
          id: 'info1', state: info ? 'PREPARE_FOR_SUBMISSION' : 'READY'),
      editableVersion: const AppleVersionRef(
          id: 'ver1',
          platform: 'IOS',
          versionString: '1.1',
          state: 'PREPARE_FOR_SUBMISSION'),
      platform: 'IOS',
      platforms: const ['IOS'],
      locales: {
        'en-US': _loc(_enValues, i: 'il-en', v2: 'vl-en'),
        'fr-FR': _loc(const {
          ListingField.appleName: 'Vieux',
          ListingField.appleDescription: 'Texte',
        }, i: 'il-fr', v2: 'vl-fr'),
      },
    );

/// Relectura tras crear la versión 2.0.
AppleListingSnapshot _reread({
  bool editableInfo = true,
  String infoLocId = 'il-new',
  String? versionLocId = 'vl-new',
  Map<ListingField, String> values = _enValues,
}) =>
    AppleListingSnapshot(
      editableInfo: editableInfo
          ? const AppleInfoRef(id: 'infoNew', state: 'PREPARE_FOR_SUBMISSION')
          : null,
      liveInfo: const AppleInfoRef(id: 'infoLive', state: 'READY_FOR_SALE'),
      editableVersion: const AppleVersionRef(
          id: 'verNew',
          platform: 'IOS',
          versionString: '2.0',
          state: 'PREPARE_FOR_SUBMISSION'),
      platform: 'IOS',
      platforms: const ['IOS'],
      locales: {'en-US': _loc(values, i: infoLocId, v2: versionLocId)},
    );

GoogleListingSnapshot _gSnap() => GoogleListingSnapshot(
      defaultLanguage: 'en-US',
      locales: {
        'en-US': {
          ListingField.googleTitle: 'T',
          ListingField.googleShortDescription: 'S',
          ListingField.googleFullDescription: 'F',
        },
      },
    );

ListingDraft _draft(Map<DraftKey, (String, String)> e,
        {PendingVersion? pending}) =>
    ListingDraft(
      edits: {
        for (final x in e.entries)
          x.key: DraftValue(base: x.value.$1, value: x.value.$2)
      },
      pendingVersion: pending,
    );

class _Sent {
  _Sent(this.store, this.request);
  final Store store;
  final WriteRequest request;
  String get line => '${request.method} ${request.url}';
}

/// Clientes falsos: registran todo y responden según el método y la URL.
class _Fake {
  final sent = <_Sent>[];
  int rereads = 0;
  Object? Function(WriteRequest)? onApple;
  Object? Function(WriteRequest)? onGoogle;
  Object? rereadResult;

  Future<Map<String, dynamic>> _handle(Store s, WriteRequest w,
      Object? Function(WriteRequest)? hook, Map<String, dynamic> dflt) async {
    sent.add(_Sent(s, w));
    final r = hook?.call(w);
    if (r is Map<String, dynamic>) return r;
    if (r != null) throw r;
    return dflt;
  }

  Future<Map<String, dynamic>> apple(WriteRequest w) => _handle(
      Store.apple,
      w,
      onApple,
      w.url.endsWith('/appStoreVersions')
          ? {
              'data': {'id': 'verNew'}
            }
          : {});

  Future<Map<String, dynamic>> google(WriteRequest w) => _handle(
      Store.google,
      w,
      onGoogle,
      w.method == 'POST' && w.url.endsWith('/edits') ? {'id': 'E1'} : {});

  Future<AppleListingSnapshot> reread() async {
    rereads++;
    final r = rereadResult;
    if (r is AppleListingSnapshot) return r;
    throw r ?? StateError('sin relectura preparada');
  }

  Future<ListingApplyResult> run(ListingPlan plan) => applyListingChanges(
      requests: kListingRequests,
      plan,
      appleSend: apple,
      googleSend: google,
      appleReread: reread);

  List<String> get lines => [for (final s in sent) s.line];
}

List<ListingStepOutcome> _outs(ListingApplyResult r) =>
    [for (final s in r.perStep) s.outcome];

const _ok = ListingStepOutcome.ok;
const _failed = ListingStepOutcome.failed;
const _conflict = ListingStepOutcome.conflict;
const _skipped = ListingStepOutcome.skipped;

void main() {
  group('solo envía plan.steps (CA-5)', () {
    test(
        'Apple sin versión nueva: mismas peticiones, mismo orden, sin relectura',
        () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleDescription, 'fr-FR'): ('Texte', 'Nuevo'),
          }));
      final f = _Fake();
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _ok]);
      expect([for (final s in f.sent) s.request],
          plan.steps.map((s) => s.request).toList());
      expect(f.rereads, 0);
      expect([for (final s in r.perStep) s.step], plan.steps);
    });

    test('el resultado cubre todos los pasos de las dos tiendas, en orden',
        () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(),
          google: _gSnap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _g(ListingField.googleTitle): ('T', 'T2'),
          }));
      final f = _Fake();
      final r = await f.run(plan);
      expect([for (final s in r.perStep) s.step], plan.steps);
      expect(_outs(r), List.filled(plan.steps.length, _ok));
      expect([
        for (final s in f.sent) s.request.toText()
      ], [
        for (final s in plan.steps)
          s.request.toText().replaceAll(kGoogleEditId, 'E1')
      ]);
    });

    test('un paso con marcador sin valor nunca se envía', () async {
      final step = ListingStep(
        store: Store.apple,
        kind: ListingStepKind.patchInfoLoc,
        request:
            AscClient.patchInfoLocRequest(newInfoLocId('en-US'), {'name': 'X'}),
        changes: [
          ListingChange(
              key: _a(ListingField.appleName), before: 'Old', after: 'X')
        ],
      );
      final f = _Fake();
      final r = await f.run(ListingPlan(steps: [step]));
      expect(_outs(r), [_skipped]);
      expect(r.perStep.single.reason, isNotNull);
      expect(f.sent, isEmpty);
    });
  });

  group('versión nueva, marcadores y relectura (CA-7, CA-15, CA-9)', () {
    ListingPlan planNew() => planListingChanges(
        requests: kListingRequests,
        _app,
        apple: _snap(info: false),
        draft: _draft({
          _a(ListingField.appleName): ('Old', 'New'),
          _a(ListingField.appleDescription): ('Desc', 'Nueva'),
        }, pending: _pending));

    test('crea la versión, relee y sustituye todos los marcadores', () async {
      final plan = planNew();
      expect(plan.steps.map((s) => s.kind), [
        ListingStepKind.createVersion,
        ListingStepKind.patchInfoLoc,
        ListingStepKind.patchVersionLoc,
      ]);
      final f = _Fake()..rereadResult = _reread();
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _ok, _ok]);
      expect(f.lines, [
        'POST ${plan.steps[0].request.url}',
        'PATCH ${plan.steps[1].request.url.replaceFirst(newInfoLocId('en-US'), 'il-new')}',
        'PATCH ${plan.steps[2].request.url.replaceFirst(newVersionLocId('en-US'), 'vl-new')}',
      ]);
      expect(f.sent[1].request.body['data'], containsPair('id', 'il-new'));
      expect(f.sent[2].request.body['data'], containsPair('id', 'vl-new'));
      for (final s in f.sent) {
        expect(writeRequestHasPlaceholder(s.request), isFalse);
      }
      expect(f.rereads, 1);
    });

    test('{info nueva} solo con la info editable releída, nunca la publicada',
        () async {
      final f = _Fake()
        ..rereadResult = _reread(editableInfo: false, infoLocId: 'il-live');
      final r = await f.run(planNew());
      expect(_outs(r), [_ok, _skipped, _ok]);
      expect(r.perStep[1].reason, 'noEditableInfo');
      expect(f.lines.any((l) => l.contains('il-live')), isFalse);
      expect(f.sent.length, 2);
    });

    test('el alta de idioma usa el id de la info nueva releída', () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(info: false),
          draft: ListingDraft(
            edits: {
              _a(ListingField.appleName, 'de-DE'):
                  const DraftValue(base: '', value: 'Name'),
              _a(ListingField.appleDescription, 'de-DE'):
                  const DraftValue(base: '', value: 'Text'),
            },
            newLocales: {(Store.apple, 'de-DE'): null},
            pendingVersion: _pending,
          ));
      expect(plan.steps.map((s) => s.kind), [
        ListingStepKind.createVersion,
        ListingStepKind.createInfoLoc,
        ListingStepKind.createVersionLoc,
      ]);
      final f = _Fake()..rereadResult = _reread();
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _ok, _ok]);
      final info = f.sent[1].request.body['data'] as Map;
      expect(((info['relationships'] as Map)['appInfo'] as Map)['data'],
          containsPair('id', 'infoNew'));
      final ver = f.sent[2].request.body['data'] as Map;
      expect(((ver['relationships'] as Map)['appStoreVersion'] as Map)['data'],
          containsPair('id', 'verNew'));
    });

    test('lo que cambió en la tienda tras crear la versión no se envía',
        () async {
      final f = _Fake()
        ..rereadResult = _reread(values: const {
          ListingField.appleName: 'Old',
          ListingField.appleDescription: 'Otro texto',
        });
      final r = await f.run(planNew());
      expect(_outs(r), [_ok, _ok, _conflict]);
      expect(
          r.perStep[2].conflicts.single.key, _a(ListingField.appleDescription));
      expect(f.sent.length, 2);
    });

    test('el id de destino debe seguir siendo el de la info editable',
        () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleDescription): ('Desc', 'Nueva'),
          }, pending: _pending));
      // El paso de info apunta a il-en (info editable al planear).
      expect(plan.steps[1].request.url, endsWith('/il-en'));
      final f = _Fake()..rereadResult = _reread(infoLocId: 'il-otra');
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _conflict, _ok]);
      expect(r.perStep[1].reason, 'targetChanged');
      expect(f.lines.any((l) => l.contains('il-en')), isFalse);
    });
  });

  group('fallo al crear la versión (CA-10, CA-15)', () {
    test('omite lo que depende de la versión y envía lo independiente',
        () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleDescription): ('Desc', 'Nueva'),
          }, pending: _pending));
      final f = _Fake()
        ..onApple = (w) => w.url.endsWith('/appStoreVersions')
            ? ApiException(409, 'La versión 2.0 ya existe')
            : null;
      final r = await f.run(plan);
      expect(_outs(r), [_failed, _ok, _skipped]);
      expect(r.perStep[0].error!.message, 'La versión 2.0 ya existe');
      expect(r.perStep[2].reason, 'createVersionFailed');
      expect(f.lines.length, 2);
      expect(f.lines.last, endsWith('/appInfoLocalizations/il-en'));
      expect(f.rereads, 0);
    });

    test('también omite los pasos con {info nueva}', () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(info: false),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
          }, pending: _pending));
      final f = _Fake()..onApple = (_) => ApiException(500, 'caído');
      final r = await f.run(plan);
      expect(_outs(r), [_failed, _skipped]);
      expect(f.sent.length, 1);
    });
  });

  group('App Store parcial (CA-10)', () {
    test('un 409 no detiene el resto y el mensaje queda tal cual', () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleDescription): ('Desc', 'Nueva'),
          }));
      final f = _Fake()
        ..onApple = (w) => w.url.contains('appInfoLocalizations')
            ? ApiException(409, 'Attribute name is not editable')
            : null;
      final r = await f.run(plan);
      expect(_outs(r), [_failed, _ok]);
      expect(r.perStep[0].error!.status, 409);
      expect(r.perStep[0].error!.message, 'Attribute name is not editable');
      expect(f.sent.length, 2);
    });
  });

  group('relectura fallida', () {
    test('el resultado lo dice y los pasos que la necesitan se omiten',
        () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleDescription): ('Desc', 'Nueva'),
          }, pending: _pending));
      final f = _Fake()..rereadResult = ApiException(503, 'sin servicio');
      final r = await f.run(plan);
      expect(r.rereadFailed, isTrue);
      expect(r.rereadError!.message, 'sin servicio');
      expect(_outs(r), [_ok, _ok, _skipped]);
      expect(r.perStep[2].reason, startsWith('rereadFailed'));
    });

    test('también con un plan que solo crea la versión', () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(),
          draft: _draft({}, pending: _pending));
      expect(plan.steps.map((s) => s.kind), [ListingStepKind.createVersion]);
      final f = _Fake()..rereadResult = ApiException(503, 'sin servicio');
      final r = await f.run(plan);
      expect(_outs(r), [_ok]);
      expect(r.rereadFailed, isTrue);
    });
  });

  group('Google (CA-11, CA-17)', () {
    ListingPlan plan() => planListingChanges(
        requests: kListingRequests,
        _app,
        google: _gSnap(),
        draft: _draft({_g(ListingField.googleTitle): ('T', 'T2')}));

    test(
        'éxito: edición en cada URL, commit con ERROR_IF_IN_REVIEW, sin DELETE',
        () async {
      final p = plan();
      final f = _Fake();
      final r = await f.run(p);
      expect(_outs(r), [_ok, _ok, _ok, _ok]);
      expect(f.sent.every((s) => s.request.method != 'DELETE'), isTrue);
      expect(f.sent[1].request.url, contains('/edits/E1/listings/en-US'));
      expect(f.sent.last.request.url,
          endsWith(':commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW'));
      expect(f.sent.last.request.url, contains('/edits/E1:commit'));
      expect(f.sent.last.request.url,
          p.steps.last.request.url.replaceFirst(kGoogleEditId, 'E1'));
    });

    test('fallo en un cambio: DELETE de la edición y nada más', () async {
      final f = _Fake()
        ..onGoogle = (w) =>
            w.method == 'PATCH' ? ApiException(400, 'título largo') : null;
      final r = await f.run(plan());
      expect(_outs(r), [_skipped, _failed, _skipped, _skipped]);
      expect(r.perStep[1].error!.message, 'título largo');
      expect(f.lines.length, 3);
      expect(f.sent.last.request.method, 'DELETE');
      expect(f.sent.last.request.url, endsWith('/edits/E1'));
      expect(f.lines.any((l) => l.contains(':validate')), isFalse);
      expect(f.lines.any((l) => l.contains(':commit')), isFalse);
    });

    test(
        'commit con 400 CHANGES_ALREADY_IN_REVIEW: fallo con el mensaje y DELETE',
        () async {
      const msg = 'CHANGES_ALREADY_IN_REVIEW: changes are already in review';
      final f = _Fake()
        ..onGoogle =
            (w) => w.url.contains(':commit') ? ApiException(400, msg) : null;
      final r = await f.run(plan());
      expect(_outs(r), [_skipped, _skipped, _skipped, _failed]);
      expect(r.perStep.last.error!.message, msg);
      expect(f.sent[f.sent.length - 2].request.url,
          contains('changesInReviewBehavior=ERROR_IF_IN_REVIEW'));
      expect(f.sent.last.request.method, 'DELETE');
      expect(f.sent.last.request.url, endsWith('/edits/E1'));
      expect(r.perStep.first.reason, 'editDiscarded');
    });

    test('si la edición no se abre no hay nada que borrar', () async {
      final f = _Fake()
        ..onGoogle = (w) =>
            w.url.endsWith('/edits') ? ApiException(403, 'sin permiso') : null;
      final r = await f.run(plan());
      expect(_outs(r), [_failed, _skipped, _skipped, _skipped]);
      expect(f.sent.length, 1);
    });

    test('si falla el DELETE, el resultado lo dice', () async {
      final f = _Fake()
        ..onGoogle = (w) => w.method == 'PATCH'
            ? ApiException(400, 'x')
            : w.method == 'DELETE'
                ? ApiException(500, 'no se pudo borrar')
                : null;
      final r = await f.run(plan());
      expect(_outs(r), [_skipped, _failed, _skipped, _skipped]);
      expect(r.googleCleanupError!.message, 'no se pudo borrar');
    });

    test('un fallo de Google no toca los pasos de App Store', () async {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(),
          google: _gSnap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _g(ListingField.googleTitle): ('T', 'T2'),
          }));
      final f = _Fake()
        ..onGoogle = (w) => w.method == 'PATCH' ? ApiException(400, 'x') : null;
      final r = await f.run(p);
      expect(_outs(r), [_ok, _skipped, _failed, _skipped, _skipped]);
    });
  });

  group('revisión T009 ronda 1', () {
    ListingPlan planVer(Map<DraftKey, (String, String)> e) =>
        planListingChanges(
            requests: kListingRequests,
            _app,
            apple: _snap(info: false),
            draft: _draft(e, pending: _pending));

    ListingPlan planNewLocale() => planListingChanges(
        requests: kListingRequests,
        _app,
        apple: _snap(info: false),
        draft: ListingDraft(
          edits: {
            _a(ListingField.appleName, 'de-DE'):
                const DraftValue(base: '', value: 'Name'),
            _a(ListingField.appleDescription, 'de-DE'):
                const DraftValue(base: '', value: 'Text'),
          },
          newLocales: {(Store.apple, 'de-DE'): null},
          pendingVersion: _pending,
        ));

    ListingPlan gPlan() => planListingChanges(
        requests: kListingRequests,
        _app,
        google: _gSnap(),
        draft: _draft({_g(ListingField.googleTitle): ('T', 'T2')}));

    test('C1/T1: conflicto parcial: se informa el paso enviado y lo recortado',
        () async {
      final plan = planVer({
        _a(ListingField.appleDescription): ('Desc', 'Nueva'),
        _a(ListingField.appleKeywords): ('', 'kw'),
      });
      final f = _Fake()
        ..rereadResult = _reread(values: const {
          ListingField.appleName: 'Old',
          ListingField.appleDescription: 'Otro texto',
        });
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _ok]);
      final sentAttrs =
          (f.sent.last.request.body['data'] as Map)['attributes'] as Map;
      expect(sentAttrs.containsKey('description'), isFalse);
      expect(sentAttrs['keywords'], 'kw');
      final last = r.perStep.last;
      // Lo informado es lo enviado: ni un cambio que no salió.
      expect([for (final c in last.step.changes) c.key],
          [_a(ListingField.appleKeywords)]);
      final repAttrs =
          (last.step.request.body['data'] as Map)['attributes'] as Map;
      expect(repAttrs.containsKey('description'), isFalse);
      expect([for (final c in last.conflicts) c.key],
          [_a(ListingField.appleDescription)]);
    });

    test('T2: un id de edición que es un marcador no envía nada más', () async {
      final f = _Fake()
        ..onGoogle = (w) => w.method == 'POST' && w.url.endsWith('/edits')
            ? <String, dynamic>{'id': kGoogleEditId}
            : null;
      final r = await f.run(gPlan());
      for (final s in f.sent.where((s) => s.request.method != 'DELETE')) {
        expect(writeRequestHasPlaceholder(s.request), isFalse);
      }
      expect(f.sent.where((s) => s.request.method != 'DELETE').length, 1);
      expect(_outs(r).contains(_ok), isFalse);
    });

    test('T5: el DELETE con marcador no se envía y se informa', () async {
      final f = _Fake()
        ..onGoogle = (w) => w.method == 'POST' && w.url.endsWith('/edits')
            ? <String, dynamic>{'id': kGoogleEditId}
            : null;
      final r = await f.run(gPlan());
      expect(f.sent.any((s) => s.request.method == 'DELETE'), isFalse);
      expect(r.googleCleanupError, isNotNull);
    });

    test('T3: createInfoLoc cuya info ya no es la editable no se envía',
        () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(),
          draft: ListingDraft(
            edits: {
              _a(ListingField.appleName, 'de-DE'):
                  const DraftValue(base: '', value: 'Name'),
              _a(ListingField.appleDescription, 'de-DE'):
                  const DraftValue(base: '', value: 'Text'),
            },
            newLocales: {(Store.apple, 'de-DE'): null},
            pendingVersion: _pending,
          ));
      expect(plan.steps[1].kind, ListingStepKind.createInfoLoc);
      final f = _Fake()..rereadResult = _reread();
      final r = await f.run(plan);
      expect(r.perStep[1].outcome, _conflict);
      expect(r.perStep[1].reason, 'targetChanged');
      expect(r.perStep[2].reason, 'localeInfoNotCreated');
      expect(f.sent.any((s) => s.request.body.toString().contains('info1')),
          isFalse);
      expect(f.sent.any((s) => s.request.url.endsWith('/appInfoLocalizations')),
          isFalse);
    });

    test('T4: si la versión editable releída no es la creada no se envía',
        () async {
      final plan = planVer({
        _a(ListingField.appleDescription): ('Desc', 'Nueva'),
      });
      final f = _Fake()
        ..onApple = ((w) => w.url.endsWith('/appStoreVersions')
            ? <String, dynamic>{
                'data': {'id': 'verCreated'}
              }
            : null)
        ..rereadResult = _reread();
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _skipped]);
      expect(f.sent.length, 1);
      expect(f.lines.any((l) => l.contains('vl-new')), isFalse);
    });

    test('T6: createVersion sin id en la respuesta: fallo, sin relectura',
        () async {
      final plan = planVer({
        _a(ListingField.appleDescription): ('Desc', 'Nueva'),
      });
      final f = _Fake()
        ..onApple = ((w) => w.url.endsWith('/appStoreVersions')
            ? <String, dynamic>{
                'data': {'id': ''}
              }
            : null)
        ..rereadResult = _reread();
      final r = await f.run(plan);
      expect(_outs(r), [_failed, _skipped]);
      expect(r.perStep[0].error, isNotNull);
      expect(r.perStep[1].reason, 'createVersionFailed');
      expect(f.rereads, 0);
    });

    test('T6: insertEdit sin id en la respuesta: fallo y nada más', () async {
      final f = _Fake()
        ..onGoogle = (w) => w.method == 'POST' && w.url.endsWith('/edits')
            ? <String, dynamic>{'id': ''}
            : null;
      final r = await f.run(gPlan());
      expect(_outs(r), [_failed, _skipped, _skipped, _skipped]);
      expect(r.perStep[0].error, isNotNull);
      expect(f.sent.length, 1);
    });

    test('T7: motivos exactos de omisión tras relectura fallida', () async {
      final plan = planVer({
        _a(ListingField.appleName): ('Old', 'New'),
        _a(ListingField.appleDescription): ('Desc', 'Nueva'),
      });
      final f = _Fake()..rereadResult = ApiException(503, 'sin servicio');
      final r = await f.run(plan);
      expect(r.perStep[1].reason, 'rereadFailed: sin servicio');
      expect(r.perStep[2].reason, 'rereadFailed: sin servicio');
    });

    test('T7/C2: sin localización de versión releída: unresolvedPlaceholder',
        () async {
      // El texto del usuario menciona "info nueva": no decide el motivo.
      final plan = planVer({
        _a(ListingField.appleDescription): ('Desc', 'info nueva para todos'),
      });
      final f = _Fake()..rereadResult = _reread(versionLocId: null);
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _skipped]);
      expect(r.perStep[1].reason, 'unresolvedPlaceholder');
      expect(f.sent.length, 1);
    });

    test('T7: sin info editable: noEditableInfo aunque el texto no lo diga',
        () async {
      final plan = planVer({_a(ListingField.appleName): ('Old', 'New')});
      final f = _Fake()..rereadResult = _reread(editableInfo: false);
      final r = await f.run(plan);
      expect(r.perStep[1].reason, 'noEditableInfo');
    });

    test('T7: plan sin crear versión con marcador: unresolvedPlaceholder',
        () async {
      final step = ListingStep(
        store: Store.apple,
        kind: ListingStepKind.patchInfoLoc,
        request:
            AscClient.patchInfoLocRequest(newInfoLocId('en-US'), {'name': 'X'}),
        changes: [
          ListingChange(
              key: _a(ListingField.appleName), before: 'Old', after: 'X')
        ],
      );
      final r = await _Fake().run(ListingPlan(steps: [step]));
      expect(r.perStep.single.reason, 'unresolvedPlaceholder');
    });

    test('T8: el id de la edición se codifica en el DELETE', () async {
      final f = _Fake()
        ..onGoogle = (w) => w.method == 'POST' && w.url.endsWith('/edits')
            ? <String, dynamic>{'id': 'a b'}
            : w.method == 'PATCH'
                ? ApiException(400, 'x')
                : null;
      await f.run(gPlan());
      expect(f.sent.last.request.method, 'DELETE');
      expect(f.sent.last.request.url, endsWith('/edits/a%20b'));
    });

    for (final (name, err) in <(String, Object)>[
      ('transporte', StateError('sin red')),
      ('estado 0', ApiException(0, 'timeout')),
    ]) {
      test(
          'Q2: commit sin estado HTTP ($name): resultado desconocido, sin DELETE',
          () async {
        final f = _Fake()
          ..onGoogle = (w) => w.url.contains(':commit') ? err : null;
        final r = await f.run(gPlan());
        expect(_outs(r), [_skipped, _skipped, _skipped, _failed]);
        expect(r.perStep.last.reason, 'commitOutcomeUnknown');
        expect(r.perStep.last.error, isNotNull);
        for (final s in r.perStep.take(3)) {
          expect(s.reason, 'commitOutcomeUnknown');
        }
        expect(f.sent.any((s) => s.request.method == 'DELETE'), isFalse);
        expect(r.googleCleanupError, isNull);
      });
    }

    for (final code in [400, 499]) {
      test(
          'Q2: commit con rechazo HTTP definitivo ($code) sigue borrando la edición',
          () async {
        final f = _Fake()
          ..onGoogle =
              (w) => w.url.contains(':commit') ? ApiException(code, 'x') : null;
        final r = await f.run(gPlan());
        expect(f.sent.last.request.method, 'DELETE');
        expect(r.perStep.first.reason, 'editDiscarded');
      });
    }

    for (final code in [500, 502, 503, 504, 507, 599]) {
      test('Q2/R2: commit con HTTP $code: resultado desconocido, sin DELETE',
          () async {
        final f = _Fake()
          ..onGoogle =
              (w) => w.url.contains(':commit') ? ApiException(code, 'x') : null;
        final r = await f.run(gPlan());
        expect(_outs(r), [_skipped, _skipped, _skipped, _failed]);
        expect(r.perStep.last.reason, 'commitOutcomeUnknown');
        expect(r.perStep.last.error!.status, code);
        for (final s in r.perStep.take(3)) {
          expect(s.reason, 'commitOutcomeUnknown');
        }
        expect(f.sent.any((s) => s.request.method == 'DELETE'), isFalse);
        expect(r.googleCleanupError, isNull);
      });
    }

    for (final err in <Object>[StateError('sin red'), ApiException(503, 'x')]) {
      test(
          'R2T3/R3T1: fallo ${err.runtimeType} en un PATCH (no el commit) sí borra la edición',
          () async {
        final f = _Fake()..onGoogle = (w) => w.method == 'PATCH' ? err : null;
        final r = await f.run(gPlan());
        expect(_outs(r), [_skipped, _failed, _skipped, _skipped]);
        expect(r.perStep[1].reason, isNull);
        expect(r.perStep.first.reason, 'editDiscarded');
        expect(f.sent.last.request.method, 'DELETE');
        expect(f.sent.last.request.url, endsWith('/edits/E1'));
      });
    }

    test('R2T1: C1 en el fallo: se informa lo enviado y los conflictos',
        () async {
      final plan = planVer({
        _a(ListingField.appleDescription): ('Desc', 'Nueva'),
        _a(ListingField.appleKeywords): ('', 'kw'),
      });
      final f = _Fake()
        ..onApple =
            ((w) => w.method == 'PATCH' ? ApiException(409, 'no') : null)
        ..rereadResult = _reread(values: const {
          ListingField.appleName: 'Old',
          ListingField.appleDescription: 'Otro texto',
        });
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _failed]);
      final last = r.perStep.last;
      expect(last.error!.status, 409);
      expect([for (final c in last.step.changes) c.key],
          [_a(ListingField.appleKeywords)]);
      final repAttrs =
          (last.step.request.body['data'] as Map)['attributes'] as Map;
      expect(repAttrs.containsKey('description'), isFalse);
      expect([for (final c in last.conflicts) c.key],
          [_a(ListingField.appleDescription)]);
      final sentAttrs =
          (f.sent.last.request.body['data'] as Map)['attributes'] as Map;
      expect(sentAttrs.containsKey('description'), isFalse);
    });

    test('R2T2: el fallo de un idioma no omite la versión de otro', () async {
      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _snap(info: false),
          draft: ListingDraft(
            edits: {
              for (final l in ['de-DE', 'it-IT']) ...{
                _a(ListingField.appleName, l):
                    const DraftValue(base: '', value: 'Name'),
                _a(ListingField.appleDescription, l):
                    const DraftValue(base: '', value: 'Text'),
              }
            },
            newLocales: {
              (Store.apple, 'de-DE'): null,
              (Store.apple, 'it-IT'): null
            },
            pendingVersion: _pending,
          ));
      expect(plan.steps.map((s) => s.kind), [
        ListingStepKind.createVersion,
        ListingStepKind.createInfoLoc,
        ListingStepKind.createVersionLoc,
        ListingStepKind.createInfoLoc,
        ListingStepKind.createVersionLoc,
      ]);
      expect(plan.steps[1].changes.first.key.locale, 'de-DE');
      expect(plan.steps[3].changes.first.key.locale, 'it-IT');
      final f = _Fake()
        ..onApple = ((w) => w.url.endsWith('/appInfoLocalizations') &&
                w.body.toString().contains('de-DE')
            ? ApiException(409, 'ya existe')
            : null)
        ..rereadResult = _reread();
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _failed, _skipped, _ok, _ok]);
      expect(r.perStep[2].reason, 'localeInfoNotCreated');
      expect(
          f.sent.where((s) =>
              s.request.url.endsWith('/appStoreVersionLocalizations') &&
              s.request.body.toString().contains('it-IT')),
          hasLength(1));
    });

    test('R2C-1: idioma añadido en la consola: conflicto, no omisión Q3',
        () async {
      final plan = planNewLocale();
      final f = _Fake()
        ..rereadResult = AppleListingSnapshot(
          editableInfo: const AppleInfoRef(
              id: 'infoNew', state: 'PREPARE_FOR_SUBMISSION'),
          liveInfo: const AppleInfoRef(id: 'infoLive', state: 'READY_FOR_SALE'),
          editableVersion: const AppleVersionRef(
              id: 'verNew',
              platform: 'IOS',
              versionString: '2.0',
              state: 'PREPARE_FOR_SUBMISSION'),
          platform: 'IOS',
          platforms: const ['IOS'],
          locales: {
            'en-US': _loc(_enValues, i: 'il-new', v2: 'vl-new'),
            'de-DE': _loc(const {
              ListingField.appleName: 'Console',
              ListingField.appleDescription: 'ConsoleText',
            }, i: 'il-de', v2: 'vl-de'),
          },
        );
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _conflict, _conflict]);
      expect(r.perStep[1].reason, 'storeChanged');
      expect(r.perStep[2].reason, 'storeChanged');
      final c = r.perStep[2].conflicts.single;
      expect(c.key, _a(ListingField.appleDescription, 'de-DE'));
      expect(c.base, isNull); // idioma nuevo: no había base
      expect(c.current, 'ConsoleText');
      expect(c.mine, 'Text');
      expect(f.sent.length, 1);
    });

    test('Q3: createInfoLoc falla: su createVersionLoc se omite', () async {
      final plan = planNewLocale();
      final f = _Fake()
        ..onApple = ((w) => w.url.endsWith('/appInfoLocalizations')
            ? ApiException(409, 'ya existe')
            : null)
        ..rereadResult = _reread();
      final r = await f.run(plan);
      expect(_outs(r), [_ok, _failed, _skipped]);
      expect(r.perStep[2].reason, 'localeInfoNotCreated');
      expect(
          f.sent.any(
              (s) => s.request.url.endsWith('/appStoreVersionLocalizations')),
          isFalse);
    });

    test(
        'Q3: createInfoLoc omitido (sin info editable): se omite también la de versión',
        () async {
      final f = _Fake()..rereadResult = _reread(editableInfo: false);
      final r = await f.run(planNewLocale());
      expect(r.perStep[1].outcome, _skipped);
      expect(r.perStep[2].outcome, _skipped);
      expect(r.perStep[1].reason, 'noEditableInfo');
      expect(r.perStep[2].reason, 'localeInfoNotCreated');
      expect(f.sent.length, 1);
    });

    test('Q3: createInfoLoc ok: su createVersionLoc se envía', () async {
      final f = _Fake()..rereadResult = _reread();
      final r = await f.run(planNewLocale());
      expect(_outs(r), [_ok, _ok, _ok]);
    });
  });

  test(
      '409 al crear la localización de versión: rellena la que App Store creó sola',
      () async {
    final plan = planListingChanges(
        requests: kListingRequests,
        _app,
        apple: _snap(),
        draft: ListingDraft(
          edits: {
            _a(ListingField.appleName, 'de-DE'):
                const DraftValue(base: '', value: 'Name'),
            _a(ListingField.appleDescription, 'de-DE'):
                const DraftValue(base: '', value: 'Text'),
          },
          newLocales: {(Store.apple, 'de-DE'): null},
        ));
    expect(plan.steps.map((s) => s.kind),
        [ListingStepKind.createInfoLoc, ListingStepKind.createVersionLoc]);
    final f = _Fake()
      ..onApple = ((w) =>
          w.method == 'POST' && w.url.endsWith('/appStoreVersionLocalizations')
              ? ApiException(409, 'Entity with locale: de-DE already exists.')
              : null)
      ..rereadResult = AppleListingSnapshot(
        editableInfo:
            const AppleInfoRef(id: 'info1', state: 'PREPARE_FOR_SUBMISSION'),
        editableVersion: const AppleVersionRef(
            id: 'ver1',
            platform: 'IOS',
            versionString: '1.1',
            state: 'PREPARE_FOR_SUBMISSION'),
        platform: 'IOS',
        platforms: const ['IOS'],
        locales: {
          'de-DE': _loc(const {ListingField.appleName: 'Name'},
              i: 'il-de', v2: 'vl-de'),
        },
      );
    final r = await f.run(plan);
    expect(_outs(r), [_ok, _ok]);
    final patch = f.sent.last.request;
    expect(patch.method, 'PATCH');
    expect(patch.url, endsWith('/appStoreVersionLocalizations/vl-de'));
    expect(((patch.body['data'] as Map)['attributes'] as Map),
        {'description': 'Text'});
  });

  test('409 y la localización ya tiene texto: no se pisa, queda el fallo',
      () async {
    final plan = planListingChanges(
        requests: kListingRequests,
        _app,
        apple: _snap(),
        draft: ListingDraft(
          edits: {
            _a(ListingField.appleName, 'de-DE'):
                const DraftValue(base: '', value: 'Name'),
            _a(ListingField.appleDescription, 'de-DE'):
                const DraftValue(base: '', value: 'Text'),
          },
          newLocales: {(Store.apple, 'de-DE'): null},
        ));
    final f = _Fake()
      ..onApple = ((w) =>
          w.method == 'POST' && w.url.endsWith('/appStoreVersionLocalizations')
              ? ApiException(409, 'already exists')
              : null)
      ..rereadResult = AppleListingSnapshot(
        editableInfo:
            const AppleInfoRef(id: 'info1', state: 'PREPARE_FOR_SUBMISSION'),
        editableVersion: const AppleVersionRef(
            id: 'ver1',
            platform: 'IOS',
            versionString: '1.1',
            state: 'PREPARE_FOR_SUBMISSION'),
        platform: 'IOS',
        platforms: const ['IOS'],
        locales: {
          'de-DE': _loc(const {ListingField.appleDescription: 'Otro'},
              i: 'il-de', v2: 'vl-de'),
        },
      );
    final r = await f.run(plan);
    expect(_outs(r), [_ok, _failed]);
    expect(r.perStep[1].error!.status, 409);
    expect(f.sent.where((s) => s.request.method == 'PATCH'), isEmpty);
  });

  group('409 al crear la localización de versión: casos que no rellenan', () {
    ListingPlan plan() => planListingChanges(
        requests: kListingRequests,
        _app,
        apple: _snap(),
        draft: ListingDraft(
          edits: {
            _a(ListingField.appleName, 'de-DE'):
                const DraftValue(base: '', value: 'Name'),
            _a(ListingField.appleDescription, 'de-DE'):
                const DraftValue(base: '', value: 'Text'),
            _a(ListingField.appleWhatsNew, 'de-DE'):
                const DraftValue(base: '', value: 'Neu'),
          },
          newLocales: {(Store.apple, 'de-DE'): null},
        ));
    AppleListingSnapshot fresh(Map<ListingField, String> values,
            {String id = 'ver1', String state = 'PREPARE_FOR_SUBMISSION'}) =>
        AppleListingSnapshot(
          editableInfo:
              const AppleInfoRef(id: 'info1', state: 'PREPARE_FOR_SUBMISSION'),
          editableVersion: AppleVersionRef(
              id: id, platform: 'IOS', versionString: '1.1', state: state),
          platform: 'IOS',
          platforms: const ['IOS'],
          locales: {'de-DE': _loc(values, i: 'il-de', v2: 'vl-de')},
        );
    Future<(ListingApplyResult, _Fake)> run(Object reread,
        {int status = 409}) async {
      final f = _Fake()
        ..onApple = ((w) => w.method == 'POST' &&
                w.url.endsWith('/appStoreVersionLocalizations')
            ? ApiException(status, 'already exists')
            : null)
        ..rereadResult = reread;
      return (await f.run(plan()), f);
    }

    void noPatch(ListingApplyResult r, _Fake f, int status) {
      expect(_outs(r), [_ok, _failed]);
      expect(r.perStep[1].error!.status, status);
      expect(f.sent.where((s) => s.request.method == 'PATCH'), isEmpty);
    }

    test('un campo vacío y otro con texto: no pisa ninguno', () async {
      final (r, f) = await run(fresh(const {ListingField.appleWhatsNew: 'x'}));
      noPatch(r, f, 409);
    });

    test('texto solo con espacios cuenta como vacío', () async {
      final (r, f) =
          await run(fresh(const {ListingField.appleDescription: '  '}));
      expect(_outs(r), [_ok, _ok]);
      expect(f.sent.last.request.method, 'PATCH');
    });

    test('la versión releída es otra: no se toca', () async {
      final (r, f) = await run(fresh(const {}, id: 'ver2'));
      noPatch(r, f, 409);
    });

    test('la versión releída ya no es editable: no se toca', () async {
      final (r, f) = await run(fresh(const {}, state: 'WAITING_FOR_REVIEW'));
      noPatch(r, f, 409);
    });

    test('otro error que no es 409: no se relee ni se rellena', () async {
      final (r, f) = await run(fresh(const {}), status: 500);
      noPatch(r, f, 500);
      expect(f.rereads, 0);
    });
  });
}
