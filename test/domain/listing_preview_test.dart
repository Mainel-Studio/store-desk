import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';
// reconcile no sale del barril público: se usa para reproducir a mano lo que
// hacía la pantalla antes de compartir la función.

// T013-01: la simulación de la app y la de CLI/MCP salen de una sola función.

const _app = LinkedApp(
  id: 'a1',
  name: 'Orbit',
  appleAppId: '1',
  googlePackage: 'com.orbit',
);

AppleListingSnapshot _apple({String name = 'Orbit'}) => AppleListingSnapshot(
      editableInfo:
          const AppleInfoRef(id: 'i1', state: 'PREPARE_FOR_SUBMISSION'),
      editableVersion: const AppleVersionRef(
          id: 'v1',
          platform: 'IOS',
          versionString: '1.0',
          state: 'PREPARE_FOR_SUBMISSION'),
      platforms: const ['IOS'],
      platform: 'IOS',
      locales: {
        'es-ES': AppleLocaleTexts(
          infoLocId: 'il',
          versionLocId: 'vl',
          values: {
            ListingField.appleName: name,
            ListingField.appleDescription: 'Descripción',
          },
        ),
      },
    );

GoogleListingSnapshot _google({String title = 'Orbit G'}) =>
    GoogleListingSnapshot(defaultLanguage: 'es-ES', locales: {
      'es-ES': {
        ListingField.googleTitle: title,
        ListingField.googleShortDescription: 'Corta',
        ListingField.googleFullDescription: 'Larga',
      },
    });

DraftKey _k(String l, ListingField f) =>
    DraftKey(store: Store.apple, platform: 'IOS', locale: l, field: f);
DraftKey _g(String l, ListingField f) =>
    DraftKey(store: Store.google, platform: null, locale: l, field: f);

/// Lo que hacía `computeListingPlan` de la pantalla antes de compartirlo.
ListingPlan _legacyPlan(
    ListingDraft pruned, AppleListingSnapshot? a, GoogleListingSnapshot? g) {
  return reconcile(
    planListingChanges(
        requests: kListingRequests, _app, apple: a, google: g, draft: pruned),
    apple: a,
    google: g,
  );
}

void main() {
  test('una edición que ya iguala a la tienda se poda y no genera pasos', () {
    final draft = ListingDraft()
        .withEdit(_g('es-ES', ListingField.googleTitle), 'viejo', 'Orbit G');
    final out = previewListingPlan(
        requests: kListingRequests, _app, google: _google(), draft: draft);
    expect(out.draft.edits, isEmpty);
    expect(out.plan.steps, isEmpty);
    expect(out.plan.conflicts, isEmpty);
    expect(out.skipped, isEmpty);
  });

  test('lo que la consola cambió es un conflicto y no un paso', () {
    final draft = ListingDraft()
        .withEdit(_k('es-ES', ListingField.appleName), 'Orbit', 'Orbit Pro');
    final out = previewListingPlan(
        requests: kListingRequests,
        _app,
        apple: _apple(name: 'Otro'),
        draft: draft);
    expect(out.plan.steps, isEmpty);
    expect(out.plan.conflicts.single.key, _k('es-ES', ListingField.appleName));
    expect(out.plan.conflicts.single.current, 'Otro');
    expect(out.plan.conflicts.single.mine, 'Orbit Pro');
  });

  test('un obligatorio vacío sin tocar en un idioma nuevo es missingRequired',
      () {
    final draft = ListingDraft().withNewLocale(Store.apple, 'fr-FR', null);
    final out = previewListingPlan(
        requests: kListingRequests, _app, apple: _apple(), draft: draft);
    expect(
      out.missing,
      [
        ListingSkip(
          key: _k('fr-FR', ListingField.appleDescription),
          reason: 'missingRequired: ${ListingField.appleDescription.name}',
        ),
        ListingSkip(
          key: _k('fr-FR', ListingField.appleName),
          reason: 'missingRequired: ${ListingField.appleName.name}',
        ),
      ],
    );
    expect(out.skipped, [...out.plan.skipped, ...out.missing]);
  });

  test(
      'da lo mismo que la composición que usaba la pantalla (poda, plan, '
      'reconcile, obligatorios)', () {
    final draft = ListingDraft()
        .withEdit(_k('es-ES', ListingField.appleName), 'Orbit', 'Orbit Pro')
        .withEdit(
            _k('es-ES', ListingField.appleDescription), 'Descripción', 'Nueva')
        .withEdit(_g('es-ES', ListingField.googleTitle), 'viejo', 'Orbit G')
        .withEdit(_g('es-ES', ListingField.googleShortDescription), 'Corta',
            'Otra corta')
        .withNewLocale(Store.apple, 'fr-FR', null);
    final a = _apple(name: 'Cambiado');
    final g = _google();
    final out = previewListingPlan(
        requests: kListingRequests, _app, apple: a, google: g, draft: draft);
    final pruned = pruneUnchanged(draft, apple: a, google: g);
    expect(out.draft.edits, pruned.edits);
    expect(out.plan, _legacyPlan(pruned, a, g));
    expect(out.plan.steps, isNotEmpty);
    expect(out.plan.conflicts, isNotEmpty);
    expect(out.missing, isNotEmpty);
  });
}
