import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_locale_list.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../l10n_locales.dart';
import '../../providers.dart';
import '../listing/listing_widgets.dart' show ListingAddLocaleDialog;
import '../versions/screenshots_labels.dart';
import '../versions/screenshots_pieces.dart';
import 'pages_controller.dart';
import 'pages_dialogs.dart';
import 'pages_labels.dart';

/// Una página personalizada: su enlace, sus textos, sus capturas y sus
/// palabras clave por idioma.
class PageEditor extends ConsumerStatefulWidget {
  const PageEditor({
    super.key,
    required this.app,
    required this.controller,
    required this.page,
    required this.edit,
    required this.viewOnly,
    required this.onBack,
    required this.onMessage,
    required this.onNewVersion,
    required this.onVisibility,
    required this.onReview,
  });
  final LinkedApp app;
  final PagesController controller;
  final CustomPage page;
  final PageEdit edit;

  /// Modo consulta: se ve, pero no se toca.
  final bool viewOnly;

  /// Vuelve a la lista; null si la lista ya está al lado.
  final VoidCallback? onBack;
  final ValueChanged<String> onMessage;
  final VoidCallback onNewVersion;
  final VoidCallback onVisibility;
  final VoidCallback onReview;

  @override
  ConsumerState<PageEditor> createState() => _PageEditorState();
}

class _PageEditorState extends ConsumerState<PageEditor> {
  String? _locale;
  final _localeMenu = MenuController();

  /// Se ven también los tamaños de los dispositivos antiguos.
  bool _allSizes = false;

  CustomPage get page => widget.page;

  Future<void> _edit(PageEdit Function(PageEdit) change) =>
      widget.controller.edit(page.id, change);

  /// Los textos, capturas y enlace se pueden tocar.
  bool get _editable => !widget.viewOnly && (page.latest?.editable ?? false);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final version = page.latest;
    final async = version == null
        ? const AsyncData<PageContent>({})
        : ref.watch(pageContentProvider(version.id));
    final view = CustomPageView(page, async.value ?? const {}, widget.edit);
    final locale =
        view.locales.contains(_locale) ? _locale : view.locales.firstOrNull;
    return ListView(
      key: const ValueKey('page-editor'),
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.xl),
      children: [
        Row(children: [
          if (widget.onBack != null)
            IconButton(
              key: const ValueKey('page-back'),
              tooltip: l.navPages,
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back, size: DeskSize.icon),
            ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(view.name, style: theme.textTheme.headlineSmall),
            ),
          ),
          if (!widget.viewOnly) _menu(l),
        ]),
        const SizedBox(height: DeskSpace.xs),
        Wrap(
          spacing: DeskSpace.sm,
          runSpacing: DeskSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(pageStateLabel(l, page),
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            if (page.url case final url? when url.isNotEmpty)
              TextButton.icon(
                key: const ValueKey('page-copy-link'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  widget.onMessage(l.pagesLinkCopied);
                },
                icon: const Icon(Icons.link, size: DeskSize.smallIcon),
                label: Text(l.pagesCopyLink),
              ),
          ],
        ),
        if (!widget.viewOnly && !(version?.editable ?? false)) ...[
          const SizedBox(height: DeskSpace.sm),
          if (version != null)
            Text(l.pagesLocked(version.approved ? 'approved' : 'other'),
                key: const ValueKey('page-locked')),
          if (page.canStartVersion)
            Padding(
              padding: const EdgeInsets.only(top: DeskSpace.sm),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton(
                  key: const ValueKey('page-new-version'),
                  onPressed: widget.onNewVersion,
                  child: Text(l.pagesNewVersion),
                ),
              ),
            ),
        ],
        const SizedBox(height: DeskSpace.md),
        if (async.isLoading && !async.hasValue)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(DeskSpace.xl),
                  child: CircularProgressIndicator()))
        else if (async.hasError)
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ShotNotice(errorText(l, async.error!), error: true),
            OutlinedButton(
                onPressed: () => ref.invalidate(pageContentProvider),
                child: Text(l.retry)),
          ])
        else ...[
          if (locale == null) ...[
            Text(l.pagesNoLocales),
            if (_editable)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton(
                    key: const ValueKey('page-add-locale'),
                    onPressed: () => _addLocale(view),
                    child: Text(l.listingAddLocale)),
              ),
          ] else ...[
            _localePicker(l, view, locale),
            const SizedBox(height: DeskSpace.sm),
            _PageField(
              key: ValueKey('page-promo-$locale'),
              label: l.pagesPromo,
              value: view.promo(locale),
              stored: view.storedPromo(locale),
              limit: kApplePagePromoLimit,
              maxLines: 4,
              enabled: _editable,
              onChanged: (v) => _edit(
                  (e) => e.withPromo(locale, view.storedPromo(locale), v)),
            ),
            const SizedBox(height: DeskSpace.lg),
            _shots(l, view, locale),
            const SizedBox(height: DeskSpace.lg),
            _keywords(l, view, locale),
          ],
          const SizedBox(height: DeskSpace.lg),
          const Divider(height: 1),
          _PageField(
            key: const ValueKey('page-deep-link'),
            label: l.pagesDeepLink,
            help: l.pagesDeepLinkHelp,
            value: view.deepLink,
            stored: view.storedDeepLink,
            error: view.deepLink.isEmpty || validDeepLink(view.deepLink)
                ? null
                : l.pagesBlock(PageBlock.badLink.name),
            enabled: _editable,
            onChanged: (v) =>
                _edit((e) => e.withDeepLink(view.storedDeepLink, v)),
          ),
          _PageField(
            key: const ValueKey('page-name'),
            label: l.pagesName,
            help: l.pagesNameHelp,
            value: view.name,
            stored: page.name,
            error: view.name.trim().isEmpty
                ? l.pagesBlock(PageBlock.emptyName.name)
                : null,
            enabled: !widget.viewOnly,
            onChanged: (v) => _edit((e) => e.withName(page.name, v)),
          ),
        ],
      ],
    );
  }

  /// Lo que se usa de vez en cuando.
  Widget _menu(AppLocalizations l) => PopupMenuButton<VoidCallback>(
        key: const ValueKey('page-more'),
        tooltip: l.shotsMore,
        icon: const Icon(Icons.more_horiz, size: DeskSize.icon),
        onSelected: (run) => run(),
        itemBuilder: (_) => [
          PopupMenuItem(
              key: const ValueKey('page-review'),
              value: widget.onReview,
              enabled: page.latest?.editable ?? false,
              child: Text(l.pagesReview)),
          PopupMenuItem(
              key: const ValueKey('page-visibility'),
              value: widget.onVisibility,
              child: Text(page.visible ? l.pagesHide : l.pagesShow)),
          if (!widget.edit.isEmpty)
            PopupMenuItem(
                key: const ValueKey('page-discard'),
                value: () =>
                    widget.controller.update((d) => d.withoutPage(page.id)),
                child: Text(l.gamesDiscardChanges)),
        ],
      );

  // -------------------------------------------------------------- Idiomas

  Widget _localePicker(
      AppLocalizations l, CustomPageView view, String selected) {
    DeskCellState state(String x) =>
        listingLength(view.promo(x)) > kApplePagePromoLimit
            ? DeskCellState.problem
            : view.localeChanged(x)
                ? DeskCellState.changed
                : DeskCellState.same;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: MenuAnchor(
        controller: _localeMenu,
        menuChildren: [
          SizedBox(
            width: 300,
            child: DeskLocaleList(
              items: [
                for (final x in view.locales)
                  DeskLocaleItem(x, state(x),
                      note: view.isNewLocale(x) ? l.listingLocaleNoteNew : ''),
              ],
              selected: selected,
              onSelected: (x) {
                _localeMenu.close();
                setState(() => _locale = x);
              },
              showSearch: view.locales.length > 8,
              searchHint: l.shotsSearchLabel,
              searchKey: const ValueKey('page-locales-search'),
              itemKey: (x) => ValueKey('page-locale-$x'),
            ),
          ),
          if (_editable) ...[
            const Divider(height: 1),
            MenuItemButton(
              key: const ValueKey('page-add-locale'),
              onPressed: () => _addLocale(view),
              child: Text(l.listingAddLocale),
            ),
          ],
          if (!widget.viewOnly && view.localeChanged(selected))
            MenuItemButton(
              key: const ValueKey('page-discard-locale'),
              onPressed: () => _edit((e) => e.withoutLocale(selected)),
              child: Text(view.isNewLocale(selected)
                  ? l.gamesRemoveLocale
                  : l.listingDiscardLocale),
            ),
        ],
        builder: (context, menu, _) => OutlinedButton(
          key: const ValueKey('page-locale-menu'),
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            DeskStatusDot(state: state(selected)),
            const SizedBox(width: DeskSpace.xs),
            Flexible(
              child: Text(localeName(context, selected),
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: DeskSpace.xs),
            const Icon(Icons.unfold_more, size: DeskSize.smallIcon),
          ]),
        ),
      ),
    );
  }

  Future<void> _addLocale(CustomPageView view) async {
    final options = [
      for (final x in kAppleListingLocales)
        if (!view.locales.contains(x)) x
    ];
    if (options.isEmpty) return;
    final pick = await showDialog<({String locale, String? copyFrom})>(
      context: context,
      builder: (_) => ListingAddLocaleDialog(
          store: Store.apple, options: options, sources: view.locales),
    );
    if (pick == null || !mounted) return;
    setState(() => _locale = pick.locale);
    final from = pick.copyFrom;
    await _edit((e) =>
        e.withLocale(pick.locale, promo: from == null ? '' : view.promo(from)));
  }

  // ------------------------------------------------------------- Capturas

  Widget _shots(AppLocalizations l, CustomPageView view, String locale) {
    final theme = Theme.of(context);
    final async = ref.watch(pageShotGroupsProvider);
    final library = ref.watch(localDataProvider
            .select((d) => d.value?.screenshots[widget.app.id])) ??
        AppScreenshots();
    final placed = view.content[locale]?.shots ?? const <AppleShotPlacement>[];
    final groups = async.value ?? const <AppleShotGroup>[];
    // Los que tienen algo se ven siempre, aunque sean de un tamaño antiguo.
    bool shown(AppleShotGroup g) =>
        _allSizes ||
        g.main ||
        placed.any((p) => p.group == g.id) ||
        widget.edit.shots.containsKey(pageShotSlot(locale, g.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.pagesShots, style: theme.textTheme.titleSmall),
        const SizedBox(height: DeskSpace.xs),
        if (async.isLoading && !async.hasValue) const LinearProgressIndicator(),
        if (async.hasError)
          Row(children: [
            Expanded(
                child: ShotNotice(errorText(l, async.error!), error: true)),
            TextButton(
                onPressed: () => ref.invalidate(pageShotGroupsProvider),
                child: Text(l.retry)),
          ]),
        for (final g in groups)
          if (shown(g)) _group(l, view, locale, g, placed, library),
        // Un tamaño que Apple ya no da se ve igualmente.
        for (final id in {for (final p in placed) p.group})
          if (async.hasValue && !groups.any((g) => g.id == id))
            _strip(id, [
              for (final p in placed)
                if (p.group == id) p
            ]),
        if (groups.any((g) => !g.main))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('page-all-sizes'),
              onPressed: () => setState(() => _allSizes = !_allSizes),
              child: Text(_allSizes ? l.pagesFewerSizes : l.shotsAllDevices),
            ),
          ),
      ],
    );
  }

  Widget _strip(String title, List<AppleShotPlacement> placed) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
          SizedBox(
            height: kShotStripHeight,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final p in placed)
                Padding(
                  padding: const EdgeInsets.only(right: DeskSpace.xs),
                  child: ShotStoreThumb(
                      shot:
                          StoreShot(p.thumbUrl(220, 300), p.fileName ?? p.id)),
                ),
            ]),
          ),
        ],
      );

  Widget _group(AppLocalizations l, CustomPageView view, String locale,
      AppleShotGroup g, List<AppleShotPlacement> placed, AppScreenshots lib) {
    final theme = Theme.of(context);
    final slot = pageShotSlot(locale, g.id);
    final now = [
      for (final p in placed)
        if (p.group == g.id) p
    ];
    final ids = widget.edit.shots[slot];
    Future<void> set(List<String> next) =>
        _edit((e) => e.withShots(slot, next));

    /// Añade al final, sin repetir. Se parte de lo guardado ahora.
    Future<void> append(List<String> more) => _edit((e) => e.withShots(
        slot,
        {...e.shots[slot] ?? _known(now, lib) ?? const <String>[], ...more}
            .toList()));

    Widget tile(int i, String id) {
      final img = lib.image(id);
      IconButton move(IconData icon, String tip, int to) => IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: tip,
          onPressed: to < 0 || to >= ids!.length
              ? null
              : () {
                  final next = [...ids];
                  next.insert(to, next.removeAt(i));
                  set(next);
                },
          icon: Icon(icon, size: DeskSize.smallIcon));
      return ShotImageTile(
        key: ValueKey('page-shot-${g.id}-$id'),
        app: widget.app,
        image: img,
        problems: [
          if (img == null)
            shotIssueText(l, 'notInLibrary', lib)
          else
            for (final x in appleImageIssues(img, g)) shotIssueText(l, x, lib)
        ],
        actions: [
          move(Icons.arrow_back, l.shotsMoveLeft, i - 1),
          move(Icons.arrow_forward, l.shotsMoveRight, i + 1),
          IconButton(
              key: ValueKey('page-shot-remove-${g.id}-$id'),
              visualDensity: VisualDensity.compact,
              tooltip: l.shotsTakeOut,
              onPressed: () => set([...ids!]..removeAt(i)),
              icon: const Icon(Icons.close, size: DeskSize.smallIcon)),
        ],
      );
    }

    return Padding(
      key: ValueKey('page-group-${g.id}'),
      padding: const EdgeInsets.only(bottom: DeskSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(appleDeviceName(l, g, g.id),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(
              ids == null
                  ? l.shotsInStore(now.length)
                  : l.shotsDraft(ids.length, g.maxCount),
              style: theme.textTheme.bodySmall?.copyWith(
                  color: ids == null
                      ? theme.colorScheme.onSurfaceVariant
                      : theme.colorScheme.primary)),
          const SizedBox(height: DeskSpace.xs),
          if (ids == null)
            if (now.isEmpty)
              Text(l.shotsNone)
            else
              SizedBox(
                height: kShotStripHeight,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final p in now)
                    Padding(
                      padding: const EdgeInsets.only(right: DeskSpace.xs),
                      child: ShotStoreThumb(
                          shot: StoreShot(
                              p.thumbUrl(220, 300), p.fileName ?? p.id)),
                    ),
                ]),
              )
          else ...[
            // Las de la tienda que no están en la biblioteca se sustituyen.
            if (now.isNotEmpty && _known(now, lib) == null)
              ShotNotice(l.pagesShotsReplaced(now.length), warning: true)
            else if (now.isNotEmpty && ids.isEmpty)
              ShotNotice(l.shotsWillRemoveAll(now.length), warning: true),
            if (ids.length > g.maxCount)
              ShotNotice(l.shotsIssueTooMany('${g.maxCount}'), error: true),
            Wrap(spacing: DeskSpace.sm, runSpacing: DeskSpace.sm, children: [
              for (final (i, id) in ids.indexed) tile(i, id),
            ]),
          ],
          if (_editable)
            Wrap(
              spacing: DeskSpace.xs,
              runSpacing: DeskSpace.xs,
              children: [
                if (ids == null)
                  TextButton(
                    key: ValueKey('page-shots-start-${g.id}'),
                    onPressed: () => set(_known(now, lib) ?? const []),
                    child: Text(l.shotsStart),
                  ),
                TextButton(
                  key: ValueKey('page-shots-add-${g.id}'),
                  onPressed: () async {
                    final r = await widget.controller.addImages(l);
                    if (r.added.isNotEmpty) await append(r.added);
                    if (r.bad.isNotEmpty) {
                      widget.onMessage(l.shotsNotImages(r.bad.join(', ')));
                    }
                  },
                  child: Text(l.shotsAddImages),
                ),
                if (lib.library.isNotEmpty)
                  TextButton(
                    key: ValueKey('page-shots-library-${g.id}'),
                    onPressed: () async {
                      final pick =
                          await pickPageImages(context, widget.app, lib, g);
                      if (pick != null) await append(pick);
                    },
                    child: Text(l.pagesShotsLibrary),
                  ),
                if (ids != null && view.locales.length > 1)
                  TextButton(
                    key: ValueKey('page-shots-all-${g.id}'),
                    onPressed: () => _edit((e) => view.locales.fold(e,
                        (x, loc) => x.withShots(pageShotSlot(loc, g.id), ids))),
                    child: Text(l.shotsCopyToAll),
                  ),
                if (ids != null)
                  TextButton(
                    key: ValueKey('page-shots-leave-${g.id}'),
                    onPressed: () => _edit((e) => e.withoutShots(slot)),
                    child: Text(l.shotsLeaveAsStore),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// Las de la tienda como imágenes de la biblioteca; null si falta alguna.
  static List<String>? _known(
      List<AppleShotPlacement> placed, AppScreenshots lib) {
    final local = {for (final e in lib.appleAssets.entries) e.value: e.key};
    final out = <String>[];
    for (final p in placed) {
      final id = local[p.imageId];
      if (id == null || lib.image(id) == null) return null;
      out.add(id);
    }
    return out;
  }

  // ------------------------------------------------------- Palabras clave

  Widget _keywords(AppLocalizations l, CustomPageView view, String locale) {
    final theme = Theme.of(context);
    final words = view.keywords(locale);
    Future<void> put(String w, bool on) => _edit((e) =>
        e.withKeyword(locale, w, on: on, stored: view.hasKeyword(locale, w)));
    final live = page.published && page.latest!.approved;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.pagesKeywords, style: theme.textTheme.titleSmall),
        const SizedBox(height: DeskSpace.xs),
        Text(l.pagesKeywordsHelp,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: DeskSpace.xs),
        if (live && widget.edit.keywords.containsKey(locale))
          ShotNotice(l.pagesLiveWarning('keywords'), warning: true),
        if (words.isEmpty) Text(l.pagesKeywordsNone),
        Wrap(spacing: DeskSpace.xs, runSpacing: DeskSpace.xs, children: [
          for (final w in words)
            InputChip(
              key: ValueKey('page-keyword-$w'),
              label: Text(w),
              selected: !view.hasKeyword(locale, w),
              showCheckmark: false,
              deleteButtonTooltipMessage: l.remove,
              onDeleted: widget.viewOnly ? null : () => put(w, false),
            ),
        ]),
        if (!widget.viewOnly)
          TextButton(
            key: const ValueKey('page-keywords-assign'),
            onPressed: () => _assign(l, view, locale, words),
            child: Text(l.pagesKeywordsAssign),
          ),
      ],
    );
  }

  Future<void> _assign(AppLocalizations l, CustomPageView view, String locale,
      List<String> now) async {
    final List<String> all;
    try {
      all = await ref
          .read(appKeywordsProvider((widget.app.appleAppId!, locale)).future);
    } catch (e) {
      widget.onMessage(errorText(l, e));
      return;
    }
    if (!mounted) return;
    if (all.isEmpty) {
      widget.onMessage(l.pagesKeywordsUnavailable);
      return;
    }
    final options = {...now, ...all}.toList();
    final pick = await pickPageKeywords(context, options, now.toSet());
    if (pick == null) return;
    await _edit((e) => options.fold(
        e,
        (x, w) => x.withKeyword(locale, w,
            on: pick.contains(w), stored: view.hasKeyword(locale, w))));
  }
}

/// Un campo de texto con su marca de borrador y su límite. Sigue al valor
/// guardado sin mover el cursor mientras se escribe.
class _PageField extends StatefulWidget {
  const _PageField({
    super.key,
    required this.label,
    required this.value,
    required this.stored,
    required this.enabled,
    required this.onChanged,
    this.help,
    this.error,
    this.limit,
    this.maxLines = 1,
  });
  final String label;
  final String value;
  final String stored;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final String? help;
  final String? error;
  final int? limit;
  final int maxLines;

  @override
  State<_PageField> createState() => _PageFieldState();
}

class _PageFieldState extends State<_PageField> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_PageField old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final length = listingLength(widget.value);
    final max = widget.limit;
    final isDraft = widget.value != widget.stored;
    return Padding(
      padding: const EdgeInsets.only(top: DeskSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
                child: Row(children: [
              Flexible(
                  child: Text(widget.label,
                      style: theme.textTheme.labelLarge,
                      overflow: TextOverflow.ellipsis)),
              const SizedBox(width: DeskSpace.xs),
              if (isDraft)
                Text(l.listingDraftMark,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: DeskStatus.of(context).warning)),
            ])),
            if (max != null)
              Text('$length/$max',
                  style: DeskType.numeric.copyWith(
                      color: length > max
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant)),
            if (isDraft)
              IconButton(
                tooltip: l.listingDiscardField,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.undo, size: DeskSize.smallIcon),
                onPressed: () => widget.onChanged(widget.stored),
              ),
          ]),
          const SizedBox(height: DeskSpace.xxs),
          DeskInert(
            inert: !widget.enabled,
            child: Semantics(
              label: widget.label,
              child: TextField(
                controller: _text,
                readOnly: !widget.enabled,
                minLines: 1,
                maxLines: widget.maxLines,
                onChanged: widget.onChanged,
                decoration: InputDecoration(
                    isDense: true,
                    helperText: widget.help,
                    helperMaxLines: 3,
                    errorText: widget.error,
                    errorMaxLines: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
