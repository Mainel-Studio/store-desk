import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// «Importar borrador» (02-DOCS/wiki/ftd/importar-borrador.md): fichas y
// capturas de una carpeta pasan al borrador local. Nada llega a una tienda.

LibraryImage _img(String name, {int w = 1260, int h = 2736}) => LibraryImage(
      id: 'sha-$name-$w',
      fileName: name,
      format: 'png',
      width: w,
      height: h,
      fileSize: 1000,
      hasAlpha: false,
      addedAt: DateTime.utc(2026, 12, 10),
    );

AppleShotGroup _group(String id, String platform, int w, int h,
        {String? displayClass}) =>
    AppleShotGroup(
      id: id,
      platform: platform,
      displayClass: displayClass,
      maxCount: 10,
      specs: [
        AppleImageSpec(
            specId: id, minWidth: w, maxWidth: w, minHeight: h, maxHeight: h),
      ],
    );

final _groups = [
  _group('IPHONE_MEDIUM', 'IPHONE_APP_STORE', 1206, 2622,
      displayClass: 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY'),
  _group('IPHONE_LARGE', 'IPHONE_APP_STORE', 1260, 2736,
      displayClass: 'IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY'),
  _group('IPAD_13', 'IPAD_APP_STORE', 2064, 2752,
      displayClass: 'IPAD_13_DISPLAY'),
];

AppleListingSnapshot _apple({bool editable = true, bool info = true}) =>
    AppleListingSnapshot(
      editableInfo: editable && info
          ? const AppleInfoRef(id: 'i', state: 'PREPARE_FOR_SUBMISSION')
          : null,
      editableVersion: editable
          ? const AppleVersionRef(
              id: 'v1',
              platform: 'IOS',
              versionString: '1.2.0',
              state: 'PREPARE_FOR_SUBMISSION')
          : null,
      liveVersion: const AppleVersionRef(
          id: 'v0', platform: 'IOS', versionString: '1.1.1'),
      platforms: const ['IOS'],
      platform: 'IOS',
      locales: {
        'es-ES': AppleLocaleTexts(values: {
          ListingField.appleName: 'Sudokuly: Sudoku clásico',
          ListingField.appleSubtitle: 'Viejo',
        }),
      },
    );

GoogleListingSnapshot _google() => GoogleListingSnapshot(
      defaultLanguage: 'en-US',
      locales: {
        'es-ES': {ListingField.googleTitle: 'Viejo título'},
      },
    );

final _json = {
  'es': {
    'ios_locale': 'es-ES',
    'play_locale': 'es-ES',
    'ios': {
      'name': 'Sudokuly: Sudoku clásico',
      'subtitle': 'Reto diario',
      'keywords': '',
    },
    'play': {'title': 'Sudokuly: Sudoku diario', 'notes': 'no va'},
  },
  'ja': {
    'ios_locale': 'ja',
    'play_locale': 'ja-JP',
    'ios': {'name': 'スドクリー'},
    'play': {'title': 'スドクリー'},
  },
};

void main() {
  test('parse: lee idiomas y descarta vacíos y campos desconocidos', () {
    final l = parseListingImport(_json);
    expect(l.map((e) => e.lang), ['es', 'ja']);
    expect(l.first.apple.keys,
        [ListingField.appleName, ListingField.appleSubtitle]);
    expect(l.first.google.keys, [ListingField.googleTitle]);
  });

  test('parse: las URL de privacidad y soporte de App Store', () {
    final l = parseListingImport({
      'fr': {
        'ios_locale': 'fr-FR',
        'ios': {
          'name': 'App',
          'privacy_url': 'https://x.com/privacy',
          'support_url': 'https://x.com/help',
        },
      },
    });
    expect(l.single.apple, {
      ListingField.appleName: 'App',
      ListingField.applePrivacyPolicyUrl: 'https://x.com/privacy',
      ListingField.appleSupportUrl: 'https://x.com/help',
    });
  });

  test('parse: rechaza lo que no es un JSON de fichas', () {
    expect(() => parseListingImport([1]), throwsFormatException);
    expect(() => parseListingImport({'es': 'x'}), throwsFormatException);
    expect(() => parseListingImport({'es': <String, Object?>{}}),
        throwsFormatException);
  });

  test('textos: base de la tienda, idioma nuevo y sin cambio si es igual', () {
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
    );
    final d = r.listing;
    DraftKey k(Store s, String? p, String loc, ListingField f) =>
        DraftKey(store: s, platform: p, locale: loc, field: f);
    // Igual que la tienda: no es un cambio.
    expect(
        d.edits.containsKey(
            k(Store.apple, 'IOS', 'es-ES', ListingField.appleName)),
        isFalse);
    final sub =
        d.edits[k(Store.apple, 'IOS', 'es-ES', ListingField.appleSubtitle)]!;
    expect(sub.base, 'Viejo');
    expect(sub.value, 'Reto diario');
    expect(
        d.edits[k(Store.apple, 'IOS', 'ja', ListingField.appleName)]!.base, '');
    expect(d.newLocales.keys,
        containsAll([(Store.apple, 'ja'), (Store.google, 'ja-JP')]));
    expect(
        d.edits[k(Store.google, null, 'es-ES', ListingField.googleTitle)]!.base,
        'Viejo título');
    expect(r.textEdits, 4);
    expect(r.newLocales, ['App Store: ja', 'Google Play: ja-JP']);
  });

  test('textos: sin versión editable no toca App Store y lo avisa', () {
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(editable: false),
      google: _google(),
    );
    expect(r.listing.edits.keys.where((k) => k.store == Store.apple), isEmpty);
    expect(r.skipped.single, contains('versión editable'));
  });

  test('textos: conserva el resto del borrador y su base original', () {
    final key = DraftKey(
        store: Store.apple,
        platform: 'IOS',
        locale: 'es-ES',
        field: ListingField.appleSubtitle);
    final other = DraftKey(
        store: Store.apple,
        platform: 'IOS',
        locale: 'es-ES',
        field: ListingField.appleDescription);
    final before = ListingDraft()
        .withEdit(key, 'Más viejo', 'Mío', current: 'Viejo')
        .withEdit(other, '', 'Desc');
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: before,
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
    );
    expect(r.listing.edits[key]!.base, 'Más viejo');
    expect(r.listing.edits[key]!.value, 'Reto diario');
    expect(r.listing.edits[other]!.value, 'Desc');
  });

  test('textos: nombre y subtítulo solo si la información es editable', () {
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(info: false),
      google: _google(),
    );
    expect(
        r.listing.edits.keys.where((k) =>
            k.store == Store.apple &&
            (k.field == ListingField.appleName ||
                k.field == ListingField.appleSubtitle)),
        isEmpty);
    expect(r.skipped.single, contains('no se pueden editar ahora'));
  });

  test('textos: sin ficha leída dice por qué', () {
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      appleError: 'clave caducada',
      googleError: 'sin red',
    );
    expect(r.skipped, [
      'App Store: no se pudo leer la ficha (clave caducada); textos sin '
          'importar.',
      'Google Play: no se pudo leer la ficha (sin red); textos sin importar.',
    ]);
  });

  test('textos: dos idiomas con el mismo locale, gana el primero', () {
    final r = importDraft(
      locales: parseListingImport({
        ..._json,
        'es-copia': {
          'ios_locale': 'es-ES',
          'ios': {'subtitle': 'Otro'},
        },
      }),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
    );
    expect(
        r
            .listing
            .edits[const DraftKey(
                store: Store.apple,
                platform: 'IOS',
                locale: 'es-ES',
                field: ListingField.appleSubtitle)]!
            .value,
        'Reto diario');
    expect(r.skipped.single, contains('ya viene de es'));
  });

  test('carpetas: reconoce las tres rutas de capturas', () {
    const langs = {'es', 'pt-BR'};
    expect(shotKindOf(['todas', 'es', 'app-store', 'iphone', '01.png'], langs),
        ('es', ImportShotKind.iphone));
    expect(shotKindOf(['pt-BR', 'app-store', 'ipad-13', '1.JPG'], langs),
        ('pt-BR', ImportShotKind.ipad));
    expect(shotKindOf(['es', 'google-play', 'a.jpeg'], langs),
        ('es', ImportShotKind.google));
    expect(shotKindOf(['es', 'google-play', 'a.txt'], langs), isNull);
    expect(shotKindOf(['fr', 'google-play', 'a.png'], langs), isNull);
    expect(shotKindOf(['es', 'app-store', 'watch', 'a.png'], langs), isNull);
    expect(shotKindOf(['es', 'app-store', 'header.png'], langs),
        ('es', ImportShotKind.appleHeader));
    expect(shotKindOf(['b', 'es', 'app-store', 'search-results.jpg'], langs),
        ('es', ImportShotKind.appleSearch));
    expect(shotKindOf(['es', 'google-play', 'feature-graphic.png'], langs),
        ('es', ImportShotKind.googleFeature));
    expect(shotKindOf(['es', 'app-store', 'otra.png'], langs), isNull);
    expect(shotKindOf(['es', 'google-play', 'tablet-7', '01.png'], langs),
        ('es', ImportShotKind.googleTablet7));
    expect(shotKindOf(['es', 'google-play', 'tablet-10', '01.png'], langs),
        ('es', ImportShotKind.googleTablet10));
    expect(shotKindOf(['es', 'google-play', 'tablet-12', '01.png'], langs),
        isNull);
  });

  test('capturas: tablets de Google con las de iPad', () {
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
      images: [
        for (final k in [
          ImportShotKind.googleTablet7,
          ImportShotKind.googleTablet10
        ])
          for (final n in ['01.png', '02.png'])
            ImportedShot('es', k, _img('${k.name}-$n', w: 2064, h: 2752)),
      ],
    );
    final draft = {
      for (final e in r.shots.draft.entries) e.key.toKeyString(): e.value
    };
    expect(draft.keys.toSet(), {
      'google|es-ES|sevenInchScreenshots',
      'google|es-ES|tenInchScreenshots',
    });
    expect(draft.values.map((v) => v.length), [2, 2]);
    expect(r.skipped, ['ja: sin imágenes en la carpeta.']);
    expect(ImportShotKind.values.where((k) => k.isGoogle).toSet(), {
      ImportShotKind.google,
      ImportShotKind.googleFeature,
      ImportShotKind.googleTablet7,
      ImportShotKind.googleTablet10,
    });
  });

  test('capturas: tablet con más de 8, la primera sin mínimo de móvil', () {
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
      images: [
        ImportedShot('es', ImportShotKind.googleTablet7,
            _img('solo.png', w: 2064, h: 2752)),
        for (var i = 1; i <= 9; i++)
          ImportedShot('es', ImportShotKind.googleTablet10,
              _img('0$i.png', w: 2064, h: 2752)),
      ],
    );
    final draft = {
      for (final e in r.shots.draft.entries) e.key.toKeyString(): e.value
    };
    expect(draft['google|es-ES|sevenInchScreenshots'], hasLength(1));
    expect(draft['google|es-ES|tenInchScreenshots'], hasLength(8));
    expect(r.skipped, [
      'es/google-play/tablet-10: 9 imágenes, máximo 8; se importan las 8 '
          'primeras.',
      'ja: sin imágenes en la carpeta.',
    ]);
  });

  test('capturas: grupo de Apple por medidas, orden por nombre, Google', () {
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
      appleGroups: _groups,
      images: [
        ImportedShot('es', ImportShotKind.iphone, _img('02.png')),
        ImportedShot('es', ImportShotKind.iphone, _img('01.png')),
        ImportedShot(
            'es', ImportShotKind.ipad, _img('01.png', w: 2064, h: 2752)),
        ImportedShot(
            'ja', ImportShotKind.google, _img('01.png', w: 1080, h: 1920)),
      ],
    );
    final s = r.shots;
    final iphone =
        s.draft[const ShotSlot(Store.apple, 'es-ES', 'IPHONE_LARGE')]!;
    expect(iphone.map((id) => s.image(id)!.fileName), ['01.png', '02.png']);
    expect(
        s.draft[const ShotSlot(Store.apple, 'es-ES', 'IPAD_13')], hasLength(1));
    expect(s.draft[const ShotSlot(Store.google, 'ja-JP', 'phoneScreenshots')],
        hasLength(1));
    expect(s.library, hasLength(4));
    expect(r.slots, hasLength(3));
    expect(r.skipped, ['ja/google-play: 1 imágenes, mínimo 2.']);
  });

  test('capturas: medidas que no caben se importan con aviso', () {
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
      appleGroups: _groups,
      images: [
        ImportedShot('es', ImportShotKind.iphone, _img('x.png', w: 10, h: 10)),
      ],
    );
    // Sin grupo que encaje: el primero (el obligatorio), con aviso.
    expect(r.shots.draft.keys.single.slot, 'IPHONE_MEDIUM');
    expect(r.skipped.first, contains('x.png: appleSize'));
    expect(r.skipped, contains('ja: sin imágenes en la carpeta.'));
  });

  test(
      'promocionales: cabecera en cada dispositivo que la admite, gráfico '
      'destacado de Google', () {
    AppleShotGroup creative(String id, String platform, String type) =>
        AppleShotGroup(
          id: id,
          platform: platform,
          placementType: type,
          maxCount: 1,
          specs: const [
            AppleImageSpec(
                specId: 'c',
                minWidth: 3840,
                maxWidth: 3840,
                minHeight: 1646,
                maxHeight: 1646),
          ],
        );
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
      appleGroups: [
        ..._groups,
        creative('IPHONE_LARGE', 'IPHONE_APP_STORE', kAppleHeader),
        creative('IPAD_13', 'IPAD_APP_STORE', kAppleHeader),
      ],
      images: [
        ImportedShot('es', ImportShotKind.appleHeader,
            _img('header.png', w: 3840, h: 1646)),
        ImportedShot('es', ImportShotKind.appleSearch,
            _img('search-results.png', w: 3840, h: 2560)),
        ImportedShot('es', ImportShotKind.googleFeature,
            _img('feature-graphic.png', w: 1024, h: 500)),
        ImportedShot(
            'ja', ImportShotKind.google, _img('01.png', w: 1080, h: 1920)),
      ],
    );
    final keys = r.shots.draft.keys.map((k) => k.toKeyString()).toSet();
    expect(keys, {
      'apple|es-ES|HEADER:IPHONE_LARGE',
      'apple|es-ES|HEADER:IPAD_13',
      'google|es-ES|featureGraphic',
      'google|ja-JP|phoneScreenshots',
    });
    expect(r.skipped, [
      'es/app-store/search-results: App Store no admite 3840×2560 en ningún '
          'dispositivo; no se importa. App Store no ofrece este tipo de '
          'imagen.',
      'ja/google-play: 1 imágenes, mínimo 2.',
    ]);
  });

  test(
      'promocionales: un solo grupo DEFAULT_PROFILE para todos (ref data real)',
      () {
    AppleShotGroup def(String type, int w, int h) => AppleShotGroup(
          id: 'DEFAULT_PROFILE',
          platform: kAppleAnyPlatform,
          displayClass: 'DEFAULT',
          placementType: type,
          maxCount: 1,
          specs: [
            AppleImageSpec(
                specId: type,
                minWidth: w,
                maxWidth: w,
                minHeight: h,
                maxHeight: h),
          ],
        );
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
      appleGroups: [
        ..._groups,
        def(kAppleHeader, 3840, 1646),
        def(kAppleSearch, 3840, 2560),
      ],
      images: [
        ImportedShot('es', ImportShotKind.appleHeader,
            _img('header.png', w: 3840, h: 1646)),
        ImportedShot('es', ImportShotKind.appleSearch,
            _img('search-results.png', w: 3840, h: 2560)),
      ],
    );
    expect(r.shots.draft.keys.map((k) => k.toKeyString()).toSet(), {
      'apple|es-ES|HEADER:DEFAULT_PROFILE',
      'apple|es-ES|SEARCH:DEFAULT_PROFILE',
    });
    expect(r.skipped, ['ja: sin imágenes en la carpeta.']);
  });

  test('textos: dos idiomas con el mismo locale de Google, gana el primero',
      () {
    final r = importDraft(
      locales: parseListingImport({
        ..._json,
        'es-copia': {
          'play_locale': 'es-ES',
          'play': {'title': 'Otro'},
        },
      }),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
    );
    expect(
        r
            .listing
            .edits[const DraftKey(
                store: Store.google,
                locale: 'es-ES',
                field: ListingField.googleTitle)]!
            .value,
        'Sudokuly: Sudoku diario');
    expect(r.skipped.single, contains('ya viene de es'));
  });

  test('capturas: más imágenes que la ranura admite, van las primeras', () {
    final header = AppleShotGroup(
      id: 'DEFAULT_PROFILE',
      platform: kAppleAnyPlatform,
      displayClass: 'DEFAULT',
      placementType: kAppleHeader,
      maxCount: 1,
      specs: const [
        AppleImageSpec(
            specId: 'h',
            minWidth: 3840,
            maxWidth: 3840,
            minHeight: 1646,
            maxHeight: 1646),
      ],
    );
    final r = importDraft(
      locales: parseListingImport(_json),
      draft: ListingDraft(),
      shots: AppScreenshots(),
      apple: _apple(),
      google: _google(),
      appleGroups: [..._groups, header],
      images: [
        ImportedShot('es', ImportShotKind.appleHeader,
            _img('header.png', w: 3840, h: 1646)),
        ImportedShot('es', ImportShotKind.appleHeader,
            _img('header.jpg', w: 3840, h: 1646)),
        for (var i = 1; i <= 9; i++)
          ImportedShot(
              'es', ImportShotKind.google, _img('0$i.png', w: 1080, h: 1920)),
      ],
    );
    final draft = {
      for (final e in r.shots.draft.entries) e.key.toKeyString(): e.value
    };
    expect(draft['apple|es-ES|HEADER:DEFAULT_PROFILE'], hasLength(1));
    expect(draft['google|es-ES|phoneScreenshots'], hasLength(8));
    final names = {for (final i in r.shots.library) i.id: i.fileName};
    expect(names[draft['google|es-ES|phoneScreenshots']!.last], '08.png');
    expect(names[draft['apple|es-ES|HEADER:DEFAULT_PROFILE']!.single],
        'header.jpg');
    expect(
        r.skipped,
        containsAll([
          'es/app-store/header: 2 imágenes, máximo 1; se importan las 1 '
              'primeras.',
          'es/google-play: 9 imágenes, máximo 8; se importan las 8 primeras.',
        ]));
  });
}
