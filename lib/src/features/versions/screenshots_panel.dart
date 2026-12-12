import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/shot_library.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../design_system/write_progress_view.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'screenshots_copy_dialog.dart';
import 'screenshots_locale_view.dart';
import 'screenshots_matrix.dart';
import 'screenshots_pieces.dart';
import 'versions_page.dart' show versionPlatformLabel;

/// «Capturas» (spec gestion-de-versiones, fase 5, solo imágenes): biblioteca
/// propia de imágenes, borrador por tienda, idioma y dispositivo, y
/// Simular / Aplicar. Google Play pide confirmación aparte para enviar.
///
/// Se abre en la matriz de todos los idiomas (rediseño, fase 1); una
/// casilla abre su editor. La barra de lo pendiente se ve en las dos.
class ScreenshotsPanel extends ConsumerStatefulWidget {
  const ScreenshotsPanel({
    super.key,
    required this.app,
    this.onClose,
    this.initialKind,
    this.initialLocale,
    this.initialStore,
  });
  final LinkedApp app;

  /// Vuelve a la pantalla que abrió el panel. Null cuando el panel es la
  /// sección entera: entonces no hay a dónde volver.
  final VoidCallback? onClose;

  /// Tipo con el que se abre la matriz ('shots', cabecera o búsqueda de App
  /// Store o un tipo promocional de Google); si no está, «Capturas».
  final String? initialKind;

  /// Con un idioma, se abre directamente su vista (desde «Idiomas que piden
  /// atención» de Versiones), en [initialStore] si se da.
  final String? initialLocale;
  final Store? initialStore;

  @override
  ConsumerState<ScreenshotsPanel> createState() => _ScreenshotsPanelState();
}

class _ScreenshotsPanelState extends ConsumerState<ScreenshotsPanel> {
  LinkedApp get app => widget.app;
  bool get _hasApple => app.appleAppId != null;
  bool get _hasGoogle => app.googlePackage?.isNotEmpty ?? false;

  /// La tienda que se ve, en la matriz y en un idioma: una tabla, una
  /// tienda. Un tipo promocional de Google abre en Google Play.
  late Store? _store = widget.initialStore ??
      (kGooglePromoTypes.contains(widget.initialKind) ? Store.google : null);
  String? _platform;
  late String? _locale = widget.initialLocale;

  /// La casilla que se abrió desde la matriz.
  ShotSlot? _opened;

  /// Filas marcadas en la matriz.
  Set<String> _selected = const {};

  /// Columnas que se ven en la matriz (para «Dejar como en la tienda»).
  List<ShotMatrixColumn> _matrixColumns = const [];

  /// Estado de cada casilla de la matriz (la del último build).
  ShotCellStatus Function(ShotSlot) _matrixCell =
      (_) => const ShotCellStatus(ShotCellKind.absent);

  /// Enseñar también los tamaños antiguos de App Store (y TV y Wear de
  /// Google) en la matriz.
  bool _allDevices = false;

  /// Se ve el editor de una casilla; si no, la matriz.
  late bool _detail = widget.initialLocale != null;

  /// Tipo de la matriz: 'shots', cabecera o búsqueda de App Store, o un
  /// tipo promocional de Google.
  late String _matrixKind = widget.initialKind ?? 'shots';

  AppScreenshots _shots() =>
      ref.read(localDataProvider).valueOrNull?.screenshots[app.id] ??
      AppScreenshots();

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Cambia lo guardado ahora; si no se puede guardar, vuelve a lo de antes.
  Future<void> _update(AppScreenshots Function(AppScreenshots) change) async {
    try {
      await ref.read(localDataProvider.notifier).mutateOrRevert((d) =>
          withScreenshots(
              d, app.id, change(d.screenshots[app.id] ?? AppScreenshots())));
    } catch (e) {
      if (!mounted) return;
      _snack(context.l10n.listingSaveError(errorText(context.l10n, e)));
    }
  }

  // ------------------------------------------------------------ Biblioteca

  Future<void> _addImages() async {
    final l = context.l10n;
    final library = ref.read(shotLibraryProvider);
    final files = await ref.read(shotFilePickerProvider)();
    if (files.isEmpty) return;
    final added = <LibraryImage>[];
    final bad = <String>[];
    for (final f in files) {
      try {
        added.add(await library.add(
            app.id, f.name, await f.readAsBytes(), DateTime.now()));
      } on NotAnImage {
        bad.add(f.name);
      } catch (e) {
        bad.add('${f.name} (${errorText(l, e)})');
      }
    }
    if (added.isNotEmpty) {
      await _update((s) => added.fold(s, (a, img) => a.withImage(img)));
    }
    if (bad.isNotEmpty) _snack(l.shotsNotImages(bad.join(', ')));
  }

  Future<void> _removeImage(LibraryImage img) async {
    final l = context.l10n;
    final used = _shots().draft.values.any((ids) => ids.contains(img.id));
    if (used) {
      final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(l.shotsRemoveTitle(img.fileName)),
              content: Text(l.shotsRemoveBody),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(l.cancel)),
                FilledButton(
                    key: const ValueKey('shots-remove-confirm'),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(l.shotsRemove)),
              ],
            ),
          ) ??
          false;
      if (!ok) return;
    }
    await _update((s) => s.withoutImage(img.id));
    await ref.read(shotLibraryProvider).remove(app.id, img);
  }

  // ------------------------------------------------------------ Plan

  Future<T> _progress<T>(String label, Future<T> Function() work) async {
    final nav = Navigator.of(context, rootNavigator: true);
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: DeskSpace.md),
            Flexible(child: Text(label)),
          ]),
        ),
      ),
    ));
    try {
      return await work();
    } finally {
      nav.pop();
    }
  }

  String? _currentPlatform() {
    final platforms =
        ref.read(appleVersionsProvider(app.id)).valueOrNull?.applePlatforms ??
            const <String>[];
    return platforms.contains(_platform) ? _platform : platforms.firstOrNull;
  }

  /// Relee las tiendas con borrador y calcula el plan.
  Future<(ShotPlan, AppleShotsState?)> _computeFresh() async {
    final shots = _shots();
    final stores = {for (final s in shots.draft.keys) s.store};
    AppleShotsState? apple;
    GoogleShotsSnapshot? google;
    if (stores.contains(Store.apple) && _hasApple) {
      apple = await ref
          .refresh(appleShotsProvider((app.id, _currentPlatform())).future);
    }
    if (stores.contains(Store.google) && _hasGoogle) {
      // Solo las ranuras con borrador: el plan no mira otras, y cada ranura
      // es una consulta a la cuota diaria de Google.
      final listing = await ref.read(googleListingProvider(app.id).future);
      final err = listing.googleError;
      if (err != null) throw err;
      final langs = listing.google?.locales.keys.toList() ?? const <String>[];
      google = await ref
          .read(screenshotOpsProvider)
          .readGoogle(app.googlePackage!, googleDraftSlots(shots, langs));
    }
    return (
      planScreenshots(app, shots, apple: apple, google: google),
      apple,
    );
  }

  void _showError(Object e) => _snack(errorText(context.l10n, e));

  Future<void> _simulate() async {
    final ShotPlan plan;
    try {
      (plan, _) = await _progress(context.l10n.releaseReading, _computeFresh);
    } catch (e) {
      _showError(e);
      return;
    }
    if (!mounted) return;
    await _showPlan(plan);
  }

  Future<void> _showPlan(ShotPlan plan) {
    final l = context.l10n;
    final shots = _shots();
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('shots-plan-dialog'),
        title: Text(l.releaseSimulateTitle),
        content: SizedBox(
          width: 720,
          height: 480,
          child: SelectionArea(
            child: ListView(children: [
              Text(l.simulationNothingSent),
              const SizedBox(height: DeskSpace.sm),
              ShotPlanView(plan: plan, shots: shots),
            ]),
          ),
        ),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
        ],
      ),
    );
  }

  Future<bool> _confirm(ShotPlan plan) async {
    final l = context.l10n;
    final shots = _shots();
    final hasGoogle = plan.changes.any((s) => s.slot.store == Store.google);
    final hasApple = plan.changes.any((s) => s.slot.store == Store.apple);
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            key: const ValueKey('shots-confirm-dialog'),
            title: Text(l.shotsConfirmTitle(app.name)),
            content: SizedBox(
              width: 720,
              height: 520,
              child: SelectionArea(
                child: ListView(children: [
                  Text(
                      hasGoogle
                          ? l.shotsGoogleStageNote
                          : l.shotsApplyAppleNote,
                      style: TextStyle(color: DeskStatus.of(ctx).warning)),
                  const SizedBox(height: DeskSpace.sm),
                  ShotPlanView(plan: plan, shots: shots),
                ]),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l.cancel)),
              FilledButton(
                  key: const ValueKey('shots-confirm-apply'),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(hasGoogle && !hasApple
                      ? l.shotsGoogleStageAction
                      : l.apply)),
            ],
          ),
        ) ??
        false;
  }

  Future<bool> _confirmGoogleReview(
    ShotPlan original,
    AppScreenshots staged,
  ) async {
    if (!mounted) return false;
    final l = context.l10n;
    final plan = ShotPlan(
        original.changes.where((s) => s.slot.store == Store.google).toList());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('shots-google-review-dialog'),
        title: Text('${app.name} · ${l.shotsGoogleReviewAction}'),
        content: SizedBox(
          width: 720,
          height: 480,
          child: ListView(children: [
            Text(l.shotsGoogleStageReady),
            const SizedBox(height: DeskSpace.sm),
            Text(l.shotsConfirmNote),
            const SizedBox(height: DeskSpace.sm),
            ShotPlanView(plan: plan, shots: staged),
          ]),
        ),
        actions: [
          TextButton(
            key: const ValueKey('shots-google-keep-draft'),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.shotsGoogleKeepDraft),
          ),
          FilledButton(
            key: const ValueKey('shots-google-send-review'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.shotsGoogleReviewAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return false;
    // Un borrador modificado en paralelo no es el que se ha confirmado.
    if (!plan.changes
        .every((s) => listEquals(_shots().draft[s.slot], s.want))) {
      _snack(l.releaseStoreChanged);
      return false;
    }
    return true; // El dominio comprueba la caducidad justo antes del commit.
  }

  Future<void> _apply() async {
    final l = context.l10n;
    // Lo que hace falta después se toma ya: si la página se cierra, el
    // historial y el borrador se guardan igual.
    final ops = ref.read(screenshotOpsProvider);
    final library = ref.read(shotLibraryProvider);
    final store = ref.read(localDataProvider.notifier);
    final appRef = app;
    final platform = _currentPlatform();

    // El borrador con el que se envió y la lectura de App Store de ese
    // momento: el avance y el resultado los necesitan.
    AppScreenshots? used;
    AppleShotsState? freshApple;

    final flow = ApplyFlow<(ShotPlan, AppleShotsState?), ShotApplyResult>(
      read: _computeFresh,
      canApply: (r) => r.$1.canApply,
      // Lo que se envía tiene que ser exactamente lo confirmado.
      covers: (confirmed, fresh) => fresh.$1 == confirmed.$1,
      send: (r, report) {
        final (plan, apple) = r;
        freshApple = apple;
        final shots = used = _shots();
        return applyScreenshots(
          appRef,
          shots,
          plan,
          requests: kShotRequests,
          apple: apple,
          bytesOf: (img) => library.bytes(appRef.id, img),
          appleOps: _hasApple ? ops.apple(appRef.appleAppId!) : null,
          googleOps: _hasGoogle ? ops.google(appRef.googlePackage!) : null,
          confirmGoogle: (_) => _confirmGoogleReview(plan, shots),
          onProgress: report,
        );
      },
      history: (_, res) => screenshotHistoryEntries(appRef, res, DateTime.now(),
          productName: l.shotsHistoryName(appRef.name),
          describe: (r) => shotIssueText(l, r, used!)),
      saveHistory: store.addHistory,
      saveDraft: (r, res) => store.mutateOrRevert((d) => withScreenshots(
          d,
          appRef.id,
          screenshotsAfterApply(
              d.screenshots[appRef.id] ?? AppScreenshots(), r.$1, res))),
    );

    final ApplyOutcome<(ShotPlan, AppleShotsState?), ShotApplyResult> outcome;
    try {
      outcome = await flow.run(
        reading: (work) => _progress(l.releaseReading, work),
        confirm: (r) async => mounted && await _confirm(r.$1) && mounted,
        sending: (confirmed, work) => runWithWriteProgress(
          context,
          title: confirmed.$1.changes.any((s) => s.slot.store == Store.google)
              ? l.shotsGoogleStageAction
              : l.shotsSendingTitle,
          note: _hasApple ? l.shotsSendingNote : null,
          units: l.writeProgressImages,
          detail: (p) => shotProgressLine(l, p, freshApple),
          work: work,
        ),
      );
    } catch (e) {
      _showError(e);
      return;
    }
    if (!mounted) return;
    switch (outcome) {
      case ApplyDeclined():
        return;
      case ApplyNothingToSend(:final plan):
        await _showPlan(plan.$1);
      case ApplyStoreChanged():
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(l.releaseStoreChanged),
            actions: [
              FilledButton(
                  onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
            ],
          ),
        );
      case ApplySent(:final result):
        final warnings = [
          if (outcome.historyError != null)
            l.historySaveError('${outcome.historyError}'),
          if (outcome.draftError != null)
            l.listingSaveError(errorText(l, outcome.draftError!)),
        ];
        await _showResult(result, used!, warnings);
        if (!mounted) return;
        ref.invalidate(appleShotsProvider((appRef.id, platform)));
        ref.invalidate(googleShotsProvider(appRef.id));
    }
  }

  Future<void> _showResult(
      ShotApplyResult r, AppScreenshots shots, List<String> warnings) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final status = DeskStatus.of(context);
    Widget row(String title, bool? ok, String detail) => Padding(
          padding: const EdgeInsets.symmetric(vertical: DeskSpace.xxs),
          child: Text(
            detail.isEmpty ? title : '$title: $detail',
            style: TextStyle(
                color: ok == true
                    ? status.success
                    : ok == false
                        ? theme.colorScheme.error
                        : status.warning),
          ),
        );
    final rows = <Widget>[
      for (final s in r.slots)
        row(
            shotSlotLine(l, s.plan.slot),
            s.outcome == ShotOutcome.ok
                ? true
                : s.outcome == ShotOutcome.failed
                    ? false
                    : null,
            [
              switch (s.outcome) {
                ShotOutcome.ok => l.listingStatusApplied,
                ShotOutcome.failed => l.listingStatusFailed(
                    s.error == null ? '' : errorText(l, s.error!)),
                ShotOutcome.conflict => l.listingStatusConflict,
                ShotOutcome.skipped => l.listingStatusSkipped(''),
              },
              if (s.reason == 'googleReviewNotConfirmed')
                l.shotsGoogleKeptDraft
              else if (s.reason != null)
                shotIssueText(l, s.reason!, shots),
            ].where((x) => x.trim().isNotEmpty).join(' · ')),
      if (r.googleCleanupError != null)
        row(Store.google.label, false, errorText(l, r.googleCleanupError!)),
      for (final w in warnings) row(w, false, ''),
    ];
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('shots-result-dialog'),
        title: Text(l.releaseResultTitle),
        content: SizedBox(
            width: 720,
            height: 420,
            child: SelectionArea(child: ListView(children: rows))),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Vista

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final local = ref.watch(localDataProvider).valueOrNull;
    final shots = local?.screenshots[app.id] ?? AppScreenshots();
    final stores = [
      if (_hasApple) Store.apple,
      if (_hasGoogle) Store.google,
    ];
    final store = stores.contains(_store) ? _store! : stores.firstOrNull;

    final platforms =
        ref.watch(appleVersionsProvider(app.id)).valueOrNull?.applePlatforms ??
            const <String>[];
    final platform =
        platforms.contains(_platform) ? _platform : platforms.firstOrNull;

    final detail = _detail && store != null;
    final pending = shotPendingSummary(shots);
    final empty = shots.draft.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            key: const ValueKey('screenshots-panel'),
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, DeskSpace.sm, DeskSpace.xl, DeskSpace.xl),
            children: [
              if (detail)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey('shots-to-matrix'),
                    onPressed: () => setState(() => _detail = false),
                    icon:
                        const Icon(Icons.arrow_back, size: DeskSize.smallIcon),
                    label: Text(l.shotsAllLocales),
                  ),
                )
              else if (widget.onClose != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey('shots-back'),
                    onPressed: widget.onClose,
                    icon:
                        const Icon(Icons.arrow_back, size: DeskSize.smallIcon),
                    label: Text(l.releaseBack),
                  ),
                ),
              // Como sección entera, la página ya lleva el título.
              if (detail || widget.onClose != null)
                Text(l.shotsTitle(app.name),
                    style: detail
                        ? Theme.of(context).textTheme.bodySmall
                        : Theme.of(context).textTheme.titleMedium),
              if (!detail) ...[
                if (widget.onClose != null)
                  const SizedBox(height: DeskSpace.xs),
                Text(l.shotsIntro),
              ],
              const SizedBox(height: DeskSpace.lg),
              if (store == null)
                Text(l.shotsNoStore)
              else if (!detail)
                _matrix(shots, stores, store, platforms, platform)
              else
                _localeView(shots, store, platforms, platform),
            ],
          ),
        ),
        if (!detail && _selected.isNotEmpty) _selectionBar(),
        DeskPendingBar(
          summary: empty ? null : _pendingText(pending),
          byStore: {
            for (final s in Store.values)
              if (shotPendingSummary(shots, store: s) case final p
                  when !p.isEmpty)
                s: _pendingText(p),
          },
          emptyText: l.shotsPendingNone,
          onDiscard:
              empty ? null : () => _update((s) => s.copyWith(draft: const {})),
          onSimulate: empty ? null : _simulate,
          onApply: empty ? null : _apply,
          discardKey: const ValueKey('shots-discard'),
          simulateKey: const ValueKey('shots-simulate'),
          applyKey: const ValueKey('shots-apply'),
        ),
      ],
    );
  }

  /// «2 idiomas, 2 ranuras, 3 imágenes».
  String _pendingText(ShotPendingSummary p) {
    final l = context.l10n;
    return [
      l.shotsPendingLocales(p.locales),
      l.shotsPendingSlots(p.slots),
      l.shotsPendingImages(p.images),
    ].join(', ');
  }

  // ------------------------------------------------------------ Un idioma

  Widget _localeView(AppScreenshots shots, Store store, List<String> platforms,
      String? platform) {
    final appleAsync =
        _hasApple ? ref.watch(appleShotsProvider((app.id, platform))) : null;
    final googleAsync =
        _hasGoogle ? ref.watch(googleShotsProvider(app.id)) : null;
    final locales = shotLocales(shots,
        apple: appleAsync?.valueOrNull,
        google: googleAsync?.valueOrNull,
        stores: {
          if (_hasApple) Store.apple,
          if (_hasGoogle) Store.google,
        });
    final locale = locales.contains(_locale) ? _locale! : locales.firstOrNull;
    if (locale == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (appleAsync != null)
          ..._appleNotices(appleAsync, platforms, platform),
        if (googleAsync != null) ..._googleNotices(googleAsync),
        Text(context.l10n.shotsNoLocales),
      ]);
    }
    return ShotsLocaleView(
      app: app,
      shots: shots,
      locales: locales,
      locale: locale,
      store: store,
      apple: appleAsync,
      google: googleAsync,
      appleNotices: appleAsync == null
          ? const []
          : _appleNotices(appleAsync, platforms, platform),
      googleNotices:
          googleAsync == null ? const [] : _googleNotices(googleAsync),
      initialSlot: _opened,
      onLocale: (v) => setState(() => _locale = v),
      onStore: (v) => setState(() => _store = v),
      onUpdate: _update,
      onAddImages: _addImages,
      onRemoveImage: _removeImage,
      onCopy: _copyFromGroup,
    );
  }

  // ------------------------------------------------------------ Copiar

  /// Lo que el diálogo de copiar necesita de cada tienda vinculada.
  List<ShotCopyStore> _copyStores(AppScreenshots shots) {
    final l = context.l10n;
    List<String> drafts(Store s) => {
          for (final k in shots.draft.keys)
            if (k.store == s) k.locale
        }.toList()
          ..sort();
    final apple = _hasApple
        ? ref.read(appleShotsProvider((app.id, _currentPlatform()))).valueOrNull
        : null;
    final google =
        _hasGoogle ? ref.read(googleShotsProvider(app.id)).valueOrNull : null;
    return [
      if (_hasApple)
        ShotCopyStore(
          store: Store.apple,
          version: apple?.versionString,
          locales: apple == null
              ? drafts(Store.apple)
              : (apple.localeIds.keys.toList()..sort()),
          slots: [
            if (apple != null)
              for (final type in kApplePlacementTypes)
                for (final g in sortAppleShotGroups([
                  for (final g in apple.groups)
                    if (g.placementType == type) g
                ]))
                  ShotCopySlot(g.slotId, appleGroupTitle(l, g),
                      main: g.main && !g.creative),
          ],
          inStore: (loc, slot) => apple?.localeIds.containsKey(loc) ?? false
              ? apple!.inSlot(loc, slot).length
              : 0,
        ),
      if (_hasGoogle)
        ShotCopyStore(
          store: Store.google,
          locales: google == null
              ? drafts(Store.google)
              : ({for (final k in google.shots.keys) k.$1}.toList()..sort()),
          slots: [
            for (final t in kGoogleImageTypes)
              ShotCopySlot(t, googleShotTypeLabel(l, t),
                  main: _kGoogleMainTypes.contains(t)),
          ],
          inStore: (loc, slot) => google?.of(loc, slot).length ?? 0,
        ),
    ];
  }

  Future<bool> _copy(ShotCopyRequest? request) async {
    if (request == null) return false;
    await _update((s) => request.apply(s).shots);
    return true;
  }

  /// «Copiar a otros idiomas…» de un grupo de la vista de un idioma.
  Future<void> _copyFromGroup(ShotSlot slot) async {
    final shots = _shots();
    await _copy(await showShotsCopyDialog(context,
        shots: shots,
        stores: _copyStores(shots),
        store: slot.store,
        from: slot.locale,
        slots: {slot.slot}));
  }

  /// «Copiar capturas desde otro idioma…» de la selección de la matriz.
  Future<void> _copyToSelection() async {
    final shots = _shots();
    final stores = _copyStores(shots);
    if (stores.isEmpty) return;
    final withDraft = stores
        .where((s) => shots.draft.keys.any((k) => k.store == s.store))
        .firstOrNull;
    final done = await _copy(await showShotsCopyDialog(context,
        shots: shots,
        stores: stores,
        store: (withDraft ?? stores.first).store,
        targets: _selected,
        pickSource: true));
    if (done && mounted) setState(() => _selected = const {});
  }

  /// «Dejar como en la tienda» de la selección: quita del borrador lo de
  /// los idiomas marcados en las columnas que se ven.
  Future<void> _leaveSelection() async {
    final l = context.l10n;
    final columns = _matrixColumns;
    final keys = [
      for (final k in _shots().draft.keys)
        if (_selected.contains(k.locale) &&
            columns.any((c) => c.store == k.store && c.slot == k.slot))
          k
    ];
    if (keys.isEmpty) {
      _snack(l.shotsSelLeaveNothing);
      return;
    }
    final locales = {for (final k in keys) k.locale}.toList()..sort();
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l.shotsSelLeaveTitle),
            content: Text(l.shotsSelLeaveBody(keys.length, locales.join(', '))),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l.cancel)),
              FilledButton(
                  key: const ValueKey('shots-sel-leave-confirm'),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.shotsLeaveAsStore)),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    await _update((s) => keys.fold(s, (a, k) => a.withoutSlot(k)));
    if (mounted) setState(() => _selected = const {});
  }

  /// «Vaciar ranura…» de la selección: deja vacía una columna en los
  /// idiomas marcados. Al aplicar se quitan de la tienda las que haya.
  Future<void> _emptySelection() async {
    final l = context.l10n;
    final columns = _matrixColumns;
    if (columns.isEmpty) return;
    final locales = _selected.toList()..sort();
    var pick = columns.first;
    final chosen = await showDialog<ShotMatrixColumn>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: Text(l.shotsSelEmptyTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.shotsSelEmptyBody(locales.length, locales.join(', '))),
                const SizedBox(height: DeskSpace.sm),
                RadioGroup<ShotMatrixColumn>(
                  groupValue: pick,
                  onChanged: (v) => setInner(() => pick = v ?? pick),
                  child: Column(children: [
                    for (final (i, c) in columns.indexed)
                      RadioListTile<ShotMatrixColumn>(
                        key: ValueKey('shots-sel-empty-$i'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: c,
                        title: Text(
                            '${c.store.label} · ${c.label.replaceAll('\n', ' · ')}'),
                      ),
                  ]),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
            FilledButton(
                key: const ValueKey('shots-sel-empty-confirm'),
                onPressed: () => Navigator.pop(ctx, pick),
                child: Text(l.shotsSelEmpty)),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    // Solo los idiomas que la tienda tiene: con imágenes en la tienda, la
    // ranura queda vacía; sin ninguna, basta con quitar lo del borrador.
    final empty = <ShotSlot>[];
    final drop = <ShotSlot>[];
    for (final loc in locales) {
      final slot = ShotSlot(chosen.store, loc, chosen.slot);
      final cell = _matrixCell(slot);
      if (cell.kind == ShotCellKind.absent || cell.inStore == null) continue;
      if (cell.inStore! > 0) {
        empty.add(slot);
      } else if (cell.inDraft != null) {
        drop.add(slot);
      }
    }
    if (empty.isEmpty && drop.isEmpty) {
      _snack(l.shotsSelEmptyNothing);
      return;
    }
    await _update((s) => drop.fold(
        empty.fold(s, (a, k) => a.withSlot(k, const [])),
        (a, k) => a.withoutSlot(k)));
    if (mounted) setState(() => _selected = const {});
  }

  Widget _selectionBar() {
    final l = context.l10n;
    final theme = Theme.of(context);
    return DecoratedBox(
      key: const ValueKey('shots-selection-bar'),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        border:
            Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: DeskSpace.xl, vertical: DeskSpace.xs),
        child: Wrap(
          spacing: DeskSpace.xs,
          runSpacing: DeskSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l.shotsSelected(_selected.length),
                style: theme.textTheme.titleSmall
                    ?.copyWith(color: theme.colorScheme.onSecondaryContainer)),
            OutlinedButton(
              key: const ValueKey('shots-sel-copy'),
              onPressed: _copyToSelection,
              child: Text(l.shotsSelCopy),
            ),
            OutlinedButton(
              key: const ValueKey('shots-sel-leave'),
              onPressed: _leaveSelection,
              child: Text(l.shotsLeaveAsStore),
            ),
            OutlinedButton(
              key: const ValueKey('shots-sel-empty'),
              onPressed: _emptySelection,
              child: Text(l.shotsSelEmpty),
            ),
            TextButton(
              key: const ValueKey('shots-sel-clear'),
              onPressed: () => setState(() => _selected = const {}),
              child: Text(l.shotsSelClear),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Matriz

  /// Abre la vista del idioma de una casilla de la matriz.
  void _open(ShotSlot s) => setState(() {
        _store = s.store;
        _locale = s.locale;
        _opened = s;
        _detail = true;
      });

  Widget _matrix(AppScreenshots shots, List<Store> stores, Store store,
      List<String> platforms, String? platform) {
    final l = context.l10n;
    final appleAsync =
        _hasApple ? ref.watch(appleShotsProvider((app.id, platform))) : null;
    final apple = appleAsync?.valueOrNull;
    final googleAsync =
        _hasGoogle ? ref.watch(googleShotsProvider(app.id)) : null;
    final google = googleAsync?.valueOrNull;

    // Solo los tipos de la tienda que se ve.
    final kinds = [
      'shots',
      if (store == Store.apple)
        for (final k in [kAppleHeader, kAppleSearch])
          if (apple?.groups.any((g) => g.placementType == k) ?? false) k,
      if (store == Store.google) ...kGooglePromoTypes,
    ];
    final kind = kinds.contains(_matrixKind) ? _matrixKind : 'shots';
    final googlePromo = kGooglePromoTypes.contains(kind);

    // Columnas de App Store: los grupos del tipo, como en el editor.
    var hidden = false;
    final appleColumns = <ShotMatrixColumn>[];
    if (store == Store.apple && apple != null && !googlePromo) {
      final type = kind == 'shots' ? kAppleScreenshot : kind;
      for (final g in sortAppleShotGroups([
        for (final g in apple.groups)
          if (g.placementType == type) g
      ])) {
        final used = shots.draft.keys
                .any((k) => k.store == Store.apple && k.slot == g.slotId) ||
            apple.localeIds.keys
                .any((loc) => apple.inSlot(loc, g.slotId).isNotEmpty);
        if (!_allDevices && !g.main && !used) {
          hidden = true;
          continue;
        }
        appleColumns.add(ShotMatrixColumn(Store.apple, g.slotId,
            _columnLabel(appleDeviceName(l, g, g.id), g.required)));
      }
    }

    // Columnas de Google Play: los tipos de captura o el promocional.
    final googleColumns = <ShotMatrixColumn>[];
    if (store == Store.google && (kind == 'shots' || googlePromo)) {
      for (final t in googlePromo ? [kind] : kGoogleShotTypes) {
        final used = shots.draft.keys
                .any((k) => k.store == Store.google && k.slot == t) ||
            (google?.shots.entries
                    .any((e) => e.key.$2 == t && e.value.isNotEmpty) ??
                false);
        if (!googlePromo &&
            !_allDevices &&
            !_kGoogleMainTypes.contains(t) &&
            !used) {
          hidden = true;
          continue;
        }
        googleColumns
            .add(ShotMatrixColumn(Store.google, t, googleShotTypeLabel(l, t)));
      }
    }

    _matrixColumns = [...appleColumns, ...googleColumns];
    _matrixCell = (s) => shotCellStatus(s, shots, apple: apple, google: google);
    final matrixStores = [
      if (appleColumns.isNotEmpty)
        ShotMatrixStore(Store.apple, VersionScope.version, appleColumns,
            version: apple?.versionString),
      if (googleColumns.isNotEmpty)
        ShotMatrixStore(Store.google, VersionScope.app, googleColumns),
    ];

    String pendingNote(Store s) {
      final n = shots.draft.keys.where((k) => k.store == s).length;
      return n == 0 ? l.shotsStoreUpToDate : l.shotsStorePending(n);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // La tienda primero: todo lo de debajo es solo de ella.
      if (stores.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.md),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: DeskStoreSelector(
              key: const ValueKey('shots-matrix-stores'),
              selected: store,
              onSelected: (s) => setState(() {
                _store = s;
                _selected = const {};
              }),
              options: [
                for (final s in stores)
                  DeskStoreOption(s,
                      note: pendingNote(s),
                      key: ValueKey('shots-matrix-store-${s.name}')),
              ],
            ),
          ),
        ),
      if (store == Store.apple && appleAsync != null)
        ..._appleNotices(appleAsync, platforms, platform),
      if (store == Store.google && googleAsync != null)
        ..._googleNotices(googleAsync),
      if (kinds.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.md),
          child:
              Wrap(spacing: DeskSpace.xs, runSpacing: DeskSpace.xs, children: [
            for (final k in kinds)
              ChoiceChip(
                key: ValueKey('shots-kind-$k'),
                label: Text(switch (k) {
                  'shots' => l.shotsKindScreenshots,
                  kAppleHeader || kAppleSearch => appleKindLabel(l, k),
                  // La tienda ya está elegida arriba: no se repite.
                  _ => googleShotTypeLabel(l, k),
                }),
                selected: k == kind,
                onSelected: (_) => setState(() => _matrixKind = k),
              ),
          ]),
        ),
      if (kind == kAppleHeader || kind == kAppleSearch)
        ShotNotice(l.shotsCreativeNote),
      ShotsMatrix(
        stores: matrixStores,
        locales: shotLocales(shots,
            apple: apple,
            google: google,
            stores: {for (final s in matrixStores) s.store}),
        cell: (s) => shotCellStatus(s, shots, apple: apple, google: google),
        onOpen: _open,
        mainOnly: hidden || _allDevices ? !_allDevices : null,
        onMainOnly: (v) => setState(() => _allDevices = !v),
        selected: _selected,
        onSelected: (v) => setState(() => _selected = v),
      ),
    ]);
  }

  String _columnLabel(String name, bool required) =>
      required ? '$name\n${context.l10n.shotsRequired}' : name;

  List<Widget> _appleNotices(AsyncValue<AppleShotsState?> async,
      List<String> platforms, String? platform) {
    final l = context.l10n;
    final state = async.valueOrNull;
    return [
      if (platforms.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: Wrap(spacing: DeskSpace.xs, children: [
            for (final p in platforms)
              ChoiceChip(
                label: Text(versionPlatformLabel(p)),
                selected: platform == p,
                onSelected: (_) => setState(() => _platform = p),
              ),
          ]),
        ),
      if (async.isLoading) const LinearProgressIndicator(),
      if (async.hasError)
        ShotNotice(l.shotsReadError(errorText(l, async.error!)), error: true),
      if (state == null && async.hasValue) ShotNotice(l.shotsNoAppleVersion),
      if (state != null)
        ShotNotice(
          state.editable
              ? l.shotsAppleEditable(state.versionString)
              : l.shotsAppleNotEditable(state.versionString),
          warning: !state.editable,
        ),
    ];
  }

  List<Widget> _googleNotices(AsyncValue<GoogleShotsSnapshot?> async) {
    final l = context.l10n;
    return [
      ShotNotice(l.shotsGoogleWholeListing, warning: true),
      if (async.isLoading) const LinearProgressIndicator(),
      if (async.hasError)
        ShotNotice(l.shotsReadError(errorText(l, async.error!)), error: true),
    ];
  }
}

/// Tipos de Google que la matriz enseña sin pedir todos los dispositivos.
const _kGoogleMainTypes = {
  'phoneScreenshots',
  'sevenInchScreenshots',
  'tenInchScreenshots',
};

// ------------------------------------------------------------ Textos

/// Nombre legible de un grupo de capturas de App Store: dispositivo y
/// pulgadas, «obligatoria» si lo es y las medidas que admite.
String appleGroupLabel(AppLocalizations l, AppleShotGroup? g, String id) => [
      appleDeviceName(l, g, id),
      if (g != null && appleGroupDetail(l, g).isNotEmpty)
        appleGroupDetail(l, g),
    ].join(' · ');

/// «obligatoria · 1206×2622»: si es obligatoria y las medidas que admite.
String appleGroupDetail(AppLocalizations l, AppleShotGroup g) {
  // Solo las verticales cuando las hay: las horizontales son las mismas
  // giradas (en Mac y TV solo hay horizontales).
  final portrait = g.specs.where((s) => s.minHeight >= s.minWidth).toList();
  final sizes = (portrait.isEmpty ? g.specs : portrait)
      .map((s) => s.sizeLabel)
      .toSet()
      .join(', ');
  return [
    if (g.required) l.shotsRequired,
    if (sizes.isNotEmpty) sizes,
  ].join(' · ');
}

/// Título de un grupo de App Store: el dispositivo, con «Cabecera» o
/// «Búsqueda» delante si lo es.
String appleGroupTitle(AppLocalizations l, AppleShotGroup g) => g.creative
    ? '${appleKindLabel(l, g.placementType)} · ${appleDeviceName(l, g, g.id)}'
    : appleDeviceName(l, g, g.id);

/// Solo el dispositivo de un grupo de App Store: «iPhone 6,3" · Dynamic
/// Island mediano», sin «obligatoria» ni medidas.
String appleDeviceName(AppLocalizations l, AppleShotGroup? g, String id) {
  String inch(String v) =>
      l.localeName.startsWith('es') ? v.replaceAll('.', ',') : v;
  final dc = g?.displayClass;
  final upper = id.toUpperCase();
  return switch (dc) {
    'IPHONE_DUO' => upper.contains('OUTER')
        ? l.shotsDuoOuter
        : upper.contains('INNER')
            ? l.shotsDuoInner
            : 'iPhone Duo',
    'IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY' =>
      'iPhone ${inch('6.9')}" · ${l.shotsDynamicIslandLarge}',
    'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY' =>
      'iPhone ${inch('6.3')}" · ${l.shotsDynamicIslandMedium}',
    'IPHONE_FACE_ID_LARGE_DISPLAY' =>
      'iPhone ${inch('6.5')}" · ${l.shotsFaceIdLarge}',
    'IPHONE_FACE_ID_MEDIUM_DISPLAY' =>
      'iPhone ${inch('6.1')}" · ${l.shotsFaceIdMedium}',
    'IPHONE_HOME_BUTTON_LARGE_DISPLAY' => 'iPhone ${inch('5.5')}"',
    'IPHONE_HOME_BUTTON_MEDIUM_DISPLAY' => 'iPhone ${inch('4.7')}"',
    'IPHONE_HOME_BUTTON_40_DISPLAY' => 'iPhone 4"',
    'IPHONE_HOME_BUTTON_35_DISPLAY' => 'iPhone ${inch('3.5')}"',
    'IPAD_13_DISPLAY' => 'iPad 13"',
    'IPAD_129_DISPLAY' => 'iPad ${inch('12.9')}"',
    'IPAD_11_DISPLAY' => 'iPad 11"',
    'IPAD_105_DISPLAY' => 'iPad ${inch('10.5')}"',
    'IPAD_97_DISPLAY' => 'iPad ${inch('9.7')}"',
    _ => switch (g?.platform) {
        kAppleAnyPlatform => l.shotsAnyDevice,
        'MAC_APP_STORE' => 'Mac',
        'TV_APP_STORE' => 'Apple TV',
        'VISION_PRO_APP_STORE' => 'Apple Vision Pro',
        _ => id.replaceAll('_PROFILE', '').replaceAll('_', ' ').toLowerCase(),
      },
  };
}

String googleShotTypeLabel(AppLocalizations l, String type) => switch (type) {
      'phoneScreenshots' => l.shotsGooglePhone,
      'sevenInchScreenshots' => l.shotsGoogleTablet7,
      'tenInchScreenshots' => l.shotsGoogleTablet10,
      'tvScreenshots' => l.shotsGoogleTv,
      'wearScreenshots' => l.shotsGoogleWear,
      'featureGraphic' => l.shotsGoogleFeature,
      'icon' => l.shotsGoogleIcon,
      'tvBanner' => l.shotsGoogleTvBanner,
      _ => type,
    };

/// Capturas, cabecera o búsqueda.
String appleKindLabel(AppLocalizations l, String placementType) =>
    switch (placementType) {
      kAppleHeader => l.shotsKindHeader,
      kAppleSearch => l.shotsKindSearch,
      _ => l.shotsKindScreenshots,
    };

/// «App Store · es-ES · IPHONE…» para planes, resultados e historial.
String shotSlotLine(AppLocalizations l, ShotSlot s) {
  if (s.store == Store.google) {
    return [s.store.label, s.locale, googleShotTypeLabel(l, s.slot)]
        .join(' · ');
  }
  final type = applePlacementTypeOf(s.slot);
  return [
    s.store.label,
    s.locale,
    if (type != kAppleScreenshot) appleKindLabel(l, type),
    s.slot.substring(s.slot.indexOf(':') + 1),
  ].join(' · ');
}

/// Qué lote se envía ahora: «App Store · es-ES · iPhone 6,9"» (sin las
/// medidas, para que quepa en el diálogo de avance).
String? shotProgressLine(
    AppLocalizations l, WriteProgress p, AppleShotsState? apple) {
  final store = p.store, locale = p.locale, slot = p.target;
  if (store == null || locale == null || slot == null) return null;
  if (store == Store.google) {
    return shotSlotLine(l, ShotSlot(store, locale, slot));
  }
  final type = applePlacementTypeOf(slot);
  final base = slot.substring(slot.indexOf(':') + 1);
  final group = apple?.group(slot) ?? apple?.group(base);
  return [
    store.label,
    locale,
    if (type != kAppleScreenshot) appleKindLabel(l, type),
    appleGroupLabel(l, group, base).split(' · ').first,
  ].join(' · ');
}

/// Texto de un problema o motivo del plan o de la aplicación.
String shotIssueText(AppLocalizations l, String code, AppScreenshots shots) {
  final i = code.indexOf(': ');
  if (i > 0) {
    final head = code.substring(0, i);
    final rest = code.substring(i + 2);
    switch (head) {
      case 'tooMany':
        return l.shotsIssueTooMany(rest);
      case 'tooFew':
        return l.shotsIssueTooFew(rest);
      case 'appleSize':
        return l.shotsIssueAppleSize(rest);
      case 'exactSize':
        return l.shotsIssueExactSize(rest);
      case 'assetFailed':
        return l.shotsIssueAssetFailed(rest);
    }
    final img = shots.image(head);
    return '${img?.fileName ?? head}: ${shotIssueText(l, rest, shots)}';
  }
  return switch (code) {
    'noAppleApp' => l.shotsIssueNoAppleApp,
    'noAppleReading' => l.shotsIssueNoAppleReading,
    'noEditableVersion' => l.shotsIssueNoEditableVersion,
    'unknownGroup' => l.shotsIssueUnknownGroup,
    'noLocale' => l.shotsIssueNoLocale,
    'notInLibrary' => l.shotsIssueNotInLibrary,
    'noGoogleApp' => l.shotsIssueNoGoogleApp,
    'noGoogleReading' => l.shotsIssueNoGoogleReading,
    'format' => l.shotsIssueFormat,
    'pngOnly' => l.shotsIssuePngOnly,
    'alpha' => l.shotsIssueAlpha,
    'tooBig' => l.shotsIssueTooBig,
    'googleSize' => l.shotsIssueGoogleSize,
    'googleRatio' => l.shotsIssueGoogleRatio,
    'storeChanged' => l.shotsIssueStoreChanged,
    'uploadFailed' => l.shotsIssueUploadFailed,
    'assetProcessing' => l.shotsIssueAssetProcessing,
    'partial' => l.shotsIssuePartial,
    'commitOutcomeUnknown' => l.listingHistoryUnknown,
    'editDiscarded' => l.shotsIssueEditDiscarded,
    'googleEditFailed' => l.shotsIssueGoogleEditFailed,
    _ => code,
  };
}

/// Lista de lo que hará Aplicar (o lo que lo impide).
class ShotPlanView extends StatelessWidget {
  const ShotPlanView({super.key, required this.plan, required this.shots});
  final ShotPlan plan;
  final AppScreenshots shots;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final changes = plan.changes;
    final blocked = plan.blocked;
    final upload = {for (final s in changes) ...s.toUpload};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (changes.isEmpty)
        Text(l.releaseNothing)
      else ...[
        Text(l.shotsPlanChanges(changes.length),
            style: theme.textTheme.titleSmall),
        for (final s in changes)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xxs),
            child: Text(
                '${shotSlotLine(l, s.slot)}: ${l.shotsPlanCounts(s.current.length, s.want.length)}'),
          ),
        if (upload.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xs),
            child: Text(l.shotsPlanUpload(upload.length)),
          ),
      ],
      if (blocked.isNotEmpty) ...[
        const SizedBox(height: DeskSpace.md),
        Text(l.releaseNotSent,
            style: theme.textTheme.titleSmall
                ?.copyWith(color: theme.colorScheme.error)),
        for (final s in blocked)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xxs),
            child: Text(
              '${shotSlotLine(l, s.slot)}: '
              '${s.issues.map((i) => shotIssueText(l, i, shots)).join(' · ')}',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
      ],
      if (plan.slots.any((s) => s.status == ShotSlotStatus.unchanged)) ...[
        const SizedBox(height: DeskSpace.md),
        Text(l.shotsPlanUnchanged(plan.slots
            .where((s) => s.status == ShotSlotStatus.unchanged)
            .length)),
      ],
    ]);
  }
}
