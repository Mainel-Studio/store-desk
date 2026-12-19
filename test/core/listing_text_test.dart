import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

DraftKey ak(ListingField f, {String locale = 'en-US'}) =>
    DraftKey(store: Store.apple, platform: 'IOS', locale: locale, field: f);
DraftKey gk(ListingField f, {String locale = 'en-US'}) =>
    DraftKey(store: Store.google, locale: locale, field: f);

AppleListingSnapshot appleSnap({
  String? infoState,
  String? versionState,
  bool live = false,
  Map<ListingField, String> values = const {},
}) =>
    AppleListingSnapshot(
      editableInfo:
          infoState == null ? null : AppleInfoRef(id: 'i1', state: infoState),
      editableVersion: versionState == null
          ? null
          : AppleVersionRef(
              id: 'v1',
              platform: 'IOS',
              versionString: '1.0',
              state: versionState),
      liveVersion: live
          ? const AppleVersionRef(
              id: 'v0',
              platform: 'IOS',
              versionString: '0.9',
              state: 'READY_FOR_SALE')
          : null,
      platforms: const ['IOS'],
      platform: 'IOS',
      locales: {'en-US': AppleLocaleTexts(values: values)},
    );

List<ListingIssueKind> kinds(Map<DraftKey, List<ListingIssue>> m, DraftKey k) =>
    [for (final i in m[k] ?? const <ListingIssue>[]) i.kind];

void main() {
  group('campos', () {
    test('límites, ámbito y clave de API', () {
      final limits = {for (final f in ListingField.values) f: f.limit};
      expect(limits, {
        ListingField.appleName: 30,
        ListingField.appleSubtitle: 30,
        ListingField.appleDescription: 4000,
        ListingField.appleKeywords: 100,
        ListingField.applePromotionalText: 170,
        ListingField.appleWhatsNew: 4000,
        ListingField.applePrivacyPolicyUrl: 255,
        ListingField.appleSupportUrl: 255,
        ListingField.googleTitle: 30,
        ListingField.googleShortDescription: 80,
        ListingField.googleFullDescription: 4000,
        ListingField.microsoftDescription: 10000,
        ListingField.microsoftShortDescription: 1000,
        ListingField.microsoftFeatures: 4019,
        ListingField.microsoftKeywords: 286,
        ListingField.microsoftReleaseNotes: 1500,
      });
      expect(ListingField.appleName.scope, ListingScope.appInfo);
      expect(ListingField.appleKeywords.scope, ListingScope.version);
      expect(ListingField.applePromotionalText.scope, ListingScope.always);
      expect(ListingField.googleTitle.scope, ListingScope.google);
      expect(ListingField.applePromotionalText.apiKey, 'promotionalText');
      expect(ListingField.googleShortDescription.apiKey, 'shortDescription');
      expect(ListingField.googleTitle.store, Store.google);
      expect(ListingField.applePrivacyPolicyUrl.scope, ListingScope.appInfo);
      expect(ListingField.applePrivacyPolicyUrl.apiKey, 'privacyPolicyUrl');
      expect(ListingField.appleSupportUrl.scope, ListingScope.version);
      expect(ListingField.appleSupportUrl.apiKey, 'supportUrl');
      expect(ListingField.forStore(Store.apple).length, 8);
      expect(ListingField.forStore(Store.google).length, 3);
      expect(ListingField.forStore(Store.microsoft).length, 5);
      expect(ListingField.microsoftFeatures.isLineList, isTrue);
      expect(ListingField.microsoftDescription.isLineList, isFalse);
    });

    test('listingLength cuenta runas, no unidades UTF-16', () {
      expect(listingLength('héé'), 3);
      expect(listingLength('😀😀'), 2);
      expect('😀😀'.length, 4);
    });

    test('estados editables', () {
      expect(isEditableState('PREPARE_FOR_SUBMISSION'), isTrue);
      expect(isEditableState('REJECTED'), isTrue);
      expect(isEditableState('READY_FOR_SALE'), isFalse);
      expect(isEditableState(null), isFalse);
    });
  });

  group('validación de límites (CA-3)', () {
    test('30 emojis caben en el nombre; 31 no', () {
      final k = ak(ListingField.appleName);
      final ok = ListingDraft().withEdit(k, '', '😀' * 30);
      expect(validateListing(draft: ok), isEmpty);
      final bad = ListingDraft().withEdit(k, '', '😀' * 31);
      final r = validateListing(draft: bad);
      expect(kinds(r, k), [ListingIssueKind.overLimit]);
      expect(ListingIssueKind.overLimit.blocking, isTrue);
    });

    test('multibyte exacto en el límite pasa en cada campo', () {
      // Las listas de Microsoft tienen además límite por línea (sus tests
      // están en test/microsoft/microsoft_listing_test.dart).
      for (final f in ListingField.values.where((f) => !f.isLineList)) {
        final k = f.store == Store.apple ? ak(f) : gk(f);
        final at = ListingDraft().withEdit(k, '', 'ñ' * f.limit);
        expect(validateListing(draft: at), isEmpty, reason: f.name);
        final over = ListingDraft().withEdit(k, '', 'ñ' * (f.limit + 1));
        expect(kinds(validateListing(draft: over), k),
            [ListingIssueKind.overLimit],
            reason: f.name);
      }
    });
  });

  group('avisos de keywords (CA-4)', () {
    final kw = ak(ListingField.appleKeywords);
    List<ListingIssue> issues(String v, {AppleListingSnapshot? snap}) =>
        validateListing(
          apple: snap,
          draft: ListingDraft().withEdit(kw, '', v),
        )[kw] ??
        [];

    test('duplicada, sin distinguir mayúsculas', () {
      final r = issues('foto,Editor,editor');
      expect(
          r, [const ListingIssue(ListingIssueKind.duplicateKeyword, 'editor')]);
      expect(r.single.kind.blocking, isFalse);
    });

    test('palabra repetida entre términos distintos', () {
      final r = issues('photo editor,photo filter');
      expect(
          r, [const ListingIssue(ListingIssueKind.duplicateKeyword, 'photo')]);
    });

    test('palabra del nombre o subtítulo del mismo idioma', () {
      final snap = appleSnap(values: {
        ListingField.appleName: 'Super Notas',
        ListingField.appleSubtitle: 'Diario rápido',
      });
      final r = issues('notas,diario,otra', snap: snap);
      expect(r.map((i) => i.detail), ['notas', 'diario']);
      expect(r.every((i) => i.kind == ListingIssueKind.keywordInNameOrSubtitle),
          isTrue);
      expect(r.first.kind.blocking, isFalse);
    });

    test('usa el nombre del borrador antes que el de la tienda', () {
      final snap = appleSnap(values: {ListingField.appleName: 'Viejo'});
      final draft = ListingDraft()
          .withEdit(ak(ListingField.appleName), 'Viejo', 'Nuevo')
          .withEdit(kw, '', 'viejo,nuevo');
      final r = validateListing(apple: snap, draft: draft)[kw]!;
      expect(r.map((i) => i.detail), ['nuevo']);
    });

    test('no mira el nombre de otro idioma', () {
      final snap = AppleListingSnapshot(platform: 'IOS', locales: {
        'es-ES': AppleLocaleTexts(values: {ListingField.appleName: 'Notas'}),
      });
      expect(issues('notas', snap: snap), isEmpty);
    });

    test('espacio junto a la coma, antes o después', () {
      expect(issues('a, b').map((i) => i.kind),
          [ListingIssueKind.spaceAfterComma]);
      expect(issues('a ,b').map((i) => i.kind),
          [ListingIssueKind.spaceAfterComma]);
      expect(issues('a,b'), isEmpty);
    });

    test('solo se avisa de las claves del borrador', () {
      final snap = appleSnap(values: {
        ListingField.appleName: 'Notas',
        ListingField.appleKeywords: 'notas,notas, x',
      });
      expect(validateListing(apple: snap, draft: ListingDraft()), isEmpty);
    });
  });

  group('idioma nuevo obligatorio (CA-8)', () {
    test('App Store pide nombre y descripción', () {
      final draft = ListingDraft()
          .withNewLocale(Store.apple, 'fr-FR', null)
          .withEdit(ak(ListingField.appleName, locale: 'fr-FR'), '', 'Mon app');
      final r = validateListing(apple: appleSnap(), draft: draft);
      final desc = ak(ListingField.appleDescription, locale: 'fr-FR');
      expect(kinds(r, desc), [ListingIssueKind.missingRequired]);
      expect(r[desc]!.single.detail, 'appleDescription');
      expect(
          r.containsKey(ak(ListingField.appleName, locale: 'fr-FR')), isFalse);
      expect(ListingIssueKind.missingRequired.blocking, isTrue);
    });

    test('App Store usa la plataforma de la versión pendiente', () {
      DraftKey mk(ListingField f) => DraftKey(
          store: Store.apple, platform: 'MAC_OS', locale: 'fr-FR', field: f);
      final draft = ListingDraft()
          .withPendingVersion(
              const PendingVersion(platform: 'MAC_OS', versionString: '2.0'))
          .withNewLocale(Store.apple, 'fr-FR', null)
          .withEdit(mk(ListingField.appleName), '', 'Mon app')
          .withEdit(mk(ListingField.appleDescription), '', 'Description');
      // Sin URL: solo avisos (no bloquean), en la plataforma de la versión.
      final warned = validateListing(apple: appleSnap(), draft: draft);
      expect(warned.keys.toSet(), {
        mk(ListingField.applePrivacyPolicyUrl),
        mk(ListingField.appleSupportUrl),
      });
      expect(warned.values.expand((i) => i).map((i) => i.kind).toSet(),
          {ListingIssueKind.missingUrl});
      expect(ListingIssueKind.missingUrl.blocking, isFalse);
      final full = draft
          .withEdit(mk(ListingField.applePrivacyPolicyUrl), '',
              'https://x.com/privacy')
          .withEdit(mk(ListingField.appleSupportUrl), '', 'https://x.com/help');
      expect(validateListing(apple: appleSnap(), draft: full), isEmpty);
      final noPlatform = AppleListingSnapshot(locales: const {});
      expect(validateListing(apple: noPlatform, draft: full), isEmpty);
    });

    test('Google pide título, descripción corta y completa', () {
      final draft = ListingDraft()
          .withNewLocale(Store.google, 'fr-FR', 'en-US')
          .withEdit(gk(ListingField.googleTitle, locale: 'fr-FR'), '', '   ');
      final r = validateListing(draft: draft);
      for (final f in [
        ListingField.googleTitle,
        ListingField.googleShortDescription,
        ListingField.googleFullDescription,
      ]) {
        expect(kinds(r, gk(f, locale: 'fr-FR')),
            [ListingIssueKind.missingRequired],
            reason: f.name);
      }
    });

    test('completo no da errores', () {
      var d = ListingDraft().withNewLocale(Store.google, 'fr-FR', null);
      for (final f in ListingField.forStore(Store.google)) {
        d = d.withEdit(gk(f, locale: 'fr-FR'), '', 'x');
      }
      expect(validateListing(draft: d), isEmpty);
    });
  });

  group('fieldEditable (CA-6, CA-18)', () {
    final locked = appleSnap(infoState: 'READY_FOR_SALE', live: true);
    final pending = ListingDraft(
        pendingVersion:
            const PendingVersion(platform: 'IOS', versionString: '2.0'));

    test('Google siempre editable', () {
      expect(fieldEditable(ListingField.googleTitle, null, ListingDraft()),
          isTrue);
    });

    test('bloqueados sin versión pendiente, abiertos con ella', () {
      expect(fieldEditable(ListingField.appleName, locked, ListingDraft()),
          isFalse);
      expect(
          fieldEditable(ListingField.appleDescription, locked, ListingDraft()),
          isFalse);
      expect(fieldEditable(ListingField.appleName, locked, pending), isTrue);
      expect(
          fieldEditable(ListingField.appleKeywords, locked, pending), isTrue);
    });

    test('texto promocional editable con versión publicada o editable', () {
      expect(
          fieldEditable(
              ListingField.applePromotionalText, locked, ListingDraft()),
          isTrue);
      expect(
          fieldEditable(
              ListingField.applePromotionalText,
              appleSnap(versionState: 'PREPARE_FOR_SUBMISSION'),
              ListingDraft()),
          isTrue);
      expect(
          fieldEditable(
              ListingField.applePromotionalText, appleSnap(), ListingDraft()),
          isFalse);
      expect(
          fieldEditable(
              ListingField.applePromotionalText, appleSnap(), pending),
          isTrue);
    });

    test('estados editables abren sin versión pendiente', () {
      final open = appleSnap(
          infoState: 'PREPARE_FOR_SUBMISSION',
          versionState: 'PREPARE_FOR_SUBMISSION');
      expect(open.infoEditable, isTrue);
      expect(open.versionEditable, isTrue);
      expect(
          fieldEditable(ListingField.appleName, open, ListingDraft()), isTrue);
      expect(fieldEditable(ListingField.appleWhatsNew, open, ListingDraft()),
          isTrue);
      expect(locked.infoEditable, isFalse);
      expect(locked.versionEditable, isFalse);
    });
  });

  group('ListingDraft', () {
    final k = ak(ListingField.appleName);

    test('withEdit quita la entrada si el valor vuelve a la base', () {
      final d = ListingDraft().withEdit(k, 'A', 'B');
      expect(d.edits[k], const DraftValue(base: 'A', value: 'B'));
      final back = d.withEdit(k, 'A', 'A');
      expect(back.edits, isEmpty);
      expect(back.isEmpty, isTrue);
    });

    test('con `current`, solo se quita si el valor iguala al valor actual', () {
      // Base 'A'; la tienda cambió a 'C'. Volver a 'A' sigue siendo un cambio.
      final kept = ListingDraft().withEdit(k, 'A', 'A', current: 'C');
      expect(kept.edits[k], const DraftValue(base: 'A', value: 'A'));
      // Escribir lo que ya hay en la tienda no cambia nada: se quita.
      final dropped = ListingDraft().withEdit(k, 'A', 'C', current: 'C');
      expect(dropped.edits, isEmpty);
    });

    test('es inmutable', () {
      final d = ListingDraft().withEdit(k, 'A', 'B');
      expect(() => d.edits.clear(), throwsUnsupportedError);
    });

    test('discardField, discardLocale, discardStore', () {
      final k2 = ak(ListingField.appleSubtitle);
      final kf = ak(ListingField.appleName, locale: 'fr-FR');
      final g = gk(ListingField.googleTitle);
      final d = ListingDraft()
          .withEdit(k, 'A', 'B')
          .withEdit(k2, 'A', 'B')
          .withEdit(kf, '', 'x')
          .withEdit(g, 'A', 'B')
          .withNewLocale(Store.apple, 'fr-FR', null)
          .withPendingVersion(
              const PendingVersion(platform: 'IOS', versionString: '2.0'));
      expect(d.discardField(k).edits.keys, isNot(contains(k)));
      expect(d.discardField(k).edits.keys, contains(k2));

      final noFr = d.discardLocale(Store.apple, 'fr-FR');
      expect(noFr.edits.keys, isNot(contains(kf)));
      expect(noFr.newLocales, isEmpty);
      expect(noFr.edits.keys, contains(k));

      final noApple = d.discardStore(Store.apple);
      expect(noApple.edits.keys, [g]);
      expect(noApple.newLocales, isEmpty);
      expect(noApple.pendingVersion, isNull);

      final noGoogle = d.discardStore(Store.google);
      expect(noGoogle.edits.keys, isNot(contains(g)));
      expect(noGoogle.pendingVersion, isNotNull);
    });

    test('DraftKey: igualdad y forma en texto', () {
      expect(ak(ListingField.appleName), ak(ListingField.appleName));
      expect(ak(ListingField.appleName).hashCode,
          ak(ListingField.appleName).hashCode);
      expect(
          ak(ListingField.appleName) == gk(ListingField.googleTitle), isFalse);
      for (final key in [
        ak(ListingField.appleKeywords),
        gk(ListingField.googleTitle)
      ]) {
        expect(DraftKey.parse(key.toKeyString()), key);
      }
    });

    test('JSON ida y vuelta', () {
      final d = ListingDraft()
          .withEdit(k, 'A', 'B')
          .withEdit(gk(ListingField.googleTitle, locale: 'fr-FR'), '', 'é😀')
          .withNewLocale(Store.google, 'fr-FR', 'en-US')
          .withNewLocale(Store.apple, 'de-DE', null)
          .withPendingVersion(
              const PendingVersion(platform: 'IOS', versionString: '2.0'));
      final back = ListingDraft.fromJson(d.toJson());
      expect(back.edits, d.edits);
      expect(back.newLocales, d.newLocales);
      expect(back.pendingVersion, d.pendingVersion);
      expect(ListingDraft.fromJson(ListingDraft().toJson()).isEmpty, isTrue);
    });
  });

  group('JSON de instantáneas', () {
    test('Apple', () {
      final s = AppleListingSnapshot(
        editableInfo: const AppleInfoRef(id: 'i1', state: 'REJECTED'),
        liveInfo: const AppleInfoRef(id: 'i0'),
        editableVersion: const AppleVersionRef(
            id: 'v1',
            platform: 'IOS',
            versionString: '1.1',
            state: 'PREPARE_FOR_SUBMISSION'),
        liveVersion: const AppleVersionRef(
            id: 'v0', platform: 'IOS', versionString: '1.0'),
        platforms: const ['IOS', 'MAC_OS'],
        platform: 'IOS',
        locales: {
          'en-US': AppleLocaleTexts(
            values: {
              ListingField.appleName: 'Nombre ñ😀',
              ListingField.appleKeywords: 'a,b',
            },
            infoLocId: 'il1',
            versionLocId: 'vl1',
          ),
          'es-ES': AppleLocaleTexts(values: {}),
        },
      );
      final back = AppleListingSnapshot.fromJson(s.toJson());
      expect(back.toJson(), s.toJson());
      expect(back.editableInfo!.state, 'REJECTED');
      expect(back.liveInfo!.state, isNull);
      expect(
          back.locales['en-US']!.values[ListingField.appleName], 'Nombre ñ😀');
      expect(back.locales['en-US']!.versionLocId, 'vl1');
      expect(back.platforms, ['IOS', 'MAC_OS']);
      expect(back.infoEditable, isTrue);
      final empty =
          AppleListingSnapshot.fromJson(AppleListingSnapshot().toJson());
      expect(empty.editableInfo, isNull);
      expect(empty.locales, isEmpty);
    });

    test('Google', () {
      final s = GoogleListingSnapshot(defaultLanguage: 'en-US', locales: {
        'en-US': {
          ListingField.googleTitle: 'T',
          ListingField.googleFullDescription: 'línea\n😀',
        },
        'es-ES': {ListingField.googleShortDescription: 'c'},
      });
      final back = GoogleListingSnapshot.fromJson(s.toJson());
      expect(back.toJson(), s.toJson());
      expect(back.defaultLanguage, 'en-US');
      expect(back.locales['en-US']![ListingField.googleFullDescription],
          'línea\n😀');
    });
  });
}
