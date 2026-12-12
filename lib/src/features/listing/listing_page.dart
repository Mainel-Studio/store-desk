import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/desk_locale_list.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../design_system/write_progress_view.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../versions/versions_overview.dart' show versionStatusLabel;
import 'draft_import_flow.dart';
import 'listing_flow.dart';
import 'listing_widgets.dart';

/// «Textos» de una app: la ficha de cada tienda, por idioma y campo. Se lee
/// de la tienda; lo que se escribe es un borrador local que no se envía.
class ListingPage extends ConsumerStatefulWidget {
  const ListingPage({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<ListingPage> createState() => _ListingPageState();
}

class _ListingPageState extends ConsumerState<ListingPage> {
  LinkedApp get app => widget.app;

  /// Plataforma de App Store que se ve; null: la que elige el cliente.
  String? _platform;

  ListingKey get _key => (app.id, _platform);

  /// Tienda que se ve; null: App Store si la app la tiene, si no Google Play.
  Store? _store;

  Store get _shownStore =>
      _store ?? (app.appleAppId != null ? Store.apple : Store.google);

  /// Idioma elegido en cada tienda; se recuerda al cambiar de tienda.
  final _selected = <Store, String>{};

  /// Filtro de la lista de idiomas.
  _LocaleFilter _filter = _LocaleFilter.all;

  /// Cambia el borrador de la app sobre lo guardado en este momento. Si no se
  /// puede guardar, vuelve a lo de antes y se avisa (principio 9).
  Future<void> _update(ListingDraft Function(ListingDraft) change) async {
    try {
      await ref.read(localDataProvider.notifier).mutateOrRevert((d) {
        final next = change(d.listingDrafts[app.id] ?? ListingDraft());
        return d.withListingDraft(app.id, next);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(context.l10n.listingSaveError(errorText(context.l10n, e)))));
    }
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: SizedBox(width: 420, child: Text(body)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(context.l10n.cancel)),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(context.l10n.listingDiscardAction)),
          ],
        ),
      ) ??
      false;

  Future<void> _discardApp() async {
    final l = context.l10n;
    if (!await _confirm(
        l.listingDiscardAppTitle(app.name), l.listingDiscardAppBody)) {
      return;
    }
    await _update((_) => ListingDraft());
  }

  Future<void> _discardLocale(
      Store store, String? platform, String locale) async {
    final l = context.l10n;
    if (!await _confirm(l.listingDiscardLocaleTitle(locale),
        l.listingDiscardLocaleBody(store.label))) {
      return;
    }
    await _update((d) => store == Store.google
        ? d.discardLocale(store, locale)
        // Con varias plataformas, solo la que se ve.
        : d.copyWith(
            edits: Map.of(d.edits)
              ..removeWhere((k, _) =>
                  k.store == store &&
                  k.locale == locale &&
                  k.platform == platform),
            newLocales: Map.of(d.newLocales)..remove((store, locale))));
  }

  // ------------------------------------------------------------ Flujos

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(errorText(context.l10n, e))));
  }

  /// Un diálogo de espera mientras [work] habla con las tiendas: no se puede
  /// tocar nada hasta que acaba.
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

  /// Relee las dos tiendas y calcula el plan con el borrador de ahora. Lo que
  /// ya coincide con la tienda sale del borrador guardado (T011 nota e).
  Future<ListingComputed> _computeFresh() async {
    final (a, g) = await (
      ref.refresh(appleListingProvider(_key).future),
      ref.refresh(googleListingProvider(app.id).future),
    ).wait;
    final draft =
        ref.read(localDataProvider).valueOrNull?.listingDrafts[app.id] ??
            ListingDraft();
    final computed = computeListingPlan(app,
        draft: draft,
        apple: a.apple,
        google: g.google,
        appleError: a.appleError,
        googleError: g.googleError);
    if (!identical(computed.draft, draft)) {
      await _update((d) => pruneUnchanged(d, apple: a.apple, google: g.google));
    }
    return computed;
  }

  Future<void> _simulate() async {
    final l = context.l10n;
    final ListingComputed computed;
    try {
      computed = await _progress(l.listingReading, _computeFresh);
    } catch (e) {
      _showError(e);
      return;
    }
    if (!mounted) return;
    await showListingPlanDialog(context, computed: computed);
  }

  Future<void> _apply() async {
    final l = context.l10n;
    // Todo lo que hace falta después de escribir en las tiendas se toma ya: si
    // la página se cierra mientras tanto, el historial se guarda igual.
    final senders = ref.read(listingSendersProvider);
    final store = ref.read(localDataProvider.notifier);
    final key = _key;
    final appRef = app;
    Future<AppleListingSnapshot> reread() async {
      final s = await ref.refresh(appleListingProvider(key).future);
      final e = s.appleError;
      if (e != null) throw e;
      return s.apple ?? (throw StateError('App Store no devolvió la ficha.'));
    }

    final flow = ApplyFlow<ListingComputed, ListingApplyResult>(
      read: _computeFresh,
      canApply: (c) => c.hasSteps,
      covers: (confirmed, fresh) => planCovers(confirmed.plan, fresh.plan),
      send: (c, report) => applyListingChanges(
          requests: kListingRequests,
          c.plan,
          appleSend: senders.apple,
          googleSend: senders.google,
          appleReread: reread,
          onProgress: report),
      history: (_, res) => textsHistory(l, appRef, res, DateTime.now()),
      saveHistory: store.addHistory,
      saveDraft: (_, res) => store.mutateOrRevert((d) {
        final next =
            draftAfterApply(d.listingDrafts[appRef.id] ?? ListingDraft(), res);
        return d.withListingDraft(appRef.id, next);
      }),
    );

    final ApplyOutcome<ListingComputed, ListingApplyResult> outcome;
    try {
      outcome = await flow.run(
        reading: (work) => _progress(l.listingReading, work),
        confirm: (c) async =>
            mounted &&
            await showListingConfirmDialog(context, app: app, computed: c) &&
            mounted,
        sending: (_, work) => runWithWriteProgress(
          context,
          title: l.listingApplying,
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
        await showListingPlanDialog(context,
            computed: plan, nothingToApply: true);
      case ApplyStoreChanged():
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(l.listingStoreChangedAgain),
            actions: [
              FilledButton(
                  onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
            ],
          ),
        );
      case ApplySent(:final plan, :final result):
        final warnings = [
          if (outcome.historyError != null)
            l.historySaveError('${outcome.historyError}'),
          if (outcome.draftError != null)
            l.listingSaveError(errorText(l, outcome.draftError!)),
        ];
        await showListingResultDialog(context,
            result: result, plan: plan.plan, warnings: warnings);
        if (!mounted) return;
        // Lo que se ve vuelve a leerse de la tienda; Google solo si se tocó.
        if (plan.plan.steps.any((s) => s.store == Store.apple)) {
          ref.invalidate(appleListingProvider(key));
        }
        if (plan.plan.steps.any((s) => s.store == Store.google)) {
          ref.invalidate(googleListingProvider(appRef.id));
        }
    }
  }

  Future<void> _addLocale(Store store) async {
    final l = context.l10n;
    final a = ref.read(appleListingProvider(_key)).valueOrNull?.apple;
    final g = ref.read(googleListingProvider(app.id)).valueOrNull?.google;
    final draft =
        ref.read(localDataProvider).valueOrNull?.listingDrafts[app.id] ??
            ListingDraft();
    final inStore = store == Store.apple
        ? (a?.locales.keys ?? const <String>[])
        : (g?.locales.keys ?? const <String>[]);
    final taken = {
      ...inStore,
      for (final k in draft.newLocales.keys)
        if (k.$1 == store) k.$2,
    };
    final options = [
      for (final loc in store == Store.apple
          ? kAppleListingLocales
          : kGoogleListingLocales)
        if (!taken.contains(loc)) loc,
    ];
    if (options.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.listingAddLocaleNone)));
      return;
    }
    final picked = await showDialog<({String locale, String? copyFrom})>(
      context: context,
      builder: (_) => ListingAddLocaleDialog(
          store: store, options: options, sources: [...inStore]..sort()),
    );
    if (picked == null) return;
    final platform = store == Store.apple
        ? (draft.pendingVersion?.platform ?? a?.platform)
        : null;
    // El idioma recién añadido se elige para poder escribirlo.
    setState(() {
      _selected[store] = picked.locale;
      _filter = _LocaleFilter.all;
    });
    await _update((d) {
      var next = d.withNewLocale(store, picked.locale, picked.copyFrom);
      final from = picked.copyFrom;
      if (from == null) return next;
      // Copiar: los valores pasan al borrador como ediciones (decisions.md,
      // T002); se ven y se pueden cambiar antes de aplicar.
      final source =
          store == Store.apple ? a?.locales[from]?.values : g?.locales[from];
      for (final f in ListingField.forStore(store)) {
        final srcKey =
            DraftKey(store: store, platform: platform, locale: from, field: f);
        final v = d.edits[srcKey]?.value ?? source?[f] ?? '';
        if (v.isEmpty) continue;
        next = next.withEdit(
            DraftKey(
                store: store,
                platform: platform,
                locale: picked.locale,
                field: f),
            '',
            v);
      }
      return next;
    });
  }

  Future<void> _prepareVersion(AppleListingSnapshot apple) async {
    final pending = ref
        .read(localDataProvider)
        .valueOrNull
        ?.listingDrafts[app.id]
        ?.pendingVersion;
    final initial = pending?.versionString ??
        nextVersionString(apple.liveVersion?.versionString ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (_) => ListingPrepareVersionDialog(initial: initial),
    );
    if (v == null) return;
    final platform = pending?.platform ??
        apple.platform ??
        (apple.platforms.isEmpty ? 'IOS' : apple.platforms.first);
    await _update((d) => d.withPendingVersion(
        PendingVersion(platform: platform, versionString: v.trim())));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final demo = ref.watch(demoModeProvider);
    final platform = Theme.of(context).platform;
    final mobile = (platform == TargetPlatform.iOS ||
            platform == TargetPlatform.android) &&
        MediaQuery.sizeOf(context).width < 700;
    final apple = ref.watch(appleListingProvider(_key));
    final google = ref.watch(googleListingProvider(app.id));
    final draft = ref.watch(localDataProvider
            .select((a) => a.valueOrNull?.listingDrafts[app.id])) ??
        ListingDraft();
    final a = apple.valueOrNull?.apple;
    final g = google.valueOrNull?.google;
    final pending = {
      Store.apple: listingStorePending(Store.apple, draft, apple: a),
      Store.google: listingStorePending(Store.google, draft, google: g),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(
          title: l.navTexts,
          actions: [
            TextButton.icon(
              onPressed: () {
                ref.invalidate(appleListingProvider(_key));
                ref.invalidate(googleListingProvider(app.id));
              },
              icon: const Icon(Icons.refresh, size: DeskSize.smallIcon),
              label: Text(l.listingReload),
            ),
          ],
        ),
        _toolbar(apple, google, draft, pending, demo: demo, mobile: mobile),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, DeskSpace.sm, DeskSpace.xl, DeskSpace.xl),
            children: [
              if (_shownStore == Store.apple)
                _asyncSection(apple, (s) => _appleSection(s, g, draft))
              else ...[
                if (google.valueOrNull?.cacheError != null)
                  ListingNotice(
                      l.listingCacheError(
                          errorText(l, google.valueOrNull!.cacheError!)),
                      warning: true),
                _asyncSection(google, (s) => _googleSection(s, a, draft)),
              ],
            ],
          ),
        ),
        DeskPendingBar(
          summary: draft.isEmpty ? null : l.listingStoreHasDraft,
          byStore: _pendingByStore(draft, pending),
          emptyText: l.listingNoChangesHint,
          onDiscard: draft.isEmpty ? null : _discardApp,
          onSimulate: draft.isEmpty ? null : _simulate,
          onApply: demo || draft.isEmpty ? null : _apply,
          discardKey: const ValueKey('listing-discard'),
          simulateKey: const ValueKey('listing-simulate'),
          applyKey: const ValueKey('listing-apply'),
        ),
      ],
    );
  }

  /// Lo pendiente de cada tienda: «2 idiomas, 3 campos, versión 1.1 nueva».
  /// Vacío con un borrador que ya iguala a la tienda: Simular lo limpia.
  Map<Store, String> _pendingByStore(
      ListingDraft draft, Map<Store, ListingStorePending> pending) {
    final l = context.l10n;
    final version = draft.pendingVersion;
    return {
      for (final store in Store.values)
        if ([
          if ((pending[store]?.locales ?? 0) > 0) ...[
            l.listingPendingLocales(pending[store]!.locales),
            l.listingPendingFields(pending[store]!.fields),
          ],
          // La versión nueva es del App Store.
          if (store == Store.apple && version != null)
            l.listingPendingVersion(version.versionString),
        ]
            case final parts when parts.isNotEmpty)
          store: parts.join(', '),
    };
  }

  /// Selector de tienda con lo pendiente de cada una y las acciones: añadir
  /// idioma, importar borrador y copiar URL.
  Widget _toolbar(
    AsyncValue<ListingSnapshots> appleRead,
    AsyncValue<ListingSnapshots> googleRead,
    ListingDraft draft,
    Map<Store, ListingStorePending> pending, {
    required bool demo,
    required bool mobile,
  }) {
    final l = context.l10n;
    final apple = appleRead.valueOrNull?.apple;
    final google = googleRead.valueOrNull?.google;
    final validation =
        validateListing(apple: apple, google: google, draft: draft);
    final applePlatform = draft.pendingVersion?.platform ?? apple?.platform;
    bool shown(DraftKey k) =>
        k.platform == (k.store == Store.apple ? applePlatform : null);
    bool hasIssues(Store s) => validation.entries
        .any((e) => e.key.store == s && shown(e.key) && e.value.isNotEmpty);
    bool readFailed(Store s) => s == Store.apple
        ? appleRead.hasError || appleRead.valueOrNull?.appleError != null
        : googleRead.hasError || googleRead.valueOrNull?.googleError != null;

    DeskStoreOption storeOption(Store s) {
      final p = pending[s]!;
      final mark = readFailed(s)
          ? Tooltip(
              message: l.listingStoreReadFailed,
              child: Icon(Icons.error_outline,
                  size: DeskSize.smallIcon,
                  semanticLabel: l.listingStoreReadFailed,
                  color: s == _shownStore
                      ? StoreIdentity.of(context, s).onColor
                      : Theme.of(context).colorScheme.error))
          : hasIssues(s)
              ? Tooltip(
                  message: l.listingStoreHasIssues,
                  child: Icon(Icons.warning_amber_rounded,
                      size: DeskSize.smallIcon,
                      semanticLabel: l.listingStoreHasIssues,
                      color: s == _shownStore
                          ? StoreIdentity.of(context, s).onColor
                          : DeskStatus.of(context).warning))
              : null;
      return DeskStoreOption(s,
          note: p.isEmpty ? l.shotsStoreUpToDate : l.shotsStorePending(p.count),
          mark: mark,
          key: ValueKey('listing-store-${s.name}'));
    }

    final store = _shownStore;
    final read = store == Store.apple ? apple != null : google != null;
    final appleLocales = apple == null
        ? 0
        : {
            ...apple.locales.keys,
            for (final k in draft.newLocales.keys)
              if (k.$1 == Store.apple) k.$2,
          }.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DeskSpace.xl),
      child: Wrap(
        spacing: DeskSpace.md,
        runSpacing: DeskSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          DeskStoreSelector(
            key: mobile
                ? const ValueKey('mobile-listing-stores')
                : const ValueKey('listing-stores'),
            semanticLabel: l.listingStoreMenu,
            selected: _shownStore,
            onSelected: (s) => setState(() => _store = s),
            options: [for (final s in Store.values) storeOption(s)],
          ),
          Wrap(
            spacing: DeskSpace.xs,
            runSpacing: DeskSpace.xs,
            children: [
              if (read)
                TextButton.icon(
                  key: ValueKey('add-locale-${store.name}'),
                  onPressed: () => _addLocale(store),
                  icon: const Icon(Icons.add, size: DeskSize.smallIcon),
                  label: Text(l.listingAddLocale),
                ),
              TextButton.icon(
                key: const ValueKey('listing-import'),
                onPressed: demo
                    ? null
                    : () => runDraftImport(context, ref, app, _platform),
                icon: const Icon(Icons.file_download_outlined,
                    size: DeskSize.smallIcon),
                label: Text(l.draftImport),
              ),
              if (store == Store.apple && apple != null && appleLocales > 1)
                TextButton.icon(
                  key: const ValueKey('copy-urls'),
                  onPressed: () => _copyUrls(
                      apple,
                      draft,
                      [
                        ...{
                          ...apple.locales.keys,
                          for (final k in draft.newLocales.keys)
                            if (k.$1 == Store.apple) k.$2,
                        }
                      ]..sort()),
                  icon: const Icon(Icons.link, size: DeskSize.smallIcon),
                  label: Text(l.listingCopyUrls),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Cada tienda carga y falla por su cuenta: cambiar de plataforma en Apple no
  /// tapa la ficha de Google.
  Widget _asyncSection(AsyncValue<ListingSnapshots> v,
          Widget Function(ListingSnapshots) section) =>
      v.when(
        loading: () => const Padding(
            padding: EdgeInsets.all(DeskSpace.xl),
            child: Center(child: CircularProgressIndicator())),
        error: (e, _) => Padding(
            padding: const EdgeInsets.all(DeskSpace.sm),
            child: Text(errorText(context.l10n, e))),
        data: section,
      );

  // ---------------------------------------------------------------- Secciones

  Widget _appleSection(
      ListingSnapshots s, GoogleListingSnapshot? google, ListingDraft draft) {
    final l = context.l10n;
    final apple = s.apple;
    final validation =
        validateListing(apple: apple, google: google, draft: draft);
    final pending = draft.pendingVersion != null;
    final children = <Widget>[];
    if (app.appleAppId == null) {
      children.add(ListingNotice(l.listingNotLinked));
    } else if (s.appleError != null) {
      children.add(ListingNotice(
          l.listingStoreError(Store.apple.label, errorText(l, s.appleError!)),
          error: true));
    } else if (apple == null) {
      children.add(ListingNotice(l.listingNotConnected));
    } else {
      if (apple.platforms.length > 1) {
        children.add(Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.only(bottom: DeskSpace.sm),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(l.listingPlatform),
              const SizedBox(width: DeskSpace.sm),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final p in apple.platforms)
                    ButtonSegment(
                        value: p, label: Text(listingPlatformName(p))),
                ],
                selected: {apple.platform ?? apple.platforms.first},
                onSelectionChanged: (v) => setState(() => _platform = v.first),
              ),
            ]),
          ),
        ));
      }
      final shown = apple.editableVersion ?? apple.liveVersion;
      final pendingVersion = draft.pendingVersion;
      if (pendingVersion != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: DeskSpace.sm,
              children: [
                Text(l.listingVersionPending(pendingVersion.versionString)),
                TextButton(
                  key: const ValueKey('edit-pending-version'),
                  onPressed: () => _prepareVersion(apple),
                  child: Text(l.listingEditPendingVersion),
                ),
                TextButton(
                  key: const ValueKey('remove-pending-version'),
                  onPressed: () => _update((d) => d.withPendingVersion(null)),
                  child: Text(l.listingRemovePendingVersion),
                ),
              ]),
        ));
      } else if (shown != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: Text(l.listingVersionShown(
              shown.versionString,
              versionStatusLabel(
                  l, appleReleaseStatus(shown.state, null), shown.state),
              apple.versionEditable ? l.listingEditable : l.listingReadOnly)),
        ));
      }
      if (!pending && !apple.infoEditable) {
        children.add(ListingNotice(l.listingReadOnlyInfo));
      }
      if (!pending && !apple.versionEditable) {
        children.add(ListingNotice(l.listingReadOnlyVersion));
        children.add(Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.only(bottom: DeskSpace.sm),
            child: OutlinedButton(
              key: const ValueKey('prepare-version'),
              onPressed: () => _prepareVersion(apple),
              child: Text(l.listingPrepareVersion),
            ),
          ),
        ));
      }
      final fresh = <String>{
        for (final k in draft.newLocales.keys)
          if (k.$1 == Store.apple && !apple.locales.containsKey(k.$2)) k.$2,
      };
      final locales = <String>[...apple.locales.keys, ...fresh]..sort();
      if (locales.isEmpty) {
        children.add(ListingNotice(l.listingNoLocales));
      } else {
        children.add(_localePanes(
          store: Store.apple,
          platform: draft.pendingVersion?.platform ?? apple.platform,
          locales: locales,
          fresh: fresh,
          values: (loc) => apple.locales[loc]?.values ?? const {},
          draft: draft,
          validation: validation,
          editable: (f) => fieldEditable(f, apple, draft),
          version: pendingVersion?.versionString ?? shown?.versionString,
        ));
      }
    }
    return KeyedSubtree(
      key: const ValueKey('store-apple'),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  Widget _googleSection(
      ListingSnapshots s, AppleListingSnapshot? apple, ListingDraft draft) {
    final l = context.l10n;
    final google = s.google;
    final validation =
        validateListing(apple: apple, google: google, draft: draft);
    final children = <Widget>[];
    final linked = app.googlePackage?.isNotEmpty == true;
    if (!linked) {
      children.add(ListingNotice(l.listingNotLinked));
    } else if (s.googleError != null) {
      children.add(ListingNotice(
          l.listingStoreError(Store.google.label, errorText(l, s.googleError!)),
          error: true));
    } else if (google == null) {
      children.add(ListingNotice(l.listingNotConnected));
    } else {
      children.add(ListingNotice(l.listingGoogleNote));
      final readAt = s.googleReadAt?.toLocal();
      if (readAt != null) {
        final m = MaterialLocalizations.of(context);
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: Text(
              l.listingGoogleReadAt(
                  '${m.formatShortDate(readAt)} ${m.formatTimeOfDay(TimeOfDay.fromDateTime(readAt))}'),
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ));
      }
      final fresh = <String>{
        for (final k in draft.newLocales.keys)
          if (k.$1 == Store.google && !google.locales.containsKey(k.$2)) k.$2,
      };
      final locales = <String>[...google.locales.keys, ...fresh]..sort((a, b) {
          if (a == google.defaultLanguage) return -1;
          if (b == google.defaultLanguage) return 1;
          return a.compareTo(b);
        });
      if (locales.isEmpty) {
        children.add(ListingNotice(l.listingNoLocales));
      } else {
        children.add(_localePanes(
          store: Store.google,
          platform: null,
          locales: locales,
          fresh: fresh,
          values: (loc) => google.locales[loc] ?? const {},
          draft: draft,
          validation: validation,
          editable: (_) => true,
          version: null,
        ));
      }
    }
    return KeyedSubtree(
      key: const ValueKey('store-google'),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  /// Lista de idiomas a la izquierda (arriba en un iPhone) y el idioma
  /// elegido en el centro.
  Widget _localePanes({
    required Store store,
    required String? platform,
    required List<String> locales,
    required Set<String> fresh,
    required Map<ListingField, String> Function(String) values,
    required ListingDraft draft,
    required Map<DraftKey, List<ListingIssue>> validation,
    required bool Function(ListingField) editable,
    required String? version,
  }) {
    final l = context.l10n;
    final status = {
      for (final loc in locales)
        loc: listingLocaleStatus(
          store: store,
          platform: platform,
          locale: loc,
          values: values(loc),
          draft: draft,
          validation: validation,
          isNew: fresh.contains(loc),
        ),
    };
    final selected =
        locales.contains(_selected[store]) ? _selected[store]! : locales.first;
    bool keep(String loc) => switch (_filter) {
          _LocaleFilter.all => true,
          _LocaleFilter.changed => status[loc]!.hasChanges,
          _LocaleFilter.issues => status[loc]!.hasIssues,
        };
    DeskCellState state(ListingLocaleStatus s) => s.blocking
        ? DeskCellState.problem
        : s.hasIssues
            ? DeskCellState.missing
            : s.hasChanges
                ? DeskCellState.changed
                : DeskCellState.same;
    String? note(ListingLocaleStatus s) {
      final parts = [
        if (s.isNew) l.listingLocaleNoteNew,
        if (s.changes > 0) l.listingLocaleChanges(s.changes),
        if (s.issues > 0) l.listingLocaleIssues(s.issues),
      ];
      return parts.isEmpty ? null : parts.join(' · ');
    }

    final list = KeyedSubtree(
      key: ValueKey('listing-locales-${store.name}'),
      child: DeskLocaleList(
        items: [
          for (final loc in locales)
            if (keep(loc))
              DeskLocaleItem(loc, state(status[loc]!),
                  note: note(status[loc]!)),
        ],
        selected: selected,
        onSelected: (loc) => setState(() => _selected[store] = loc),
        searchHint: l.shotsSearchLabel,
        searchKey: ValueKey('listing-locales-search-${store.name}'),
        itemKey: (loc) => ValueKey('locale-header-${store.name}-$loc'),
        header: DeskFilterChips<_LocaleFilter>(
          options: [
            DeskFilterOption(
                _LocaleFilter.all, l.listingFilterAll, locales.length,
                key: const ValueKey('listing-filter-all')),
            DeskFilterOption(_LocaleFilter.changed, l.listingFilterChanged,
                locales.where((x) => status[x]!.hasChanges).length,
                key: const ValueKey('listing-filter-changed')),
            DeskFilterOption(_LocaleFilter.issues, l.listingFilterIssues,
                locales.where((x) => status[x]!.hasIssues).length,
                key: const ValueKey('listing-filter-issues')),
          ],
          selected: _filter,
          onSelected: (f) => setState(() => _filter = f),
        ),
      ),
    );
    final i = locales.indexOf(selected);
    final centre = _localeBlock(
      store: store,
      platform: platform,
      locale: selected,
      status: status[selected]!,
      values: values(selected),
      draft: draft,
      validation: validation,
      editable: editable,
      version: version,
      prev: i > 0 ? locales[i - 1] : null,
      next: i < locales.length - 1 ? locales[i + 1] : null,
    );
    final scheme = Theme.of(context).colorScheme;
    Widget card(Widget child) => DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(DeskRadius.md),
          ),
          child: child,
        );
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 760) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            card(DeskCollapsibleGroup(
              key: ValueKey('listing-locales-group-${store.name}'),
              title: l.shotsLocalesTitle,
              subtitle: selected,
              child: list,
            )),
            const SizedBox(height: DeskSpace.md),
            centre,
          ],
        );
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 240, child: card(list)),
        const SizedBox(width: DeskSpace.lg),
        Expanded(child: centre),
      ]);
    });
  }

  /// Copia la URL de privacidad y la de soporte de un idioma a otros: a los
  /// que no tienen o a todos. Solo toca lo editable; luego se puede cambiar
  /// a mano en cada idioma.
  Future<void> _copyUrls(AppleListingSnapshot apple, ListingDraft draft,
      List<String> locales) async {
    final platform = draft.pendingVersion?.platform ?? apple.platform;
    DraftKey key(String loc, ListingField f) =>
        DraftKey(store: Store.apple, platform: platform, locale: loc, field: f);
    String value(String loc, ListingField f) =>
        draft.edits[key(loc, f)]?.value ?? apple.locales[loc]?.values[f] ?? '';
    const fields = [
      ListingField.applePrivacyPolicyUrl,
      ListingField.appleSupportUrl,
    ];
    final sources = [
      for (final loc in locales)
        if (fields.any((f) => value(loc, f).trim().isNotEmpty)) loc
    ];
    if (sources.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.listingCopyUrlsNone)));
      return;
    }
    final picked = await showDialog<({String from, bool all})>(
      context: context,
      builder: (_) => ListingCopyUrlsDialog(
        sources: sources,
        preview: (loc) => [for (final f in fields) value(loc, f)],
      ),
    );
    if (picked == null) return;
    await _update((d) {
      var next = d;
      for (final loc in locales) {
        if (loc == picked.from) continue;
        for (final f in fields) {
          final v = value(picked.from, f);
          if (v.trim().isEmpty || !fieldEditable(f, apple, d)) continue;
          if (!picked.all && value(loc, f).trim().isNotEmpty) continue;
          final store = apple.locales[loc]?.values[f] ?? '';
          next = next.withEdit(
              key(loc, f), d.edits[key(loc, f)]?.base ?? store, v,
              current: store);
        }
      }
      return next;
    });
  }

  /// El idioma elegido: título con su nombre en la ficha, Anterior y
  /// Siguiente, y sus campos en dos grupos según su alcance.
  Widget _localeBlock({
    required Store store,
    required String? platform,
    required String locale,
    required ListingLocaleStatus status,
    required Map<ListingField, String> values,
    required ListingDraft draft,
    required Map<DraftKey, List<ListingIssue>> validation,
    required bool Function(ListingField) editable,
    required String? version,
    required String? prev,
    required String? next,
  }) {
    final l = context.l10n;
    final theme = Theme.of(context);
    DraftKey keyOf(ListingField f) =>
        DraftKey(store: store, platform: platform, locale: locale, field: f);
    // Las novedades se escriben en Versiones; aquí solo se leen.
    Widget whatsNew(ListingField f) => ListingWhatsNewCell(
          key: ValueKey('cell-${store.name}-$locale-${f.name}'),
          label: listingFieldLabel(l, f),
          storeValue: values[f] ?? '',
          draftValue: draft.edits[keyOf(f)]?.value,
          onEdit: () => ref.read(openVersionsRequestProvider.notifier).state++,
        );
    Widget cell(ListingField f) => f == ListingField.appleWhatsNew
        ? whatsNew(f)
        : ListingFieldCell(
            key: ValueKey('cell-${store.name}-$locale-${f.name}'),
            label: listingFieldLabel(l, f),
            limit: f.limit,
            storeValue: values[f] ?? '',
            draftValue: draft.edits[keyOf(f)]?.value,
            editable: editable(f),
            issues: validation[keyOf(f)] ?? const [],
            // Se quita solo al igualar lo que la tienda tiene ahora; la base
            // es la de la primera edición (T012 ve el cambio de la consola).
            onChanged: (v) => _update((d) => d.withEdit(
                keyOf(f), d.edits[keyOf(f)]?.base ?? (values[f] ?? ''), v,
                current: values[f] ?? '')),
            onDiscard: () => _update((d) => d.discardField(keyOf(f))),
          );

    Widget group(String id, String title, VersionScope scope,
        List<ListingField> fields) {
      final drafts = fields
          .where((f) =>
              draft.edits[keyOf(f)] != null &&
              draft.edits[keyOf(f)]!.value != (values[f] ?? ''))
          .length;
      final issues = [for (final f in fields) ...?validation[keyOf(f)]].length;
      final subtitle = [
        if (drafts > 0) l.listingGroupDrafts(drafts),
        if (issues > 0) l.listingLocaleIssues(issues),
      ].join(' · ');
      return DecoratedBox(
        key: ValueKey('listing-group-$id-${store.name}'),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(DeskRadius.md),
        ),
        child: Padding(
          padding: const EdgeInsets.all(DeskSpace.xs),
          child: DeskCollapsibleGroup(
            title: title,
            subtitle: subtitle.isEmpty ? null : subtitle,
            trailing: [DeskScopeTag(scope: scope, version: version)],
            initiallyExpanded: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final f in fields) cell(f)],
            ),
          ),
        ),
      );
    }

    final fields = ListingField.forStore(store);
    final ofVersion = [
      if (store == Store.apple) ...fields.where(listingFieldOfVersion)
    ];
    final ofListing = [
      for (final f in fields)
        if (!ofVersion.contains(f)) f
    ];
    final warning = DeskStatus.of(context).warning;
    return Column(
      key: ValueKey('locale-${store.name}-$locale'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          key: const ValueKey('listing-locale-header'),
          spacing: DeskSpace.md,
          runSpacing: DeskSpace.xs,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: DeskLocaleName(locale,
                  codeKey: const ValueKey('listing-locale-title'),
                  nameStyle: theme.textTheme.headlineSmall),
            ),
            Wrap(
              spacing: DeskSpace.xs,
              runSpacing: DeskSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (status.isNew)
                  Text(l.listingNewLocaleMark,
                      style: TextStyle(
                          fontWeight: FontWeight.w600, color: warning)),
                if (status.hasChanges)
                  TextButton(
                      onPressed: () => _discardLocale(store, platform, locale),
                      child: Text(l.listingDiscardLocale)),
                OutlinedButton.icon(
                  key: const ValueKey('listing-prev'),
                  onPressed: prev == null
                      ? null
                      : () => setState(() => _selected[store] = prev),
                  icon:
                      const Icon(Icons.chevron_left, size: DeskSize.smallIcon),
                  label: Text(l.shotsPrevLocale),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('listing-next'),
                  onPressed: next == null
                      ? null
                      : () => setState(() => _selected[store] = next),
                  icon:
                      const Icon(Icons.chevron_right, size: DeskSize.smallIcon),
                  label: Text(l.shotsNextLocale),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: DeskSpace.md),
        if (ofVersion.isNotEmpty) ...[
          group(
              'version',
              version == null
                  ? l.listingGroupVersionNone
                  : l.listingGroupVersion(version),
              VersionScope.version,
              ofVersion),
          const SizedBox(height: DeskSpace.md),
        ],
        group('listing', l.listingGroupListing, VersionScope.app, ofListing),
      ],
    );
  }
}

/// Filtro de la lista de idiomas de Textos.
enum _LocaleFilter { all, changed, issues }
