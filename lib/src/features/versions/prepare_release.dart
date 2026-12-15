import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_locale_list.dart';
import '../../design_system/desk_resizable_field.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../design_system/write_progress_view.dart';
import '../../l10n.dart';
import '../../local_repositories.dart';
import '../../providers.dart';
import '../listing/listing_flow.dart';
import 'package:file_selector/file_selector.dart' show XFile;

import 'versions_overview.dart' show versionTrackLabel;
import 'versions_page.dart' show versionPlatformLabel;
import 'release_controller.dart';
import 'release_labels.dart';

export 'release_labels.dart';

/// «Preparar versión» (spec gestion-de-versiones, fase 2): número, build,
/// publicación, despliegue, versionCodes y novedades. Se guarda en el
/// archivo local hasta Aplicar. Nunca envía a revisión ni publica.
class PrepareReleasePanel extends ConsumerStatefulWidget {
  const PrepareReleasePanel({
    super.key,
    required this.app,
    required this.suggestedVersion,
    required this.onClose,
  });
  final LinkedApp app;
  final String suggestedVersion;
  final VoidCallback onClose;

  @override
  ConsumerState<PrepareReleasePanel> createState() =>
      _PrepareReleasePanelState();
}

class _PrepareReleasePanelState extends ConsumerState<PrepareReleasePanel> {
  LinkedApp get app => widget.app;
  bool get _hasApple => app.appleAppId != null;
  bool get _hasGoogle => app.googlePackage?.isNotEmpty ?? false;

  /// Las operaciones de «Preparar versión» sobre la app que se ve ahora.
  ReleaseController get _controller =>
      ReleaseController(ref, app, suggestedVersion: widget.suggestedVersion,
          onSaveError: (e) {
        if (!mounted) return;
        _snack(context.l10n.listingSaveError(errorText(context.l10n, e)));
      });

  Future<void> _update(ReleaseDraft Function(ReleaseDraft) change) =>
      _controller.update(change);

  Future<void> _updateTexts(ListingDraft Function(ListingDraft) change) =>
      _controller.updateTexts(change);

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _discard() async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(l.releaseDiscardTitle),
            content: SizedBox(width: 420, child: Text(l.releaseDiscardBody)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(l.cancel)),
              FilledButton(
                  key: const ValueKey('release-discard-confirm'),
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(l.listingDiscardAction)),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    try {
      await ref.read(releaseDraftsProvider).change(app.id, (_) => null);
    } catch (e) {
      _snack(l.listingSaveError(errorText(l, e)));
      return;
    }
    widget.onClose();
  }

  // ---------------------------------------------------------------- Plan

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

  Future<ReleasePlan> _computeFresh() => _controller.computeFresh();

  void _showError(Object e) => _snack(errorText(context.l10n, e));

  Future<void> _simulate() async {
    final ReleasePlan plan;
    try {
      plan = await _progress(context.l10n.releaseReading, _computeFresh);
    } catch (e) {
      _showError(e);
      return;
    }
    if (!mounted) return;
    await _showPlan(plan);
  }

  Future<void> _showPlan(ReleasePlan plan) {
    final l = context.l10n;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('release-plan-dialog'),
        title: Text(l.releaseSimulateTitle),
        content: SizedBox(
          width: 720,
          height: 480,
          child: SelectionArea(
            child: ListView(children: [
              Text(l.simulationNothingSent),
              const SizedBox(height: DeskSpace.sm),
              ReleasePlanView(plan: plan),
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

  Future<bool> _confirm(ReleasePlan plan) async {
    final l = context.l10n;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            key: const ValueKey('release-confirm-dialog'),
            title:
                Text(l.releaseConfirmTitle(plan.draft.versionString, app.name)),
            content: SizedBox(
              width: 720,
              height: 520,
              child: SelectionArea(
                child: ListView(children: [
                  Text(l.releaseConfirmNote,
                      style: TextStyle(color: DeskStatus.of(ctx).warning)),
                  const SizedBox(height: DeskSpace.sm),
                  ReleasePlanView(plan: plan),
                ]),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l.cancel)),
              FilledButton(
                  key: const ValueKey('release-confirm-apply'),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.apply)),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _apply() async {
    final l = context.l10n;
    final controller = _controller;
    final appRef = app;
    final run = controller.applyRun(l);
    final flow = run.flow;

    final ApplyOutcome<ReleasePlan, ReleaseApplyResult> outcome;
    try {
      outcome = await flow.run(
        reading: (work) => _progress(l.releaseReading, work),
        confirm: (p) async {
          run.listingKey = (appRef.id, p.draft.applePlatform);
          return mounted && await _confirm(p) && mounted;
        },
        sending: (_, work) => runWithWriteProgress(
          context,
          title: l.releaseApplying,
          units: l.writeProgressRequests,
          detail: (p) => [p.store?.label, p.target].nonNulls.join(' · '),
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
        await _showPlan(plan);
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
        await _showResult(result, warnings);
        if (!mounted) return;
        controller.rereadAfter(run);
    }
  }

  Future<void> _showResult(ReleaseApplyResult r, List<String> warnings) {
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
      for (final s in r.listing.perStep)
        row(
            '${s.step.store.label} · ${listingStepLine(l, s.step)}',
            s.outcome == ListingStepOutcome.ok
                ? true
                : s.outcome == ListingStepOutcome.failed
                    ? false
                    : null,
            switch (s.outcome) {
              ListingStepOutcome.ok => l.listingStatusApplied,
              ListingStepOutcome.failed => l.listingStatusFailed(
                  s.error == null ? '' : errorText(l, s.error!)),
              ListingStepOutcome.conflict => l.listingStatusConflict,
              ListingStepOutcome.skipped =>
                l.listingStatusSkipped(listingReasonText(l, s.reason ?? '')),
            }),
      for (final s in r.perStep)
        row(
            '${s.step.store.label} · ${releaseStepLine(l, s.step)}',
            s.outcome == ReleaseStepOutcome.ok
                ? true
                : s.outcome == ReleaseStepOutcome.failed
                    ? false
                    : null,
            switch (s.outcome) {
              ReleaseStepOutcome.ok => l.listingStatusApplied,
              ReleaseStepOutcome.failed => l.listingStatusFailed(
                  s.error == null ? '' : errorText(l, s.error!)),
              _ => l.listingStatusSkipped(releaseReasonText(l, s.reason ?? '')),
            }),
      if (r.googleCleanupError != null)
        row(Store.google.label, false, errorText(l, r.googleCleanupError!)),
      for (final w in warnings) row(w, false, ''),
    ];
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('release-result-dialog'),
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

  // ---------------------------------------------------------------- Vista

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final local = ref.watch(localDataProvider).valueOrNull;
    final versions = ref.watch(appleVersionsProvider(app.id)).valueOrNull;
    final tracks = ref.watch(googleTracksProvider(app.id)).valueOrNull?.google;
    final platforms = versions?.applePlatforms ?? const <String>[];
    final draft =
        local?.releaseDrafts[app.id] ?? _controller.initial(platforms);
    final texts = local?.listingDrafts[app.id] ?? ListingDraft();
    final listing = draft.apple
        ? ref
            .watch(appleListingProvider((app.id, draft.applePlatform)))
            .valueOrNull
            ?.apple
        : null;

    return ListView(
      key: const ValueKey('prepare-release'),
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, DeskSpace.sm, DeskSpace.xl, DeskSpace.xl),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const ValueKey('release-back'),
            onPressed: widget.onClose,
            icon: const Icon(Icons.arrow_back, size: DeskSize.smallIcon),
            label: Text(l.releaseBack),
          ),
        ),
        Text(l.releaseTitle(app.name),
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: DeskSpace.xs),
        Text(l.releaseIntro),
        const SizedBox(height: DeskSpace.lg),
        _VersionField(
          key: ValueKey('release-version-${app.id}'),
          initial: draft.versionString,
          onChanged: (v) => _update((d) => d.copyWith(versionString: v.trim())),
        ),
        const SizedBox(height: DeskSpace.lg),
        // Cada tienda, su bloque: ajustes y novedades juntos.
        if (_hasApple) ...[
          _storeHeading(Store.apple),
          _appleSection(draft, platforms),
          if (draft.apple)
            _notesSection(Store.apple, draft, texts, listing, tracks),
          const SizedBox(height: DeskSpace.xl),
        ],
        if (_hasGoogle) ...[
          _storeHeading(Store.google),
          _googleSection(draft, tracks),
          if (draft.google)
            _notesSection(Store.google, draft, texts, listing, tracks,
                googleLanguages:
                    local?.googleListingCache[app.id]?.snapshot.locales.keys ??
                        const <String>[]),
          const SizedBox(height: DeskSpace.xl),
        ],
        Wrap(spacing: DeskSpace.sm, runSpacing: DeskSpace.sm, children: [
          TextButton(
              key: const ValueKey('release-discard'),
              onPressed: local?.releaseDrafts[app.id] == null ? null : _discard,
              child: Text(l.releaseDiscard)),
          OutlinedButton(
              key: const ValueKey('release-simulate'),
              onPressed: _simulate,
              child: Text(l.simulate)),
          FilledButton(
              key: const ValueKey('release-apply'),
              // En la demo no se envía nada a las tiendas.
              onPressed: ref.watch(demoModeProvider) ? null : _apply,
              child: Text(l.apply)),
        ]),
      ],
    );
  }

  /// El título del bloque de una tienda, con su icono y su color.
  Widget _storeHeading(Store store) => Padding(
        padding: const EdgeInsets.fromLTRB(
            DeskSpace.xxs, 0, DeskSpace.xxs, DeskSpace.xs),
        child: Semantics(
          header: true,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: DeskStoreLabel(store,
                key: ValueKey('release-store-${store.name}'),
                style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
      );

  Widget _appleSection(ReleaseDraft draft, List<String> platforms) {
    final l = context.l10n;
    final on = draft.apple;
    final platform = draft.applePlatform;
    final builds = on && platform != null && draft.versionString.isNotEmpty
        ? ref.watch(appleBuildsProvider(
            (app.appleAppId!, draft.versionString, platform)))
        : null;
    final buildOptions = <String?, String>{
      null: l.releaseBuildNone,
      for (final b in builds?.valueOrNull ?? const <AppleBuildRef>[])
        b.id: _buildLabel(b),
      if (draft.appleBuildId != null &&
          !(builds?.valueOrNull ?? const [])
              .any((b) => b.id == draft.appleBuildId))
        draft.appleBuildId: draft.appleBuildVersion ?? draft.appleBuildId!,
    };
    final date = draft.appleEarliestReleaseDate?.toLocal();
    final m = MaterialLocalizations.of(context);
    return DeskGroup(children: [
      DeskRow(
        title: l.releaseAppleToggle,
        trailing: DeskSwitch(
          key: const ValueKey('release-apple-toggle'),
          value: on,
          onChanged: (v) => _update((d) => d.copyWith(
              applePlatform: () =>
                  v ? (platforms.isNotEmpty ? platforms.first : 'IOS') : null)),
        ),
      ),
      if (on && platforms.length > 1)
        DeskRow(
          title: l.releasePlatform,
          trailing: DeskSelect<String>(
            value: platform ?? platforms.first,
            options: {for (final p in platforms) p: versionPlatformLabel(p)},
            onChanged: (p) => _update((d) => d.copyWith(
                applePlatform: () => p,
                appleBuildId: () => null,
                appleBuildVersion: () => null)),
          ),
        ),
      if (on)
        DeskRow(
          title: l.releaseBuild,
          subtitle: builds == null
              ? null
              : builds.hasError
                  ? l.releaseBuildError(errorText(l, builds.error!))
                  : (builds.valueOrNull?.isEmpty ?? false)
                      ? l.releaseBuildEmpty(draft.versionString)
                      : null,
          trailing: DeskSelect<String?>(
            key: const ValueKey('release-build'),
            value: draft.appleBuildId,
            options: buildOptions,
            onChanged: (id) {
              final b = (builds?.valueOrNull ?? const <AppleBuildRef>[])
                  .where((b) => b.id == id)
                  .firstOrNull;
              _update((d) => d.copyWith(
                  appleBuildId: () => id, appleBuildVersion: () => b?.version));
            },
          ),
        ),
      if (on)
        DeskRow(
          title: l.releaseType,
          subtitle: draft.appleReleaseType == 'SCHEDULED' && date != null
              ? m.formatMediumDate(date)
              : null,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (draft.appleReleaseType == 'SCHEDULED')
              TextButton(
                  key: const ValueKey('release-date'),
                  onPressed: () => _pickDate(date),
                  child: Text(l.releasePickDate)),
            DeskSelect<String?>(
              key: const ValueKey('release-type'),
              value: draft.appleReleaseType,
              options: {
                null: l.releaseKeep,
                'MANUAL': l.releaseTypeManual,
                'AFTER_APPROVAL': l.releaseTypeAfterApproval,
                'SCHEDULED': l.releaseTypeScheduled,
              },
              onChanged: (t) =>
                  _update((d) => d.copyWith(appleReleaseType: () => t)),
            ),
          ]),
        ),
      if (on)
        DeskRow(
          title: l.releasePhased,
          trailing: DeskSelect<bool?>(
            key: const ValueKey('release-phased'),
            value: draft.applePhased,
            options: {
              null: l.releaseKeep,
              true: l.releasePhasedOn,
              false: l.releasePhasedOff,
            },
            onChanged: (v) => _update((d) => d.copyWith(applePhased: () => v)),
          ),
        ),
    ]);
  }

  Future<void> _pickDate(DateTime? current) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    await _update((d) => d.copyWith(
        appleEarliestReleaseDate: () =>
            DateTime(picked.year, picked.month, picked.day, 9).toUtc()));
  }

  String _buildLabel(AppleBuildRef b) {
    final d = b.uploadedDate?.toLocal();
    if (d == null) return b.version;
    return '${b.version} · ${MaterialLocalizations.of(context).formatShortDate(d)}';
  }

  Future<void> _pickBundle() async {
    final l = context.l10n;
    final XFile? picked;
    try {
      picked = await ref.read(bundleFilePickerProvider)();
    } catch (e) {
      _showError(e);
      return;
    }
    if (picked == null || !mounted) return;
    try {
      await _progress(
          l.releaseBundleReading, () => _controller.setBundle(picked!.path));
    } catch (e) {
      _showError(e);
    }
  }

  Widget _bundleRow(ReleaseDraft draft) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final b = draft.googleBundle;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.releaseBundleTitle),
      const SizedBox(height: DeskSpace.xs),
      if (b == null)
        OutlinedButton.icon(
          key: const ValueKey('release-bundle-pick'),
          onPressed: _pickBundle,
          icon: const Icon(Icons.upload_file, size: DeskSize.smallIcon),
          label: Text(l.releaseBundlePick),
        )
      else
        Row(children: [
          const Icon(Icons.android, size: DeskSize.smallIcon),
          const SizedBox(width: DeskSpace.xs),
          Flexible(
            child: Text(
              l.releaseBundleInfo(
                  b.fileName, b.packageName, b.versionCode, _megabytes(b.size)),
              key: const ValueKey('release-bundle-info'),
            ),
          ),
          IconButton(
            key: const ValueKey('release-bundle-change'),
            tooltip: l.releaseBundlePick,
            icon: const Icon(Icons.swap_horiz, size: DeskSize.smallIcon),
            onPressed: _pickBundle,
          ),
          IconButton(
            key: const ValueKey('release-bundle-remove'),
            tooltip: l.releaseBundleRemove,
            icon: const Icon(Icons.close, size: DeskSize.smallIcon),
            onPressed: _controller.removeBundle,
          ),
        ]),
      const SizedBox(height: DeskSpace.xxs),
      Text(l.releaseBundleHelp, style: theme.textTheme.bodySmall),
    ]);
  }

  static String _megabytes(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  Widget _googleSection(ReleaseDraft draft, GoogleTracksSnapshot? tracks) {
    final l = context.l10n;
    final on = draft.google;
    final track = draft.googleTrack;
    final trackChoices = {
      ...(tracks?.selectableTracks ?? kGoogleStandardTracks),
      track,
    }.toList();
    final inTrack = <String>{
      for (final r in tracks?.inTrack(track) ?? const <GoogleTrackRelease>[])
        if (r.status != 'draft') ...r.versionCodes
    };
    final available = [
      for (final c in tracks?.bundleVersionCodes ?? const <String>[])
        if (!inTrack.contains(c)) c
    ]..sort((a, b) => (int.tryParse(b) ?? 0).compareTo(int.tryParse(a) ?? 0));
    return DeskGroup(children: [
      DeskRow(
        title: l.releaseGoogleToggle,
        trailing: DeskSwitch(
          key: const ValueKey('release-google-toggle'),
          value: on,
          onChanged: (v) => _update((d) => d.copyWith(google: v)),
        ),
      ),
      if (on)
        Padding(
          padding: const EdgeInsets.all(DeskSpace.sm),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(l.releaseGoogleTrack),
              const SizedBox(width: DeskSpace.sm),
              DropdownButton<String>(
                key: const ValueKey('release-google-track'),
                value: track,
                items: [
                  for (final t in trackChoices)
                    DropdownMenuItem(
                        key: ValueKey('release-track-$t'),
                        value: t,
                        child: Text(versionTrackLabel(l, t))),
                ],
                onChanged: (t) {
                  if (t != null) _update((d) => d.copyWith(googleTrack: t));
                },
              ),
            ]),
            Text(l.releaseGoogleTrackHelp,
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: DeskSpace.md),
            _bundleRow(draft),
            const SizedBox(height: DeskSpace.md),
            Text(l.releaseVersionCodes),
            const SizedBox(height: DeskSpace.xs),
            if (available.isNotEmpty)
              Wrap(spacing: DeskSpace.xs, children: [
                for (final c in available)
                  FilterChip(
                    key: ValueKey('release-code-$c'),
                    label: Text(c),
                    selected: draft.googleVersionCodes.contains(c),
                    onSelected: (sel) => _update((d) => d.copyWith(
                          googleVersionCodes: sel
                              ? [...d.googleVersionCodes, c]
                              : [
                                  for (final x in d.googleVersionCodes)
                                    if (x != c) x
                                ],
                          googleName: d.googleName == null && sel
                              ? () => '$c (${d.versionString})'
                              : null,
                        )),
                  ),
              ])
            else
              _InitialTextField(
                key: const ValueKey('release-codes-text'),
                initial: draft.googleVersionCodes.join(', '),
                hint: l.releaseVersionCodesHint,
                onChanged: (v) =>
                    _update((d) => d.copyWith(googleVersionCodes: [
                          for (final p in v.split(','))
                            if (p.trim().isNotEmpty) p.trim()
                        ])),
              ),
            const SizedBox(height: DeskSpace.sm),
            _InitialTextField(
              key: ValueKey('release-name-${draft.googleName == null}'),
              label: l.releaseGoogleName,
              initial: draft.googleName ?? '',
              onChanged: (v) => _update((d) =>
                  d.copyWith(googleName: () => v.trim().isEmpty ? null : v)),
            ),
          ]),
        ),
    ]);
  }

  /// Las novedades de una tienda, un campo por idioma. Cada tienda lleva
  /// las suyas dentro de su bloque: no se mezclan en una misma fila.
  Widget _notesSection(Store store, ReleaseDraft draft, ListingDraft texts,
      AppleListingSnapshot? listing, GoogleTracksSnapshot? tracks,
      {Iterable<String> googleLanguages = const []}) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final platform = draft.applePlatform;
    final liveNotes = <String, String>{
      for (final r
          in tracks?.inTrack(draft.googleTrack) ?? const <GoogleTrackRelease>[])
        if (r.status != 'draft') ...r.releaseNotes
    };
    // App Store: los idiomas de la versión. Google Play: los de su ficha
    // (última lectura guardada), los que ya tienen novedades en cualquier
    // carril y, si también se prepara App Store, los de allí, para poder
    // copiarlas.
    final locales = <String>{
      if (draft.apple) ...?listing?.locales.keys,
      if (store == Store.google) ...draft.googleNotes.keys,
      if (store == Store.google) ...liveNotes.keys,
      if (store == Store.google) ...googleLanguages,
      if (store == Store.google)
        for (final r in tracks?.releases ?? const <GoogleTrackRelease>[])
          ...r.releaseNotes.keys,
    }.toList()
      ..sort();
    DraftKey key(String locale) => DraftKey(
        store: Store.apple,
        platform: platform,
        locale: locale,
        field: ListingField.appleWhatsNew);
    String appleValue(String locale) =>
        texts.edits[key(locale)]?.value ??
        listing?.locales[locale]?.values[ListingField.appleWhatsNew] ??
        '';
    Widget appleField(String loc) => _InitialTextField(
          key: ValueKey('release-apple-notes-$loc'),
          initial: appleValue(loc),
          maxLength: ListingField.appleWhatsNew.limit,
          enabled: listing?.locales[loc] != null,
          onChanged: (v) {
            final base =
                listing?.locales[loc]?.values[ListingField.appleWhatsNew] ?? '';
            _updateTexts((t) => t.withEdit(
                key(loc), t.edits[key(loc)]?.base ?? base, v,
                current: base));
          },
        );
    Widget googleField(String loc) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _InitialTextField(
                // Copiar de App Store cambia la clave para que el campo
                // enseñe el texto nuevo.
                key: ValueKey(
                    'release-google-notes-$loc-${draft.googleNotes[loc]?.hashCode}'),
                initial: draft.googleNotes[loc] ?? '',
                maxLength: kGoogleReleaseNotesLimit,
                onChanged: (v) => _update((d) => d.copyWith(
                    googleNotes: v.isEmpty
                        ? (Map.of(d.googleNotes)..remove(loc))
                        : {...d.googleNotes, loc: v})),
              ),
            ),
            if (draft.apple)
              IconButton(
                key: ValueKey('release-copy-$loc'),
                tooltip: l.releaseCopyFromApple,
                icon: const Icon(Icons.content_copy, size: DeskSize.smallIcon),
                onPressed: appleValue(loc).isEmpty
                    ? null
                    : () {
                        final v = appleValue(loc);
                        _update((d) => d
                            .copyWith(googleNotes: {...d.googleNotes, loc: v}));
                      },
              ),
          ],
        );
    return Column(
      key: ValueKey('release-notes-${store.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              DeskSpace.xxs, DeskSpace.sm, DeskSpace.xxs, DeskSpace.xs),
          child: Semantics(
            header: true,
            child: Text(l.releaseNotesTitle, style: theme.textTheme.labelLarge),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(DeskRadius.lg),
          ),
          child: Padding(
            padding: const EdgeInsets.all(DeskSpace.md),
            child: locales.isEmpty
                ? Text(l.releaseNoLocales)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final loc in locales)
                        Padding(
                          padding: const EdgeInsets.only(bottom: DeskSpace.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              DeskLocaleName(loc),
                              const SizedBox(height: DeskSpace.xxs),
                              store == Store.apple
                                  ? appleField(loc)
                                  : googleField(loc),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _VersionField extends StatelessWidget {
  const _VersionField(
      {super.key, required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 240,
        child: _InitialTextField(
          key: const ValueKey('release-version'),
          label: context.l10n.releaseVersionLabel,
          initial: initial,
          onChanged: onChanged,
        ),
      );
}

/// Campo de texto que toma su valor inicial una vez (el borrador se guarda
/// en cada cambio y no debe mover el cursor).
class _InitialTextField extends StatefulWidget {
  const _InitialTextField({
    super.key,
    required this.initial,
    required this.onChanged,
    this.label,
    this.hint,
    this.maxLength,
    this.enabled = true,
  });
  final String initial;
  final ValueChanged<String> onChanged;
  final String? label;
  final String? hint;
  final int? maxLength;
  final bool enabled;

  @override
  State<_InitialTextField> createState() => _InitialTextFieldState();
}

class _InitialTextFieldState extends State<_InitialTextField> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final long =
        widget.maxLength != null && widget.maxLength! > kLongFieldLimit;
    Widget field(double? height) => TextField(
          controller: _c,
          enabled: widget.enabled,
          maxLength: widget.maxLength,
          maxLines: height != null ? null : (long ? 4 : 1),
          minLines: height != null ? null : 1,
          expands: height != null,
          textAlignVertical: height != null ? TextAlignVertical.top : null,
          decoration:
              InputDecoration(labelText: widget.label, hintText: widget.hint),
          onChanged: widget.onChanged,
        );
    // Los textos largos llevan tirador para darles altura.
    return long
        ? DeskResizableField(builder: (context, height) => field(height))
        : field(null);
  }
}
