import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../design_system/write_progress_view.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'draft_import_flow.dart';
import 'listing_flow.dart';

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

  /// Idiomas abiertos (`<tienda>-<idioma>`); se recuerdan al cambiar de tienda.
  final _openLocales = <String>{};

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
    final ListingComputed first;
    try {
      first = await _progress(l.listingReading, _computeFresh);
    } catch (e) {
      _showError(e);
      return;
    }
    if (!mounted) return;
    if (!first.hasSteps) {
      await showListingPlanDialog(context,
          computed: first, nothingToApply: true);
      return;
    }
    if (!await showListingConfirmDialog(context, app: app, computed: first)) {
      return;
    }
    if (!mounted) return;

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

    ListingComputed? second;
    ListingApplyResult? result;
    try {
      await runWithWriteProgress(
        context,
        title: l.listingApplying,
        units: l.writeProgressRequests,
        detail: (p) => p.store?.label,
        work: (report) async {
          // Otra lectura nueva: lo que se envía sale de ella, no de la de antes.
          second = await _computeFresh();
          // Nunca se envía nada que no estuviera en la lista confirmada.
          if (!planCovers(first.plan, second!.plan)) return;
          result = await applyListingChanges(second!.plan,
              appleSend: senders.apple,
              googleSend: senders.google,
              appleReread: reread,
              onProgress: report);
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
          content: Text(l.listingStoreChangedAgain),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
          ],
        ),
      );
      return;
    }

    // Las tiendas ya respondieron: si algo no se guarda, se avisa y el
    // resultado se ve igualmente.
    final warnings = <String>[];
    for (final e in textsHistory(l, appRef, res, DateTime.now())) {
      try {
        await store.addHistory(e);
      } catch (err) {
        if (warnings.isEmpty) warnings.add(l.historySaveError('$err'));
      }
    }
    try {
      await store.mutateOrRevert((d) {
        final next =
            draftAfterApply(d.listingDrafts[appRef.id] ?? ListingDraft(), res);
        return d.withListingDraft(appRef.id, next);
      });
    } catch (err) {
      warnings.add(l.listingSaveError(errorText(l, err)));
    }
    if (!mounted) return;
    final plan = second!.plan;
    await showListingResultDialog(context,
        result: res, plan: plan, warnings: warnings);
    if (!mounted) return;
    // Lo que se ve vuelve a leerse de la tienda; Google solo si se tocó.
    if (plan.steps.any((s) => s.store == Store.apple)) {
      ref.invalidate(appleListingProvider(key));
    }
    if (plan.steps.any((s) => s.store == Store.google)) {
      ref.invalidate(googleListingProvider(appRef.id));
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
      builder: (_) => _AddLocaleDialog(
          store: store, options: options, sources: [...inStore]..sort()),
    );
    if (picked == null) return;
    final platform = store == Store.apple
        ? (draft.pendingVersion?.platform ?? a?.platform)
        : null;
    // El idioma recién añadido se abre para poder escribirlo.
    setState(() => _openLocales.add('${store.name}-${picked.locale}'));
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
      builder: (_) => _PrepareVersionDialog(initial: initial),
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
            const SizedBox(width: DeskSpace.xs),
            IconButton(
              key: const ValueKey('listing-import'),
              tooltip: l.draftImport,
              onPressed: demo
                  ? null
                  : () => runDraftImport(context, ref, app, _platform),
              icon: const Icon(Icons.file_download_outlined,
                  size: DeskSize.smallIcon),
            ),
            const SizedBox(width: DeskSpace.xs),
            TextButton(
              onPressed: draft.isEmpty ? null : _discardApp,
              child: Text(l.listingDiscardApp),
            ),
            const SizedBox(width: DeskSpace.xs),
            OutlinedButton(
              key: const ValueKey('listing-simulate'),
              onPressed: draft.isEmpty ? null : _simulate,
              child: Text(l.listingSimulate),
            ),
            const SizedBox(width: DeskSpace.xs),
            FilledButton(
              key: const ValueKey('listing-apply'),
              onPressed: demo || draft.isEmpty ? null : _apply,
              child: Text(l.listingApply),
            ),
          ],
        ),
        if (mobile)
          SizedBox(
              height: 76,
              child: _storeMenu(apple, google, draft, horizontal: true)),
        if (draft.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DeskSpace.xl),
            child: Text(l.listingNoChangesHint,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!mobile) _storeMenu(apple, google, draft),
              if (!mobile) const VerticalDivider(width: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                      DeskSpace.lg, DeskSpace.xs, DeskSpace.xl, DeskSpace.xl),
                  children: [
                    if (_shownStore == Store.apple)
                      _asyncSection(
                          apple,
                          (s) => _appleSection(
                              s, google.valueOrNull?.google, draft))
                    else ...[
                      if (google.valueOrNull?.cacheError != null)
                        _Notice(
                            l.listingCacheError(
                                errorText(l, google.valueOrNull!.cacheError!)),
                            warning: true),
                      _asyncSection(
                          google,
                          (s) => _googleSection(
                              s, apple.valueOrNull?.apple, draft)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Menú lateral: qué tienda se ve, y si tiene borrador o avisos.
  /// Marca lo mismo que marcan los paneles: la plataforma que se ve y solo lo
  /// que difiere de la tienda.
  Widget _storeMenu(AsyncValue<ListingSnapshots> appleRead,
      AsyncValue<ListingSnapshots> googleRead, ListingDraft draft,
      {bool horizontal = false}) {
    final l = context.l10n;
    final apple = appleRead.valueOrNull?.apple;
    final google = googleRead.valueOrNull?.google;
    final validation =
        validateListing(apple: apple, google: google, draft: draft);
    final applePlatform = draft.pendingVersion?.platform ?? apple?.platform;
    bool shown(DraftKey k) =>
        k.platform == (k.store == Store.apple ? applePlatform : null);
    String? current(DraftKey k) => k.store == Store.apple
        ? (apple == null
            ? null
            : apple.locales[k.locale]?.values[k.field] ?? '')
        : (google == null ? null : google.locales[k.locale]?[k.field] ?? '');
    bool hasDraft(Store s) =>
        (s == Store.apple && draft.pendingVersion != null) ||
        draft.newLocales.keys.any((k) => k.$1 == s) ||
        draft.edits.entries.any((e) =>
            e.key.store == s &&
            shown(e.key) &&
            e.value.value != current(e.key));
    bool hasIssues(Store s) => validation.entries
        .any((e) => e.key.store == s && shown(e.key) && e.value.isNotEmpty);
    bool readFailed(Store s) => s == Store.apple
        ? appleRead.hasError || appleRead.valueOrNull?.appleError != null
        : googleRead.hasError || googleRead.valueOrNull?.googleError != null;
    return SizedBox(
      key: horizontal ? const ValueKey('mobile-listing-stores') : null,
      width: horizontal ? null : 200,
      child: Semantics(
        label: l.listingStoreMenu,
        child: ListView(
          scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
          padding: const EdgeInsets.symmetric(
              horizontal: DeskSpace.sm, vertical: DeskSpace.xs),
          children: [
            for (final s in [Store.apple, Store.google])
              SizedBox(
                  width: horizontal ? 160 : null,
                  child: ListTile(
                    key: ValueKey('listing-store-${s.name}'),
                    selected: _shownStore == s,
                    dense: true,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(DeskRadius.md)),
                    selectedTileColor:
                        Theme.of(context).colorScheme.secondaryContainer,
                    title: Text(s.label),
                    subtitle: hasDraft(s)
                        ? Text(l.listingStoreHasDraft,
                            style: TextStyle(
                                color: DeskStatus.of(context).warning))
                        : null,
                    trailing: readFailed(s)
                        ? Tooltip(
                            message: l.listingStoreReadFailed,
                            child: Icon(Icons.error_outline,
                                size: DeskSize.smallIcon,
                                semanticLabel: l.listingStoreReadFailed,
                                color: Theme.of(context).colorScheme.error))
                        : hasIssues(s)
                            ? Tooltip(
                                message: l.listingStoreHasIssues,
                                child: Icon(Icons.warning_amber_rounded,
                                    size: DeskSize.smallIcon,
                                    semanticLabel: l.listingStoreHasIssues,
                                    color: DeskStatus.of(context).warning))
                            : null,
                    onTap: () => setState(() => _store = s),
                  )),
          ],
        ),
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
      children.add(_Notice(l.listingNotLinked));
    } else if (s.appleError != null) {
      children.add(_Notice(
          l.listingStoreError(Store.apple.label, errorText(l, s.appleError!)),
          error: true));
    } else if (apple == null) {
      children.add(_Notice(l.listingNotConnected));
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
                    ButtonSegment(value: p, label: Text(_platformName(p))),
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
          child: Row(children: [
            Text(l.listingVersionPending(pendingVersion.versionString)),
            const SizedBox(width: DeskSpace.sm),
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
              shown.state ?? '',
              apple.versionEditable ? l.listingEditable : l.listingReadOnly)),
        ));
      }
      if (!pending && !apple.infoEditable) {
        children.add(_Notice(l.listingReadOnlyInfo));
      }
      if (!pending && !apple.versionEditable) {
        children.add(_Notice(l.listingReadOnlyVersion));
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
      children.add(Wrap(spacing: DeskSpace.sm, children: [
        _addLocaleButton(Store.apple),
        if (locales.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: DeskSpace.sm),
            child: TextButton.icon(
              key: const ValueKey('copy-urls'),
              onPressed: () => _copyUrls(apple, draft, locales),
              icon: const Icon(Icons.link, size: DeskSize.smallIcon),
              label: Text(l.listingCopyUrls),
            ),
          ),
      ]));
      if (locales.isEmpty) children.add(_Notice(l.listingNoLocales));
      for (final loc in locales) {
        children.add(_localeBlock(
          store: Store.apple,
          platform: draft.pendingVersion?.platform ?? apple.platform,
          locale: loc,
          isNew: fresh.contains(loc),
          values: apple.locales[loc]?.values ?? const {},
          draft: draft,
          validation: validation,
          editable: (f) => fieldEditable(f, apple, draft),
        ));
      }
    }
    return KeyedSubtree(
      key: const ValueKey('store-apple'),
      child: DeskSection(
        title: Store.apple.label,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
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
      children.add(_Notice(l.listingNotLinked));
    } else if (s.googleError != null) {
      children.add(_Notice(
          l.listingStoreError(Store.google.label, errorText(l, s.googleError!)),
          error: true));
    } else if (google == null) {
      children.add(_Notice(l.listingNotConnected));
    } else {
      children.add(_Notice(l.listingGoogleNote));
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
      children.add(_addLocaleButton(Store.google));
      final fresh = <String>{
        for (final k in draft.newLocales.keys)
          if (k.$1 == Store.google && !google.locales.containsKey(k.$2)) k.$2,
      };
      final locales = <String>[...google.locales.keys, ...fresh]..sort((a, b) {
          if (a == google.defaultLanguage) return -1;
          if (b == google.defaultLanguage) return 1;
          return a.compareTo(b);
        });
      if (locales.isEmpty) children.add(_Notice(l.listingNoLocales));
      for (final loc in locales) {
        children.add(_localeBlock(
          store: Store.google,
          platform: null,
          locale: loc,
          isNew: fresh.contains(loc),
          values: google.locales[loc] ?? const {},
          draft: draft,
          validation: validation,
          editable: (_) => true,
        ));
      }
    }
    return KeyedSubtree(
      key: const ValueKey('store-google'),
      child: DeskSection(
        title: Store.google.label,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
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
      builder: (_) => _CopyUrlsDialog(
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

  Widget _addLocaleButton(Store store) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: TextButton.icon(
            key: ValueKey('add-locale-${store.name}'),
            onPressed: () => _addLocale(store),
            icon: const Icon(Icons.add, size: DeskSize.smallIcon),
            label: Text(context.l10n.listingAddLocale),
          ),
        ),
      );

  Widget _localeBlock({
    required Store store,
    required String? platform,
    required String locale,
    bool isNew = false,
    required Map<ListingField, String> values,
    required ListingDraft draft,
    required Map<DraftKey, List<ListingIssue>> validation,
    required bool Function(ListingField) editable,
  }) {
    final l = context.l10n;
    DraftKey keyOf(ListingField f) =>
        DraftKey(store: store, platform: platform, locale: locale, field: f);
    // Cambia algo respecto a la tienda (una entrada que ya la iguala no cuenta).
    final edited = isNew ||
        draft.edits.entries.any((e) =>
            e.key.store == store &&
            e.key.locale == locale &&
            e.key.platform == platform &&
            e.value.value != (values[e.key.field] ?? ''));
    final id = '${store.name}-$locale';
    final open = _openLocales.contains(id);
    final nameField = store == Store.apple
        ? ListingField.appleName
        : ListingField.googleTitle;
    final name =
        draft.edits[keyOf(nameField)]?.value ?? values[nameField] ?? '';
    final issues = [
      for (final f in ListingField.forStore(store)) ...?validation[keyOf(f)],
    ].length;
    final theme = Theme.of(context);
    return Container(
      key: ValueKey('locale-${store.name}-$locale'),
      margin: const EdgeInsets.only(bottom: DeskSpace.sm),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(DeskRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            hint: l.listingToggleLocale,
            child: InkWell(
              key: ValueKey('locale-header-$id'),
              borderRadius: BorderRadius.circular(DeskRadius.md),
              onTap: () => setState(
                  () => open ? _openLocales.remove(id) : _openLocales.add(id)),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: DeskSpace.sm, vertical: DeskSpace.xs),
                child: Row(children: [
                  Icon(open ? Icons.expand_less : Icons.expand_more,
                      size: DeskSize.smallIcon),
                  const SizedBox(width: DeskSpace.xs),
                  SizedBox(
                    width: 72,
                    child: Semantics(
                        header: true,
                        child: Text(locale, style: theme.textTheme.titleSmall)),
                  ),
                  if (!open)
                    Expanded(
                      child: Text(name.isEmpty ? '—' : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: name.isEmpty
                                  ? theme.colorScheme.onSurfaceVariant
                                  : null)),
                    )
                  else
                    const Spacer(),
                  if (isNew || edited || (!open && issues > 0))
                    Flexible(
                      child: Wrap(
                        spacing: DeskSpace.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (isNew)
                            Text(l.listingNewLocaleMark,
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: DeskStatus.of(context).warning)),
                          if (!open && edited && !isNew)
                            Text(l.listingDraftMark,
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: DeskStatus.of(context).warning)),
                          if (!open && issues > 0)
                            Text(l.listingLocaleIssues(issues),
                                style: TextStyle(
                                    color: DeskStatus.of(context).warning)),
                          if (edited)
                            TextButton(
                                onPressed: () =>
                                    _discardLocale(store, platform, locale),
                                child: Text(l.listingDiscardLocale)),
                        ],
                      ),
                    ),
                ]),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  DeskSpace.sm, 0, DeskSpace.sm, DeskSpace.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final f in ListingField.forStore(store))
                    _FieldCell(
                      key: ValueKey('cell-${store.name}-$locale-${f.name}'),
                      label: listingFieldLabel(l, f),
                      limit: f.limit,
                      storeValue: values[f] ?? '',
                      draftValue: draft.edits[keyOf(f)]?.value,
                      editable: editable(f),
                      issues: validation[keyOf(f)] ?? const [],
                      // Se quita solo al igualar lo que la tienda tiene ahora; la base
                      // es la de la primera edición (T012 ve el cambio de la consola).
                      onChanged: (v) => _update((d) => d.withEdit(keyOf(f),
                          d.edits[keyOf(f)]?.base ?? (values[f] ?? ''), v,
                          current: values[f] ?? '')),
                      onDiscard: () => _update((d) => d.discardField(keyOf(f))),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String _platformName(String p) => switch (p) {
      'IOS' => 'iOS',
      'MAC_OS' => 'macOS',
      'TV_OS' => 'tvOS',
      'VISION_OS' => 'visionOS',
      _ => p,
    };

String _issueText(AppLocalizations l, ListingIssue i) {
  final d = i.detail ?? '';
  return switch (i.kind) {
    ListingIssueKind.overLimit => l.listingOverLimit(d),
    ListingIssueKind.missingRequired => l.listingMissingRequired(d),
    ListingIssueKind.duplicateKeyword => l.listingDuplicateKeyword(d),
    ListingIssueKind.keywordInNameOrSubtitle => l.listingKeywordInTitle(d),
    ListingIssueKind.spaceAfterComma => l.listingSpaceAfterComma,
    ListingIssueKind.missingUrl => l.listingMissingUrl,
  };
}

/// Aviso en línea; `error` lo pinta como fallo, `warning` como aviso.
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

/// Un campo de un idioma: valor, contador, marca de borrador y avisos.
class _FieldCell extends StatefulWidget {
  const _FieldCell({
    super.key,
    required this.label,
    required this.limit,
    required this.storeValue,
    required this.draftValue,
    required this.editable,
    required this.issues,
    required this.onChanged,
    required this.onDiscard,
  });
  final String label;
  final int limit;
  final String storeValue;
  final String? draftValue;
  final bool editable;
  final List<ListingIssue> issues;
  final ValueChanged<String> onChanged;
  final VoidCallback onDiscard;

  @override
  State<_FieldCell> createState() => _FieldCellState();
}

class _FieldCellState extends State<_FieldCell> {
  late final TextEditingController _controller =
      TextEditingController(text: _value);

  String get _value => widget.draftValue ?? widget.storeValue;

  @override
  void didUpdateWidget(_FieldCell old) {
    super.didUpdateWidget(old);
    // Cambió por fuera (descartar, recargar, guardado revertido).
    if (_controller.text != _value) {
      _controller.value = TextEditingValue(
          text: _value,
          selection: TextSelection.collapsed(offset: _value.length));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    // Borrador: lo escrito difiere de lo que la tienda tiene ahora.
    final isDraft =
        widget.draftValue != null && widget.draftValue != widget.storeValue;
    final length = listingLength(_value);
    return Padding(
      padding: const EdgeInsets.only(top: DeskSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Flexible(
              child: Text(widget.label,
                  style: theme.textTheme.labelLarge,
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: DeskSpace.xs),
            if (isDraft)
              Text(l.listingDraftMark,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: DeskStatus.of(context).warning)),
            if (!widget.editable)
              Padding(
                padding: const EdgeInsets.only(left: DeskSpace.xs),
                child: Text(l.listingReadOnly,
                    style:
                        TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              ),
            const Spacer(),
            Text('$length/${widget.limit}',
                style: DeskType.numeric.copyWith(
                    color: length > widget.limit
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant)),
            if (isDraft)
              IconButton(
                tooltip: l.listingDiscardField,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.undo, size: DeskSize.smallIcon),
                onPressed: widget.onDiscard,
              ),
          ]),
          const SizedBox(height: DeskSpace.xxs),
          if (widget.editable)
            TextField(
              controller: _controller,
              minLines: 1,
              maxLines: 6,
              onChanged: widget.onChanged,
            )
          else
            SelectableText(_value),
          for (final i in widget.issues)
            Padding(
              padding: const EdgeInsets.only(top: DeskSpace.xxs),
              child: Text(_issueText(l, i),
                  style: TextStyle(
                      color: i.kind.blocking
                          ? theme.colorScheme.error
                          : DeskStatus.of(context).warning)),
            ),
        ],
      ),
    );
  }
}

/// Elegir el idioma nuevo y, si se quiere, de cuál copiar los textos.
class _AddLocaleDialog extends StatefulWidget {
  const _AddLocaleDialog(
      {required this.store, required this.options, required this.sources});
  final Store store;
  final List<String> options;
  final List<String> sources;

  @override
  State<_AddLocaleDialog> createState() => _AddLocaleDialogState();
}

class _AddLocaleDialogState extends State<_AddLocaleDialog> {
  late String _locale = widget.options.first;
  String _copy = '';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.listingAddLocaleTitle(widget.store.label)),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.listingAddLocaleLabel),
            const SizedBox(height: DeskSpace.xs),
            DeskSelect<String>(
              key: const ValueKey('add-locale-pick'),
              width: 220,
              value: _locale,
              options: {for (final o in widget.options) o: o},
              onChanged: (v) => setState(() => _locale = v),
            ),
            if (widget.sources.isNotEmpty) ...[
              const SizedBox(height: DeskSpace.md),
              Text(l.listingAddLocaleCopy),
              const SizedBox(height: DeskSpace.xs),
              DeskSelect<String>(
                key: const ValueKey('add-locale-copy'),
                width: 220,
                value: _copy,
                options: {
                  '': l.listingAddLocaleCopyNone,
                  for (final s in widget.sources) s: s,
                },
                onChanged: (v) => setState(() => _copy = v),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('add-locale-confirm'),
          onPressed: () => Navigator.pop(context,
              (locale: _locale, copyFrom: _copy.isEmpty ? null : _copy)),
          child: Text(l.listingAddLocaleAction),
        ),
      ],
    );
  }
}

/// Elige de qué idioma se copian las URL y a cuáles.
class _CopyUrlsDialog extends StatefulWidget {
  const _CopyUrlsDialog({required this.sources, required this.preview});
  final List<String> sources;
  final List<String> Function(String locale) preview;

  @override
  State<_CopyUrlsDialog> createState() => _CopyUrlsDialogState();
}

class _CopyUrlsDialogState extends State<_CopyUrlsDialog> {
  late String _from = widget.sources.first;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted =
        TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final urls = widget.preview(_from);
    return AlertDialog(
      title: Text(l.listingCopyUrlsTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.listingCopyUrlsFrom),
            const SizedBox(height: DeskSpace.xs),
            DeskSelect<String>(
              key: const ValueKey('copy-urls-from'),
              width: 220,
              value: _from,
              options: {for (final s in widget.sources) s: s},
              onChanged: (v) => setState(() => _from = v),
            ),
            const SizedBox(height: DeskSpace.sm),
            Text(
                '${l.listingFieldApplePrivacyUrl}: '
                '${urls[0].isEmpty ? '—' : urls[0]}',
                style: muted),
            Text(
                '${l.listingFieldAppleSupportUrl}: '
                '${urls[1].isEmpty ? '—' : urls[1]}',
                style: muted),
            const SizedBox(height: DeskSpace.md),
            RadioGroup<bool>(
              groupValue: _all,
              onChanged: (v) => setState(() => _all = v ?? false),
              child: Column(children: [
                RadioListTile<bool>(
                  key: const ValueKey('copy-urls-missing'),
                  contentPadding: EdgeInsets.zero,
                  value: false,
                  title: Text(l.listingCopyUrlsMissing),
                ),
                RadioListTile<bool>(
                  key: const ValueKey('copy-urls-all'),
                  contentPadding: EdgeInsets.zero,
                  value: true,
                  title: Text(l.listingCopyUrlsAll),
                ),
              ]),
            ),
            Text(l.listingCopyUrlsNote, style: muted),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('copy-urls-confirm'),
          onPressed: () => Navigator.pop(context, (from: _from, all: _all)),
          child: Text(l.listingCopyUrlsAction),
        ),
      ],
    );
  }
}

/// Número de la versión de App Store que se crea al aplicar.
class _PrepareVersionDialog extends StatefulWidget {
  const _PrepareVersionDialog({required this.initial});
  final String initial;

  @override
  State<_PrepareVersionDialog> createState() => _PrepareVersionDialogState();
}

class _PrepareVersionDialogState extends State<_PrepareVersionDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.listingPrepareTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.listingPrepareBody),
            const SizedBox(height: DeskSpace.md),
            TextField(
              key: const ValueKey('prepare-version-field'),
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(labelText: l.listingPrepareField),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) Navigator.pop(context, v);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (_, v, __) => FilledButton(
            key: const ValueKey('prepare-version-confirm'),
            onPressed: v.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, v.text),
            child: Text(l.listingPrepareAction),
          ),
        ),
      ],
    );
  }
}
