import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Borradores locales por aplicar, por app (rediseño de pantallas, fase 6).
// Solo leen lo guardado en este equipo: textos, capturas y versión. Precios
// no guarda borrador: lo propuesto se calcula al abrir la pantalla.

const _a = LinkedApp(id: 'a', name: 'Atlas', appleAppId: '1');
const _b = LinkedApp(id: 'b', name: 'Mosaico', googlePackage: 'com.b');

DraftKey _key(Store store, String locale, ListingField field) =>
    DraftKey(store: store, locale: locale, field: field);

void main() {
  test('sin borradores no hay nada pendiente', () {
    expect(pendingDrafts(const LocalData(apps: [_a, _b])), isEmpty);
  });

  test('textos: idiomas, campos, idiomas nuevos y versión por crear', () {
    final data = LocalData(apps: const [
      _a
    ], listingDrafts: {
      'a': ListingDraft(
        edits: {
          _key(Store.apple, 'es-ES', ListingField.appleDescription):
              const DraftValue(base: 'x', value: 'y'),
          _key(Store.apple, 'es-ES', ListingField.appleKeywords):
              const DraftValue(base: 'x', value: 'y'),
          _key(Store.google, 'es-ES', ListingField.googleTitle):
              const DraftValue(base: 'x', value: 'y'),
        },
        newLocales: const {(Store.apple, 'ja'): 'es-ES'},
        pendingVersion:
            const PendingVersion(platform: 'IOS', versionString: '2.4.0'),
      ),
    });
    expect(pendingDrafts(data), [
      const PendingDraft(
        appId: 'a',
        kind: PendingDraftKind.texts,
        stores: {Store.apple, Store.google},
        locales: 3,
        fields: 3,
        newLocales: 1,
        version: '2.4.0',
      ),
    ]);
  });

  test('capturas: idiomas, ranuras e imágenes del borrador', () {
    final data = LocalData(apps: const [
      _a
    ], screenshots: {
      'a': AppScreenshots(draft: {
        const ShotSlot(Store.apple, 'es-ES', 'IPHONE'): ['i1', 'i2'],
        const ShotSlot(Store.apple, 'ja', 'IPHONE'): ['i1'],
      }),
    });
    expect(pendingDrafts(data), [
      const PendingDraft(
        appId: 'a',
        kind: PendingDraftKind.screenshots,
        stores: {Store.apple},
        locales: 2,
        slots: 2,
        images: 2,
      ),
    ]);
  });

  test('una biblioteca sin borrador no cuenta como pendiente', () {
    final data = LocalData(apps: const [
      _a
    ], screenshots: {
      'a': AppScreenshots(appleAssets: const {'i1': 'as-1'}),
    });
    expect(pendingDrafts(data), isEmpty);
  });

  test('versión en preparación con sus tiendas', () {
    final data = LocalData(apps: const [
      _a,
      _b
    ], releaseDrafts: {
      'b': ReleaseDraft(versionString: '1.8.0', google: true),
      'a': ReleaseDraft(versionString: '2.4.0', applePlatform: 'IOS'),
    });
    expect(pendingDrafts(data), [
      const PendingDraft(
          appId: 'a',
          kind: PendingDraftKind.release,
          stores: {Store.apple},
          version: '2.4.0'),
      const PendingDraft(
          appId: 'b',
          kind: PendingDraftKind.release,
          stores: {Store.google},
          version: '1.8.0'),
    ]);
  });

  test('orden de las apps y por tipo; borradores de apps quitadas fuera', () {
    final data = LocalData(apps: const [
      _b,
      _a
    ], releaseDrafts: {
      'a': ReleaseDraft(versionString: '2.4.0', applePlatform: 'IOS'),
      'gone': ReleaseDraft(versionString: '9.9', google: true),
    }, screenshots: {
      'a': AppScreenshots(draft: {
        const ShotSlot(Store.google, 'es-ES', 'phone'): const <String>[],
      }),
    }, listingDrafts: {
      'b': ListingDraft(newLocales: const {(Store.google, 'fr-FR'): null}),
    });
    final all = pendingDrafts(data);
    expect([
      for (final d in all) (d.appId, d.kind)
    ], [
      ('b', PendingDraftKind.texts),
      ('a', PendingDraftKind.screenshots),
      ('a', PendingDraftKind.release),
    ]);
    // Quitar todas las capturas de una ranura también es un cambio.
    expect(all[1].slots, 1);
    expect(all[1].images, 0);
    expect(pendingDrafts(data, appId: 'a').map((d) => d.kind),
        [PendingDraftKind.screenshots, PendingDraftKind.release]);
  });
}
