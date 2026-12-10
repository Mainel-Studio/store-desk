import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Estado de cada idioma de «Textos» y lo pendiente de cada tienda
// (rediseño de pantallas, fase 5). Solo mira el borrador, lo leído y los
// avisos que ya calcula validateListing.

DraftKey _a(String locale, ListingField f, {String platform = 'IOS'}) =>
    DraftKey(store: Store.apple, platform: platform, locale: locale, field: f);
DraftKey _g(String locale, ListingField f) =>
    DraftKey(store: Store.google, locale: locale, field: f);

final _apple = AppleListingSnapshot(
  platform: 'IOS',
  platforms: const ['IOS', 'MAC_OS'],
  locales: {
    'es-ES': AppleLocaleTexts(values: const {
      ListingField.appleName: 'Orbit',
      ListingField.appleKeywords: 'notas,diario',
    }),
    'en-US': AppleLocaleTexts(values: const {ListingField.appleName: 'Orbit'}),
  },
);

final _google = GoogleListingSnapshot(locales: {
  'es-ES': {ListingField.googleTitle: 'Orbit'},
});

void main() {
  group('estado de un idioma', () {
    test('cuenta los campos que cambian y los avisos', () {
      final draft = ListingDraft()
          .withEdit(_a('es-ES', ListingField.appleName), 'Orbit', 'Orbit Pro')
          .withEdit(_a('es-ES', ListingField.appleKeywords), 'notas,diario',
              'diario,diario')
          // De otra plataforma: no cuenta en la que se ve.
          .withEdit(_a('es-ES', ListingField.appleSubtitle, platform: 'MAC_OS'),
              '', 'Mac');
      final s = listingLocaleStatus(
        store: Store.apple,
        platform: 'IOS',
        locale: 'es-ES',
        values: _apple.locales['es-ES']!.values,
        draft: draft,
        validation:
            validateListing(apple: _apple, google: _google, draft: draft),
      );
      expect(s.changes, 2);
      expect(s.issues, 1, reason: 'palabra repetida');
      expect(s.blocking, isFalse);
      expect(s.hasChanges && s.hasIssues, isTrue);
      expect(s.isNew, isFalse);
    });

    test('un valor igual al de la tienda no es un cambio', () {
      final draft = ListingDraft(edits: {
        _a('en-US', ListingField.appleName):
            const DraftValue(base: 'Viejo', value: 'Orbit'),
      });
      final s = listingLocaleStatus(
        store: Store.apple,
        platform: 'IOS',
        locale: 'en-US',
        values: _apple.locales['en-US']!.values,
        draft: draft,
        validation: const {},
      );
      expect(s.hasChanges, isFalse);
    });

    test(
        'pasar del límite es un aviso que bloquea; idioma nuevo cuenta '
        'como cambio', () {
      final draft = ListingDraft()
          .withNewLocale(Store.google, 'fr-FR', null)
          .withEdit(_g('fr-FR', ListingField.googleTitle), '', 'x' * 31);
      final s = listingLocaleStatus(
        store: Store.google,
        locale: 'fr-FR',
        values: const {},
        draft: draft,
        validation:
            validateListing(apple: _apple, google: _google, draft: draft),
        isNew: true,
      );
      expect(s.isNew, isTrue);
      expect(s.hasChanges, isTrue);
      expect(s.blocking, isTrue);
    });
  });

  group('pendiente de una tienda', () {
    test('idiomas, campos, idiomas nuevos y versión pendiente', () {
      final draft = ListingDraft()
          .withEdit(_a('es-ES', ListingField.appleName), 'Orbit', 'A')
          .withEdit(_a('es-ES', ListingField.appleSubtitle), '', 'B')
          .withEdit(_a('en-US', ListingField.appleName), 'Orbit', 'C')
          .withEdit(_g('es-ES', ListingField.googleTitle), 'Orbit', 'G')
          .withNewLocale(Store.google, 'fr-FR', null)
          .withPendingVersion(
              const PendingVersion(platform: 'IOS', versionString: '1.1'));
      final a = listingStorePending(Store.apple, draft, apple: _apple);
      expect((a.locales, a.fields, a.newLocales, a.pendingVersion),
          (2, 3, 0, true));
      expect(a.count, 4);
      final g = listingStorePending(Store.google, draft, google: _google);
      expect((g.locales, g.fields, g.newLocales, g.pendingVersion),
          (2, 1, 1, false));
      expect(g.count, 2);
    });

    test('sin cambios reales ni de la plataforma que se ve: al día', () {
      final draft = ListingDraft(edits: {
        _g('es-ES', ListingField.googleTitle):
            const DraftValue(base: 'Viejo', value: 'Orbit'),
        _a('es-ES', ListingField.appleName, platform: 'MAC_OS'):
            const DraftValue(base: 'Orbit', value: 'Mac'),
      });
      expect(listingStorePending(Store.google, draft, google: _google).isEmpty,
          isTrue);
      expect(listingStorePending(Store.apple, draft, apple: _apple).isEmpty,
          isTrue);
    });
  });

  test('campos de la versión y de toda la ficha', () {
    expect([
      for (final f in ListingField.forStore(Store.apple))
        if (listingFieldOfVersion(f)) f
    ], [
      ListingField.appleDescription,
      ListingField.appleKeywords,
      ListingField.applePromotionalText,
      ListingField.appleWhatsNew,
      ListingField.appleSupportUrl,
    ]);
    expect(ListingField.forStore(Store.google).where(listingFieldOfVersion),
        isEmpty,
        reason: 'la ficha de Google es de toda la app');
  });
}
