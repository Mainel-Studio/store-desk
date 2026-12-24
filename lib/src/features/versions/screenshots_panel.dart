import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_review_pieces.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../design_system/write_progress_view.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'screenshots_controller.dart';
import 'screenshots_copy_dialog.dart';
import 'screenshots_dialogs.dart';
import 'screenshots_locale_view.dart';
import 'screenshots_matrix.dart';
import 'screenshots_pieces.dart';
import 'screenshots_labels.dart';

export 'screenshots_labels.dart';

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

  /// Las operaciones de Capturas sobre la app que se ve ahora.
  ScreenshotsController get _controller =>
      ScreenshotsController(ref, app, onSaveError: (e) {
        if (!mounted) return;
        _snack(context.l10n.listingSaveError(errorText(context.l10n, e)));
      });

  AppScreenshots _shots() => _controller.shots();

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _update(AppScreenshots Function(AppScreenshots) change) =>
      _controller.update(change);

  // ------------------------------------------------------------ Biblioteca

  Future<void> _addImages() async {
    final l = context.l10n;
    final bad = await _controller.addImages(l);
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
        ref.read(appleVersionsProvider(app.id)).value?.applePlatforms ??
            const <String>[];
    return platforms.contains(_platform) ? _platform : platforms.firstOrNull;
  }

  Future<(ShotPlan, AppleShotsState?)> _computeFresh() =>
      _controller.computeFresh(_currentPlatform());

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
    await showShotPlanDialog(context, plan, _shots());
  }

  Future<bool> _confirmGoogleReview(
    ShotPlan original,
    AppScreenshots staged,
  ) async {
    if (!mounted) return false;
    final l = context.l10n;
    final plan = ShotPlan(
        original.changes.where((s) => s.slot.store == Store.google).toList());
    final confirmed =
        await confirmGoogleShotReview(context, app.name, plan, staged);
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
    final controller = _controller;
    final platform = _currentPlatform();
    final run = controller.applyRun(l,
        read: _computeFresh, confirmGoogle: _confirmGoogleReview);
    final flow = run.flow;

    final ApplyOutcome<(ShotPlan, AppleShotsState?), ShotApplyResult> outcome;
    try {
      outcome = await flow.run(
        reading: (work) => _progress(l.releaseReading, work),
        confirm: (r) async =>
            mounted &&
            await confirmShotPlan(context, app.name, r.$1, _shots()) &&
            mounted,
        sending: (confirmed, work) => runWithWriteProgress(
          context,
          title: confirmed.$1.changes.any((s) => s.slot.store == Store.google)
              ? l.shotsGoogleStageAction
              : l.shotsSendingTitle,
          note: _hasApple ? l.shotsSendingNote : null,
          units: l.writeProgressImages,
          detail: (p) => shotProgressLine(l, p, run.freshApple),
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
        await showShotPlanDialog(context, plan.$1, _shots());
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
        await showShotResultDialog(context, result, run.used!, warnings);
        if (!mounted) return;
        controller.rereadAfter(platform);
    }
  }

  // ------------------------------------------------------------ Vista

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final local = ref.watch(localDataProvider).value;
    final shots = local?.screenshots[app.id] ?? AppScreenshots();
    final stores = [
      if (_hasApple) Store.apple,
      if (_hasGoogle) Store.google,
    ];
    final store = stores.contains(_store) ? _store! : stores.firstOrNull;

    final platforms =
        ref.watch(appleVersionsProvider(app.id)).value?.applePlatforms ??
            const <String>[];
    final platform =
        platforms.contains(_platform) ? _platform : platforms.firstOrNull;

    final viewOnly = ref.watch(viewOnlyProvider);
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
                if (!viewOnly) Text(l.shotsIntro),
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
        if (!viewOnly && !detail && _selected.isNotEmpty) _selectionBar(),
        if (!viewOnly)
          DeskPendingBar(
            summary: empty ? null : _pendingText(pending),
            byStore: {
              for (final s in Store.values)
                if (shotPendingSummary(shots, store: s) case final p
                    when !p.isEmpty)
                  s: _pendingText(p),
            },
            emptyText: l.shotsPendingNone,
            onDiscard: empty
                ? null
                : () => _update((s) => s.copyWith(draft: const {})),
            onSimulate: empty ? null : _simulate,
            // En la demo no se envía nada a las tiendas.
            onApply: empty || ref.watch(demoModeProvider) ? null : _apply,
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
        apple: appleAsync?.value,
        google: googleAsync?.value,
        stores: {
          if (_hasApple) Store.apple,
          if (_hasGoogle) Store.google,
        });
    final locale = locales.contains(_locale) ? _locale! : locales.firstOrNull;
    if (locale == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (appleAsync != null)
          ...appleShotNotices(context, appleAsync, platforms, platform,
              onPlatform: (p) => setState(() => _platform = p)),
        if (googleAsync != null) ...googleShotNotices(context, googleAsync),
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
          : appleShotNotices(context, appleAsync, platforms, platform,
              onPlatform: (p) => setState(() => _platform = p)),
      googleNotices: googleAsync == null
          ? const []
          : googleShotNotices(context, googleAsync),
      initialSlot: _opened,
      onLocale: (v) => setState(() => _locale = v),
      onStore: (v) => setState(() => _store = v),
      onUpdate: _update,
      onAddImages: _addImages,
      onRemoveImage: _removeImage,
      onCopy: _copyFromGroup,
      viewOnly: ref.watch(viewOnlyProvider),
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
        ? ref.read(appleShotsProvider((app.id, _currentPlatform()))).value
        : null;
    final google =
        _hasGoogle ? ref.read(googleShotsProvider(app.id)).value : null;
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
                  main: kGoogleMainShotTypes.contains(t)),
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
    final ok = await confirmLeaveShotSelection(context, keys.length, locales);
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
    final chosen = await pickShotColumnToEmpty(context, columns, locales);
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
    final apple = appleAsync?.value;
    final googleAsync =
        _hasGoogle ? ref.watch(googleShotsProvider(app.id)) : null;
    final google = googleAsync?.value;

    final layout = shotMatrixLayout(l,
        store: store,
        shots: shots,
        apple: apple,
        google: google,
        wantedKind: _matrixKind,
        allDevices: _allDevices);
    final kinds = layout.kinds;
    final kind = layout.kind;
    final hidden = layout.hidden;
    final appleColumns = layout.apple;
    final googleColumns = layout.google;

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
        ...appleShotNotices(context, appleAsync, platforms, platform,
            onPlatform: (p) => setState(() => _platform = p)),
      if (store == Store.google && googleAsync != null)
        ...googleShotNotices(context, googleAsync),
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
        selected: ref.watch(viewOnlyProvider) ? null : _selected,
        onSelected: (v) => setState(() => _selected = v),
      ),
    ]);
  }
}
