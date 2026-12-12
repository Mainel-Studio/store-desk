import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Estado de cada casilla de la matriz «Capturas: todos los idiomas»
// (rediseño de pantallas, fase 0). Solo lee lo que ya está leído y guardado.

const _iphone = 'IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE';
const _old = 'IPHONE_HOME_BUTTON_LARGE_PROFILE';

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

AppleShotGroup _group(String id, String dc, {int max = 3}) => AppleShotGroup(
      id: id,
      platform: 'IPHONE_APP_STORE',
      displayClass: dc,
      maxCount: max,
      specs: const [
        AppleImageSpec(
            specId: 's',
            minWidth: 1080,
            maxWidth: 1080,
            minHeight: 1920,
            maxHeight: 1920),
      ],
    );

final _apple = AppleShotsState(
  versionId: 'v240',
  versionString: '2.4.0',
  platform: 'IOS',
  editable: true,
  localeIds: const {'es-ES': 'vl-es', 'ja': 'vl-ja'},
  groups: [
    _group(_iphone, 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY'),
    _group(_old, 'IPHONE_HOME_BUTTON_LARGE_DISPLAY'),
  ],
  placements: const {
    'vl-es': [
      AppleShotPlacement(id: 'p1', group: _iphone, imageId: 'as-a'),
      AppleShotPlacement(id: 'p2', group: _iphone, imageId: 'as-b'),
    ],
    'vl-ja': [],
  },
);

final _google = GoogleShotsSnapshot({
  ('es-ES', 'phoneScreenshots'): const [
    GoogleShot(id: 'g1', sha256: 'a'),
    GoogleShot(id: 'g2', sha256: 'b'),
  ],
  ('es-ES', 'tenInchScreenshots'): const [],
});

AppScreenshots _shots(Map<ShotSlot, List<String>> draft,
        {List<LibraryImage>? library}) =>
    AppScreenshots(
      library: library ?? [_img('a'), _img('b'), _img('c')],
      draft: draft,
      appleAssets: const {'a': 'as-a', 'b': 'as-b'},
    );

ShotCellStatus _cell(ShotSlot slot, AppScreenshots shots,
        {AppleShotsState? apple, GoogleShotsSnapshot? google}) =>
    shotCellStatus(slot, shots,
        apple: apple ?? _apple, google: google ?? _google);

void main() {
  group('casilla de App Store', () {
    const es = ShotSlot(Store.apple, 'es-ES', _iphone);

    test('sin borrador: igual que en la tienda, con su número', () {
      expect(_cell(es, _shots({})),
          const ShotCellStatus(ShotCellKind.same, inStore: 2));
    });

    test('borrador igual que la tienda: sigue igual', () {
      expect(
          _cell(
              es,
              _shots({
                es: ['a', 'b']
              })).kind,
          ShotCellKind.same);
    });

    test('borrador distinto: de cuántas a cuántas', () {
      expect(
          _cell(
              es,
              _shots({
                es: ['a', 'b', 'c']
              })),
          const ShotCellStatus(ShotCellKind.changed, inStore: 2, inDraft: 3));
      // Mismo número, otro orden: también es un cambio.
      expect(
          _cell(
              es,
              _shots({
                es: ['b', 'a']
              })).kind,
          ShotCellKind.changed);
    });

    test('obligatoria vacía en la tienda y sin borrador: falta', () {
      const ja = ShotSlot(Store.apple, 'ja', _iphone);
      expect(_cell(ja, _shots({})),
          const ShotCellStatus(ShotCellKind.missing, inStore: 0));
    });

    test('obligatoria que el borrador deja vacía: falta', () {
      expect(_cell(es, _shots({es: []})),
          const ShotCellStatus(ShotCellKind.missing, inStore: 2, inDraft: 0));
    });

    test('opcional vacía: 0, no falta', () {
      const ja = ShotSlot(Store.apple, 'ja', _old);
      expect(_cell(ja, _shots({})),
          const ShotCellStatus(ShotCellKind.same, inStore: 0));
    });

    test('una imagen que no sirve, que no está o de más: problema', () {
      final big = _img('big', w: 2000, h: 2000);
      expect(
          _cell(
              es,
              _shots({
                es: ['big']
              }, library: [
                big
              ])).kind,
          ShotCellKind.problem);
      expect(
          _cell(
              es,
              _shots({
                es: ['zz']
              })).kind,
          ShotCellKind.problem);
      expect(
          _cell(
              es,
              _shots({
                es: ['a', 'b', 'c', 'a']
              })).kind,
          ShotCellKind.problem);
    });

    test('idioma que no está en App Store: — (y problema si hay borrador)', () {
      const fr = ShotSlot(Store.apple, 'fr-FR', _iphone);
      expect(_cell(fr, _shots({})), const ShotCellStatus(ShotCellKind.absent));
      expect(
          _cell(
              fr,
              _shots({
                fr: ['a']
              })).kind,
          ShotCellKind.problem);
    });

    test('sin lectura de App Store: el borrador se ve como cambio', () {
      expect(shotCellStatus(es, _shots({})),
          const ShotCellStatus(ShotCellKind.absent));
      expect(
          shotCellStatus(
              es,
              _shots({
                es: ['a']
              })),
          const ShotCellStatus(ShotCellKind.changed, inDraft: 1));
    });
  });

  group('casilla de Google Play', () {
    const phone = ShotSlot(Store.google, 'es-ES', 'phoneScreenshots');

    test('igual, distinta y vacía (en Google no hay obligatorias aquí)', () {
      expect(_cell(phone, _shots({})),
          const ShotCellStatus(ShotCellKind.same, inStore: 2));
      expect(
          _cell(
              phone,
              _shots({
                phone: ['a', 'b']
              })).kind,
          ShotCellKind.same);
      expect(
          _cell(
              phone,
              _shots({
                phone: ['a', 'c']
              })),
          const ShotCellStatus(ShotCellKind.changed, inStore: 2, inDraft: 2));
      const tab = ShotSlot(Store.google, 'es-ES', 'tenInchScreenshots');
      expect(_cell(tab, _shots({})),
          const ShotCellStatus(ShotCellKind.same, inStore: 0));
    });

    test('una sola de teléfono o medida que no vale: problema', () {
      expect(
          _cell(
              phone,
              _shots({
                phone: ['a']
              })).kind,
          ShotCellKind.problem);
      const feature = ShotSlot(Store.google, 'es-ES', 'featureGraphic');
      expect(
          _cell(
              feature,
              _shots({
                feature: ['a']
              }),
              google: GoogleShotsSnapshot(
                  {('es-ES', 'featureGraphic'): const []})).kind,
          ShotCellKind.problem);
    });

    test('idioma que la ficha no tiene: —', () {
      const ja = ShotSlot(Store.google, 'ja-JP', 'phoneScreenshots');
      expect(_cell(ja, _shots({})), const ShotCellStatus(ShotCellKind.absent));
    });

    test('ranura de la ficha sin leer (cuota): cambio, no problema', () {
      const tv = ShotSlot(Store.google, 'es-ES', 'tvScreenshots');
      final snap = GoogleShotsSnapshot(
          {('es-ES', 'phoneScreenshots'): const []},
          locales: {'es-ES', 'fr-FR'});
      expect(snap.unread('es-ES', 'tvScreenshots'), isTrue);
      expect(snap.unread('es-ES', 'phoneScreenshots'), isFalse);
      expect(snap.unread('ja-JP', 'tvScreenshots'), isFalse);
      expect(_cell(tv, _shots({}), google: snap),
          const ShotCellStatus(ShotCellKind.absent));
      expect(
          _cell(
                  tv,
                  _shots({
                    tv: ['a']
                  }),
                  google: snap)
              .kind,
          ShotCellKind.changed);
      expect(shotLocales(_shots({}), google: snap), ['es-ES', 'fr-FR']);
    });
  });

  test('estado de un idioma: suma de sus casillas', () {
    const cells = [
      ShotCellStatus(ShotCellKind.same, inStore: 2),
      ShotCellStatus(ShotCellKind.changed, inStore: 2, inDraft: 3),
      ShotCellStatus(ShotCellKind.missing, inStore: 0),
      ShotCellStatus(ShotCellKind.problem, inDraft: 1),
      ShotCellStatus(ShotCellKind.changed, inStore: 0, inDraft: 4),
      ShotCellStatus(ShotCellKind.absent),
    ];
    final s = shotLocaleStatus(cells);
    expect((s.changed, s.missing, s.problems), (2, 1, 1));
    expect(s.hasChanges && s.incomplete && s.hasProblems, isTrue);
    final quiet = shotLocaleStatus(const [ShotCellStatus(ShotCellKind.same)]);
    expect(quiet.hasChanges || quiet.incomplete || quiet.hasProblems, isFalse);
  });

  test('idiomas: los de las dos tiendas y los del borrador, ordenados', () {
    final shots =
        _shots({const ShotSlot(Store.google, 'pt-BR', 'phoneScreenshots'): []});
    expect(shotLocales(shots, apple: _apple, google: _google),
        ['es-ES', 'ja', 'pt-BR']);
    expect(
        shotLocales(shots,
            apple: _apple, google: _google, stores: const {Store.google}),
        ['es-ES', 'pt-BR']);
  });

  test('resumen de lo pendiente: idiomas, ranuras e imágenes distintas', () {
    final shots = _shots({
      const ShotSlot(Store.apple, 'es-ES', _iphone): ['a', 'b'],
      const ShotSlot(Store.google, 'es-ES', 'phoneScreenshots'): ['a', 'c'],
      const ShotSlot(Store.apple, 'ja', _iphone): [],
    });
    expect(shotPendingSummary(shots),
        const ShotPendingSummary(locales: 2, slots: 3, images: 3));
    expect(shotPendingSummary(AppScreenshots()).isEmpty, isTrue);
    // Por tienda: solo las ranuras de esa tienda.
    expect(shotPendingSummary(shots, store: Store.apple),
        const ShotPendingSummary(locales: 2, slots: 2, images: 2));
    expect(shotPendingSummary(shots, store: Store.google),
        const ShotPendingSummary(locales: 1, slots: 1, images: 2));
  });
}
