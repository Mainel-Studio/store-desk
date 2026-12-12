import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Capturas: comprobación, plan y aplicación (spec gestion-de-versiones,
// fase 5, T14 y T16). Nada llega a una tienda.

const _app =
    LinkedApp(id: 'a1', name: 'App', appleAppId: '111', googlePackage: 'com.x');
const _iphone = 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE';

LibraryImage _img(String id,
        {int w = 1290,
        int h = 2796,
        bool alpha = false,
        int size = 1000,
        String format = 'png'}) =>
    LibraryImage(
      id: id,
      fileName: '$id.png',
      format: format,
      width: w,
      height: h,
      fileSize: size,
      hasAlpha: alpha,
      addedAt: DateTime.utc(2026, 12, 10),
    );

const _group = AppleShotGroup(
  id: _iphone,
  platform: 'IPHONE_APP_STORE',
  maxCount: 3,
  specs: [
    AppleImageSpec(
        specId: 's',
        minWidth: 1290,
        maxWidth: 1290,
        minHeight: 2796,
        maxHeight: 2796,
        maxFileSize: 5000),
  ],
);

AppleShotsState _apple(
        {bool editable = true, List<AppleShotPlacement>? placed}) =>
    AppleShotsState(
      versionId: 'v230',
      versionString: '2.3.0',
      platform: 'IOS',
      editable: editable,
      localeIds: const {'es-ES': 'vl-es'},
      groups: const [_group],
      placements: {
        'vl-es': placed ??
            const [
              AppleShotPlacement(id: 'pl-old', group: _iphone, imageId: 'as-a'),
            ],
      },
    );

const _aSlot = ShotSlot(Store.apple, 'es-ES', _iphone);
const _gSlot = ShotSlot(Store.google, 'es-ES', 'phoneScreenshots');

AppScreenshots _shots({Map<ShotSlot, List<String>>? draft}) => AppScreenshots(
      library: [
        _img('a'),
        _img('b'),
        _img('g1', w: 1080, h: 1920),
        _img('g2', w: 1080, h: 1920),
      ],
      draft: draft ??
          {
            _aSlot: ['a', 'b'],
            _gSlot: ['g1', 'g2'],
          },
      appleAssets: const {'a': 'as-a'},
    );

GoogleShotsSnapshot _google([List<GoogleShot>? now]) => GoogleShotsSnapshot({
      ('en-US', 'phoneScreenshots'): const [],
      ('es-ES', 'phoneScreenshots'):
          now ?? const [GoogleShot(id: 'gold', sha256: 'old')],
    });

void main() {
  _readGoogleListingShotsTests();
  group('comprobación', () {
    test('App Store: medidas exactas, alfa y tamaño', () {
      expect(appleImageIssues(_img('a'), _group), isEmpty);
      expect(appleImageIssues(_img('a', w: 1284, h: 2778), _group).single,
          'appleSize: 1290×2796');
      expect(appleImageIssues(_img('a', alpha: true), _group), ['alpha']);
      expect(appleImageIssues(_img('a', size: 6000), _group), ['tooBig']);
    });

    test('Google: lados, proporción, alfa y 15 MB', () {
      expect(googleImageIssues(_img('g', w: 1080, h: 1920)), isEmpty);
      expect(googleImageIssues(_img('g', w: 300, h: 600)), ['googleSize']);
      expect(googleImageIssues(_img('g', w: 1000, h: 2100)), ['googleRatio']);
      expect(googleImageIssues(_img('g', w: 1080, h: 1920, alpha: true)),
          ['alpha']);
      expect(
          googleImageIssues(
              _img('g', w: 1080, h: 1920, size: kGoogleMaxFileSize + 1)),
          ['tooBig']);
    });
  });

  group('planScreenshots', () {
    test('cambios en las dos tiendas; solo se sube lo que falta', () {
      final p =
          planScreenshots(_app, _shots(), apple: _apple(), google: _google());
      expect(p.changes.map((s) => s.slot), [_aSlot, _gSlot]);
      final a = p.changes.first;
      expect(a.current, ['pl-old']);
      expect(a.toUpload, ['b'],
          reason: '«a» ya está en la biblioteca de Apple');
    });

    test('lo que ya está igual no se toca', () {
      final p = planScreenshots(
        _app,
        _shots(draft: {
          _aSlot: ['a'],
          _gSlot: ['g1', 'g2']
        }),
        apple: _apple(),
        google: _google(const [
          GoogleShot(id: 'x1', sha256: 'g1'),
          GoogleShot(id: 'x2', sha256: 'g2'),
        ]),
      );
      expect(p.slots.map((s) => s.status),
          [ShotSlotStatus.unchanged, ShotSlotStatus.unchanged]);
      expect(p.canApply, isFalse);
    });

    test('sin versión editable, App Store queda bloqueado y Google sigue', () {
      final p = planScreenshots(_app, _shots(),
          apple: _apple(editable: false), google: _google());
      expect(p.blocked.single.issues, ['noEditableVersion']);
      expect(p.changes.single.slot, _gSlot);
    });

    test('demasiadas, medidas malas o pocas de teléfono bloquean la ranura',
        () {
      final p = planScreenshots(
        _app,
        AppScreenshots(
          library: [
            _img('a'),
            _img('bad', w: 100, h: 100),
            _img('g1', w: 1080, h: 1920)
          ],
          draft: {
            _aSlot: ['a', 'a', 'a', 'bad'],
            _gSlot: ['g1'],
          },
        ),
        apple: _apple(),
        google: _google(),
      );
      final a = p.slots.firstWhere((s) => s.slot == _aSlot);
      expect(a.status, ShotSlotStatus.blocked);
      expect(a.issues, ['tooMany: 3', 'bad: appleSize: 1290×2796']);
      final g = p.slots.firstWhere((s) => s.slot == _gSlot);
      expect(g.issues, ['tooFew: 2']);
    });

    test('quitar todas es un cambio (Google no exige 2 si queda vacío)', () {
      final p =
          planScreenshots(_app, _shots(draft: {_gSlot: []}), google: _google());
      expect(p.changes.single.want, isEmpty);
    });
  });

  group('applyScreenshots', () {
    late List<String> sent;
    late List<Duration> waits;
    late List<String> googleCalls;
    late List<AppleShotPlacement> applePlaced;
    late List<String> assetStates;
    late List<GoogleShot> googleNow;
    late bool googleUploadFails;
    late int expiresAt;
    late ApiException? commitError;

    setUp(() {
      sent = [];
      waits = [];
      googleCalls = [];
      applePlaced = const [
        AppleShotPlacement(id: 'pl-old', group: _iphone, imageId: 'as-a'),
      ];
      assetStates = ['UPLOAD_COMPLETE', 'PREPARE_FOR_SUBMISSION'];
      googleNow = const [GoogleShot(id: 'gold', sha256: 'old')];
      googleUploadFails = false;
      commitError = null;
      expiresAt = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 600;
    });

    var n = 0;
    AppleShotOps appleOps() => AppleShotOps(
          libraryId: () async => 'lib-1',
          send: (w) async {
            sent.add('${w.method} ${w.url.split('/v1/').last}');
            if (w.url.endsWith('/v1/appAssetLibraryImages')) {
              return {
                'data': {
                  'id': 'as-b',
                  'attributes': {
                    'uploadOperations': [
                      {
                        'method': 'PUT',
                        'url': 'https://x.apple.com/u',
                        'offset': 0,
                        'length': 1000
                      }
                    ],
                  },
                },
              };
            }
            if (w.url.endsWith('/v1/appAssetLibraryPlacements')) {
              return {
                'data': {'id': 'pl-new-${n++}'}
              };
            }
            return {};
          },
          upload: (ops, bytes) async => sent.add('UPLOAD ${bytes.length}'),
          readAsset: (id) async => AppleLibraryAsset(
              id: id,
              state: assetStates.length > 1
                  ? assetStates.removeAt(0)
                  : assetStates.first,
              stateDetail: 'IMAGE_INCORRECT_DIMENSIONS'),
          readPlacements: (_) async => applePlaced,
        );

    // La edición de Google se comporta como la de verdad: deleteall vacía
    // el tipo y cada subida añade una imagen.
    GoogleShotOps googleOps() {
      final inEdit = <String, List<GoogleShot>>{};
      var edits = 0;
      return GoogleShotOps(
        send: (w) async {
          googleCalls.add('${w.method} ${w.url.split('/applications/').last}');
          if (w.url.endsWith('/edits')) {
            inEdit.clear();
            return {'id': 'e${++edits}', 'expiryTimeSeconds': '$expiresAt'};
          }
          if (w.url.contains(':commit') && commitError != null) {
            throw commitError!;
          }
          if (w.method == 'DELETE') {
            final path = w.url.split('/');
            inEdit['${path[path.length - 2]}/${path.last}'] = [];
          }
          return {};
        },
        list: (edit, loc, type) async {
          googleCalls.add('LIST $loc $type');
          return inEdit['$loc/$type'] ??
              (loc == 'es-ES' && type == 'phoneScreenshots' ? googleNow : []);
        },
        upload: (edit, loc, type, bytes, mime) async {
          if (googleUploadFails) {
            throw ApiException(400, 'imagen rechazada');
          }
          googleCalls.add('UPLOAD $type ${bytes.length} $mime');
          const shot = GoogleShot(id: 'new');
          (inEdit['$loc/$type'] ??= []).add(shot);
          return shot;
        },
        deleteEdit: (id) async => googleCalls.add('DELETE-EDIT $id'),
      );
    }

    Future<ShotApplyResult> apply(
      AppScreenshots s, {
      Future<bool> Function(DateTime)? confirm,
    }) {
      n = 0;
      final plan = planScreenshots(_app, s, apple: _apple(), google: _google());
      return applyScreenshots(_app, s, plan,
          requests: kShotRequests,
          apple: _apple(),
          bytesOf: (img) async => Uint8List(img.fileSize),
          appleOps: appleOps(),
          googleOps: googleOps(),
          confirmGoogle: confirm ?? (_) async => true,
          wait: (d) async => waits.add(d));
    }

    test('todo bien en las dos tiendas', () async {
      final r = await apply(_shots());
      expect(r.slots.map((s) => s.outcome), [ShotOutcome.ok, ShotOutcome.ok]);
      expect(sent, [
        'POST appAssetLibraryImages',
        'UPLOAD 1000',
        'PATCH appAssetLibraryImages/as-b',
        'DELETE appAssetLibraryPlacements/pl-old',
        'POST appAssetLibraryPlacements',
        'POST appAssetLibraryPlacements',
        'POST appAssetLibraryPlacementOrderingRequests',
      ]);
      expect(waits, [const Duration(seconds: 2)],
          reason: 'se espera a que App Store la procese antes de tocar nada');
      expect(r.newAppleAssets, {'b': 'as-b'});
      expect(googleCalls, [
        'POST com.x/edits',
        'LIST es-ES phoneScreenshots',
        'DELETE com.x/edits/e1/listings/es-ES/phoneScreenshots',
        'UPLOAD phoneScreenshots 1000 image/png',
        'UPLOAD phoneScreenshots 1000 image/png',
        'LIST es-ES phoneScreenshots',
        'POST com.x/edits/e1:validate',
        'POST com.x/edits/e1:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW',
      ]);
      final after = screenshotsAfterApply(
          _shots(),
          planScreenshots(_app, _shots(), apple: _apple(), google: _google()),
          r);
      expect(after.draft, isEmpty);
      expect(after.appleAssets, {'a': 'as-a', 'b': 'as-b'});
    });

    test('si App Store cambió desde la simulación, esa ranura no se toca',
        () async {
      applePlaced = const [];
      final r = await apply(_shots(draft: {
        _aSlot: ['a', 'b']
      }));
      expect(r.slots.single.outcome, ShotOutcome.conflict);
      expect(sent, isEmpty);
    });

    test('si App Store rechaza la imagen al procesarla, no se borra nada',
        () async {
      assetStates = ['FAILED'];
      final r = await apply(_shots(draft: {
        _aSlot: ['a', 'b']
      }));
      expect(r.slots.single.outcome, ShotOutcome.failed);
      expect(r.slots.single.reason, 'assetFailed: IMAGE_INCORRECT_DIMENSIONS');
      expect(sent.where((s) => s.startsWith('DELETE')), isEmpty);
      expect(r.newAppleAssets, {'b': 'as-b'},
          reason: 'se recuerda para no volver a subirla');
    });

    test('si tarda demasiado en procesarse, la ranura se deja para luego',
        () async {
      assetStates = ['UPLOAD_COMPLETE'];
      final r = await apply(_shots(draft: {
        _aSlot: ['a', 'b']
      }));
      expect(r.slots.single.outcome, ShotOutcome.skipped);
      expect(r.slots.single.reason, 'assetProcessing');
      expect(waits.length, kAssetPollDelays.length);
      expect(sent.where((s) => s.startsWith('DELETE')), isEmpty);
    });

    test('si Google cambió, se borra la edición y no se confirma nada',
        () async {
      googleNow = const [GoogleShot(id: 'other')];
      final r = await apply(_shots(draft: {
        _gSlot: ['g1', 'g2']
      }));
      expect(r.slots.single.outcome, ShotOutcome.conflict);
      expect(googleCalls.where((c) => c.contains(':commit')), isEmpty);
      expect(googleCalls.last, 'DELETE-EDIT e1');
    });

    test('si una subida a Google falla, se borra la edición', () async {
      googleUploadFails = true;
      final r = await apply(_shots(draft: {
        _gSlot: ['g1', 'g2']
      }));
      expect(r.slots.single.outcome, ShotOutcome.failed);
      expect(googleCalls.last, 'DELETE-EDIT e1');
      expect(googleCalls.where((c) => c.contains(':commit')), isEmpty);
    });

    const english = ShotSlot(Store.google, 'en-US', 'phoneScreenshots');

    AppScreenshots bothSlots() => _shots(draft: {
          _gSlot: ['g1', 'g2'],
          english: ['g2', 'g1'],
        });

    test('dos lotes, una edición y ningún commit hasta confirmar', () async {
      final r = await apply(bothSlots(), confirm: (_) async {
        expect(googleCalls.where((x) => x == 'POST com.x/edits'), hasLength(1));
        expect(googleCalls.where((x) => x.contains(':commit')), isEmpty);
        expect(googleCalls.last, 'POST com.x/edits/e1:validate');
        expect(googleCalls.where((x) => x.startsWith('UPLOAD')), hasLength(4));
        return true;
      });
      expect(r.slots.map((s) => s.outcome), [ShotOutcome.ok, ShotOutcome.ok]);
      expect(googleCalls.where((x) => x.contains(':commit')), hasLength(1));
    });

    test('cancelar conserva el borrador y descarta el edit sin commit',
        () async {
      final s = bothSlots();
      final r = await apply(s, confirm: (_) async => false);
      expect(r.slots.map((s) => s.outcome),
          [ShotOutcome.skipped, ShotOutcome.skipped]);
      expect(googleCalls.last, 'DELETE-EDIT e1');
      expect(googleCalls.where((x) => x.contains(':commit')), isEmpty);
      final plan = planScreenshots(_app, s, apple: _apple(), google: _google());
      expect(screenshotsAfterApply(s, plan, r).draft, s.draft);
    });

    test('un segundo lote fallido no confirma el primer lote', () async {
      // en-US se procesa antes de es-ES.
      final s = bothSlots();
      final ops = googleOps();
      final plan = planScreenshots(_app, s, apple: _apple(), google: _google());
      final r = await applyScreenshots(
        _app,
        s,
        plan,
        requests: kShotRequests,
        apple: _apple(),
        bytesOf: (img) async => Uint8List(img.fileSize),
        googleOps: GoogleShotOps(
          send: ops.send,
          list: ops.list,
          upload: (edit, loc, type, bytes, mime) {
            if (loc == 'es-ES') {
              throw ApiException(400, 'imagen rechazada');
            }
            return ops.upload(edit, loc, type, bytes, mime);
          },
          deleteEdit: ops.deleteEdit,
        ),
        confirmGoogle: (_) async {
          fail('no se pide confirmar un edit incompleto');
        },
      );
      expect(r.slots.map((s) => s.outcome),
          [ShotOutcome.failed, ShotOutcome.failed]);
      expect(googleCalls.where((x) => x.startsWith('UPLOAD')), hasLength(2));
      expect(googleCalls.last, 'DELETE-EDIT e1');
      expect(googleCalls.where((x) => x.contains(':commit')), isEmpty);
      expect(screenshotsAfterApply(s, plan, r).draft, s.draft);
    });

    test('una edición caducada nunca llega a confirmar', () async {
      expiresAt = 1;
      final r = await apply(bothSlots(), confirm: (_) async {
        fail('no se pide confirmar una edición caducada');
      });
      expect(r.slots.every((s) => s.outcome == ShotOutcome.failed), isTrue);
      expect(googleCalls.last, 'DELETE-EDIT e1');
      expect(googleCalls.where((x) => x.contains(':commit')), isEmpty);
    });

    test('una revisión abierta bloquea el único commit sin reenviar', () async {
      commitError = ApiException(400, 'CHANGES_ALREADY_IN_REVIEW');
      final s = bothSlots();
      final r = await apply(s);
      expect(r.slots.every((x) => x.outcome == ShotOutcome.failed), isTrue);
      expect(googleCalls.where((x) => x.contains(':commit')), hasLength(1));
      expect(googleCalls.last, 'DELETE-EDIT e1');
      final plan = planScreenshots(_app, s, apple: _apple(), google: _google());
      expect(screenshotsAfterApply(s, plan, r).draft, s.draft);
    });

    test('resultado incierto no vuelve a confirmar ni borra el edit', () async {
      commitError = ApiException(503, 'Service unavailable');
      final r = await apply(bothSlots());
      expect(r.slots.every((x) => x.reason == 'commitOutcomeUnknown'), isTrue);
      expect(googleCalls.where((x) => x.contains(':commit')), hasLength(1));
      expect(googleCalls.where((x) => x.startsWith('DELETE-EDIT')), isEmpty);
    });

    test('el historial lleva una entrada por tienda', () async {
      final r = await apply(_shots());
      final h = screenshotHistoryEntries(_app, r, DateTime.utc(2026),
          productName: 'Capturas', describe: (x) => x);
      expect(h.map((e) => '${e.store.name}:${e.kind}:${e.changed}'),
          ['apple:screenshots:1', 'google:screenshots:1']);
      expect(h.first.details.single['after'], 2);
    });
  });

  test(
      'loadAppleShotsState: versión editable, grupos de su plataforma y '
      'colocadas por idioma', () async {
    final asked = <String>[];
    final mac = const AppleShotGroup(
        id: 'DESKTOP', platform: 'MAC_APP_STORE', maxCount: 10, specs: []);
    final s = await loadAppleShotsState(
      listing: () async => AppleListingSnapshot(
        liveVersion: const AppleVersionRef(
            id: 'v220', platform: 'IOS', versionString: '2.2.0'),
        editableVersion: const AppleVersionRef(
            id: 'v230',
            platform: 'IOS',
            versionString: '2.3.0',
            state: 'PREPARE_FOR_SUBMISSION'),
        platform: 'IOS',
        locales: {
          'es-ES': AppleLocaleTexts(values: const {}, versionLocId: 'vl-es'),
          'en-US': AppleLocaleTexts(values: const {}),
        },
      ),
      groups: () async => [_group, mac],
      placements: (id) async {
        asked.add(id);
        return const [AppleShotPlacement(id: 'p1', group: _iphone)];
      },
    );
    expect(s!.versionId, 'v230');
    expect(s.editable, isTrue);
    expect(s.localeIds, {'es-ES': 'vl-es'});
    expect(s.groups.map((g) => g.id), [_iphone]);
    expect(asked, ['vl-es']);
    expect(s.inSlot('es-ES', _iphone).map((p) => p.id), ['p1']);

    final none = await loadAppleShotsState(
        listing: () async => AppleListingSnapshot(),
        groups: () async => [],
        placements: (_) async => []);
    expect(none, isNull);
  });
}

// Leer las capturas de Google gastando poca cuota (Manel, 2026-12-11).
void _readGoogleListingShotsTests() {
  group('readGoogleListingShots', () {
    late List<List<(String, String)>> calls;
    Future<GoogleShotsSnapshot> read(List<(String, String)> slots) async {
      calls.add(slots);
      return GoogleShotsSnapshot({
        for (final s in slots)
          s: s == ('es-ES', 'phoneScreenshots') ||
                  s == ('es-ES', 'featureGraphic')
              ? const [GoogleShot(id: 'x', sha256: 'x')]
              : const <GoogleShot>[]
      });
    }

    setUp(() => calls = []);

    test('idioma por defecto entero; los demás, solo los tipos usados',
        () async {
      final snap = await readGoogleListingShots(
        read: read,
        languages: ['es-ES', 'fr-FR', 'de-DE'],
        defaultLanguage: 'es-ES',
        draft: const [
          ShotSlot(Store.google, 'de-DE', 'tvScreenshots'),
          ShotSlot(Store.apple, 'fr-FR', 'APP_IPHONE_67'),
        ],
      );
      expect(calls, hasLength(2));
      expect(calls[0], [for (final t in kGoogleImageTypes) ('es-ES', t)]);
      expect(calls[1], [
        ('fr-FR', 'phoneScreenshots'),
        ('fr-FR', 'featureGraphic'),
        ('de-DE', 'phoneScreenshots'),
        ('de-DE', 'tvScreenshots'),
        ('de-DE', 'featureGraphic'),
      ]);
      expect(snap.locales, {'es-ES', 'fr-FR', 'de-DE'});
      expect(snap.unread('fr-FR', 'tvScreenshots'), isTrue);
      expect(snap.unread('de-DE', 'tvScreenshots'), isFalse);
      expect(snap.unread('es-ES', 'tvScreenshots'), isFalse);
    });

    test('sin idioma por defecto: todos los tipos de todos', () async {
      final snap = await readGoogleListingShots(
          read: read, languages: ['es-ES', 'fr-FR'], defaultLanguage: null);
      expect(calls, hasLength(1));
      expect(calls.single, hasLength(2 * kGoogleImageTypes.length));
      expect(snap.locales, {'es-ES', 'fr-FR'});
    });

    test('ranuras con borrador: solo de Google y de idiomas de la ficha', () {
      final shots = AppScreenshots(draft: {
        ShotSlot(Store.google, 'es-ES', 'phoneScreenshots'): [],
        ShotSlot(Store.google, 'ja-JP', 'phoneScreenshots'): [],
        ShotSlot(Store.apple, 'es-ES', 'APP_IPHONE_67'): [],
      });
      expect(googleDraftSlots(shots, ['es-ES', 'fr-FR']),
          [('es-ES', 'phoneScreenshots')]);
    });
  });
}
