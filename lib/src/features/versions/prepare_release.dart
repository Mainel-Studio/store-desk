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
import '../../providers.dart';
import '../listing/listing_flow.dart';
import 'versions_page.dart' show versionPlatformLabel;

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

  ReleaseDraft _initial(List<String> platforms) => ReleaseDraft(
        versionString: widget.suggestedVersion,
        applePlatform:
            _hasApple ? (platforms.isNotEmpty ? platforms.first : 'IOS') : null,
        google: _hasGoogle,
      );

  ReleaseDraft _current() {
    final saved =
        ref.read(localDataProvider).valueOrNull?.releaseDrafts[app.id];
    final platforms =
        ref.read(appleVersionsProvider(app.id)).valueOrNull?.applePlatforms ??
            const <String>[];
    return saved ?? _initial(platforms);
  }

  /// Cambia el borrador sobre lo guardado ahora; si no se puede guardar,
  /// vuelve a lo de antes y se avisa.
  Future<void> _update(ReleaseDraft Function(ReleaseDraft) change) async {
    final base = _current();
    try {
      await ref.read(localDataProvider.notifier).mutateOrRevert((d) =>
          withReleaseDraft(d, app.id, change(d.releaseDrafts[app.id] ?? base)));
    } catch (e) {
      if (!mounted) return;
      _snack(context.l10n.listingSaveError(errorText(context.l10n, e)));
    }
  }

  Future<void> _updateTexts(ListingDraft Function(ListingDraft) change) async {
    try {
      await ref.read(localDataProvider.notifier).mutateOrRevert((d) =>
          d.withListingDraft(
              app.id, change(d.listingDrafts[app.id] ?? ListingDraft())));
    } catch (e) {
      if (!mounted) return;
      _snack(context.l10n.listingSaveError(errorText(context.l10n, e)));
    }
  }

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
      await ref
          .read(localDataProvider.notifier)
          .mutateOrRevert((d) => withReleaseDraft(d, app.id, null));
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

  /// Relee las tiendas y calcula el plan con el borrador de ahora.
  Future<ReleasePlan> _computeFresh() async {
    final draft = _current();
    final (v, t) = await (
      ref.refresh(appleVersionsProvider(app.id).future),
      ref.refresh(googleTracksProvider(app.id).future),
    ).wait;
    AppleListingSnapshot? listing;
    if (draft.apple) {
      if (v.appleError != null) throw v.appleError!;
      final s = await ref
          .refresh(appleListingProvider((app.id, draft.applePlatform)).future);
      if (s.appleError != null) throw s.appleError!;
      listing = s.apple;
    }
    if (draft.google && t.googleError != null) throw t.googleError!;
    final texts =
        ref.read(localDataProvider).valueOrNull?.listingDrafts[app.id] ??
            ListingDraft();
    return planRelease(
        requests: kReleaseRequests,
        app,
        draft: draft,
        texts: texts,
        appleListing: listing,
        appleVersions: draft.apple ? v.apple : null,
        googleTracks: draft.google ? t.google : null);
  }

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
    // Todo lo que hace falta después de escribir se toma ya: si la página se
    // cierra mientras tanto, el historial y el borrador se guardan igual.
    final senders = ref.read(listingSendersProvider);
    final ops = ref.read(releaseOpsProvider);
    final store = ref.read(localDataProvider.notifier);
    final appRef = app;
    final pkg = app.googlePackage ?? '';
    // La plataforma de App Store es la del plan confirmado.
    ListingKey? listingKey;
    Future<AppleListingSnapshot> reread() async {
      final s = await ref.refresh(appleListingProvider(listingKey!).future);
      final e = s.appleError;
      if (e != null) throw e;
      return s.apple ?? (throw StateError('App Store no devolvió la ficha.'));
    }

    final flow = ApplyFlow<ReleasePlan, ReleaseApplyResult>(
      read: _computeFresh,
      canApply: (p) => p.canApply,
      // Lo que se envía tiene que ser exactamente lo confirmado (nunca algo
      // de fuera de la lista).
      covers: (confirmed, fresh) => fresh == confirmed,
      send: (plan, report) => applyRelease(
        requests: kReleaseRequests,
        plan,
        appleSend: senders.apple,
        appleListingReread: reread,
        appleVersions: () => ops.appleVersions(appRef.appleAppId!),
        googleSend: senders.google,
        googleTrack: (editId) => ops.googleProduction(pkg, editId),
        googleDeleteEdit: (editId) => ops.googleDeleteEdit(pkg, editId),
        onProgress: report,
      ),
      history: (plan, res) {
        final now = DateTime.now();
        return [
          ...textsHistory(l, appRef, res.listing, now),
          ...releaseHistoryEntries(appRef, plan, res, now,
              productName: l.releaseHistoryName(appRef.name),
              describe: (r) => releaseReasonText(l, r)),
        ];
      },
      saveHistory: store.addHistory,
      saveDraft: (_, res) => store.mutateOrRevert((d) {
        final texts = draftAfterApply(
            d.listingDrafts[appRef.id] ?? ListingDraft(), res.listing);
        final release = d.releaseDrafts[appRef.id];
        return withReleaseDraft(d.withListingDraft(appRef.id, texts), appRef.id,
            release == null ? null : releaseDraftAfterApply(release, res));
      }),
    );

    final ApplyOutcome<ReleasePlan, ReleaseApplyResult> outcome;
    try {
      outcome = await flow.run(
        reading: (work) => _progress(l.releaseReading, work),
        confirm: (p) async {
          listingKey = (appRef.id, p.draft.applePlatform);
          return mounted && await _confirm(p) && mounted;
        },
        sending: (_, work) => runWithWriteProgress(
          context,
          title: l.releaseApplying,
          units: l.writeProgressRequests,
          detail: (p) => p.store?.label,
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
        ref.invalidate(appleVersionsProvider(appRef.id));
        ref.invalidate(googleTracksProvider(appRef.id));
        ref.invalidate(appleListingProvider(listingKey!));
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
    final draft = local?.releaseDrafts[app.id] ?? _initial(platforms);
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
            _notesSection(Store.google, draft, texts, listing, tracks),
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
              onPressed: _apply,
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

  Widget _googleSection(ReleaseDraft draft, GoogleTracksSnapshot? tracks) {
    final l = context.l10n;
    final on = draft.google;
    final inProduction = <String>{
      for (final r
          in tracks?.inTrack('production') ?? const <GoogleTrackRelease>[])
        if (r.status != 'draft') ...r.versionCodes
    };
    final available = [
      for (final c in tracks?.bundleVersionCodes ?? const <String>[])
        if (!inProduction.contains(c)) c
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
      AppleListingSnapshot? listing, GoogleTracksSnapshot? tracks) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final platform = draft.applePlatform;
    final liveNotes = <String, String>{
      for (final r
          in tracks?.inTrack('production') ?? const <GoogleTrackRelease>[])
        if (r.status != 'draft') ...r.releaseNotes
    };
    // App Store: los idiomas de la versión. Google Play: los que ya tienen
    // novedades y, si también se prepara App Store, los de allí, para poder
    // copiarlas.
    final locales = <String>{
      if (draft.apple) ...?listing?.locales.keys,
      if (store == Store.google) ...draft.googleNotes.keys,
      if (store == Store.google) ...liveNotes.keys,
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

// ------------------------------------------------------------- Textos

/// Un paso de textos (alta de versión o novedades) en una línea.
String listingStepLine(AppLocalizations l, ListingStep s) {
  if (s.kind == ListingStepKind.createVersion) {
    final a = (s.request.body['data'] as Map?)?['attributes'] as Map? ??
        const <String, Object?>{};
    return l.releaseStepCreateVersion(
        '${a['versionString']}', versionPlatformLabel('${a['platform']}'));
  }
  final locales = {for (final c in s.changes) c.key.locale}.join(', ');
  return l.releaseStepWhatsNew(locales);
}

String _releaseTypeLabel(AppLocalizations l, String? t) => switch (t) {
      'MANUAL' => l.releaseTypeManual,
      'AFTER_APPROVAL' => l.releaseTypeAfterApproval,
      'SCHEDULED' => l.releaseTypeScheduled,
      null => '—',
      _ => t,
    };

/// Un paso propio en una línea.
String releaseStepLine(AppLocalizations l, ReleaseStep s) {
  String change(String? Function(String?) label) {
    final before = s.before;
    final after = label(s.after) ?? '';
    return before == null || before.isEmpty
        ? after
        : '${label(before)} → $after';
  }

  return switch (s.kind) {
    ReleaseStepKind.appleReleaseType =>
      l.releaseStepReleaseType(change((v) => _releaseTypeLabel(l, v))),
    ReleaseStepKind.appleAttachBuild => l.releaseStepBuild(change((v) => v)),
    ReleaseStepKind.applePhasedOn => l.releaseStepPhasedOn,
    ReleaseStepKind.applePhasedOff => l.releaseStepPhasedOff,
    ReleaseStepKind.googleInsertEdit => l.releaseStepGoogleEdit,
    ReleaseStepKind.googleUpdateTrack => [
        l.releaseStepGoogleDraft(s.after ?? ''),
        if (s.before != null) l.releaseStepGoogleReplaces(s.before!),
      ].join(' · '),
    ReleaseStepKind.googleCommit => l.releaseStepGoogleCommit,
  };
}

/// Un detalle del historial `versions` en una línea.
String releaseHistoryLine(AppLocalizations l, Map<String, dynamic> d) {
  final kind =
      ReleaseStepKind.values.where((k) => k.name == d['step']).firstOrNull;
  if (kind == null) return '${d['step']}';
  final before = '${d['before'] ?? ''}';
  return releaseStepLine(
      l,
      ReleaseStep(
        store: d['store'] == 'google' ? Store.google : Store.apple,
        kind: kind,
        request: const WriteRequest('GET', '', {}),
        before: before.isEmpty ? null : before,
        after: '${d['after'] ?? ''}',
      ));
}

/// Motivo de un bloqueo, una omisión o un paso no enviado, traducido.
String releaseReasonText(AppLocalizations l, String reason, [String? detail]) {
  final d = detail ?? '';
  return switch (reason) {
    'noVersionString' => l.releaseBlockNoVersionString,
    'otherEditableVersion' => l.releaseBlockOtherEditable(d),
    'textsPendingVersionDiffers' => l.releaseBlockTextsPending(d),
    'versionAlreadyExists' => l.releaseBlockVersionExists(d),
    'scheduledWithoutDate' => l.releaseBlockScheduledNoDate,
    'noVersionCodes' => l.releaseBlockNoVersionCodes,
    'badVersionCode' => l.releaseBlockBadVersionCode(d),
    'unknownVersionCode' => l.releaseBlockUnknownVersionCode(d),
    'alreadyInProduction' => l.releaseBlockAlreadyInProduction(d),
    'notesTooLong' => l.releaseBlockNotesTooLong(d),
    'readingOutdated' => l.releaseBlockReadingOutdated,
    'unchanged' ||
    'releaseTypeUnchanged' ||
    'buildUnchanged' ||
    'phasedUnchanged' =>
      l.releaseSkipUnchanged,
    'phasedStarted' => l.releaseSkipPhasedStarted,
    'newVersionNotFound' => l.releaseSkipNewVersionNotFound,
    'trackChanged' => l.releaseSkipTrackChanged,
    _ => detail == null
        ? listingReasonText(l, reason)
        : '${listingReasonText(l, reason)} ($detail)',
  };
}

/// Lo que haría el plan: pasos, bloqueos, omisiones y las peticiones tal cual.
class ReleasePlanView extends StatelessWidget {
  const ReleasePlanView({super.key, required this.plan});
  final ReleasePlan plan;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final error = Theme.of(context).colorScheme.error;
    final bold = const TextStyle(fontWeight: FontWeight.w600);
    final requests = [
      for (final s in plan.listing.steps) s.request.toText(),
      for (final s in plan.steps) s.request.toText(),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (plan.blockers.isNotEmpty) ...[
        Text(l.releaseBlocked, style: bold.copyWith(color: error)),
        for (final b in plan.blockers)
          Text('${b.store.label} · ${releaseReasonText(l, b.reason, b.detail)}',
              style: TextStyle(color: error)),
        const SizedBox(height: DeskSpace.sm),
      ],
      if (plan.isEmpty && plan.blockers.isEmpty) Text(l.releaseNothing),
      for (final s in plan.listing.steps)
        Text('${s.store.label} · ${listingStepLine(l, s)}'),
      for (final s in plan.steps)
        Text('${s.store.label} · ${releaseStepLine(l, s)}'),
      if (plan.skipped.isNotEmpty) ...[
        const SizedBox(height: DeskSpace.sm),
        Text(l.releaseNotSent, style: bold),
        for (final s in plan.skipped)
          Text(
              '${s.store.label} · ${releaseReasonText(l, s.reason, s.detail)}'),
      ],
      if (requests.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(l.releaseRequests),
          children: [
            for (final r in requests)
              Padding(
                padding: const EdgeInsets.only(bottom: DeskSpace.sm),
                child: Text(r, style: DeskType.numeric),
              ),
          ],
        ),
    ]);
  }
}
