import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/pages_support.dart';

// Borrador, simulación y envío de páginas personalizadas (spec
// paginas-personalizadas). Nada llega a una tienda.

LibraryImage _img(String id) => LibraryImage(
    id: id,
    fileName: '$id.png',
    format: 'png',
    width: 1206,
    height: 2622,
    fileSize: 1000,
    hasAlpha: false,
    addedAt: DateTime(2026));

final _library = AppScreenshots(
    library: [_img('a'), _img('b')], appleAssets: const {'a': 'as-a'});

PagesDraft _draft(String id, PageEdit Function(PageEdit) change) =>
    PagesDraft().withPage(id, change);

final _slot = pageShotSlot('en-US', kIphone);

void main() {
  late FakePagesStore store;
  final waits = <Duration>[];

  setUp(() {
    waits.clear();
    store = FakePagesStore()
      ..pages = [
        customPage('p1'),
        customPage('p2', state: 'APPROVED', deepLink: 'app://old'),
      ]
      ..content['p1-v1'] = {
        'en-US': PageLocale(
            id: 'l1',
            promo: 'Old',
            shots: [placement('pl1', image: 'as-x')],
            keywords: const ['one']),
      }
      ..content['p2-v1'] = {
        'en-US': PageLocale(id: 'l2', promo: 'Live', keywords: const ['two']),
      };
  });

  Future<PagesPlan> plan(PagesDraft d) async =>
      planPages(pagesApp, d, _library, await readPagesFor(store, '111', d),
          requests: kPageRequests);

  Future<PagesApplyResult> apply(PagesPlan p, PagesDraft d) =>
      applyPages(pagesApp, p, d, _library,
          requests: kPageRequests,
          store: store,
          bytesOf: (_) async => Uint8List(1000),
          wait: (d) async => waits.add(d));

  group('plan', () {
    test('cada cambio lleva su petición; lo que ya está igual no sale',
        () async {
      final p = await plan(_draft(
          'p1',
          (e) => e
              .withName('Página p1', 'Verano')
              .withDeepLink('', 'app://x')
              .withPromo('en-US', 'Old', 'New')
              .withKeyword('en-US', 'three', on: true, stored: false)
              .withKeyword('en-US', 'one', on: false, stored: true)
              // Alguien ya la asignó desde App Store Connect.
              .withKeyword('en-US', 'zero', on: false, stored: true)));
      expect([
        for (final s in p.steps) s.kind
      ], [
        PageStepKind.name,
        PageStepKind.deepLink,
        PageStepKind.promo,
        PageStepKind.addKeywords,
        PageStepKind.removeKeywords,
      ]);
      expect(p.steps.every((s) => s.ready && !s.live), isTrue);
      final sent = [for (final s in p.steps) ...s.requests];
      expect([
        for (final r in sent) '${r.method} ${r.url.split('/v1/').last}'
      ], [
        'PATCH appCustomProductPages/p1',
        'PATCH appCustomProductPageVersions/p1-v1',
        'PATCH appCustomProductPageLocalizations/l1',
        'POST appCustomProductPageLocalizations/l1/relationships/searchKeywords',
        'DELETE appCustomProductPageLocalizations/l1/relationships/searchKeywords',
      ]);
      expect(p.steps.last.words, ['one']);
      expect(p.sameAs(await plan(_draft('p1', (e) => e))), isFalse);
    });

    test('una versión aprobada solo admite nombre y palabras, con aviso',
        () async {
      final p = await plan(_draft(
          'p2',
          (e) => e
              .withName('Página p2', 'Otro')
              .withDeepLink('app://old', 'app://new')
              .withPromo('en-US', 'Live', 'New')
              .withKeyword('en-US', 'three', on: true, stored: false)
              .withShots(_slot, ['a'])));
      final by = {for (final s in p.steps) s.kind: s};
      expect(by[PageStepKind.name]!.ready, isTrue);
      expect(by[PageStepKind.addKeywords]!.ready, isTrue);
      expect(by[PageStepKind.addKeywords]!.live, isTrue);
      for (final k in [
        PageStepKind.deepLink,
        PageStepKind.promo,
        PageStepKind.shots
      ]) {
        expect(by[k]!.block, PageBlock.locked, reason: k.name);
        expect(by[k]!.requests, isEmpty);
      }
    });

    test('lo que no vale dice por qué', () async {
      Future<PageBlock?> block(PageEdit Function(PageEdit) f,
              [String id = 'p1']) async =>
          (await plan(_draft(id, f))).steps.single.block;
      expect(await block((e) => e.withName('Página p1', ' ')),
          PageBlock.emptyName);
      expect(
          await block((e) => e.withName('Antes', 'Nuevo')), PageBlock.conflict);
      expect(await block((e) => e.withDeepLink('', 'sin esquema')),
          PageBlock.badLink);
      expect(await block((e) => e.withPromo('en-US', 'Old', 'x' * 171)),
          PageBlock.tooLong);
      expect(await block((e) => e.withPromo('en-US', 'Otro', 'x')),
          PageBlock.conflict);
      expect(await block((e) => e.withPromo('fr-FR', '', 'x')),
          PageBlock.noLocale);
      expect(await block((e) => e.withName('a', 'b'), 'zz'), PageBlock.gone);
      expect((await plan(_draft('zz', (e) => e.withName('a', 'b')))).canApply,
          isFalse);
    });
  });

  group('aplicar', () {
    test('un idioma nuevo se crea antes y lo suyo usa su id', () async {
      final fr = pageShotSlot('fr-FR', kIphone);
      final d = _draft(
          'p1',
          (e) => e
              .withLocale('fr-FR', promo: 'Bonjour')
              .withKeyword('fr-FR', 'un', on: true, stored: false)
              .withShots(fr, ['a']));
      final p = await plan(d);
      final r = await apply(p, d);
      expect(r.steps.every((s) => s.ok), isTrue,
          reason: '${r.steps.map((s) => (s.reason, s.error))}');
      expect(store.log.take(3), [
        'POST appCustomProductPageLocalizations',
        'POST appCustomProductPageLocalizations/new1/relationships/searchKeywords',
        'POST appAssetLibraryPlacements',
      ]);
      expect(
          jsonEncode(store.sent[2].body),
          allOf(
              contains('"appCustomProductPageLocalization"'),
              contains('"id":"new1"'),
              contains('"as-a"'),
              isNot(contains('appStoreVersionLocalization'))));
      expect(pagesAfterApply(d, d, p, r).isEmpty, isTrue);
    });

    test('si el idioma no se crea, lo suyo no se envía y sigue pendiente',
        () async {
      store.fail = (w) => w.url.endsWith('appCustomProductPageLocalizations')
          ? ApiException(409, 'no')
          : null;
      final d = _draft(
          'p1',
          (e) => e
              .withLocale('fr-FR', promo: 'Bonjour')
              .withKeyword('fr-FR', 'un', on: true, stored: false)
              .withPromo('en-US', 'Old', 'New'));
      final p = await plan(d);
      final r = await apply(p, d);
      expect([
        for (final s in r.steps) (s.step.kind, s.outcome)
      ], [
        (PageStepKind.locale, PageOutcome.failed),
        (PageStepKind.promo, PageOutcome.ok),
        (PageStepKind.addKeywords, PageOutcome.skipped),
      ]);
      expect(store.sent, hasLength(2));
      final left = pagesAfterApply(d, d, p, r).of('p1');
      expect(left.newLocales, {'fr-FR'});
      expect(left.keywords, {
        'fr-FR': {'un': true}
      });
      expect(left.promo.keys, ['fr-FR']);
    });

    test('sin respuesta no se sabe si se hizo', () async {
      store.fail = (_) => ApiException(503, 'x');
      final d = _draft('p1', (e) => e.withName('Página p1', 'N'));
      final p = await plan(d);
      final r = await apply(p, d);
      expect(r.steps.single.outcome, PageOutcome.unknown);
      expect(pagesAfterApply(d, d, p, r).isEmpty, isFalse);
      final h = pageHistoryEntries(pagesApp, r.steps, DateTime(2026),
              productName: 'x')
          .single;
      expect((h.kind, h.changed, h.failed), ('pages', 0, 0));
      expect(h.details.single['outcome'], 'unknown');
    });

    test('las capturas se suben, sustituyen y quedan en la biblioteca',
        () async {
      final d = _draft('p1', (e) => e.withShots(_slot, ['a', 'b']));
      final p = await plan(d);
      expect(p.steps.single.shots!.toUpload, hasLength(1));
      final r = await apply(p, d);
      expect(r.steps.single.ok, isTrue,
          reason: '${r.steps.single.reason} ${r.steps.single.error}');
      expect(store.uploads, 1);
      expect(r.newAppleAssets.keys, ['b']);
      expect(store.log, contains('DELETE appAssetLibraryPlacements/pl1'));
      expect(store.log.last, 'POST appAssetLibraryPlacementOrderingRequests');
      expect(jsonEncode(store.sent.last.body),
          contains('"appCustomProductPageLocalization"'));
    });

    test('lo editado durante el envío no se pierde', () async {
      final sent = _draft(
          'p1',
          (e) => e
              .withPromo('en-US', 'Old', 'New')
              .withLocale('fr-FR', promo: 'A'));
      final p = await plan(sent);
      final r = await apply(p, sent);
      final now = sent.withPage(
          'p1',
          (e) =>
              e.withPromo('en-US', 'Old', 'Newer').withPromo('fr-FR', '', 'B'));
      final left = pagesAfterApply(now, sent, p, r).of('p1');
      expect(left.newLocales, isEmpty);
      expect(left.promo['en-US']!.value, 'Newer');
      expect(
          (left.promo['fr-FR']!.base, left.promo['fr-FR']!.value), ('A', 'B'));
    });
  });

  group('acciones sueltas', () {
    Future<PageActionResult> create(PageSource source) => createCustomPage(
        createPageAction('111', ' Nueva ', source, kPageRequests), source,
        requests: kPageRequests, store: store, wait: (d) async => waits.add(d));

    test('crear desde la versión de la app completa lo que Apple no copia',
        () async {
      store
        ..appContent = {
          'en-US': PageLocale(id: 'a1', promo: 'Hi', shots: [
            placement('x', image: 'i1'),
            placement('y', image: 'i2')
          ]),
          'es-ES': PageLocale(id: 'a2', promo: 'Hola'),
        }
        ..versions['new1'] = [
          const CustomPageVersion(
              id: 'v9', number: '1', state: 'PREPARE_FOR_SUBMISSION')
        ]
        ..content['v9'] = {'en-US': PageLocale(id: 'n1', promo: 'Hi')};
      final r = await create(const AppVersionPageSource('av1', '2.0'));
      expect(r.pageId, 'new1');
      expect(r.steps.every((s) => s.ok), isTrue);
      expect(waits, [for (final s in kPageCopyDelays) Duration(seconds: s)]);
      expect(store.log, [
        'POST appCustomProductPages',
        'POST appAssetLibraryPlacements',
        'POST appAssetLibraryPlacements',
        'POST appAssetLibraryPlacementOrderingRequests',
        'POST appCustomProductPageLocalizations',
      ]);
    });

    test('crear desde otra página copia el enlace y no las palabras clave',
        () async {
      store
        ..versions['new1'] = [
          const CustomPageVersion(
              id: 'v9', number: '1', state: 'PREPARE_FOR_SUBMISSION')
        ]
        ..content['v9'] = {'en-US': PageLocale(id: 'n1', promo: 'Live')};
      await create(CopyPageSource(store.pages[1]));
      expect(store.log, [
        'POST appCustomProductPages',
        'PATCH appCustomProductPageVersions/v9',
      ]);
      expect(waits, isEmpty);
    });

    test('si no se puede leer el punto de partida no se crea nada', () async {
      final broken = _BrokenStore();
      const source = AppVersionPageSource('av1', '2.0');
      await expectLater(
          createCustomPage(
              createPageAction('111', 'N', source, kPageRequests), source,
              requests: kPageRequests, store: broken),
          throwsA(isA<ApiException>()));
      expect(broken.sent, isEmpty);
    });

    test('una versión nueva conserva enlace, textos y palabras', () async {
      final page = store.pages[1];
      store
        ..versions['p2'] = [
          const CustomPageVersion(
              id: 'v2', number: '2', state: 'PREPARE_FOR_SUBMISSION'),
          ...page.versions,
        ]
        ..content['v2'] = {};
      final r = await startPageVersion(
          newVersionAction(page, kPageRequests), page,
          requests: kPageRequests,
          store: store,
          wait: (d) async => waits.add(d));
      expect(r.steps.every((s) => s.ok), isTrue);
      expect(jsonEncode(store.sent.first.body), contains('app://old'));
      expect(store.log, [
        'POST appCustomProductPageVersions',
        'PATCH appCustomProductPageVersions/v2',
        'POST appCustomProductPageLocalizations',
        'POST appCustomProductPageLocalizations/new3/relationships/searchKeywords',
      ]);
    });

    test('mostrar u ocultar avisa solo si hay algo a la vista', () async {
      final live = visibilityAction(store.pages[1], false, kPageRequests);
      expect(live.steps.single.live, isTrue);
      expect(
          visibilityAction(store.pages[0], false, kPageRequests)
              .steps
              .single
              .live,
          isFalse);
      await sendPageAction(live, store);
      expect(jsonEncode(store.sent.single.body), contains('"visible":false'));
    });

    test('a revisión: crea el borrador si no hay y nunca lo envía', () async {
      final page = store.pages[0];
      Future<void> add(GameReviewTargets t) => addPageToReview(
          pageReviewAction(
              '111', page, pageReviewOptions(t).first, kPageRequests),
          page,
          requests: kPageRequests,
          store: store);
      await add(store.targets);
      expect(
          store.log, ['POST reviewSubmissions', 'POST reviewSubmissionItems']);
      expect(jsonEncode(store.sent.last.body),
          allOf(contains('"id":"new1"'), contains('"id":"p1-v1"')));
      store.sent.clear();
      await add((
        drafts: const [GameReviewDraft(id: 'r7', platform: 'IOS')],
        platforms: const ['IOS']
      ));
      expect(store.log, ['POST reviewSubmissionItems']);
      expect(jsonEncode(store.sent.map((w) => w.body).toList()),
          allOf(contains('"id":"r7"'), isNot(contains('submitted'))));
    });

    test('no se añade a revisión con cambios, publicada o sin idiomas', () {
      final c = store.content['p1-v1']!;
      final p = store.pages[0];
      expect(pageReviewBlock(CustomPageView(p, c, PageEdit())), isNull);
      expect(
          pageReviewBlock(
              CustomPageView(p, c, PageEdit().withName('Página p1', 'x'))),
          PageReviewBlock.pending);
      expect(pageReviewBlock(CustomPageView(store.pages[1], c, PageEdit())),
          PageReviewBlock.notReady);
      expect(pageReviewBlock(CustomPageView(p, const {}, PageEdit())),
          PageReviewBlock.noLocales);
    });
  });

  group('guardado', () {
    final draft = _draft(
        'p1',
        (e) => e
            .withName('A', 'B')
            .withDeepLink('', 'app://x')
            .withLocale('fr-FR', promo: 'Salut')
            .withKeyword('en-US', 'one', on: false, stored: true)
            .withShots(_slot, ['a']));

    test('se guarda y se lee igual', () {
      final data =
          withPagesDraft(LocalData(apps: const [pagesApp]), pagesApp.id, draft);
      final back = LocalData.fromJson(
          jsonDecode(jsonEncode(data.toJson())) as Map<String, dynamic>);
      expect(jsonEncode(back.pageDrafts['p1']!.toJson()),
          jsonEncode(draft.toJson()));
      expect(back.pageDrafts['p1']!.of('p1').shots, {
        _slot: ['a']
      });
      expect(withPagesDraft(back, 'p1', PagesDraft()).pageDrafts, isEmpty);
    });

    test('van con App Store al separar, y vuelven al unir', () {
      final data = LocalData(pageDrafts: {'p1': draft});
      expect(
          data
              .splitListingData('p1', 'g2', store: Store.google)
              .pageDrafts
              .keys,
          ['p1']);
      final split = data.splitListingData('p1', 'g2', store: Store.apple);
      expect(split.pageDrafts.keys, ['g2']);
      expect(split.mergeListingData('p1', 'g2').pageDrafts.keys, ['p1']);
    });

    test('cuenta como pendiente en el Resumen', () {
      final p = pendingDrafts(LocalData(
          apps: const [pagesApp], pageDrafts: {pagesApp.id: draft})).single;
      expect((p.kind, p.items), (PendingDraftKind.pages, 1));
      expect(p.stores, {Store.apple});
    });

    test('volver al valor de la tienda quita el cambio', () {
      final e = PageEdit()
          .withPromo('en-US', 'Old', 'New')
          .withPromo('en-US', 'Old', 'Old')
          .withKeyword('en-US', 'one', on: false, stored: true)
          .withKeyword('en-US', 'one', on: true, stored: true);
      expect(e.isEmpty, isTrue);
    });
  });
}

class _BrokenStore extends FakePagesStore {
  @override
  Future<PageContent> readAppVersionContent(String versionId) async =>
      throw ApiException(500, 'x');
}
