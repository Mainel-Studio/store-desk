import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../l10n.dart';
import '../../local_repositories.dart';
import '../../providers.dart';
import '../versions/screenshots_controller.dart';

/// Lo que se sabe para crear una página.
typedef PageCreateInfo = ({
  List<CustomPage> pages,
  ({String id, String version})? published,
  String? primaryLocale,
});

/// Lo que la persona eligió al crearla.
typedef PageCreateChoice = ({String name, PageSource source});

/// Lo que hace falta para añadir una página a revisión.
typedef PageReviewInfo = ({
  CustomPage? page,
  PageReviewBlock? block,
  GameReviewTargets targets,
});

/// Lo que Páginas hace con el borrador y la tienda, sin interfaz: la página
/// pregunta y enseña diálogos.
class PagesController {
  PagesController(this._ref, this.app, {required this.onSaveError});

  final WidgetRef _ref;
  final LinkedApp app;

  /// No se pudo guardar: ya se ha vuelto a lo de antes y la página avisa.
  final void Function(Object error) onSaveError;

  String get _appId => app.appleAppId!;
  AppRecords<PagesDraft> get _records => _ref.read(pageRecordsProvider);
  ApplePagesStore get _store =>
      _ref.read(customPagesStoreProvider) ??
      (throw StateError('App Store sin cuenta conectada.'));

  PagesDraft draft() => _records.of(app.id) ?? PagesDraft();
  AppScreenshots shots() =>
      _ref.read(screenshotRecordsProvider).of(app.id) ?? AppScreenshots();

  Future<void> update(PagesDraft Function(PagesDraft) change) async {
    try {
      await _records.change(app.id, (d) => change(d ?? PagesDraft()));
    } catch (e) {
      onSaveError(e);
    }
  }

  Future<void> edit(String pageId, PageEdit Function(PageEdit) change) =>
      update((d) => d.withPage(pageId, change));

  /// Añade imágenes a la biblioteca de la app, la misma de Capturas. Devuelve
  /// las nuevas y las que no se pudieron añadir.
  Future<({List<String> added, List<String> bad})> addImages(
      AppLocalizations l) async {
    final before = {for (final i in shots().library) i.id};
    final bad = await ScreenshotsController(_ref, app, onSaveError: onSaveError)
        .addImages(l);
    return (
      added: [
        for (final i in shots().library)
          if (!before.contains(i.id)) i.id
      ],
      bad: bad,
    );
  }

  /// Relee App Store y calcula el plan.
  Future<(PagesPlan, PagesDraft)> computeFresh() async {
    final now = draft();
    final reading = await readPagesFor(_store, _appId, now);
    return (
      planPages(app, now, shots(), reading, requests: kPageRequests),
      now,
    );
  }

  /// El envío del borrador. Lo que hace falta después se toma ya: si la
  /// página se cierra, el historial y el borrador se guardan igual.
  ApplyFlow<(PagesPlan, PagesDraft), PagesApplyResult> applyFlow(
      AppLocalizations l) {
    final store = _store;
    final library = _ref.read(shotLibraryProvider);
    final records = _records;
    final shotRecords = _ref.read(screenshotRecordsProvider);
    final history = _ref.read(historyLogProvider);
    final appRef = app;
    return ApplyFlow(
      read: computeFresh,
      canApply: (p) => p.$1.canApply,
      covers: (confirmed, fresh) => fresh.$1.sameAs(confirmed.$1),
      send: (p, report) => applyPages(appRef, p.$1, p.$2, shots(),
          requests: kPageRequests,
          store: store,
          bytesOf: (img) => library.bytes(appRef.id, img),
          onProgress: report),
      history: (_, r) => pageHistoryEntries(appRef, r.steps, DateTime.now(),
          productName: l.pagesHistoryName(appRef.name)),
      saveHistory: history.add,
      saveDraft: (p, r) async {
        await records.change(appRef.id,
            (d) => pagesAfterApply(d ?? PagesDraft(), p.$2, p.$1, r));
        if (r.newAppleAssets.isNotEmpty) {
          // Una imagen subida no se vuelve a subir, tampoco desde Capturas.
          await shotRecords.change(appRef.id, (s) {
            final now = s ?? AppScreenshots();
            return now.copyWith(
                appleAssets: {...now.appleAssets, ...r.newAppleAssets});
          });
        }
      },
    );
  }

  /// Una acción suelta: leer, confirmar, releer y enviar. No toca el borrador.
  ApplyFlow<P, PageActionResult> _actionFlow<P>(
    AppLocalizations l, {
    required Future<P> Function() read,
    required bool Function(P) canApply,
    required bool Function(P confirmed, P fresh) covers,
    required Future<PageActionResult> Function(P) send,
  }) {
    final history = _ref.read(historyLogProvider);
    final appRef = app;
    return ApplyFlow(
      read: read,
      canApply: canApply,
      covers: covers,
      send: (p, _) => send(p),
      history: (_, r) => pageHistoryEntries(appRef, r.steps, DateTime.now(),
          productName: l.pagesHistoryName(appRef.name)),
      saveHistory: history.add,
      saveDraft: (_, __) async {},
    );
  }

  ApplyFlow<PageCreateInfo, PageActionResult> createFlow(
      AppLocalizations l, PageCreateChoice? Function() choice) {
    final store = _store;
    final id = _appId;
    return _actionFlow(
      l,
      read: () async => (
        pages: await store.readPages(id),
        published: await store.readPublishedVersion(id),
        primaryLocale: await store.readPrimaryLocale(id),
      ),
      canApply: (i) => i.pages.length < kAppleMaxCustomPages,
      covers: (_, now) =>
          now.pages.length < kAppleMaxCustomPages &&
          switch (choice()!.source) {
            BlankPageSource() => true,
            AppVersionPageSource(:final versionId) =>
              now.published?.id == versionId,
            CopyPageSource(:final page) => now.pages
                .any((p) => p.id == page.id && p.latest?.id == page.latest?.id),
          },
      send: (_) {
        final c = choice()!;
        return createCustomPage(
            createPageAction(id, c.name, c.source, kPageRequests), c.source,
            requests: kPageRequests, store: store);
      },
    );
  }

  /// [page] como está ahora en App Store.
  Future<CustomPage?> _now(
          ApplePagesStore store, String id, String pageId) async =>
      (await store.readPages(id)).where((p) => p.id == pageId).firstOrNull;

  ApplyFlow<CustomPage?, PageActionResult> versionFlow(
      AppLocalizations l, CustomPage page) {
    final store = _store;
    final id = _appId;
    return _actionFlow(
      l,
      read: () => _now(store, id, page.id),
      canApply: (p) => p != null && p.canStartVersion,
      covers: (a, b) =>
          b != null && b.canStartVersion && b.latest?.id == a!.latest?.id,
      send: (p) => startPageVersion(newVersionAction(p!, kPageRequests), p,
          requests: kPageRequests, store: store),
    );
  }

  ApplyFlow<CustomPage?, PageActionResult> visibilityFlow(
      AppLocalizations l, CustomPage page, bool visible) {
    final store = _store;
    final id = _appId;
    return _actionFlow(
      l,
      read: () => _now(store, id, page.id),
      canApply: (p) => p != null && p.visible != visible,
      // El aviso confirmado depende de si hay una versión a la vista.
      covers: (a, b) =>
          b != null && b.visible != visible && b.live?.id == a!.live?.id,
      send: (p) =>
          sendPageAction(visibilityAction(p!, visible, kPageRequests), store),
    );
  }

  ApplyFlow<PageReviewInfo, PageActionResult> reviewFlow(AppLocalizations l,
      CustomPage page, GameReviewTarget? Function() target) {
    final store = _store;
    final id = _appId;
    return _actionFlow(
      l,
      read: () async {
        final now = await _now(store, id, page.id);
        final version = now?.latest;
        return (
          page: now,
          block: now == null
              ? PageReviewBlock.notReady
              : pageReviewBlock(CustomPageView(
                  now,
                  version == null
                      ? const {}
                      : await store.readContent(version.id),
                  draft().of(page.id))),
          targets: await store.readReviewTargets(id),
        );
      },
      canApply: (i) => i.block == null,
      covers: (a, b) =>
          b.block == null &&
          b.page?.latest?.id == a.page?.latest?.id &&
          pageReviewOptions(b.targets).any((o) => o.id == target()!.id),
      send: (i) => addPageToReview(
          pageReviewAction(id, i.page!, target()!, kPageRequests), i.page!,
          requests: kPageRequests, store: store),
    );
  }

  /// Vuelve a leer las páginas y lo que se tenga abierto.
  void reread() {
    _ref.invalidate(customPagesProvider(app.id));
    _ref.invalidate(pageContentProvider);
  }
}
