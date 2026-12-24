import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../design_system/write_progress_view.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../versions/versions_overview.dart' show versionStatusLabel;
import 'draft_import_flow.dart';
import 'listing_controller.dart';
import 'listing_flow.dart';
import 'listing_sections.dart';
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
  ListingLocaleFilter _filter = ListingLocaleFilter.all;

  /// Las operaciones de Textos sobre la app que se ve ahora.
  ListingController get _controller =>
      ListingController(ref, app, onSaveError: _saveError);

  void _saveError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text(context.l10n.listingSaveError(errorText(context.l10n, e)))));
  }

  Future<void> _update(ListingDraft Function(ListingDraft) change) =>
      _controller.update(change);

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
    await _controller.discardAll();
  }

  Future<void> _discardLocale(
      Store store, String? platform, String locale) async {
    final l = context.l10n;
    if (!await _confirm(l.listingDiscardLocaleTitle(locale),
        l.listingDiscardLocaleBody(store.label))) {
      return;
    }
    await _controller.discardLocale(store, platform, locale);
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

  Future<ListingComputed> _computeFresh() => _controller.computeFresh(_key);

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
    final key = _key;
    final flow = _controller.applyFlow(key, l);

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
        _controller.rereadAfter(plan.plan, key);
    }
  }

  Future<void> _addLocale(Store store) async {
    final l = context.l10n;
    final choices = _controller.localeChoices(store, _key);
    if (choices.options.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.listingAddLocaleNone)));
      return;
    }
    final picked = await showDialog<({String locale, String? copyFrom})>(
      context: context,
      builder: (_) => ListingAddLocaleDialog(
          store: store,
          options: choices.options,
          sources: [...choices.inStore]..sort()),
    );
    if (picked == null) return;
    // El idioma recién añadido se elige para poder escribirlo.
    setState(() {
      _selected[store] = picked.locale;
      _filter = ListingLocaleFilter.all;
    });
    await _controller.addLocale(store, _key, picked.locale,
        copyFrom: picked.copyFrom);
  }

  Future<void> _prepareVersion(AppleListingSnapshot apple) async {
    final v = await showDialog<String>(
      context: context,
      builder: (_) => ListingPrepareVersionDialog(
          initial: _controller.suggestedVersion(apple)),
    );
    if (v == null) return;
    await _controller.prepareVersion(apple, v);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final demo = ref.watch(demoModeProvider);
    final viewOnly = ref.watch(viewOnlyProvider);
    final platform = Theme.of(context).platform;
    final mobile = (platform == TargetPlatform.iOS ||
            platform == TargetPlatform.android) &&
        MediaQuery.sizeOf(context).width < 700;
    final apple = ref.watch(appleListingProvider(_key));
    final google = ref.watch(googleListingProvider(app.id));
    final hasMicrosoft = app.linkedTo(Store.microsoft);
    final microsoft = hasMicrosoft
        ? ref.watch(microsoftListingProvider(app.id))
        : const AsyncValue<ListingSnapshots>.data(ListingSnapshots());
    final draft = ref.watch(
            localDataProvider.select((a) => a.value?.listingDrafts[app.id])) ??
        ListingDraft();
    final a = apple.value?.apple;
    final g = google.value?.google;
    final pending = {
      Store.apple: listingStorePending(Store.apple, draft, apple: a),
      Store.google: listingStorePending(Store.google, draft, google: g),
      if (hasMicrosoft)
        Store.microsoft: listingStorePending(Store.microsoft, draft,
            microsoft: microsoft.value?.microsoft),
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
                if (hasMicrosoft) {
                  ref.invalidate(microsoftListingProvider(app.id));
                }
              },
              icon: const Icon(Icons.refresh, size: DeskSize.smallIcon),
              label: Text(l.listingReload),
            ),
          ],
        ),
        ListingToolbar(
          appleRead: apple,
          googleRead: google,
          microsoftRead: microsoft,
          draft: draft,
          pending: pending,
          shownStore: _shownStore,
          mobile: mobile,
          onStore: (s) => setState(() => _store = s),
          onAddLocale: _addLocale,
          onImport:
              demo ? null : () => runDraftImport(context, ref, app, _platform),
          onCopyUrls: _copyUrls,
          viewOnly: viewOnly,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, DeskSpace.sm, DeskSpace.xl, DeskSpace.xl),
            children: [
              if (_shownStore == Store.apple)
                _asyncSection(apple, (s) => _appleSection(s, g, draft))
              else if (_shownStore == Store.microsoft)
                _asyncSection(microsoft, (s) => _microsoftSection(s, draft))
              else ...[
                if (google.value?.cacheError != null)
                  ListingNotice(
                      l.listingCacheError(
                          errorText(l, google.value!.cacheError!)),
                      warning: true),
                _asyncSection(google, (s) => _googleSection(s, a, draft)),
              ],
            ],
          ),
        ),
        if (!viewOnly)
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
    final viewOnly = ref.watch(viewOnlyProvider);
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
            // Wrap: en un teléfono estrecho el selector baja de línea.
            child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: DeskSpace.sm,
                runSpacing: DeskSpace.xs,
                children: [
                  Text(l.listingPlatform),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: [
                      for (final p in apple.platforms)
                        ButtonSegment(
                            value: p, label: Text(listingPlatformName(p))),
                    ],
                    selected: {apple.platform ?? apple.platforms.first},
                    onSelectionChanged: (v) =>
                        setState(() => _platform = v.first),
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
                if (!viewOnly) ...[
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
                ],
              ]),
        ));
      } else if (shown != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: Text(l.listingVersionShown(
              shown.versionString,
              versionStatusLabel(
                  l, appleReleaseStatus(shown.state, null), shown.state),
              apple.versionEditable && !viewOnly
                  ? l.listingEditable
                  : l.listingReadOnly)),
        ));
      }
      if (!viewOnly && !pending && !apple.infoEditable) {
        children.add(ListingNotice(l.listingReadOnlyInfo));
      }
      if (!viewOnly && !pending && !apple.versionEditable) {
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
        children.add(_panes(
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
        children.add(_panes(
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

  Widget _microsoftSection(ListingSnapshots s, ListingDraft draft) {
    final l = context.l10n;
    final ms = s.microsoft;
    final validation = validateListing(microsoft: ms, draft: draft);
    final children = <Widget>[];
    if (s.microsoftError != null) {
      children.add(ListingNotice(
          l.listingStoreError(
              Store.microsoft.label, errorText(l, s.microsoftError!)),
          error: true));
    } else if (ms == null) {
      children.add(ListingNotice(l.listingNotConnected));
    } else if (ms.submissionId == null) {
      children.add(ListingNotice(l.listingReasonMicrosoftNotPublished));
    } else {
      children.add(ListingNotice(ms.editable
          ? l.listingMicrosoftPending
          : l.listingReasonMicrosoftBusy(ms.pendingStatus ?? '')));
      children.add(ListingNotice(l.listingMicrosoftNoTitle));
      final fresh = <String>{
        for (final k in draft.newLocales.keys)
          if (k.$1 == Store.microsoft && !ms.locales.containsKey(k.$2)) k.$2,
      };
      final locales = <String>[...ms.locales.keys, ...fresh]..sort();
      if (locales.isEmpty) {
        children.add(ListingNotice(l.listingNoLocales));
      } else {
        children.add(_panes(
          store: Store.microsoft,
          platform: null,
          locales: locales,
          fresh: fresh,
          values: (loc) => ms.locales[loc] ?? const {},
          draft: draft,
          validation: validation,
          editable: (_) => ms.editable,
          version: null,
        ));
      }
    }
    return KeyedSubtree(
      key: const ValueKey('store-microsoft'),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  /// La lista de idiomas y el idioma elegido de una tienda, con lo que la
  /// página recuerda: idioma elegido por tienda y filtro.
  Widget _panes({
    required Store store,
    required String? platform,
    required List<String> locales,
    required Set<String> fresh,
    required Map<ListingField, String> Function(String) values,
    required ListingDraft draft,
    required Map<DraftKey, List<ListingIssue>> validation,
    required bool Function(ListingField) editable,
    required String? version,
  }) =>
      ListingLocalePanes(
        store: store,
        platform: platform,
        locales: locales,
        fresh: fresh,
        values: values,
        draft: draft,
        validation: validation,
        editable: editable,
        version: version,
        chosen: _selected[store],
        filter: _filter,
        onSelected: (loc) => setState(() => _selected[store] = loc),
        onFilter: (f) => setState(() => _filter = f),
        onUpdate: _update,
        viewOnly: ref.watch(viewOnlyProvider),
        onDiscardLocale: (loc) => _discardLocale(store, platform, loc),
        onEditNotes: () =>
            ref.read(openVersionsRequestProvider.notifier).value++,
      );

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
}
