import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// «Copiar las capturas de un idioma a otros» (rediseño de pantallas, fase 3):
// solo cambia el borrador local.

const _iphone = 'IPHONE_67';
const _header = 'HEADER:DEFAULT';

ShotSlot _a(String locale, [String slot = _iphone]) =>
    ShotSlot(Store.apple, locale, slot);

void main() {
  final shots = AppScreenshots(draft: {
    _a('ja'): ['x', 'y'],
    _a('ja', _header): ['h'],
    _a('fr-FR'): ['z'],
    const ShotSlot(Store.google, 'ja', 'phoneScreenshots'): ['g'],
  });

  /// En la tienda: es-ES tiene 6 en el iPhone; el resto, nada.
  int inStore(String locale, String slot) =>
      locale == 'es-ES' && slot == _iphone ? 6 : 0;

  test('vacía: sin capturas en la tienda y sin borrador', () {
    expect(shotSlotEmpty(shots, _a('de-DE'), inStore: 0), isTrue);
    expect(shotSlotEmpty(shots, _a('es-ES'), inStore: 6), isFalse);
    expect(shotSlotEmpty(shots, _a('fr-FR'), inStore: 0), isFalse);
    // Un borrador vacío (quitar todas) no está vacío: es una decisión.
    final cleared = shots.withSlot(_a('de-DE'), const []);
    expect(shotSlotEmpty(cleared, _a('de-DE'), inStore: 0), isFalse);
  });

  test('rellenar solo los vacíos no toca los que ya tienen', () {
    final r = copyShotsToLocales(shots,
        store: Store.apple,
        from: 'ja',
        slots: const [_iphone],
        to: const ['es-ES', 'fr-FR', 'de-DE', 'ko', 'ja'],
        inStore: inStore);
    expect(r.shots.draft[_a('de-DE')], ['x', 'y']);
    expect(r.shots.draft[_a('ko')], ['x', 'y']);
    expect(r.shots.draft.containsKey(_a('es-ES')), isFalse);
    expect(r.shots.draft[_a('fr-FR')], ['z']);
    expect(r.shots.draft[_a('ja')], ['x', 'y']);
    expect((r.locales, r.images, r.replaced), (2, 4, 0));
  });

  test('sustituir pone las del origen también donde ya había', () {
    final r = copyShotsToLocales(shots,
        store: Store.apple,
        from: 'ja',
        slots: const [_iphone, _header],
        to: const ['es-ES', 'fr-FR', 'de-DE'],
        mode: ShotCopyMode.replace,
        inStore: inStore);
    for (final loc in ['es-ES', 'fr-FR', 'de-DE']) {
      expect(r.shots.draft[_a(loc)], ['x', 'y']);
      expect(r.shots.draft[_a(loc, _header)], ['h']);
    }
    // 3 idiomas; 3 × (2 + 1) imágenes; es-ES (tienda) y fr-FR (borrador).
    expect((r.locales, r.images, r.replaced), (3, 9, 2));
    // La biblioteca, los assets y la otra tienda no cambian.
    expect(
        r.shots.draft[const ShotSlot(Store.google, 'ja', 'phoneScreenshots')],
        ['g']);
  });

  test('una ranura sin borrador en el origen no copia nada', () {
    final r = copyShotsToLocales(shots,
        store: Store.apple,
        from: 'fr-FR',
        slots: const [_header],
        to: const ['de-DE'],
        inStore: inStore);
    expect(r.shots.draft, shots.draft);
    expect((r.locales, r.images, r.replaced), (0, 0, 0));
    expect(r.changesNothing, isTrue);
  });

  test('un destino que ya es igual no cuenta como cambio', () {
    final same = shots.withSlot(_a('de-DE'), const ['x', 'y']);
    final r = copyShotsToLocales(same,
        store: Store.apple,
        from: 'ja',
        slots: const [_iphone],
        to: const ['de-DE'],
        mode: ShotCopyMode.replace,
        inStore: inStore);
    expect((r.locales, r.images, r.replaced), (0, 0, 0));
  });

  test('sin lectura de la tienda, cuenta como vacía', () {
    final r = copyShotsToLocales(shots,
        store: Store.google,
        from: 'ja',
        slots: const ['phoneScreenshots'],
        to: const ['es-ES']);
    expect(
        r.shots
            .draft[const ShotSlot(Store.google, 'es-ES', 'phoneScreenshots')],
        ['g']);
    expect((r.locales, r.images, r.replaced), (1, 1, 0));
  });
}
