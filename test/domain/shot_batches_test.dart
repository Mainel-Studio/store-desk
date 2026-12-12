import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Capturas por lotes (idioma × dispositivo) con avance real: spec
// gestion-de-versiones, fase 5c. Nada llega a una tienda.

const _app =
    LinkedApp(id: 'a1', name: 'App', appleAppId: '111', googlePackage: 'com.x');
const _iphone = 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE';
const _ipad = 'IPAD_PRO_3GEN_129';

LibraryImage _img(String id) => LibraryImage(
      id: id,
      fileName: '$id.png',
      format: 'png',
      width: 1290,
      height: 2796,
      fileSize: 1000,
      hasAlpha: false,
      addedAt: DateTime.utc(2026, 12, 10),
    );

AppleShotGroup _g(String id) => AppleShotGroup(
      id: id,
      platform: 'IPHONE_APP_STORE',
      maxCount: 10,
      specs: const [],
    );

final _appleState = AppleShotsState(
  versionId: 'v1',
  versionString: '1.0',
  platform: 'IOS',
  editable: true,
  localeIds: const {'es-ES': 'vl-es', 'en-US': 'vl-en'},
  groups: [_g(_iphone), _g(_ipad)],
  placements: const {'vl-es': [], 'vl-en': []},
);

ShotSlotPlan _slot(Store store, String locale, String slot, List<String> want,
        {List<String> current = const []}) =>
    ShotSlotPlan(
      slot: ShotSlot(store, locale, slot),
      want: want,
      current: current,
      status: ShotSlotStatus.change,
    );

AppScreenshots _shots(List<String> ids) =>
    AppScreenshots(library: [for (final id in ids) _img(id)]);

void main() {
  group('App Store por lotes', () {
    late List<String> calls;
    late Map<String, String> states;
    var asset = 0;

    AppleShotOps ops() => AppleShotOps(
          libraryId: () async => 'lib',
          send: (w) async {
            final path = w.url.split('/v1/').last;
            calls.add('${w.method} $path');
            if (path == 'appAssetLibraryImages') {
              final id = 'as${++asset}';
              states[id] = 'PREPARE_FOR_SUBMISSION';
              return {
                'data': {
                  'id': id,
                  'attributes': {'uploadOperations': []}
                }
              };
            }
            if (path == 'appAssetLibraryPlacements') {
              return {
                'data': {'id': 'pl${calls.length}'}
              };
            }
            return {};
          },
          upload: (_, __) async {},
          readAsset: (id) async =>
              AppleLibraryAsset(id: id, state: states[id] ?? 'FAILED'),
          readPlacements: (loc) async {
            calls.add('READ $loc');
            return const [];
          },
        );

    setUp(() {
      calls = [];
      states = {};
      asset = 0;
    });

    test('cada idioma y dispositivo termina antes de empezar el siguiente',
        () async {
      final plan = ShotPlan([
        _slot(Store.apple, 'es-ES', _iphone, ['a', 'b']),
        _slot(Store.apple, 'en-US', _iphone, ['a', 'c']),
      ]);
      final r = await applyScreenshots(_app, _shots(['a', 'b', 'c']), plan,
          requests: kShotRequests,
          apple: _appleState,
          bytesOf: (i) async => Uint8List(i.fileSize),
          appleOps: ops(),
          wait: (_) async {});
      expect(r.slots.map((s) => s.outcome), [ShotOutcome.ok, ShotOutcome.ok]);
      // Lote 1 entero (leer, subir, colocar, ordenar) y luego el lote 2,
      // que reutiliza «a» sin volver a subirla.
      expect(calls, [
        'READ vl-es',
        'POST appAssetLibraryImages',
        'PATCH appAssetLibraryImages/as1',
        'POST appAssetLibraryImages',
        'PATCH appAssetLibraryImages/as2',
        'POST appAssetLibraryPlacements',
        'POST appAssetLibraryPlacements',
        'POST appAssetLibraryPlacementOrderingRequests',
        'READ vl-en',
        'POST appAssetLibraryImages',
        'PATCH appAssetLibraryImages/as3',
        'POST appAssetLibraryPlacements',
        'POST appAssetLibraryPlacements',
        'POST appAssetLibraryPlacementOrderingRequests',
      ]);
      expect(r.newAppleAssets, {'a': 'as1', 'b': 'as2', 'c': 'as3'});
    });

    test('un lote que falla no detiene los siguientes', () async {
      final base = ops();
      final failing = AppleShotOps(
        libraryId: base.libraryId,
        send: base.send,
        upload: base.upload,
        readAsset: base.readAsset,
        readPlacements: (loc) async {
          if (loc == 'vl-es') throw ApiException(503, 'Service Unavailable');
          return base.readPlacements(loc);
        },
      );
      final plan = ShotPlan([
        _slot(Store.apple, 'es-ES', _iphone, ['a']),
        _slot(Store.apple, 'en-US', _ipad, ['b']),
      ]);
      final r = await applyScreenshots(_app, _shots(['a', 'b']), plan,
          requests: kShotRequests,
          apple: _appleState,
          bytesOf: (i) async => Uint8List(i.fileSize),
          appleOps: failing,
          wait: (_) async {});
      expect(
          r.slots.map((s) => s.outcome), [ShotOutcome.failed, ShotOutcome.ok]);
      expect(r.slots.first.error?.status, 503);
    });

    test('una imagen que otro lote subió y aún se procesa se espera', () async {
      var reads = 0;
      final base = ops();
      final slow = AppleShotOps(
        libraryId: base.libraryId,
        send: base.send,
        upload: base.upload,
        readAsset: (id) async => AppleLibraryAsset(
            id: id,
            state: ++reads < 10 ? 'UPLOAD_COMPLETE' : 'PREPARE_FOR_SUBMISSION'),
        readPlacements: base.readPlacements,
      );
      final plan = ShotPlan([
        _slot(Store.apple, 'es-ES', _iphone, ['a']),
        _slot(Store.apple, 'en-US', _iphone, ['a']),
      ]);
      final r = await applyScreenshots(_app, _shots(['a']), plan,
          requests: kShotRequests,
          apple: _appleState,
          bytesOf: (i) async => Uint8List(i.fileSize),
          appleOps: slow,
          wait: (_) async {});
      expect(r.slots.first.reason, 'assetProcessing');
      expect(r.slots.last.outcome, ShotOutcome.ok,
          reason: 'el lote 2 vuelve a esperar a «a» antes de colocarla');
      expect(calls.where((c) => c == 'POST appAssetLibraryImages').length, 1);
    });
  });

  group('Google por lotes', () {
    late List<String> calls;
    late Set<String> failUploadIn;
    late int keepOnly;
    late List<String> confirmedAfter;

    GoogleShotOps ops() {
      var edits = 0;
      var shot = 0;
      final inEdit = <String, List<GoogleShot>>{};
      final expiry = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 600;
      return GoogleShotOps(
        send: (w) async {
          final path = w.url.split('/applications/').last;
          calls.add('${w.method} ${path.split('?').first}');
          if (path.endsWith('/edits')) {
            return {'id': 'e${++edits}', 'expiryTimeSeconds': '$expiry'};
          }
          if (w.method == 'DELETE') {
            // deleteall de un idioma y tipo: …/edits/e1/listings/es-ES/tipo
            final parts = path.split('/');
            inEdit.remove('${parts[2]} ${parts[parts.length - 2]}');
          }
          return {};
        },
        list: (edit, loc, type) async => inEdit['$edit $loc'] ?? const [],
        upload: (edit, loc, type, bytes, mime) async {
          if (failUploadIn.contains(loc)) throw ApiException(503, 'busy');
          final l = inEdit.putIfAbsent('$edit $loc', () => []);
          final s = GoogleShot(id: 'x${++shot}');
          if (l.length < keepOnly) l.add(s);
          calls.add('UPLOAD $edit $loc');
          return s;
        },
        deleteEdit: (id) async => calls.add('DELETE-EDIT $id'),
      );
    }

    setUp(() {
      calls = [];
      failUploadIn = {};
      keepOnly = 99;
      confirmedAfter = [];
    });

    Future<ShotApplyResult> apply(ShotPlan plan, {bool confirm = true}) =>
        applyScreenshots(_app, _shots(['g1', 'g2']), plan,
            requests: kShotRequests,
            apple: null,
            bytesOf: (i) async => Uint8List(i.fileSize),
            googleOps: ops(),
            confirmGoogle: (_) async {
              confirmedAfter = [...calls];
              return confirm;
            },
            wait: (_) async {});

    test('una sola edición validada y un único commit tras confirmar',
        () async {
      final r = await apply(ShotPlan([
        _slot(Store.google, 'es-ES', 'phoneScreenshots', ['g1', 'g2']),
        _slot(Store.google, 'en-US', 'phoneScreenshots', ['g1']),
      ]));
      expect(r.slots.map((s) => s.outcome), [ShotOutcome.ok, ShotOutcome.ok]);
      expect(calls.where((c) => c == 'POST com.x/edits'), hasLength(1));
      expect(calls.where((c) => c.startsWith('UPLOAD')), hasLength(3));
      expect(confirmedAfter.last, 'POST com.x/edits/e1:validate');
      expect(confirmedAfter.where((c) => c.endsWith(':commit')), isEmpty);
      expect(calls.where((c) => c.endsWith(':commit')),
          ['POST com.x/edits/e1:commit']);
      expect(calls.where((c) => c.startsWith('DELETE-EDIT')), isEmpty);
    });

    test('si un lote falla, no se confirma ninguno y se descarta la edición',
        () async {
      failUploadIn = {'en-US'};
      final r = await apply(ShotPlan([
        _slot(Store.google, 'es-ES', 'phoneScreenshots', ['g1', 'g2']),
        _slot(Store.google, 'en-US', 'phoneScreenshots', ['g1']),
      ]));
      expect(r.slots.map((s) => s.outcome),
          [ShotOutcome.failed, ShotOutcome.failed]);
      expect(r.slots.first.error?.status, 503);
      expect(confirmedAfter, isEmpty, reason: 'no se pide confirmar');
      expect(calls.where((c) => c.endsWith(':commit')), isEmpty);
      expect(calls.last, 'DELETE-EDIT e1');
    });

    test('si Google no guardó todas, no se confirma', () async {
      keepOnly = 1;
      final r = await apply(ShotPlan([
        _slot(Store.google, 'es-ES', 'phoneScreenshots', ['g1', 'g2']),
      ]));
      expect(r.slots.single.outcome, ShotOutcome.failed);
      expect(r.slots.single.error?.message, contains('todas las imágenes'));
      expect(confirmedAfter, isEmpty);
      expect(calls.where((c) => c.endsWith(':commit')), isEmpty);
      expect(calls.last, 'DELETE-EDIT e1');
    });

    test('sin confirmación se descarta la edición y no hay commit', () async {
      final r = await apply(
          ShotPlan([
            _slot(Store.google, 'es-ES', 'phoneScreenshots', ['g1']),
          ]),
          confirm: false);
      expect(r.slots.single.outcome, ShotOutcome.skipped);
      expect(r.slots.single.reason, 'googleReviewNotConfirmed');
      expect(calls.where((c) => c.endsWith(':commit')), isEmpty);
      expect(calls.last, 'DELETE-EDIT e1');
    });
  });

  group('avance', () {
    test('cuenta imágenes por lote y acaba en el 100 %', () async {
      final seen = <WriteProgress>[];
      final uploaded = <GoogleShot>[];
      final plan = ShotPlan([
        _slot(Store.apple, 'es-ES', _iphone, ['a', 'b']),
        _slot(Store.google, 'en-US', 'phoneScreenshots', ['a', 'b', 'c']),
      ]);
      expect(plan.changes.map(shotSlotUnits), [4, 4]);
      await applyScreenshots(_app, _shots(['a', 'b', 'c']), plan,
          requests: kShotRequests,
          apple: null,
          bytesOf: (i) async => Uint8List(i.fileSize),
          googleOps: GoogleShotOps(
            send: (w) async => w.url.endsWith('/edits')
                ? {
                    'id': 'e1',
                    'expiryTimeSeconds':
                        '${DateTime.now().millisecondsSinceEpoch ~/ 1000 + 600}',
                  }
                : {},
            list: (edit, loc, type) async => uploaded,
            upload: (edit, loc, type, bytes, mime) async {
              final s = GoogleShot(id: 'u${uploaded.length}');
              uploaded.add(s);
              return s;
            },
            deleteEdit: (_) async {},
          ),
          confirmGoogle: (_) async => true,
          onProgress: seen.add,
          wait: (_) async {});
      expect(seen.first.total, 8);
      expect(seen.last.done, 8);
      expect(seen.last.fraction, 1.0);
      final dones = [for (final p in seen) p.done];
      expect(dones, orderedEquals([...dones]..sort()),
          reason: 'nunca va hacia atrás');
      final batches = {for (final p in seen) (p.batch, p.store, p.locale)};
      expect(
          batches,
          containsAll([
            (1, Store.apple, 'es-ES'),
            (2, Store.google, 'en-US'),
          ]));
      expect(seen.where((p) => p.batches != null).every((p) => p.batches == 2),
          isTrue);
    });
  });

  group('tiempo restante', () {
    test('sin base todavía, no se estima', () {
      expect(estimateRemaining(const Duration(seconds: 1), 0.5), isNull);
      expect(estimateRemaining(const Duration(seconds: 30), 0.01), isNull);
    });

    test('proporcional a lo que se tardó', () {
      expect(estimateRemaining(const Duration(seconds: 30), 0.25),
          const Duration(seconds: 90));
      expect(estimateRemaining(const Duration(seconds: 30), 1), Duration.zero);
    });
  });
}
