import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/shot_library.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../design_system/write_progress_view.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'screenshots_matrix.dart';
import 'versions_page.dart' show versionPlatformLabel;

/// «Capturas» (spec gestion-de-versiones, fase 5, solo imágenes): biblioteca
/// propia de imágenes, borrador por tienda, idioma y dispositivo, y
/// Simular / Aplicar. Nunca envía a revisión ni publica.
///
/// Se abre en la matriz de todos los idiomas (rediseño, fase 1); una
/// casilla abre su editor. La barra de lo pendiente se ve en las dos.
class ScreenshotsPanel extends ConsumerStatefulWidget {
  const ScreenshotsPanel({super.key, required this.app, required this.onClose});
  final LinkedApp app;
  final VoidCallback onClose;

  @override
  ConsumerState<ScreenshotsPanel> createState() => _ScreenshotsPanelState();
}

class _ScreenshotsPanelState extends ConsumerState<ScreenshotsPanel> {
  LinkedApp get app => widget.app;
  bool get _hasApple => app.appleAppId != null;
  bool get _hasGoogle => app.googlePackage?.isNotEmpty ?? false;

  Store? _store;
  String? _platform;
  String? _locale;
  String? _slot;

  /// Enseñar también los tamaños antiguos de App Store (y TV y Wear de
  /// Google en la matriz).
  bool _allDevices = false;

  /// Se ve el editor de una casilla; si no, la matriz.
  bool _detail = false;

  /// Tipo de la matriz: 'shots', cabecera o búsqueda de App Store, o un
  /// tipo promocional de Google.
  String _matrixKind = 'shots';

  /// Tipo que se ve: capturas, cabecera o búsqueda (App Store); capturas o
  /// un tipo promocional (Google).
  String? _appleKind;
  String? _googleKind;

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

  // ------------------------------------------------------------ Ranuras

  Future<void> _setSlot(ShotSlot slot, List<String>? ids) =>
      _update((s) => ids == null ? s.withoutSlot(slot) : s.withSlot(slot, ids));

  Future<void> _addToSlot(ShotSlot slot, String id) => _update((s) {
        final now = s.draft[slot] ?? const <String>[];
        return now.contains(id) ? s : s.withSlot(slot, [...now, id]);
      });

  Future<void> _move(ShotSlot slot, int from, int to) => _update((s) {
        final ids = [...?s.draft[slot]];
        if (to < 0 || to >= ids.length) return s;
        final x = ids.removeAt(from);
        ids.insert(to, x);
        return s.withSlot(slot, ids);
      });

  /// Pone la lista de [slot] en las mismas ranuras de los demás idiomas.
  Future<void> _copyToLocales(ShotSlot slot, List<String> locales) =>
      _update((s) {
        final ids = s.draft[slot] ?? const <String>[];
        var out = s;
        for (final loc in locales) {
          if (loc == slot.locale) continue;
          out = out.withSlot(ShotSlot(slot.store, loc, slot.slot), ids);
        }
        return out;
      });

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
      google = await ref.refresh(googleShotsProvider(app.id).future);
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
                  Text(l.shotsConfirmNote,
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
                  child: Text(l.apply)),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _apply() async {
    final l = context.l10n;
    final ShotPlan first;
    try {
      (first, _) = await _progress(l.releaseReading, _computeFresh);
    } catch (e) {
      _showError(e);
      return;
    }
    if (!mounted) return;
    if (!first.canApply) {
      await _showPlan(first);
      return;
    }
    if (!await _confirm(first)) return;
    if (!mounted) return;

    // Lo que hace falta después se toma ya: si la página se cierra, el
    // historial y el borrador se guardan igual.
    final ops = ref.read(screenshotOpsProvider);
    final library = ref.read(shotLibraryProvider);
    final store = ref.read(localDataProvider.notifier);
    final appRef = app;
    final platform = _currentPlatform();

    ShotPlan? second;
    AppScreenshots? used;
    ShotApplyResult? result;
    AppleShotsState? freshApple;
    try {
      await runWithWriteProgress(
        context,
        title: l.shotsSendingTitle,
        note: _hasApple ? l.shotsSendingNote : null,
        units: l.writeProgressImages,
        detail: (p) => shotProgressLine(l, p, freshApple),
        work: (report) async {
          // Otra lectura: lo que se envía tiene que ser lo confirmado.
          final (plan, apple) = await _computeFresh();
          second = plan;
          freshApple = apple;
          if (plan != first) return;
          used = _shots();
          result = await applyScreenshots(
            appRef,
            used!,
            plan,
            apple: apple,
            bytesOf: (img) => library.bytes(appRef.id, img),
            appleOps: _hasApple ? ops.apple(appRef.appleAppId!) : null,
            googleOps: _hasGoogle ? ops.google(appRef.googlePackage!) : null,
            onProgress: report,
          );
        },
      );
    } catch (e) {
      _showError(e);
      return;
    }
    if (!mounted) return;
    final res = result;
    if (res == null) {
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
      return;
    }

    final warnings = <String>[];
    final now = DateTime.now();
    for (final e in screenshotHistoryEntries(appRef, res, now,
        productName: l.shotsHistoryName(appRef.name),
        describe: (r) => shotIssueText(l, r, used!))) {
      try {
        await store.addHistory(e);
      } catch (err) {
        if (warnings.isEmpty) warnings.add(l.historySaveError('$err'));
      }
    }
    try {
      await store.mutateOrRevert((d) => withScreenshots(
          d,
          appRef.id,
          screenshotsAfterApply(
              d.screenshots[appRef.id] ?? AppScreenshots(), second!, res)));
    } catch (err) {
      warnings.add(l.listingSaveError(errorText(l, err)));
    }
    if (!mounted) return;
    await _showResult(res, used!, warnings);
    if (!mounted) return;
    ref.invalidate(appleShotsProvider((appRef.id, platform)));
    ref.invalidate(googleShotsProvider(appRef.id));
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
              if (s.reason != null) shotIssueText(l, s.reason!, shots),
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
    if (!detail) _shownSlot = null;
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
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: detail
                    ? TextButton.icon(
                        key: const ValueKey('shots-to-matrix'),
                        onPressed: () => setState(() => _detail = false),
                        icon: const Icon(Icons.arrow_back,
                            size: DeskSize.smallIcon),
                        label: Text(l.shotsAllLocales),
                      )
                    : TextButton.icon(
                        key: const ValueKey('shots-back'),
                        onPressed: widget.onClose,
                        icon: const Icon(Icons.arrow_back,
                            size: DeskSize.smallIcon),
                        label: Text(l.releaseBack),
                      ),
              ),
              Text(l.shotsTitle(app.name),
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: DeskSpace.xs),
              Text(l.shotsIntro),
              const SizedBox(height: DeskSpace.lg),
              if (store == null)
                Text(l.shotsNoStore)
              else if (!detail)
                _matrix(shots, platforms, platform)
              else ...[
                if (stores.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DeskSpace.md),
                    child: SegmentedButton<Store>(
                      key: const ValueKey('shots-store'),
                      segments: [
                        for (final s in stores)
                          ButtonSegment(value: s, label: Text(s.label)),
                      ],
                      selected: {store},
                      onSelectionChanged: (v) =>
                          setState(() => _store = v.first),
                    ),
                  ),
                if (store == Store.apple)
                  _appleSection(shots, platforms, platform)
                else
                  _googleSection(shots),
                const SizedBox(height: DeskSpace.lg),
                // Después del editor: «Añadir a la ranura» usa la ranura que
                // se ve.
                _librarySection(shots),
                const SizedBox(height: DeskSpace.lg),
                _draftSummary(shots),
              ],
            ],
          ),
        ),
        DeskPendingBar(
          summary: empty
              ? null
              : [
                  l.shotsPendingLocales(pending.locales),
                  l.shotsPendingSlots(pending.slots),
                  l.shotsPendingImages(pending.images),
                ].join(' · '),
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

  // ------------------------------------------------------------ Matriz

  /// Abre el editor de una casilla de la matriz.
  void _open(ShotSlot s) => setState(() {
        if (s.store == Store.apple) {
          _appleKind = applePlacementTypeOf(s.slot);
        } else {
          _googleKind = kGooglePromoTypes.contains(s.slot) ? s.slot : 'shots';
        }
        _store = s.store;
        _locale = s.locale;
        _slot = s.slot;
        _detail = true;
      });

  Widget _matrix(
      AppScreenshots shots, List<String> platforms, String? platform) {
    final l = context.l10n;
    final appleAsync =
        _hasApple ? ref.watch(appleShotsProvider((app.id, platform))) : null;
    final apple = appleAsync?.valueOrNull;
    final googleAsync =
        _hasGoogle ? ref.watch(googleShotsProvider(app.id)) : null;
    final google = googleAsync?.valueOrNull;

    final kinds = [
      'shots',
      for (final k in [kAppleHeader, kAppleSearch])
        if (apple?.groups.any((g) => g.placementType == k) ?? false) k,
      if (_hasGoogle) ...kGooglePromoTypes,
    ];
    final kind = kinds.contains(_matrixKind) ? _matrixKind : 'shots';
    final googlePromo = kGooglePromoTypes.contains(kind);

    // Columnas de App Store: los grupos del tipo, como en el editor.
    var hidden = false;
    final appleColumns = <ShotMatrixColumn>[];
    if (apple != null && !googlePromo) {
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
    if (_hasGoogle && (kind == 'shots' || googlePromo)) {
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

    final matrixStores = [
      if (appleColumns.isNotEmpty)
        ShotMatrixStore(Store.apple, VersionScope.version, appleColumns,
            version: apple?.versionString),
      if (googleColumns.isNotEmpty)
        ShotMatrixStore(Store.google, VersionScope.app, googleColumns),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (appleAsync != null) ..._appleNotices(appleAsync, platforms, platform),
      if (googleAsync != null) ..._googleNotices(googleAsync),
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
                  _ => l.shotsKindGoogle(googleShotTypeLabel(l, k)),
                }),
                selected: k == kind,
                onSelected: (_) => setState(() => _matrixKind = k),
              ),
          ]),
        ),
      if (kind == kAppleHeader || kind == kAppleSearch)
        _Notice(l.shotsCreativeNote),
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
        _Notice(l.shotsReadError(errorText(l, async.error!)), error: true),
      if (state == null && async.hasValue) _Notice(l.shotsNoAppleVersion),
      if (state != null)
        _Notice(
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
      _Notice(l.shotsGoogleWholeListing, warning: true),
      if (async.isLoading) const LinearProgressIndicator(),
      if (async.hasError)
        _Notice(l.shotsReadError(errorText(l, async.error!)), error: true),
    ];
  }

  Widget _librarySection(AppScreenshots shots) {
    final l = context.l10n;
    final slot = _shownSlot;
    return _Section(
      title: l.shotsLibrary,
      action: OutlinedButton.icon(
        key: const ValueKey('shots-add-images'),
        onPressed: _addImages,
        icon: const Icon(Icons.add_photo_alternate_outlined,
            size: DeskSize.smallIcon),
        label: Text(l.shotsAddImages),
      ),
      child: shots.library.isEmpty
          ? Text(l.shotsLibraryEmpty)
          : Wrap(spacing: DeskSpace.sm, runSpacing: DeskSpace.sm, children: [
              for (final img in shots.library)
                _ImageTile(
                  key: ValueKey('shots-lib-${img.id}'),
                  app: app,
                  image: img,
                  actions: [
                    IconButton(
                      key: ValueKey('shots-lib-add-${img.id}'),
                      tooltip: l.shotsAddToSlot,
                      onPressed:
                          slot == null ? null : () => _addToSlot(slot, img.id),
                      icon: const Icon(Icons.add, size: DeskSize.smallIcon),
                    ),
                    IconButton(
                      key: ValueKey('shots-lib-remove-${img.id}'),
                      tooltip: l.shotsRemove,
                      onPressed: () => _removeImage(img),
                      icon: const Icon(Icons.delete_outline,
                          size: DeskSize.smallIcon),
                    ),
                  ],
                ),
            ]),
    );
  }

  /// La ranura que se ve ahora (para «Añadir a la ranura»).
  ShotSlot? _shownSlot;

  Widget _appleSection(
      AppScreenshots shots, List<String> platforms, String? platform) {
    final l = context.l10n;
    final async = ref.watch(appleShotsProvider((app.id, platform)));
    final state = async.valueOrNull;
    final notices = _appleNotices(async, platforms, platform);
    if (state == null) {
      _shownSlot = null;
      return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: notices);
    }
    final locales = {
      ...state.localeIds.keys,
      for (final s in shots.draft.keys)
        if (s.store == Store.apple) s.locale,
    }.toList()
      ..sort();
    final kinds = [
      for (final k in kApplePlacementTypes)
        if (state.groups.any((g) => g.placementType == k)) k
    ];
    final kind = kinds.contains(_appleKind)
        ? _appleKind!
        : (kinds.firstOrNull ?? kAppleScreenshot);
    final groups = [
      for (final g in state.groups)
        if (g.placementType == kind) g
    ];
    final headers = [
      for (final k in shots.draft.keys)
        if (k.store == Store.apple &&
            applePlacementTypeOf(k.slot) == kAppleHeader)
          k
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ...notices,
      if (kinds.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.md),
          child: SegmentedButton<String>(
            key: const ValueKey('shots-kind-apple'),
            segments: [
              for (final k in kinds)
                ButtonSegment(value: k, label: Text(appleKindLabel(l, k))),
            ],
            selected: {kind},
            onSelectionChanged: (v) => setState(() => _appleKind = v.first),
          ),
        ),
      if (kind != kAppleScreenshot) _Notice(l.shotsCreativeNote),
      _slotEditor(
        shots,
        store: Store.apple,
        locales: locales,
        slots: [
          for (final g in sortAppleShotGroups(groups))
            if (_allDevices ||
                g.main ||
                shots.draft.keys
                    .any((k) => k.store == Store.apple && k.slot == g.slotId) ||
                state.localeIds.keys
                    .any((loc) => state.inSlot(loc, g.slotId).isNotEmpty))
              g.slotId
        ],
        slotLabel: (id) => appleGroupLabel(l, state.group(id), id),
        extra: groups.any((g) => !g.main)
            ? FilterChip(
                key: const ValueKey('shots-all-devices'),
                label: Text(l.shotsAllDevices),
                selected: _allDevices,
                onSelected: (v) => setState(() => _allDevices = v),
              )
            : null,
        current: (loc, slot) => [
          for (final p in state.inSlot(loc, slot))
            _StoreShot(p.thumbUrl(300, 600), p.fileName ?? p.id)
        ],
        issues: (img, slot) {
          final g = state.group(slot);
          return g == null ? const [] : appleImageIssues(img, g);
        },
        maxCount: (slot) => state.group(slot)?.maxCount,
        copyFrom: kind == kAppleSearch
            ? [
                for (final h in headers) (h, l.shotsUseHeader(h.locale)),
              ]
            : const [],
      ),
    ]);
  }

  Widget _googleSection(AppScreenshots shots) {
    final l = context.l10n;
    final async = ref.watch(googleShotsProvider(app.id));
    final snap = async.valueOrNull;
    final locales = {
      for (final k in snap?.shots.keys ?? const <(String, String)>[]) k.$1,
      for (final s in shots.draft.keys)
        if (s.store == Store.google) s.locale,
    }.toList()
      ..sort();
    const kinds = ['shots', ...kGooglePromoTypes];
    final kind = kinds.contains(_googleKind) ? _googleKind! : 'shots';
    final promo = kind != 'shots';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ..._googleNotices(async),
      Padding(
        padding: const EdgeInsets.only(bottom: DeskSpace.md),
        child: SegmentedButton<String>(
          key: const ValueKey('shots-kind-google'),
          segments: [
            for (final k in kinds)
              ButtonSegment(
                  value: k,
                  label: Text(k == 'shots'
                      ? l.shotsKindScreenshots
                      : googleShotTypeLabel(l, k))),
          ],
          selected: {kind},
          onSelectionChanged: (v) => setState(() => _googleKind = v.first),
        ),
      ),
      _slotEditor(
        shots,
        store: Store.google,
        locales: locales,
        slots: promo ? [kind] : kGoogleShotTypes,
        showSlotPicker: !promo,
        slotLabel: (t) => googleShotTypeLabel(l, t),
        current: (loc, slot) => [
          for (final s in snap?.of(loc, slot) ?? const <GoogleShot>[])
            _StoreShot(s.url, s.id)
        ],
        issues: (img, slot) => googleImageIssues(img, slot),
        hint: switch (kind) {
          'featureGraphic' => l.shotsGoogleFeatureRules,
          'icon' => l.shotsGoogleIconRules,
          'tvBanner' => l.shotsGoogleTvBannerRules,
          _ => l.shotsGoogleRules,
        },
        maxCount: googleMaxImages,
        copyFrom: promo
            ? const []
            : [
                for (final s in shots.draft.keys)
                  if (s.store == Store.apple &&
                      applePlacementTypeOf(s.slot) == kAppleScreenshot)
                    (s, l.shotsUseApple(s.locale, s.slot)),
              ],
      ),
    ]);
  }

  Widget _slotEditor(
    AppScreenshots shots, {
    required Store store,
    required List<String> locales,
    required List<String> slots,
    required String Function(String) slotLabel,
    required List<_StoreShot> Function(String locale, String slot) current,
    required List<String> Function(LibraryImage, String slot) issues,
    required int? Function(String slot) maxCount,
    List<(ShotSlot, String)> copyFrom = const [],
    bool showSlotPicker = true,
    Widget? extra,
    String? hint,
  }) {
    final l = context.l10n;
    final theme = Theme.of(context);
    if (locales.isEmpty || slots.isEmpty) {
      _shownSlot = null;
      return Text(l.shotsNoLocales);
    }
    final locale = locales.contains(_locale) ? _locale! : locales.first;
    final slotId = slots.contains(_slot) ? _slot! : slots.first;
    final slot = ShotSlot(store, locale, slotId);
    _shownSlot = slot;
    final ids = shots.draft[slot];
    final now = current(locale, slotId);
    final max = maxCount(slotId);
    final otherLocales = [
      for (final s in shots.draft.keys)
        if (s.store == store && s.slot == slotId && s.locale != locale) s.locale
    ]..sort();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: DeskSpace.md, runSpacing: DeskSpace.sm, children: [
        DropdownMenu<String>(
          key: const ValueKey('shots-locale'),
          label: Text(l.shotsLocale),
          initialSelection: locale,
          onSelected: (v) => setState(() => _locale = v),
          dropdownMenuEntries: [
            for (final loc in locales)
              DropdownMenuEntry(value: loc, label: loc),
          ],
        ),
        if (showSlotPicker)
          DropdownMenu<String>(
            key: ValueKey('shots-slot-$store'),
            label: Text(l.shotsDevice),
            initialSelection: slotId,
            onSelected: (v) => setState(() => _slot = v),
            width: 520,
            dropdownMenuEntries: [
              for (final s in slots)
                DropdownMenuEntry(value: s, label: slotLabel(s)),
            ],
          ),
        if (extra != null) extra,
      ]),
      if (hint != null)
        Padding(
          padding: const EdgeInsets.only(top: DeskSpace.xs),
          child: Text(hint, style: theme.textTheme.bodySmall),
        ),
      const SizedBox(height: DeskSpace.md),
      Text(l.shotsInStore(now.length), style: theme.textTheme.labelLarge),
      const SizedBox(height: DeskSpace.xs),
      if (now.isEmpty)
        Text(l.shotsNone)
      else
        SizedBox(
          height: 180,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final s in now)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: DeskSpace.sm),
                child: _NetThumb(url: s.url, label: s.label),
              ),
          ]),
        ),
      const SizedBox(height: DeskSpace.md),
      Row(children: [
        Expanded(
          child: Text(
              ids == null
                  ? l.shotsDraftNone
                  : l.shotsDraft(ids.length, max ?? ids.length),
              style: theme.textTheme.labelLarge),
        ),
        if (ids == null)
          OutlinedButton(
            key: const ValueKey('shots-start'),
            onPressed: () => _setSlot(slot, const []),
            child: Text(l.shotsStart),
          )
        else ...[
          PopupMenuButton<String>(
            key: const ValueKey('shots-more'),
            tooltip: l.shotsMore,
            onSelected: (v) {
              if (v == '#all') {
                unawaited(_copyToLocales(slot, locales));
              } else if (v == '#leave') {
                unawaited(_setSlot(slot, null));
              } else if (v.startsWith('apple|')) {
                final from = ShotSlot.parse(v);
                unawaited(_setSlot(slot, [...?shots.draft[from]]));
              } else {
                unawaited(_setSlot(slot, [
                  ...?shots.draft[ShotSlot(store, v, slotId)],
                ]));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: '#all', child: Text(l.shotsCopyToAll)),
              for (final loc in otherLocales)
                PopupMenuItem(value: loc, child: Text(l.shotsCopyFrom(loc))),
              for (final (a, label) in copyFrom)
                PopupMenuItem(value: a.toKeyString(), child: Text(label)),
              PopupMenuItem(value: '#leave', child: Text(l.shotsLeave)),
            ],
          ),
        ],
      ]),
      const SizedBox(height: DeskSpace.xs),
      if (ids != null && ids.isEmpty && now.isNotEmpty)
        _Notice(l.shotsWillRemoveAll(now.length), warning: true),
      if (ids != null && ids.isEmpty) Text(l.shotsDraftEmpty),
      if (ids != null && ids.isNotEmpty)
        Wrap(spacing: DeskSpace.sm, runSpacing: DeskSpace.sm, children: [
          for (final (i, id) in ids.indexed)
            _draftTile(shots, slot, i, id, ids.length, issues),
        ]),
    ]);
  }

  Widget _draftTile(AppScreenshots shots, ShotSlot slot, int i, String id,
      int count, List<String> Function(LibraryImage, String) issues) {
    final l = context.l10n;
    final img = shots.image(id);
    final problems =
        img == null ? const ['notInLibrary'] : issues(img, slot.slot);
    return _ImageTile(
      key: ValueKey('shots-draft-$i'),
      app: app,
      image: img,
      problems: [for (final p in problems) shotIssueText(l, p, shots)],
      actions: [
        IconButton(
          tooltip: l.shotsMoveLeft,
          onPressed: i == 0 ? null : () => _move(slot, i, i - 1),
          icon: const Icon(Icons.chevron_left, size: DeskSize.smallIcon),
        ),
        IconButton(
          tooltip: l.shotsMoveRight,
          onPressed: i == count - 1 ? null : () => _move(slot, i, i + 1),
          icon: const Icon(Icons.chevron_right, size: DeskSize.smallIcon),
        ),
        IconButton(
          key: ValueKey('shots-draft-remove-$i'),
          tooltip: l.shotsTakeOut,
          onPressed: () => _update((s) {
            final ids = [...?s.draft[slot]]..removeAt(i);
            return s.withSlot(slot, ids);
          }),
          icon: const Icon(Icons.close, size: DeskSize.smallIcon),
        ),
      ],
    );
  }

  Widget _draftSummary(AppScreenshots shots) {
    final l = context.l10n;
    final keys = shots.draft.keys.toList()
      ..sort((a, b) => a.toKeyString().compareTo(b.toKeyString()));
    return _Section(
      title: l.shotsPending,
      child: keys.isEmpty
          ? Text(l.shotsPendingNone)
          : Column(children: [
              for (final k in keys)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                      k.store == Store.apple ? Icons.apple : Icons.android,
                      size: DeskSize.smallIcon),
                  title: Text(shotSlotLine(l, k)),
                  subtitle: Text(l.shotsCount(shots.draft[k]!.length)),
                  onTap: () => setState(() {
                    if (k.store == Store.apple) {
                      _appleKind = applePlacementTypeOf(k.slot);
                    } else {
                      _googleKind =
                          kGooglePromoTypes.contains(k.slot) ? k.slot : 'shots';
                    }
                    _store = k.store;
                    _locale = k.locale;
                    _slot = k.slot;
                  }),
                  trailing: IconButton(
                    tooltip: l.shotsLeave,
                    onPressed: () => _setSlot(k, null),
                    icon: const Icon(Icons.close, size: DeskSize.smallIcon),
                  ),
                ),
            ]),
    );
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
String appleGroupLabel(AppLocalizations l, AppleShotGroup? g, String id) {
  // Solo las verticales cuando las hay: las horizontales son las mismas
  // giradas (en Mac y TV solo hay horizontales).
  final specs = g?.specs ?? const <AppleImageSpec>[];
  final portrait = specs.where((s) => s.minHeight >= s.minWidth).toList();
  final sizes = (portrait.isEmpty ? specs : portrait)
      .map((s) => s.sizeLabel)
      .toSet()
      .join(', ');
  return [
    appleDeviceName(l, g, id),
    if (g?.required ?? false) l.shotsRequired,
    if (sizes.isNotEmpty) sizes,
  ].join(' · ');
}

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

// ------------------------------------------------------------ Piezas

class _StoreShot {
  const _StoreShot(this.url, this.label);
  final String? url;
  final String label;
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.action});
  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
        if (action != null) action!,
      ]),
      const SizedBox(height: DeskSpace.sm),
      child,
    ]);
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.error = false, this.warning = false});
  final String text;
  final bool error;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = error
        ? scheme.error
        : warning
            ? DeskStatus.of(context).warning
            : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: DeskSpace.sm),
      child: Text(text, style: TextStyle(color: color)),
    );
  }
}

const double _thumbW = 110;
const double _thumbH = 150;

Widget _placeholder(BuildContext context) => Container(
      width: _thumbW,
      height: _thumbH,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined),
    );

/// Miniatura de una captura que ya está en la tienda (URL pública, sin token).
class _NetThumb extends StatelessWidget {
  const _NetThumb({required this.url, required this.label});
  final String? url;
  final String label;

  @override
  Widget build(BuildContext context) {
    final u = url;
    return SizedBox(
      width: _thumbW,
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: u == null
              ? _placeholder(context)
              : Image.network(u,
                  width: _thumbW,
                  height: _thumbH,
                  fit: BoxFit.contain,
                  errorBuilder: (c, _, __) => _placeholder(c)),
        ),
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}

/// Miniatura de una imagen de la biblioteca, con sus medidas y acciones.
class _ImageTile extends ConsumerWidget {
  const _ImageTile({
    super.key,
    required this.app,
    required this.image,
    this.actions = const [],
    this.problems = const [],
  });
  final LinkedApp app;
  final LibraryImage? image;
  final List<Widget> actions;
  final List<String> problems;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final img = image;
    final theme = Theme.of(context);
    return SizedBox(
      width: _thumbW + 40,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: img == null
              ? _placeholder(context)
              : FutureBuilder<File>(
                  future: ref.read(shotLibraryProvider).file(app.id, img),
                  builder: (c, snap) => snap.data == null
                      ? _placeholder(c)
                      : Image.file(snap.data!,
                          width: _thumbW,
                          height: _thumbH,
                          fit: BoxFit.contain,
                          cacheWidth: 300,
                          errorBuilder: (c, _, __) => _placeholder(c)),
                ),
        ),
        Text(img?.fileName ?? '?',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall),
        if (img != null)
          Text('${img.width}×${img.height} · ${_kb(img.fileSize)}',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        for (final p in problems)
          Text(p,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.error)),
        Row(mainAxisSize: MainAxisSize.min, children: actions),
      ]),
    );
  }
}

String _kb(int bytes) => bytes >= 1024 * 1024
    ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
    : '${(bytes / 1024).ceil()} KB';
