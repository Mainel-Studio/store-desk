import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Resúmenes de la tarjeta «Contenido de la versión por idioma» e «Idiomas
// que piden atención» (rediseño de pantallas, fase 4). Solo leen lo que ya
// está leído y guardado.

const _iphone = 'IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE';
const _header = 'HEADER:IPHONE_HEADER';

LibraryImage _img(String id, {int w = 1080, int h = 1920}) => LibraryImage(
      id: id,
      fileName: '$id.png',
      format: 'png',
      width: w,
      height: h,
      fileSize: 1000,
      hasAlpha: false,
      addedAt: DateTime.utc(2026, 12, 10),
    );

const _spec = AppleImageSpec(
    specId: 's',
    minWidth: 1080,
    maxWidth: 1080,
    minHeight: 1920,
    maxHeight: 1920);

final _apple = AppleShotsState(
  versionId: 'v240',
  versionString: '2.4.0',
  platform: 'IOS',
  editable: true,
  localeIds: const {'es-ES': 'vl-es', 'ja': 'vl-ja', 'ko': 'vl-ko'},
  groups: const [
    AppleShotGroup(
        id: _iphone,
        platform: 'IPHONE_APP_STORE',
        displayClass: 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY',
        maxCount: 3,
        specs: [_spec]),
  ],
  placements: const {
    'vl-es': [AppleShotPlacement(id: 'p1', group: _iphone, imageId: 'as-a')],
    'vl-ja': [],
    'vl-ko': [AppleShotPlacement(id: 'p2', group: _iphone, imageId: 'as-a')],
  },
);

AppScreenshots _shots(Map<ShotSlot, List<String>> draft) => AppScreenshots(
      library: [_img('a'), _img('b'), _img('big', w: 2000, h: 2000)],
      draft: draft,
      appleAssets: const {'a': 'as-a'},
    );

void main() {
  group('capturas de una tienda', () {
    test('App Store leída: completos, con cambios, faltan y problemas', () {
      final shots = _shots({
        const ShotSlot(Store.apple, 'es-ES', _iphone): ['a', 'b'],
        const ShotSlot(Store.apple, 'ko', _iphone): ['big'],
      });
      final s = versionShotsSummary(
          shots, Store.apple, VersionShotKind.screenshots,
          apple: _apple);
      expect(s.read, isTrue);
      expect(s.locales, 3);
      expect(s.complete, 1, reason: 'es-ES: un cambio, nada que falte');
      expect(s.changed, 1);
      expect(s.missing, 1, reason: 'ja: la obligatoria está vacía');
      expect(s.problems, 1, reason: 'ko: una imagen que no sirve');
      expect(s.withDraft, 2);
    });

    test('sin lectura: solo lo que dice el borrador', () {
      final shots = _shots({
        const ShotSlot(Store.google, 'es-ES', 'phoneScreenshots'): ['a', 'b'],
        const ShotSlot(Store.google, 'fr-FR', 'phoneScreenshots'): ['a'],
        const ShotSlot(Store.google, 'de-DE', 'featureGraphic'): ['a'],
      });
      final s =
          versionShotsSummary(shots, Store.google, VersionShotKind.screenshots);
      expect(s.read, isFalse);
      expect(s.withDraft, 2, reason: 'el gráfico es una imagen promocional');
      expect(s.problems, 1, reason: 'fr-FR: una sola de teléfono');
      final promo =
          versionShotsSummary(shots, Store.google, VersionShotKind.promo);
      expect(promo.withDraft, 1);
    });

    test('imágenes promocionales de App Store: cabecera y búsqueda', () {
      final shots = _shots({
        const ShotSlot(Store.apple, 'es-ES', _iphone): ['a', 'b'],
        const ShotSlot(Store.apple, 'ja', _header): ['a'],
      });
      final s = versionShotsSummary(shots, Store.apple, VersionShotKind.promo,
          apple: _apple);
      expect(s.withDraft, 1);
      expect(s.missing, 0, reason: 'la cabecera no es obligatoria');
    });
  });

  test('idiomas que piden atención: falta o problema, por tienda', () {
    final shots = _shots({
      const ShotSlot(Store.apple, 'es-ES', _iphone): ['a', 'b'],
      const ShotSlot(Store.google, 'de-DE', 'phoneScreenshots'): ['a'],
    });
    final list = versionShotsAttention(shots, const {Store.apple, Store.google},
        apple: _apple);
    expect([
      for (final a in list) (a.locale, a.store, a.missing, a.problems)
    ], [
      ('de-DE', Store.google, 0, 1),
      ('ja', Store.apple, 1, 0),
    ]);
    expect(
        versionShotsAttention(shots, const {Store.apple}, apple: _apple)
            .map((a) => a.locale),
        ['ja']);
  });

  group('textos de una tienda', () {
    final listing = AppleListingSnapshot(
      platform: 'IOS',
      locales: {
        'es-ES': AppleLocaleTexts(
            values: const {ListingField.appleWhatsNew: 'Modo oscuro.'}),
        'ja': AppleLocaleTexts(values: const {}),
        'ko': AppleLocaleTexts(
            values: const {ListingField.appleWhatsNew: 'Arreglos.'}),
      },
    );

    test('novedades: cuántos idiomas tienen texto, contando el borrador', () {
      final draft = ListingDraft().withEdit(
          const DraftKey(
              store: Store.apple,
              platform: 'IOS',
              locale: 'ja',
              field: ListingField.appleWhatsNew),
          '',
          'Nuevo.');
      final s = versionTextsSummary(draft, {ListingField.appleWhatsNew},
          apple: listing);
      expect((s.withText, s.locales), (3, 3));
      expect((s.draftLocales, s.draftFields), (1, 1));

      final cleared = ListingDraft().withEdit(
          const DraftKey(
              store: Store.apple,
              platform: 'IOS',
              locale: 'ko',
              field: ListingField.appleWhatsNew),
          'Arreglos.',
          '');
      expect(
          versionTextsSummary(cleared, {ListingField.appleWhatsNew},
                  apple: listing)
              .withText,
          1);
    });

    test('sin lectura: solo lo pendiente del borrador', () {
      final draft = ListingDraft()
          .withEdit(
              const DraftKey(
                  store: Store.google,
                  locale: 'es-ES',
                  field: ListingField.googleFullDescription),
              'a',
              'b')
          .withEdit(
              const DraftKey(
                  store: Store.google,
                  locale: 'fr-FR',
                  field: ListingField.googleFullDescription),
              'a',
              'c')
          .withEdit(
              const DraftKey(
                  store: Store.google,
                  locale: 'fr-FR',
                  field: ListingField.googleTitle),
              'a',
              'c');
      final s = versionTextsSummary(draft, {
        ListingField.googleFullDescription,
        ListingField.googleShortDescription
      });
      expect(s.withText, isNull);
      expect(s.locales, isNull);
      expect((s.draftLocales, s.draftFields), (2, 2));
    });
  });
}
