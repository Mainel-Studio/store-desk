import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// T008 (CA-3, CA-5, CA-8, CA-9, CA-15, CA-16, CA-18): del borrador al plan
// ordenado, con omitidos con motivo y conflictos. Sin red.

const _app = LinkedApp(
    id: 'a1', name: 'App', appleAppId: '555', googlePackage: 'com.example.app');

DraftKey _a(ListingField f, [String locale = 'en-US']) =>
    DraftKey(store: Store.apple, platform: 'IOS', locale: locale, field: f);
DraftKey _g(ListingField f, [String locale = 'en-US']) =>
    DraftKey(store: Store.google, locale: locale, field: f);

AppleLocaleTexts _loc(Map<ListingField, String> v, {String? i, String? v2}) =>
    AppleLocaleTexts(values: v, infoLocId: i, versionLocId: v2);

AppleListingSnapshot _appleSnap({
  bool info = true,
  bool version = true,
  bool live = true,
  Map<String, AppleLocaleTexts>? locales,
}) =>
    AppleListingSnapshot(
      editableInfo: AppleInfoRef(
          id: 'info1', state: info ? 'PREPARE_FOR_SUBMISSION' : 'READY'),
      editableVersion: version
          ? const AppleVersionRef(
              id: 'ver1',
              platform: 'IOS',
              versionString: '1.1',
              state: 'PREPARE_FOR_SUBMISSION')
          : null,
      liveVersion: live
          ? const AppleVersionRef(
              id: 'ver0',
              platform: 'IOS',
              versionString: '1.0',
              state: 'READY_FOR_SALE')
          : null,
      platform: 'IOS',
      platforms: const ['IOS'],
      locales: locales ??
          {
            'en-US': _loc({
              ListingField.appleName: 'Old',
              ListingField.appleSubtitle: 'Sub',
              ListingField.appleDescription: 'Desc',
              ListingField.applePromotionalText: 'Promo',
            }, i: 'il-en', v2: 'vl-en'),
            'fr-FR': _loc({
              ListingField.appleName: 'Vieux',
              ListingField.appleDescription: 'Texte',
            }, i: 'il-fr', v2: 'vl-fr'),
          },
    );

GoogleListingSnapshot _googleSnap() => GoogleListingSnapshot(
      defaultLanguage: 'en-US',
      locales: {
        'en-US': {
          ListingField.googleTitle: 'T',
          ListingField.googleShortDescription: 'S',
          ListingField.googleFullDescription: 'F',
        },
        'de-DE': {
          ListingField.googleTitle: 'Titel',
          ListingField.googleShortDescription: 'Kurz',
          ListingField.googleFullDescription: 'Lang',
        },
      },
    );

ListingDraft _draft(Map<DraftKey, (String, String)> e,
        {Map<(Store, String), String?> nl = const {},
        PendingVersion? pending}) =>
    ListingDraft(
      edits: {
        for (final x in e.entries)
          x.key: DraftValue(base: x.value.$1, value: x.value.$2)
      },
      newLocales: nl,
      pendingVersion: pending,
    );

List<ListingStepKind> _kinds(ListingPlan p) =>
    [for (final s in p.steps) s.kind];

Map<String, dynamic> _attrs(ListingStep s) =>
    (s.request.body['data'] as Map)['attributes'] as Map<String, dynamic>;

void main() {
  group('App Store', () {
    test('un PATCH por localización con todos sus campos', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleSubtitle): ('Sub', 'Sub2'),
            _a(ListingField.appleDescription): ('Desc', 'Desc2'),
            _a(ListingField.applePromotionalText): ('Promo', 'Promo2'),
            _a(ListingField.appleName, 'fr-FR'): ('Vieux', 'Nouveau'),
          }));
      expect(_kinds(p), [
        ListingStepKind.patchInfoLoc,
        ListingStepKind.patchVersionLoc,
        ListingStepKind.patchInfoLoc,
      ]);
      expect(p.steps[0].request.url, endsWith('/appInfoLocalizations/il-en'));
      expect(_attrs(p.steps[0]), {'name': 'New', 'subtitle': 'Sub2'});
      expect(p.steps[1].request.url,
          endsWith('/appStoreVersionLocalizations/vl-en'));
      expect(_attrs(p.steps[1]),
          {'description': 'Desc2', 'promotionalText': 'Promo2'});
      expect(p.steps[2].request.url, endsWith('/appInfoLocalizations/il-fr'));
      expect(p.steps[1].changes.map((c) => (c.before, c.after)),
          [('Desc', 'Desc2'), ('Promo', 'Promo2')]);
      expect(p.skipped, isEmpty);
      expect(p.conflicts, isEmpty);
    });

    test('versión pendiente: crear versión primero y marcadores', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(version: false, info: false),
          draft: _draft({
            _a(ListingField.appleDescription): ('Desc', 'Desc2'),
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleDescription, 'it-IT'): ('', 'Testo'),
            _a(ListingField.appleName, 'it-IT'): ('', 'Nome'),
          },
              nl: {
                (Store.apple, 'it-IT'): null
              },
              pending:
                  const PendingVersion(platform: 'IOS', versionString: '2.0')));
      expect(_kinds(p), [
        ListingStepKind.createVersion,
        ListingStepKind.createInfoLoc,
        ListingStepKind.createVersionLoc,
        ListingStepKind.patchInfoLoc,
        ListingStepKind.patchVersionLoc,
      ]);
      expect(p.steps[0].request.url, endsWith('/appStoreVersions'));
      expect(p.steps[0].changes, isEmpty);
      final cv = p.steps[2].request.body['data'] as Map;
      expect(((cv['relationships'] as Map)['appStoreVersion'] as Map)['data'],
          {'type': 'appStoreVersions', 'id': kNewVersionId});
      expect(
          p.steps[4].request.url,
          endsWith(
              '/appStoreVersionLocalizations/${newVersionLocId('en-US')}'));
      expect(p.skipped, isEmpty);
    });

    test('idioma nuevo: alta en info y en versión (CA-16)', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleName, 'es-ES'): ('', 'Nombre'),
            _a(ListingField.appleDescription, 'es-ES'): ('', 'Texto'),
            _a(ListingField.appleKeywords, 'es-ES'): ('', 'a,b'),
          }, nl: {
            (Store.apple, 'es-ES'): null
          }));
      expect(_kinds(p),
          [ListingStepKind.createInfoLoc, ListingStepKind.createVersionLoc]);
      expect(_attrs(p.steps[0]), {'locale': 'es-ES', 'name': 'Nombre'});
      expect(_attrs(p.steps[1]),
          {'locale': 'es-ES', 'description': 'Texto', 'keywords': 'a,b'});
      final rel =
          (p.steps[1].request.body['data'] as Map)['relationships'] as Map;
      expect((rel['appStoreVersion'] as Map)['data'],
          {'type': 'appStoreVersions', 'id': 'ver1'});
    });

    test('idioma nuevo sin campo obligatorio: omitido con motivo (CA-8)', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleName, 'es-ES'): ('', 'Nombre'),
          }, nl: {
            (Store.apple, 'es-ES'): null
          }));
      expect(p.steps, isEmpty);
      final reasons = {for (final s in p.skipped) s.key: s.reason};
      expect(reasons[_a(ListingField.appleDescription, 'es-ES')],
          contains('missingRequired'));
      expect(reasons[_a(ListingField.appleName, 'es-ES')], isNotNull);
    });

    test('texto sobre el límite: omitido con el límite, el resto sigue (CA-3)',
        () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'x' * 31),
            _a(ListingField.appleSubtitle): ('Sub', 'ok'),
          }));
      expect(_kinds(p), [ListingStepKind.patchInfoLoc]);
      expect(_attrs(p.steps.single), {'subtitle': 'ok'});
      expect(p.skipped.single.key, _a(ListingField.appleName));
      expect(p.skipped.single.reason, contains('overLimit'));
      expect(p.skipped.single.reason, contains('31/30'));
    });

    test('sin info ni versión editables: omitidos, texto promocional pasa', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(info: false, version: false),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleDescription): ('Desc', 'D2'),
            _a(ListingField.applePromotionalText): ('Promo', 'P2'),
          }));
      expect(_kinds(p), [ListingStepKind.patchVersionLoc]);
      expect(_attrs(p.steps.single), {'promotionalText': 'P2'});
      expect(p.skipped.map((s) => s.key).toSet(), {
        _a(ListingField.appleName),
        _a(ListingField.appleDescription),
      });
      expect(p.skipped.every((s) => s.reason.startsWith('locked')), isTrue);
    });
  });

  group('Google Play', () {
    test('sobre: insertEdit, PUT, PATCH, validate, commit con {edición}', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          google: _googleSnap(),
          draft: _draft({
            _g(ListingField.googleTitle, 'de-DE'): ('Titel', 'T2'),
            _g(ListingField.googleShortDescription, 'de-DE'): ('Kurz', 'K2'),
            _g(ListingField.googleTitle, 'fr-FR'): ('', 'Titre'),
            _g(ListingField.googleShortDescription, 'fr-FR'): ('', 'Court'),
            _g(ListingField.googleFullDescription, 'fr-FR'): ('', 'Long'),
          }, nl: {
            (Store.google, 'fr-FR'): null
          }));
      expect(_kinds(p), [
        ListingStepKind.insertEdit,
        ListingStepKind.putListing,
        ListingStepKind.patchListing,
        ListingStepKind.validate,
        ListingStepKind.commit,
      ]);
      expect(p.steps[1].request.method, 'PUT');
      expect(p.steps[1].request.url, contains(kGoogleEditId));
      expect(p.steps[2].request.body,
          {'title': 'T2', 'shortDescription': 'K2', 'language': 'de-DE'});
      expect(p.steps[4].request.url, contains('ERROR_IF_IN_REVIEW'));
    });

    test('sin cambios de Google no hay sobre', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          google: _googleSnap(),
          draft: _draft({_a(ListingField.appleName): ('Old', 'New')}));
      expect(p.steps.where((s) => s.store == Store.google), isEmpty);
    });

    test('idioma nuevo incompleto o sobre el límite: omitido, sin sobre', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          google: _googleSnap(),
          draft: _draft({
            _g(ListingField.googleTitle, 'fr-FR'): ('', 'Titre'),
            _g(ListingField.googleShortDescription, 'fr-FR'): ('', 'c' * 81),
            _g(ListingField.googleFullDescription, 'fr-FR'): ('', 'Long'),
          }, nl: {
            (Store.google, 'fr-FR'): null
          }));
      expect(p.steps, isEmpty);
      expect(
          p.skipped.any((s) =>
              s.key == _g(ListingField.googleShortDescription, 'fr-FR') &&
              s.reason.contains('overLimit')),
          isTrue);
    });
  });

  test('determinista: mismo borrador y lectura, mismo plan (CA-5)', () {
    ListingPlan run() => planListingChanges(
        requests: kListingRequests,
        _app,
        apple: _appleSnap(),
        google: _googleSnap(),
        draft: _draft({
          _g(ListingField.googleTitle, 'de-DE'): ('Titel', 'T2'),
          _a(ListingField.appleName, 'fr-FR'): ('Vieux', 'N'),
          _a(ListingField.appleSubtitle): ('Sub', 'S2'),
          _a(ListingField.appleName): ('Old', 'x' * 40),
        }));
    expect(run(), run());
    expect(run().toText(), run().toText());
  });

  group('reconcile (CA-9)', () {
    ListingPlan plan() => planListingChanges(
        requests: kListingRequests,
        _app,
        apple: _appleSnap(),
        google: _googleSnap(),
        draft: _draft({
          _a(ListingField.appleName): ('Old', 'New'),
          _a(ListingField.appleSubtitle): ('Sub', 'Sub2'),
          _a(ListingField.appleDescription): ('Desc', 'D2'),
          _g(ListingField.googleTitle, 'de-DE'): ('Titel', 'T2'),
        }));

    test('sin cambios en la tienda: el plan queda igual', () {
      expect(reconcile(plan(), apple: _appleSnap(), google: _googleSnap()),
          plan());
    });

    test('un campo cambiado en la tienda sale a conflictos y del paso', () {
      final fresh = _appleSnap(locales: {
        'en-US': _loc({
          ListingField.appleName: 'Console',
          ListingField.appleSubtitle: 'Sub',
          ListingField.appleDescription: 'Desc',
        }, i: 'il-en', v2: 'vl-en'),
      });
      final r = reconcile(plan(), apple: fresh, google: _googleSnap());
      expect(r.conflicts, [
        ListingConflict(
            key: _a(ListingField.appleName),
            base: 'Old',
            current: 'Console',
            mine: 'New'),
      ]);
      final info =
          r.steps.firstWhere((s) => s.kind == ListingStepKind.patchInfoLoc);
      expect(_attrs(info), {'subtitle': 'Sub2'});
      expect(info.changes.single.key, _a(ListingField.appleSubtitle));
    });

    test('paso sin cambios restantes se elimina', () {
      final fresh = _appleSnap(locales: {
        'en-US': _loc({
          ListingField.appleName: 'Old',
          ListingField.appleSubtitle: 'Sub',
          ListingField.appleDescription: 'Changed',
        }, i: 'il-en', v2: 'vl-en'),
      });
      final r = reconcile(plan(), apple: fresh, google: _googleSnap());
      expect(r.steps.map((s) => s.kind),
          isNot(contains(ListingStepKind.patchVersionLoc)));
      expect(r.conflicts.single.key, _a(ListingField.appleDescription));
    });

    test('Google: sin contenido, se cae el sobre entero', () {
      final fresh = GoogleListingSnapshot(locales: {
        'de-DE': {ListingField.googleTitle: 'Otro'},
      });
      final r = reconcile(plan(), apple: _appleSnap(), google: fresh);
      expect(r.steps.where((s) => s.store == Store.google), isEmpty);
      expect(r.conflicts.single.key, _g(ListingField.googleTitle, 'de-DE'));
      expect(r.conflicts.single.current, 'Otro');
    });

    test('idioma nuevo que ya existe en la tienda es conflicto', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleName, 'es-ES'): ('', 'Nombre'),
            _a(ListingField.appleDescription, 'es-ES'): ('', 'Texto'),
          }, nl: {
            (Store.apple, 'es-ES'): null
          }));
      final fresh = _appleSnap(locales: {
        'es-ES': _loc({ListingField.appleName: 'Ya'}, i: 'x', v2: 'y'),
      });
      final r = reconcile(p, apple: fresh);
      expect(r.steps, isEmpty);
      expect(r.conflicts.map((c) => c.key), [
        _a(ListingField.appleName, 'es-ES'),
        _a(ListingField.appleDescription, 'es-ES'),
      ]);
      expect(r.conflicts.first.current, 'Ya');
    });

    test('crear versión sobrevive aunque no tenga cambios', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(version: false),
          draft: _draft({
            _a(ListingField.appleDescription): ('Desc', 'D2'),
          },
              pending:
                  const PendingVersion(platform: 'IOS', versionString: '2.0')));
      final r = reconcile(p, apple: _appleSnap(version: false));
      expect(r, p);
    });
  });

  group('revisión ronda 1', () {
    // Lectura como la deja AscClient.readListing: sin editableInfo, el id de
    // info viene de la app en vivo y los atributos nulos no aparecen.
    AppleListingSnapshot realisticSnap() => AppleListingSnapshot(
          liveInfo: const AppleInfoRef(id: 'liveinfo', state: 'READY_FOR_SALE'),
          liveVersion: const AppleVersionRef(
              id: 'ver0',
              platform: 'IOS',
              versionString: '1.0',
              state: 'READY_FOR_SALE'),
          platform: 'IOS',
          platforms: const ['IOS'],
          locales: {
            'en-US': _loc({
              ListingField.appleName: 'Old',
              ListingField.appleDescription: 'Desc',
            }, i: 'il-live', v2: 'vl-live'),
          },
        );

    test('C1 Apple: base vacío contra campo ausente no es conflicto', () {
      final snap = _appleSnap(locales: {
        'en-US': _loc({
          ListingField.appleName: 'Old',
          ListingField.appleDescription: 'Desc',
        }, i: 'il-en', v2: 'vl-en'),
      });
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: snap,
          draft: _draft({
            _a(ListingField.appleSubtitle): ('', 'Sub nuevo'),
            _a(ListingField.appleWhatsNew): ('', 'Novedades'),
          }));
      expect(_kinds(p),
          [ListingStepKind.patchInfoLoc, ListingStepKind.patchVersionLoc]);
      final r = reconcile(p, apple: snap);
      expect(r.conflicts, isEmpty);
      expect(r, p);
    });

    test('C1 Google: base vacío contra campo ausente no es conflicto', () {
      final snap = GoogleListingSnapshot(locales: {
        'de-DE': {
          ListingField.googleTitle: 'Titel',
          ListingField.googleFullDescription: 'Lang',
        },
      });
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          google: snap,
          draft: _draft({
            _g(ListingField.googleShortDescription, 'de-DE'): ('', 'Kurz'),
          }));
      final r = reconcile(p, google: snap);
      expect(r.conflicts, isEmpty);
      expect(r, p);
      expect(_kinds(r), contains(ListingStepKind.patchListing));
    });

    test(
        'C1: un valor real en la tienda contra base vacío sigue siendo '
        'conflicto', () {
      final snap = GoogleListingSnapshot(locales: {
        'de-DE': {ListingField.googleShortDescription: 'Otro'},
      });
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          google: GoogleListingSnapshot(locales: {'de-DE': {}}),
          draft: _draft({
            _g(ListingField.googleShortDescription, 'de-DE'): ('', 'Kurz'),
          }));
      final r = reconcile(p, google: snap);
      expect(r.conflicts.single.current, 'Otro');
      expect(r.steps, isEmpty);
    });

    test('C2: versión pendiente sin info editable no apunta a la info en vivo',
        () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: realisticSnap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleName, 'it-IT'): ('', 'Nome'),
            _a(ListingField.appleDescription, 'it-IT'): ('', 'Testo'),
          },
              nl: {
                (Store.apple, 'it-IT'): null
              },
              pending:
                  const PendingVersion(platform: 'IOS', versionString: '2.0')));
      expect(_kinds(p), [
        ListingStepKind.createVersion,
        ListingStepKind.createInfoLoc,
        ListingStepKind.createVersionLoc,
        ListingStepKind.patchInfoLoc,
      ]);
      final ci = p.steps[1].request.body['data'] as Map;
      expect(((ci['relationships'] as Map)['appInfo'] as Map)['data'],
          {'type': 'appInfos', 'id': kNewInfoId});
      final cv = p.steps[2].request.body['data'] as Map;
      expect(((cv['relationships'] as Map)['appStoreVersion'] as Map)['data'],
          {'type': 'appStoreVersions', 'id': kNewVersionId});
      expect(p.steps[3].request.url,
          endsWith('/appInfoLocalizations/${newInfoLocId('en-US')}'));
      final text = p.toText();
      expect(text, isNot(contains('liveinfo')));
      expect(text, isNot(contains('il-live')));
    });

    test('C2: con info editable se mantienen sus ids reales', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleName, 'it-IT'): ('', 'Nome'),
            _a(ListingField.appleDescription, 'it-IT'): ('', 'Testo'),
          },
              nl: {
                (Store.apple, 'it-IT'): null
              },
              pending:
                  const PendingVersion(platform: 'IOS', versionString: '2.0')));
      final ci = p.steps[1].request.body['data'] as Map;
      expect(((ci['relationships'] as Map)['appInfo'] as Map)['data'],
          {'type': 'appInfos', 'id': 'info1'});
      expect(p.steps[3].request.url, endsWith('/appInfoLocalizations/il-en'));
    });

    test('C3: Google con lectura fresca nula: todo a conflictos, sin pasos',
        () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          google: _googleSnap(),
          draft: _draft({
            _g(ListingField.googleTitle, 'de-DE'): ('Titel', 'T2'),
            _g(ListingField.googleShortDescription, 'de-DE'): ('Kurz', 'K2'),
          }));
      final r = reconcile(p, google: null);
      expect(r.steps, isEmpty);
      expect(r.conflicts.map((c) => c.key), [
        _g(ListingField.googleTitle, 'de-DE'),
        _g(ListingField.googleShortDescription, 'de-DE'),
      ]);
      expect(r.conflicts.every((c) => c.current == null), isTrue);
      expect(r.conflicts.first.base, 'Titel');
      expect(r.conflicts.first.mine, 'T2');
    });

    test('C3: Apple con lectura fresca nula: se cae también crear versión', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(version: false),
          draft: _draft({
            _a(ListingField.appleDescription): ('Desc', 'D2'),
          },
              pending:
                  const PendingVersion(platform: 'IOS', versionString: '2.0')));
      expect(_kinds(p), contains(ListingStepKind.createVersion));
      final r = reconcile(p, apple: null);
      expect(r.steps, isEmpty);
      expect(r.conflicts.single.key, _a(ListingField.appleDescription));
    });

    test('C3: la lectura nula de una tienda no toca los pasos de la otra', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          google: _googleSnap(),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _g(ListingField.googleTitle, 'de-DE'): ('Titel', 'T2'),
          }));
      final r = reconcile(p, apple: _appleSnap(), google: null);
      expect(r.steps.where((s) => s.store == Store.google), isEmpty);
      expect(r.steps.where((s) => s.store == Store.apple), isNotEmpty);
      expect(r.conflicts.single.key, _g(ListingField.googleTitle, 'de-DE'));
    });

    test('C4: idioma con info pero sin id de versión: alta de la versión', () {
      final snap = _appleSnap(locales: {
        'en-US': _loc({ListingField.appleName: 'Old'}, i: 'il-en'),
      });
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: snap,
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
            _a(ListingField.appleDescription): ('', 'Desc'),
          }));
      expect(_kinds(p),
          [ListingStepKind.createVersionLoc, ListingStepKind.patchInfoLoc]);
      expect(_attrs(p.steps[0]), {'locale': 'en-US', 'description': 'Desc'});
      final rel =
          (p.steps[0].request.body['data'] as Map)['relationships'] as Map;
      expect((rel['appStoreVersion'] as Map)['data'],
          {'type': 'appStoreVersions', 'id': 'ver1'});
      expect(p.skipped, isEmpty);
    });

    test('C4: idioma con versión pero sin id de info: alta de la info', () {
      final snap = _appleSnap(locales: {
        'en-US': _loc({ListingField.appleDescription: 'Desc'}, v2: 'vl-en'),
      });
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: snap,
          draft: _draft({
            _a(ListingField.appleName): ('', 'New'),
            _a(ListingField.appleDescription): ('Desc', 'D2'),
          }));
      expect(_kinds(p),
          [ListingStepKind.createInfoLoc, ListingStepKind.patchVersionLoc]);
      expect(_attrs(p.steps[0]), {'locale': 'en-US', 'name': 'New'});
      final rel =
          (p.steps[0].request.body['data'] as Map)['relationships'] as Map;
      expect(
          (rel['appInfo'] as Map)['data'], {'type': 'appInfos', 'id': 'info1'});
      expect(p.skipped, isEmpty);
    });

    // --- Revisor de pruebas

    test('TE-1 Google: conflicto parcial quita solo el campo en conflicto', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          google: _googleSnap(),
          draft: _draft({
            _g(ListingField.googleTitle, 'de-DE'): ('Titel', 'T2'),
            _g(ListingField.googleShortDescription, 'de-DE'): ('Kurz', 'K2'),
          }));
      final fresh = GoogleListingSnapshot(locales: {
        'de-DE': {
          ListingField.googleTitle: 'Otro',
          ListingField.googleShortDescription: 'Kurz',
          ListingField.googleFullDescription: 'Lang',
        },
      });
      final r = reconcile(p, google: fresh);
      final patch =
          r.steps.firstWhere((s) => s.kind == ListingStepKind.patchListing);
      expect(patch.request.body.containsKey('title'), isFalse);
      expect(patch.request.body['shortDescription'], 'K2');
      expect(r.conflicts.map((c) => c.key),
          [_g(ListingField.googleTitle, 'de-DE')]);
    });

    test('TE-2 Google: idioma nuevo que ya existe es conflicto y sin PUT', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          google: _googleSnap(),
          draft: _draft({
            _g(ListingField.googleTitle, 'fr-FR'): ('', 'Titre'),
            _g(ListingField.googleShortDescription, 'fr-FR'): ('', 'Court'),
            _g(ListingField.googleFullDescription, 'fr-FR'): ('', 'Long'),
          }, nl: {
            (Store.google, 'fr-FR'): null
          }));
      final fresh = GoogleListingSnapshot(locales: {
        'fr-FR': {ListingField.googleTitle: 'Ya'},
      });
      final r = reconcile(p, google: fresh);
      expect(
          r.steps.where((s) => s.kind == ListingStepKind.putListing), isEmpty);
      expect(r.steps, isEmpty);
      expect(r.conflicts, hasLength(3));
    });

    test('TE-3 determinismo: el orden de inserción del borrador no cuenta', () {
      final cells = <(DraftKey, (String, String))>[
        (_a(ListingField.appleName, 'fr-FR'), ('Vieux', 'N')),
        (_a(ListingField.appleSubtitle), ('Sub', 'S2')),
        (_a(ListingField.appleName), ('Old', 'New')),
      ];
      ListingPlan run(List<int> order) => planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({for (final i in order) cells[i].$1: cells[i].$2}));
      final a = run([0, 1, 2]);
      final b = run([2, 1, 0]);
      final c = run([1, 2, 0]);
      expect(a.toText(), b.toText());
      expect(a.toText(), c.toText());
      expect(_kinds(a), _kinds(b));
      expect(a, b);
    });

    test(
        'TE-4 idioma nuevo: la alta de info apunta a la editable, no a la '
        'en vivo', () {
      final snap = AppleListingSnapshot(
        editableInfo:
            const AppleInfoRef(id: 'info1', state: 'PREPARE_FOR_SUBMISSION'),
        liveInfo: const AppleInfoRef(id: 'liveinfo', state: 'READY_FOR_SALE'),
        editableVersion: const AppleVersionRef(
            id: 'ver1',
            platform: 'IOS',
            versionString: '1.1',
            state: 'PREPARE_FOR_SUBMISSION'),
        platform: 'IOS',
        platforms: const ['IOS'],
        locales: {'en-US': _loc({}, i: 'il', v2: 'vl')},
      );
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: snap,
          draft: _draft({
            _a(ListingField.appleName, 'es-ES'): ('', 'Nombre'),
            _a(ListingField.appleDescription, 'es-ES'): ('', 'Texto'),
          }, nl: {
            (Store.apple, 'es-ES'): null
          }));
      final ci = p.steps.first.request.body['data'] as Map;
      expect(((ci['relationships'] as Map)['appInfo'] as Map)['data']['id'],
          'info1');
      expect(p.toText(), isNot(contains('liveinfo')));
    });

    test('TE-5 reconcile: idioma nuevo con info ya creada y versión no', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleName, 'es-ES'): ('', 'Nombre'),
            _a(ListingField.appleDescription, 'es-ES'): ('', 'Texto'),
          }, nl: {
            (Store.apple, 'es-ES'): null
          }));
      final fresh = _appleSnap(locales: {
        'es-ES': _loc({ListingField.appleName: 'Ya'}, i: 'x'),
      });
      final r = reconcile(p, apple: fresh);
      expect(
          r.conflicts.map((c) => c.key), [_a(ListingField.appleName, 'es-ES')]);
      expect(_kinds(r), [ListingStepKind.createVersionLoc]);
      expect(r.steps.single.changes.single.key,
          _a(ListingField.appleDescription, 'es-ES'));
    });

    test('TE-6 un aviso no omite la celda (CA-4)', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleKeywords): ('', 'a, b'),
          }));
      expect(_kinds(p), [ListingStepKind.patchVersionLoc]);
      expect(_attrs(p.steps.single), {'keywords': 'a, b'});
      expect(p.skipped, isEmpty);
    });

    test('TE-7 plataforma distinta a la de la lectura: platformMismatch', () {
      const mac = DraftKey(
          store: Store.apple,
          platform: 'MAC_OS',
          locale: 'en-US',
          field: ListingField.appleDescription);
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({mac: ('Desc', 'D2')}));
      expect(p.steps, isEmpty);
      expect(p.skipped.single.key, mac);
      expect(p.skipped.single.reason, startsWith('platformMismatch'));
    });

    test('TE-8 reconcile dos veces conserva el conflicto de la primera', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          google: _googleSnap(),
          draft: _draft({
            _g(ListingField.googleTitle, 'de-DE'): ('Titel', 'T2'),
            _g(ListingField.googleShortDescription, 'de-DE'): ('Kurz', 'K2'),
          }));
      final fresh = GoogleListingSnapshot(locales: {
        'de-DE': {
          ListingField.googleTitle: 'Otro',
          ListingField.googleShortDescription: 'Kurz',
        },
      });
      final once = reconcile(p, google: fresh);
      final twice = reconcile(once, google: fresh);
      expect(twice.conflicts, once.conflicts);
      expect(twice.conflicts, hasLength(1));
      expect(twice.steps, once.steps);
    });

    test('TE-9 el validate usa el marcador de la edición', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          google: _googleSnap(),
          draft: _draft({
            _g(ListingField.googleTitle, 'de-DE'): ('Titel', 'T2'),
          }));
      final v = p.steps.firstWhere((s) => s.kind == ListingStepKind.validate);
      expect(v.request.url, contains(kGoogleEditId));
    });

    test('TE-10 CA-8: el motivo nombra el campo obligatorio que falta', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleName, 'es-ES'): ('', 'Nombre'),
          }, nl: {
            (Store.apple, 'es-ES'): null
          }));
      final name = p.skipped
          .firstWhere((s) => s.key == _a(ListingField.appleName, 'es-ES'));
      expect(name.reason, contains('newLocaleIncomplete'));
      expect(name.reason, contains('appleDescription'));
    });
  });

  group('revisión ronda 2', () {
    AppleListingSnapshot liveOnly(AppleLocaleTexts en) => AppleListingSnapshot(
          liveInfo: const AppleInfoRef(id: 'liveinfo', state: 'READY_FOR_SALE'),
          liveVersion: const AppleVersionRef(
              id: 'ver0',
              platform: 'IOS',
              versionString: '1.0',
              state: 'READY_FOR_SALE'),
          platform: 'IOS',
          platforms: const ['IOS'],
          locales: {'en-US': en},
        );
    const pending = PendingVersion(platform: 'IOS', versionString: '2.0');

    test('R2-C-1: PATCH sobre un idioma que ya no existe es conflicto', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleSubtitle, 'fr-FR'): ('', 'Sous'),
            _a(ListingField.appleKeywords, 'fr-FR'): ('', 'a,b'),
          }));
      expect(_kinds(p),
          [ListingStepKind.patchInfoLoc, ListingStepKind.patchVersionLoc]);
      final fresh = _appleSnap(locales: {
        'en-US': _loc({
          ListingField.appleName: 'Old',
          ListingField.appleDescription: 'Desc',
        }, i: 'il-en', v2: 'vl-en'),
      });
      final r = reconcile(p, apple: fresh);
      expect(r.steps, isEmpty);
      expect(r.conflicts.map((c) => c.key).toSet(), {
        _a(ListingField.appleSubtitle, 'fr-FR'),
        _a(ListingField.appleKeywords, 'fr-FR'),
      });
    });

    test('R2-C-1: PATCH cuyo lado ya no tiene localización es conflicto', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleKeywords, 'fr-FR'): ('', 'a,b'),
          }));
      final fresh = _appleSnap(locales: {
        'fr-FR': _loc({
          ListingField.appleName: 'Vieux',
        }, i: 'il-fr'),
      });
      final r = reconcile(p, apple: fresh);
      expect(r.steps, isEmpty);
      expect(r.conflicts.single.key, _a(ListingField.appleKeywords, 'fr-FR'));
    });

    test('R2-C-2: info no editable + versión pendiente usa {info nueva}', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(info: false),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'New'),
          }, pending: pending));
      final patch =
          p.steps.singleWhere((s) => s.kind == ListingStepKind.patchInfoLoc);
      expect(patch.request.url,
          endsWith('/appInfoLocalizations/${newInfoLocId('en-US')}'));
      expect(p.toText(), isNot(contains('il-en')));
    });

    test('R2-C-Q2: alta de la info que falta exige el nombre', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(locales: {
            'fr-FR':
                _loc({ListingField.appleDescription: 'Texte'}, v2: 'vl-fr'),
          }),
          draft: _draft({
            _a(ListingField.appleSubtitle, 'fr-FR'): ('', 'Sous'),
          }));
      expect(p.steps, isEmpty);
      final skip = p.skipped.single;
      expect(skip.key, _a(ListingField.appleSubtitle, 'fr-FR'));
      expect(skip.reason, contains('appleName'));
    });

    test('R2-C-Q2: alta de la versión que falta exige la descripción', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(locales: {
            'fr-FR': _loc({ListingField.appleName: 'Vieux'}, i: 'il-fr'),
          }),
          draft: _draft({
            _a(ListingField.appleKeywords, 'fr-FR'): ('', 'a,b'),
          }));
      expect(p.steps, isEmpty);
      expect(p.skipped.single.reason, contains('appleDescription'));
    });

    test('R2-C-Q3: sin lectura fresca tampoco pasa un createVersion solo', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(version: false),
          draft: _draft({
            _a(ListingField.appleName): ('Old', 'x' * 31),
          }, pending: pending));
      expect(_kinds(p), [ListingStepKind.createVersion]);
      expect(reconcile(p).steps, isEmpty);
      expect(
          reconcile(p, apple: _appleSnap(version: false)).steps, hasLength(1));
    });

    test('TE-R2-1: info que falta con versión pendiente va a {info nueva}', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: liveOnly(
              _loc({ListingField.appleDescription: 'Desc'}, v2: 'vl-live')),
          draft: _draft({
            _a(ListingField.appleName): ('', 'New'),
          }, pending: pending));
      expect(_kinds(p),
          [ListingStepKind.createVersion, ListingStepKind.createInfoLoc]);
      final data = p.steps[1].request.body['data'] as Map;
      expect(((data['relationships'] as Map)['appInfo'] as Map)['data'],
          {'type': 'appInfos', 'id': kNewInfoId});
      expect(p.toText(), isNot(contains('liveinfo')));
    });

    test(
        'TE-R2-2: versión que falta con versión pendiente va a {versión nueva}',
        () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: liveOnly(_loc({ListingField.appleName: 'Old'}, i: 'il-live')),
          draft: _draft({
            _a(ListingField.appleDescription): ('', 'D'),
          }, pending: pending));
      expect(_kinds(p),
          [ListingStepKind.createVersion, ListingStepKind.createVersionLoc]);
      final data = p.steps[1].request.body['data'] as Map;
      expect(((data['relationships'] as Map)['appStoreVersion'] as Map)['data'],
          {'type': 'appStoreVersions', 'id': kNewVersionId});
      expect(p.toText(), isNot(contains('ver0')));
    });
  });

  group('revisión ronda 3', () {
    test('TE-R3-1: un nombre en blanco no crea la info que falta', () {
      for (final name in [('', '   '), ('Vieux', '')]) {
        final p = planListingChanges(
            requests: kListingRequests,
            _app,
            apple: _appleSnap(locales: {
              'fr-FR':
                  _loc({ListingField.appleDescription: 'Texte'}, v2: 'vl-fr'),
            }),
            draft: _draft({
              _a(ListingField.appleName, 'fr-FR'): name,
              _a(ListingField.appleSubtitle, 'fr-FR'): ('', 'Sous'),
            }));
        expect(p.steps.where((s) => s.kind == ListingStepKind.createInfoLoc),
            isEmpty,
            reason: '$name');
      }
    });

    test('TE-R3-2: PATCH de info sin localización de info es conflicto', () {
      final p = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(),
          draft: _draft({
            _a(ListingField.appleSubtitle, 'fr-FR'): ('', 'Sous'),
          }));
      expect(_kinds(p), [ListingStepKind.patchInfoLoc]);
      final r = reconcile(p,
          apple: _appleSnap(locales: {
            'fr-FR':
                _loc({ListingField.appleDescription: 'Texte'}, v2: 'vl-fr'),
          }));
      expect(r.steps, isEmpty);
      expect(r.conflicts.single.key, _a(ListingField.appleSubtitle, 'fr-FR'));
    });

    test('TE-R3-3: cada lado usa su propia editabilidad', () {
      final info = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(version: false, locales: {
            'fr-FR':
                _loc({ListingField.appleDescription: 'Texte'}, v2: 'vl-fr'),
          }),
          draft: _draft({
            _a(ListingField.appleName, 'fr-FR'): ('', 'N'),
          }));
      expect(_kinds(info), [ListingStepKind.createInfoLoc]);
      final version = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _appleSnap(info: false, locales: {
            'fr-FR': _loc({ListingField.appleName: 'Vieux'}, i: 'il-fr'),
          }),
          draft: _draft({
            _a(ListingField.appleDescription, 'fr-FR'): ('', 'D'),
          }));
      expect(_kinds(version), [ListingStepKind.createVersionLoc]);
    });
  });
}
