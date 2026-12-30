import 'dart:typed_data';

import '../core/api_exception.dart';
import '../core/custom_pages.dart';
import '../core/game_services.dart' show GameReviewTargets;
import '../core/listing_text.dart';
import '../core/local_data.dart';
import '../core/models.dart';
import '../core/screenshots.dart';
import '../core/write_progress.dart';
import '../ports/custom_page_writing.dart';
import '../ports/screenshot_writing.dart';
import 'game_review.dart' show GameReviewTarget;
import 'screenshot_service.dart';

// Páginas de producto personalizadas de App Store (spec
// paginas-personalizadas). Los cambios de una página se guardan como borrador
// y se simulan o aplican juntos; crear una página, preparar otra versión,
// mostrarla u ocultarla y añadirla a un borrador de envío son acciones
// sueltas, cada una con su confirmación. Nada de aquí envía a revisión.

/// Qué hace un paso.
enum PageStepKind {
  // Del borrador, en el orden en que se envían.
  name,
  deepLink,
  locale,
  promo,
  addKeywords,
  removeKeywords,
  shots,
  // Acciones sueltas.
  create,
  version,
  visible,
  reviewDraft,
  review,
}

/// Por qué un paso no se envía.
enum PageBlock {
  /// La página ya no está en App Store Connect.
  gone,

  /// La versión no se puede cambiar: está publicada o en revisión.
  locked,

  /// La tienda cambió desde que se empezó a editar.
  conflict,
  emptyName,
  tooLong,
  badLink,

  /// Es de un idioma que la página no tiene.
  noLocale,

  /// Algo de las capturas no vale: ver [PageStep.shots].
  shots,
}

class PageStep {
  PageStep({
    required this.kind,
    this.pageId = '',
    this.page = '',
    this.locale,
    this.from = '',
    this.to = '',
    List<String> words = const [],
    this.shots,
    this.block,
    this.live = false,
    List<WriteRequest> requests = const [],
  })  : words = List.unmodifiable(words),
        requests = List.unmodifiable(requests);

  final PageStepKind kind;
  final String pageId;

  /// El nombre de la página.
  final String page;
  final String? locale;
  final String from;
  final String to;

  /// Las palabras que se asignan o se quitan.
  final List<String> words;

  /// La ranura de capturas, cuando [kind] es `shots`.
  final ShotSlotPlan? shots;
  final PageBlock? block;

  /// Cambia lo que ven los clientes sin pasar por revisión.
  final bool live;

  /// Lo que se enviará. Lo que aún no existe lleva `<id>`; las capturas no
  /// lo enseñan: dependen de lo que devuelva cada subida.
  final List<WriteRequest> requests;

  bool get ready => block == null;

  String toText() => [
        kind.name,
        pageId,
        locale,
        from,
        to,
        words.join(','),
        shots?.toText(),
        block?.name,
        live,
        for (final r in requests) r.toText(),
      ].join('|');
}

class PagesPlan {
  PagesPlan(List<PageStep> steps, this.states)
      : steps = List.unmodifiable(steps);
  final List<PageStep> steps;

  /// Lo que hay en la tienda para las capturas, por página.
  final Map<String, AppleShotsState> states;

  bool get canApply => steps.any((s) => s.ready);

  /// Lo mismo, sobre la misma lectura.
  bool sameAs(PagesPlan other) =>
      steps.map((s) => s.toText()).join('\n') ==
      other.steps.map((s) => s.toText()).join('\n');
}

/// La lectura que necesita el plan.
typedef PagesReading = ({
  List<CustomPage> pages,

  /// Por id de página: lo de su última versión.
  Map<String, PageContent> content,
  List<AppleShotGroup> groups,
});

/// Lee lo justo para [draft].
Future<PagesReading> readPagesFor(
    ApplePagesStore store, String appleAppId, PagesDraft draft) async {
  final pages = await store.readPages(appleAppId);
  final content = <String, PageContent>{};
  for (final p in pages) {
    final v = p.latest;
    if (v != null && draft.pages.containsKey(p.id)) {
      content[p.id] = await store.readContent(v.id);
    }
  }
  final shots = draft.pages.values.any((e) => e.shots.isNotEmpty);
  return (
    pages: pages,
    content: content,
    groups: shots ? await store.readPageShotGroups() : const <AppleShotGroup>[],
  );
}

const _newId = '<id>';

/// Lo de Capturas para una página: su borrador con la biblioteca de la app.
AppScreenshots _shotsOf(AppScreenshots library, PageEdit edit) =>
    library.copyWith(draft: edit.shots);

/// Compara el borrador con lo leído. Solo calcula.
PagesPlan planPages(
  LinkedApp app,
  PagesDraft draft,
  AppScreenshots library,
  PagesReading now, {
  required ApplePageRequests requests,
}) {
  final steps = <PageStep>[];
  final states = <String, AppleShotsState>{};
  final byId = {for (final p in now.pages) p.id: p};
  for (final MapEntry(key: id, value: edit) in draft.pages.entries) {
    final page = byId[id];
    if (page == null) {
      steps.add(PageStep(
          kind: PageStepKind.name,
          pageId: id,
          page: edit.name?.base ?? id,
          block: PageBlock.gone));
      continue;
    }
    final view = CustomPageView(page, now.content[id] ?? const {}, edit);
    final version = page.latest;
    final editable = version?.editable ?? false;
    void add(PageStepKind kind,
        {String? locale,
        String from = '',
        String to = '',
        List<String> words = const [],
        ShotSlotPlan? shots,
        PageBlock? block,
        bool live = false,
        List<WriteRequest> requests = const []}) {
      steps.add(PageStep(
          kind: kind,
          pageId: id,
          page: page.name,
          locale: locale,
          from: from,
          to: to,
          words: words,
          shots: shots,
          block: block,
          live: live,
          requests: block == null ? requests : const []));
    }

    /// Lo que la tienda tiene ahora no es de lo que se partió.
    PageBlock? moved(DraftValue v, String stored) =>
        v.base == stored ? null : PageBlock.conflict;

    if (edit.name case final v? when v.value != page.name) {
      add(PageStepKind.name,
          from: page.name,
          to: v.value,
          block: v.value.trim().isEmpty
              ? PageBlock.emptyName
              : moved(v, page.name),
          requests: [requests.patchPage(id, name: v.value.trim())]);
    }
    if (edit.deepLink case final v? when v.value != view.storedDeepLink) {
      add(PageStepKind.deepLink,
          from: view.storedDeepLink,
          to: v.value,
          block: !editable
              ? PageBlock.locked
              : v.value.isNotEmpty && !validDeepLink(v.value)
                  ? PageBlock.badLink
                  : moved(v, view.storedDeepLink),
          requests: [
            if (version != null)
              requests.patchVersion(version.id, deepLink: v.value.trim())
          ]);
    }
    for (final l in edit.newLocales) {
      // Si alguien ya lo añadió, queda solo cambiar su texto.
      if (!view.isNewLocale(l)) continue;
      final promo = view.promo(l);
      add(PageStepKind.locale,
          locale: l,
          to: promo,
          block: !editable
              ? PageBlock.locked
              : listingLength(promo) > kApplePagePromoLimit
                  ? PageBlock.tooLong
                  : null,
          requests: [
            if (version != null) requests.createLocale(version.id, l, promo)
          ]);
    }
    PageBlock? localeBlock(String l) =>
        view.isNewLocale(l) && !edit.newLocales.contains(l)
            ? PageBlock.noLocale
            : null;
    for (final MapEntry(key: l, value: v) in edit.promo.entries) {
      if (view.isNewLocale(l) && edit.newLocales.contains(l)) continue;
      final stored = view.storedPromo(l);
      if (v.value == stored) continue;
      add(PageStepKind.promo,
          locale: l,
          from: stored,
          to: v.value,
          block: localeBlock(l) ??
              (!editable
                  ? PageBlock.locked
                  : listingLength(v.value) > kApplePagePromoLimit
                      ? PageBlock.tooLong
                      : moved(v, stored)),
          requests: [
            if (view.content[l] case final x?)
              requests.patchLocale(x.id, v.value)
          ]);
    }
    for (final l in edit.keywords.keys) {
      final change = edit.keywords[l]!;
      final locId = view.content[l]?.id ?? _newId;
      // Un idioma nuevo que no se puede crear tampoco lleva palabras.
      final block = localeBlock(l) ??
          (view.isNewLocale(l) && !editable ? PageBlock.locked : null);
      final live = page.published && (version?.approved ?? false);
      final on = [
        for (final e in change.entries)
          if (e.value && !view.hasKeyword(l, e.key)) e.key
      ]..sort();
      final off = [
        for (final e in change.entries)
          if (!e.value && view.hasKeyword(l, e.key)) e.key
      ]..sort();
      if (on.isNotEmpty) {
        add(PageStepKind.addKeywords,
            locale: l,
            words: on,
            block: block,
            live: live,
            requests: [requests.addKeywords(locId, on)]);
      }
      if (off.isNotEmpty) {
        add(PageStepKind.removeKeywords,
            locale: l,
            words: off,
            block: block,
            live: live,
            requests: [requests.removeKeywords(locId, off)]);
      }
    }
    if (edit.shots.isNotEmpty) {
      final state = states[id] = AppleShotsState(
        versionId: version?.id ?? '',
        versionString: version?.number ?? '',
        platform: 'IOS',
        editable: editable,
        localeIds: {
          for (final l in view.locales) l: view.content[l]?.id ?? '$_newId$l'
        },
        groups: now.groups,
        placements: {
          for (final e in view.content.values) e.id: e.shots,
        },
      );
      for (final s
          in planScreenshots(app, _shotsOf(library, edit), apple: state)
              .slots) {
        if (s.status == ShotSlotStatus.unchanged) continue;
        add(PageStepKind.shots,
            locale: s.slot.locale,
            shots: s,
            block: s.status != ShotSlotStatus.blocked
                ? null
                : editable
                    ? PageBlock.shots
                    : PageBlock.locked);
      }
    }
  }
  return PagesPlan(steps, states);
}

// ------------------------------------------------------------------ Envío

enum PageOutcome { ok, failed, unknown, skipped }

class PageStepResult {
  const PageStepResult(this.step, this.outcome, {this.reason, this.error});
  final PageStep step;
  final PageOutcome outcome;

  /// Un código de `ShotSlotResult.reason`, `noLocale` o `noImageId`.
  final String? reason;
  final ApiException? error;
  bool get ok => outcome == PageOutcome.ok;
}

class PagesApplyResult {
  const PagesApplyResult(this.steps, {this.newAppleAssets = const {}});
  final List<PageStepResult> steps;

  /// Imágenes subidas: van a la biblioteca de la app, como en Capturas.
  final Map<String, String> newAppleAssets;
}

PageStepResult _failed(PageStep s, Object e, {String? reason}) {
  final err = e is ApiException ? e : ApiException(0, '$e');
  // Sin respuesta o con un fallo de la tienda no se sabe si lo hizo.
  final unknown = err.status == 0 || err.status >= 500;
  return PageStepResult(s, unknown ? PageOutcome.unknown : PageOutcome.failed,
      reason: reason, error: err);
}

String _idOf(Map<String, dynamic> r) {
  final id = (r['data'] as Map?)?['id'];
  if (id is! String || id.isEmpty) {
    throw ApiException(0, 'La tienda no devolvió el id de lo creado.');
  }
  return id;
}

AppleShotOps _shotOps(ApplePagesStore store, String appleAppId) => AppleShotOps(
      libraryId: () => store.assetLibraryId(appleAppId),
      send: store.send,
      upload: store.upload,
      readAsset: store.readLibraryImage,
      readPlacements: store.readPagePlacements,
    );

/// Envía lo que se puede del plan. Un fallo en un paso no frena los demás,
/// salvo los que necesitan un idioma que no se pudo crear.
Future<PagesApplyResult> applyPages(
  LinkedApp app,
  PagesPlan plan,
  PagesDraft draft,
  AppScreenshots library, {
  required ApplePageRequests requests,
  required ApplePagesStore store,
  required Future<Uint8List> Function(LibraryImage) bytesOf,
  Future<void> Function(Duration) wait = Future.delayed,
  WriteProgressFn? onProgress,
}) async {
  final ready = [
    for (final s in plan.steps)
      if (s.ready) s
  ];
  int units(PageStep s) => s.shots == null ? 1 : shotSlotUnits(s.shots!);
  final meter =
      WriteProgressMeter(ready.fold(0, (n, s) => n + units(s)), onProgress);
  final out = <PageStepResult>[];
  // (página, idioma) → id del idioma recién creado; null si falló.
  final created = <(String, String), String?>{};
  final assets = {...library.appleAssets};
  final newAssets = <String, String>{};
  var done = 0;
  for (final s in ready) {
    meter.at(store: Store.apple, locale: s.locale, target: s.page);
    final key = (s.pageId, s.locale ?? '');
    final newLocale = created.containsKey(key);
    if (newLocale && created[key] == null) {
      out.add(PageStepResult(s, PageOutcome.skipped, reason: 'noLocale'));
    } else if (s.shots case final slot?) {
      final state = plan.states[s.pageId]!;
      final locId = created[key] ?? state.localeIds[s.locale]!;
      final start = done;
      final r = await applyScreenshots(
        app,
        _shotsOf(library, draft.of(s.pageId)).copyWith(appleAssets: assets),
        ShotPlan([slot]),
        requests:
            ShotRequests(apple: requests.shots, google: const _NoGoogleShots()),
        apple: AppleShotsState(
          versionId: state.versionId,
          versionString: state.versionString,
          platform: state.platform,
          editable: state.editable,
          localeIds: {...state.localeIds, s.locale!: locId},
          groups: state.groups,
          placements: state.placements,
        ),
        bytesOf: bytesOf,
        appleOps: _shotOps(store, app.appleAppId!),
        wait: wait,
        onProgress: (p) => meter.advanceTo(start + p.done),
      );
      assets.addAll(r.newAppleAssets);
      newAssets.addAll(r.newAppleAssets);
      final x = r.slots.single;
      out.add(switch (x.outcome) {
        ShotOutcome.ok => PageStepResult(s, PageOutcome.ok),
        ShotOutcome.failed when x.error != null =>
          _failed(s, x.error!, reason: x.reason),
        ShotOutcome.failed ||
        ShotOutcome.conflict =>
          PageStepResult(s, PageOutcome.failed, reason: x.reason),
        ShotOutcome.skipped =>
          PageStepResult(s, PageOutcome.skipped, reason: x.reason),
      });
    } else {
      // En un idioma recién creado, la petición lleva ya su id.
      final fresh = created[key];
      final list = fresh == null
          ? s.requests
          : [
              if (s.kind == PageStepKind.addKeywords)
                requests.addKeywords(fresh, s.words)
              else if (s.kind == PageStepKind.removeKeywords)
                requests.removeKeywords(fresh, s.words)
            ];
      try {
        Map<String, dynamic> response = const {};
        for (final w in list) {
          response = await store.send(w);
        }
        if (s.kind == PageStepKind.locale) created[key] = _idOf(response);
        out.add(PageStepResult(s, PageOutcome.ok));
      } catch (e) {
        if (s.kind == PageStepKind.locale) created[key] = null;
        out.add(_failed(s, e));
      }
    }
    meter.advanceTo(done += units(s));
  }
  meter.finish();
  return PagesApplyResult(out, newAppleAssets: newAssets);
}

/// Una página no tiene nada de Google.
class _NoGoogleShots implements GoogleShotRequests {
  const _NoGoogleShots();
  Never _no() => throw UnsupportedError('Google Play no tiene estas páginas.');
  @override
  WriteRequest insertEdit(String pkg) => _no();
  @override
  WriteRequest deleteAllShots(
          String pkg, String editId, String locale, String type) =>
      _no();
  @override
  WriteRequest validate(String pkg, String editId) => _no();
  @override
  WriteRequest commit(String pkg, String editId) => _no();
}

/// El borrador sin lo aplicado ni lo que ya estaba igual en la tienda. Lo que
/// se editó mientras tanto se queda.
PagesDraft pagesAfterApply(
    PagesDraft now, PagesDraft sent, PagesPlan plan, PagesApplyResult r) {
  var out = now;
  // De lo enviado, lo que no salió en el plan ya estaba igual.
  for (final MapEntry(key: id, value: edit) in sent.pages.entries) {
    final steps = [
      for (final s in plan.steps)
        if (s.pageId == id) s
    ];
    if (steps.any((s) => s.block == PageBlock.gone)) continue;
    bool pending(bool Function(PageStep) of) => steps
        .any((s) => of(s) && !r.steps.any((x) => identical(x.step, s) && x.ok));
    out = out.withPage(id, (e) {
      if (e.name == edit.name && !pending((s) => s.kind == PageStepKind.name)) {
        e = e.withoutName();
      }
      if (e.deepLink == edit.deepLink &&
          !pending((s) => s.kind == PageStepKind.deepLink)) {
        e = e.withoutDeepLink();
      }
      for (final l in edit.newLocales) {
        if (pending((s) => s.kind == PageStepKind.locale && s.locale == l)) {
          continue;
        }
        final v = e.promo[l];
        final wasSent =
            steps.any((s) => s.kind == PageStepKind.locale && s.locale == l);
        // Alguien lo añadió antes: su texto fue un cambio normal.
        final promoDone =
            !pending((s) => s.kind == PageStepKind.promo && s.locale == l);
        if (v == null || (v == edit.promo[l] && promoDone)) {
          e = e.localeCreated(l);
        } else {
          // Ya existe en la tienda, con otro texto: queda el cambio.
          final base = wasSent ? edit.promo[l]?.value ?? '' : v.base;
          e = e.localeCreated(l).withPromo(l, base, v.value);
        }
      }
      for (final MapEntry(key: l, value: v) in edit.promo.entries) {
        if (edit.newLocales.contains(l)) continue;
        if (e.promo[l] == v &&
            !pending((s) => s.kind == PageStepKind.promo && s.locale == l)) {
          e = e.withPromo(l, '', '');
        }
      }
      for (final MapEntry(key: l, value: words) in edit.keywords.entries) {
        for (final on in const [true, false]) {
          final kind =
              on ? PageStepKind.addKeywords : PageStepKind.removeKeywords;
          if (pending((s) => s.kind == kind && s.locale == l)) continue;
          e = e.withoutKeywords(l, [
            for (final w in words.entries)
              if (w.value == on && e.keywords[l]?[w.key] == on) w.key
          ]);
        }
      }
      for (final MapEntry(key: slot, value: ids) in edit.shots.entries) {
        if (e.shots[slot]?.join('|') == ids.join('|') &&
            !pending((s) => s.shots?.slot == slot)) {
          e = e.withoutShots(slot);
        }
      }
      return e;
    });
  }
  return out;
}

// --------------------------------------------------------- Acciones sueltas

/// Lo que se va a hacer y con qué página.
class PageAction {
  const PageAction(this.steps);
  final List<PageStep> steps;
  String toText() => steps.map((s) => s.toText()).join('\n');
}

/// Crear una página.
PageAction createPageAction(String appleAppId, String name, PageSource source,
        ApplePageRequests requests) =>
    PageAction([
      PageStep(
          kind: PageStepKind.create,
          page: name.trim(),
          to: name.trim(),
          requests: [requests.createPage(appleAppId, name.trim(), source)]),
    ]);

/// Preparar otra versión de una página aprobada: la publicada sigue a la
/// vista, con la misma dirección, hasta que Apple apruebe la nueva.
PageAction newVersionAction(CustomPage page, ApplePageRequests requests) =>
    PageAction([
      PageStep(
          kind: PageStepKind.version,
          pageId: page.id,
          page: page.name,
          requests: [
            requests.createVersion(page.id, deepLink: page.latest?.deepLink)
          ]),
    ]);

PageAction visibilityAction(
        CustomPage page, bool visible, ApplePageRequests requests) =>
    PageAction([
      PageStep(
          kind: PageStepKind.visible,
          pageId: page.id,
          page: page.name,
          to: '$visible',
          live: page.live != null,
          requests: [requests.patchPage(page.id, visible: visible)]),
    ]);

/// Lo que pasó y la página de la que se trata.
class PageActionResult {
  const PageActionResult(this.steps, {this.pageId});
  final List<PageStepResult> steps;
  final String? pageId;
}

/// Las esperas antes de completar lo copiado: Apple puede tardar en copiar.
const kPageCopyDelays = [2, 4];

/// Crea una página y completa lo que Apple no copie de [source].
Future<PageActionResult> createCustomPage(
  PageAction action,
  PageSource source, {
  required ApplePageRequests requests,
  required ApplePagesStore store,
  Future<void> Function(Duration) wait = Future.delayed,
}) async {
  final step = action.steps.single;
  // El punto de partida se lee antes de crear nada: si falla, no se envía.
  final from = switch (source) {
    BlankPageSource() => const <String, PageLocale>{},
    AppVersionPageSource(:final versionId) =>
      await store.readAppVersionContent(versionId),
    CopyPageSource(:final page) => page.latest == null
        ? const <String, PageLocale>{}
        : await store.readContent(page.latest!.id),
  };
  final String id;
  try {
    id = _idOf(await store.send(step.requests.single));
  } catch (e) {
    return PageActionResult([_failed(step, e)]);
  }
  final out = [PageStepResult(step, PageOutcome.ok)];
  try {
    var version = (await store.readVersions(id)).firstOrNull;
    final link =
        source is CopyPageSource ? source.page.latest?.deepLink ?? '' : '';
    if (version == null) {
      final w = requests.createVersion(id, deepLink: link);
      final made = PageStep(
          kind: PageStepKind.version,
          pageId: id,
          page: step.page,
          requests: [w]);
      try {
        await store.send(w);
        out.add(PageStepResult(made, PageOutcome.ok));
      } catch (e) {
        out.add(_failed(made, e));
        return PageActionResult(out, pageId: id);
      }
      version = (await store.readVersions(id)).firstOrNull;
    }
    if (version != null && source is! BlankPageSource) {
      out.addAll(await _complete(version, from,
          pageId: id,
          page: step.page,
          deepLink: link,
          // Cada palabra clave debe llevar a una sola página.
          keywords: false,
          requests: requests,
          store: store,
          wait: wait));
    }
  } catch (e) {
    out.add(_failed(
        PageStep(kind: PageStepKind.version, pageId: id, page: step.page), e));
  }
  return PageActionResult(out, pageId: id);
}

/// Crea otra versión y completa lo que Apple no copie de la anterior.
Future<PageActionResult> startPageVersion(
  PageAction action,
  CustomPage page, {
  required ApplePageRequests requests,
  required ApplePagesStore store,
  Future<void> Function(Duration) wait = Future.delayed,
}) async {
  final step = action.steps.single;
  final before = page.latest;
  // Lo de la anterior se lee antes de crear nada: si falla, no se envía.
  final PageContent from =
      before == null ? const {} : await store.readContent(before.id);
  try {
    await store.send(step.requests.single);
  } catch (e) {
    return PageActionResult([_failed(step, e)], pageId: page.id);
  }
  final out = [PageStepResult(step, PageOutcome.ok)];
  try {
    final version = (await store.readVersions(page.id))
        .where((v) => v.id != before?.id && v.editable)
        .firstOrNull;
    if (version == null) {
      throw ApiException(0, 'App Store no enseña aún la versión nueva.');
    }
    out.addAll(await _complete(version, from,
        pageId: page.id,
        page: page.name,
        deepLink: before?.deepLink ?? '',
        keywords: true,
        requests: requests,
        store: store,
        wait: wait));
  } catch (e) {
    out.add(_failed(
        PageStep(kind: PageStepKind.locale, pageId: page.id, page: page.name),
        e));
  }
  return PageActionResult(out, pageId: page.id);
}

/// Apple no documenta qué copia: se mira lo que hay y se añade lo que falte.
/// Nunca quita ni cambia nada que ya esté.
Future<List<PageStepResult>> _complete(
  CustomPageVersion version,
  PageContent from, {
  required String pageId,
  required String page,
  required String deepLink,
  required bool keywords,
  required ApplePageRequests requests,
  required ApplePagesStore store,
  required Future<void> Function(Duration) wait,
}) async {
  bool misses(PageContent now) => from.entries.any((e) {
        final x = now[e.key];
        return x == null ||
            (x.promo.isEmpty && e.value.promo.isNotEmpty) ||
            (x.shots.isEmpty && e.value.shots.isNotEmpty) ||
            (keywords && x.keywords.isEmpty && e.value.keywords.isNotEmpty);
      });
  var now = await store.readContent(version.id);
  for (final s in kPageCopyDelays) {
    if (!misses(now)) break;
    await wait(Duration(seconds: s));
    now = await store.readContent(version.id);
  }

  final out = <PageStepResult>[];
  Future<Map<String, dynamic>?> run(PageStep s) async {
    try {
      Map<String, dynamic> r = const {};
      for (final w in s.requests) {
        r = await store.send(w);
      }
      out.add(PageStepResult(s, PageOutcome.ok));
      return r;
    } catch (e) {
      out.add(_failed(s, e));
      return null;
    }
  }

  PageStep step(PageStepKind kind, List<WriteRequest> w,
          {String? locale, String to = '', List<String> words = const []}) =>
      PageStep(
          kind: kind,
          pageId: pageId,
          page: page,
          locale: locale,
          to: to,
          words: words,
          requests: w);

  if (deepLink.isNotEmpty && (version.deepLink ?? '').isEmpty) {
    await run(step(PageStepKind.deepLink,
        [requests.patchVersion(version.id, deepLink: deepLink)],
        to: deepLink));
  }
  for (final MapEntry(key: l, value: old) in from.entries) {
    final there = now[l];
    var id = there?.id;
    if (id == null) {
      final r = await run(step(PageStepKind.locale,
          [requests.createLocale(version.id, l, old.promo)],
          locale: l, to: old.promo));
      id = (r?['data'] as Map?)?['id'] as String?;
      if (id == null) continue;
    } else if (there!.promo.isEmpty && old.promo.isNotEmpty) {
      await run(step(PageStepKind.promo, [requests.patchLocale(id, old.promo)],
          locale: l, to: old.promo));
    }
    if (keywords &&
        (there?.keywords.isEmpty ?? true) &&
        old.keywords.isNotEmpty) {
      await run(step(
          PageStepKind.addKeywords, [requests.addKeywords(id, old.keywords)],
          locale: l, words: old.keywords));
    }
    if ((there?.shots.isEmpty ?? true) && old.shots.isNotEmpty) {
      out.addAll(await _copyShots(id, l, old.shots,
          pageId: pageId, page: page, requests: requests, store: store));
    }
  }
  return out;
}

/// Coloca en un idioma las mismas imágenes de la biblioteca, por tamaño.
Future<List<PageStepResult>> _copyShots(
  String localeId,
  String locale,
  List<AppleShotPlacement> shots, {
  required String pageId,
  required String page,
  required ApplePageRequests requests,
  required ApplePagesStore store,
}) async {
  final groups = <String, List<AppleShotPlacement>>{};
  for (final p in shots) {
    (groups[p.group] ??= []).add(p);
  }
  final out = <PageStepResult>[];
  for (final MapEntry(key: group, value: list) in groups.entries) {
    final step = PageStep(
      kind: PageStepKind.shots,
      pageId: pageId,
      page: page,
      locale: locale,
      shots: ShotSlotPlan(
          slot: pageShotSlot(locale, group),
          want: [for (final p in list) p.imageId ?? '?'],
          current: const [],
          status: ShotSlotStatus.change),
    );
    if (list.any((p) => p.imageId == null)) {
      out.add(PageStepResult(step, PageOutcome.skipped, reason: 'noImageId'));
      continue;
    }
    try {
      final ids = <String>[];
      for (final p in list) {
        ids.add(_idOf(await store.send(requests.shots.createPlacement(
            localeId, group, p.imageId!,
            placementType: kAppleScreenshot))));
      }
      if (ids.length > 1) {
        await store.send(requests.shots.orderPlacements(localeId, group, ids));
      }
      out.add(PageStepResult(step, PageOutcome.ok));
    } catch (e) {
      out.add(_failed(step, e));
    }
  }
  return out;
}

/// Muestra u oculta una página.
Future<PageActionResult> sendPageAction(
    PageAction action, ApplePagesStore store) async {
  final out = <PageStepResult>[];
  for (final s in action.steps) {
    try {
      for (final w in s.requests) {
        await store.send(w);
      }
      out.add(PageStepResult(s, PageOutcome.ok));
    } catch (e) {
      out.add(_failed(s, e));
      break;
    }
  }
  return PageActionResult(out, pageId: action.steps.firstOrNull?.pageId);
}

// --------------------------------------------------------------- Revisión

/// Por qué una página no se puede añadir a un borrador de envío.
enum PageReviewBlock {
  /// Tiene cambios sin aplicar.
  pending,

  /// Su última versión no está preparada: publicada o ya en un envío.
  notReady,

  /// No tiene ningún idioma.
  noLocales,
}

PageReviewBlock? pageReviewBlock(CustomPageView v) => !v.edit.isEmpty
    ? PageReviewBlock.pending
    : !(v.page.latest?.editable ?? false)
        ? PageReviewBlock.notReady
        : v.content.isEmpty
            ? PageReviewBlock.noLocales
            : null;

/// Los borradores que hay o, si no hay ninguno, uno nuevo de iOS. Un borrador
/// sin enviar no se puede borrar con la API: no se crean de más.
List<GameReviewTarget> pageReviewOptions(GameReviewTargets t) => [
      for (final d in t.drafts) GameReviewTarget.existing(d),
      if (t.drafts.isEmpty) const GameReviewTarget.create('IOS'),
    ];

PageAction pageReviewAction(String appleAppId, CustomPage page,
        GameReviewTarget target, ApplePageRequests requests) =>
    PageAction([
      if (target.draft == null)
        PageStep(
            kind: PageStepKind.reviewDraft,
            pageId: page.id,
            page: page.name,
            requests: [requests.createReviewDraft(appleAppId, 'IOS')]),
      PageStep(
          kind: PageStepKind.review,
          pageId: page.id,
          page: page.name,
          requests: [
            requests.addToReviewDraft(
                target.draft?.id ?? _newId, page.latest!.id)
          ]),
    ]);

/// Añade la versión al borrador elegido. No lo envía a revisión.
Future<PageActionResult> addPageToReview(
  PageAction action,
  CustomPage page, {
  required ApplePageRequests requests,
  required ApplePagesStore store,
}) async {
  final out = <PageStepResult>[];
  String? draftId;
  for (final s in action.steps) {
    try {
      final made = s.kind == PageStepKind.review && draftId != null
          ? requests.addToReviewDraft(draftId, page.latest!.id)
          : s.requests.single;
      final r = await store.send(made);
      if (s.kind == PageStepKind.reviewDraft) draftId = _idOf(r);
      out.add(PageStepResult(s, PageOutcome.ok));
    } catch (e) {
      out.add(_failed(s, e));
      break;
    }
  }
  return PageActionResult(out, pageId: page.id);
}

// -------------------------------------------------- Historial y guardado

/// Guarda (o quita, si queda vacío) el borrador de páginas de [appId].
LocalData withPagesDraft(LocalData d, String appId, PagesDraft? p) =>
    d.copyWith(
        pageDrafts: p == null || p.isEmpty
            ? (Map.of(d.pageDrafts)..remove(appId))
            : {...d.pageDrafts, appId: p});

/// La entrada del historial, o ninguna si no se envió nada.
List<HistoryEntry> pageHistoryEntries(
    LinkedApp app, List<PageStepResult> steps, DateTime now,
    {required String productName}) {
  final sent = [
    for (final s in steps)
      if (s.outcome != PageOutcome.skipped) s
  ];
  if (sent.isEmpty) return const [];
  int count(PageOutcome o) => sent.where((s) => s.outcome == o).length;
  return [
    HistoryEntry(
      date: now,
      appId: app.id,
      productKey: 'pages',
      productName: productName,
      store: Store.apple,
      changed: count(PageOutcome.ok),
      failed: count(PageOutcome.failed),
      kind: 'pages',
      details: [
        for (final s in sent)
          {
            'store': Store.apple.name,
            'step': s.step.kind.name,
            'title': s.step.page,
            if (s.step.locale != null) 'locale': s.step.locale,
            if (s.step.from.isNotEmpty) 'before': s.step.from,
            if (s.step.to.isNotEmpty) 'after': s.step.to,
            if (s.step.words.isNotEmpty) 'words': s.step.words.join(', '),
            if (s.step.shots case final x?) ...{
              'slot': x.slot.slot,
              'before': '${x.current.length}',
              'after': '${x.want.length}',
            },
            'ok': s.outcome == PageOutcome.unknown ? null : s.ok,
            if (s.outcome == PageOutcome.unknown) 'outcome': 'unknown',
            'message': [
              if (s.reason != null) s.reason!,
              if (s.error != null) s.error!.message,
            ].join(' · '),
          },
      ],
    ),
  ];
}
