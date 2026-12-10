import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import 'screenshots_library.dart';
import 'screenshots_matrix.dart';
import 'screenshots_panel.dart';
import 'screenshots_pieces.dart';

// «Capturas: un idioma» (rediseño, fase 2): lista de idiomas a la izquierda,
// un grupo plegable por dispositivo de la tienda elegida en el centro y la
// biblioteca a la derecha. En anchos estrechos, una sola columna.

/// Cambio del borrador guardado (lo guarda el panel).
typedef ShotsUpdate = Future<void> Function(
    AppScreenshots Function(AppScreenshots) change);

/// Un grupo de la vista: una ranura de la tienda en el idioma que se ve.
class _Group {
  _Group({
    required this.slot,
    required this.title,
    this.subtitle,
    this.required = false,
    this.legacy = false,
    this.creative = false,
    required this.inStore,
    required this.issues,
    required this.max,
    this.hint,
    this.sources = const [],
  });
  final ShotSlot slot;
  final String title;
  final String? subtitle;
  final bool required;

  /// Tamaño antiguo de App Store, sin nada en este idioma.
  final bool legacy;

  /// Cabecera o búsqueda de App Store.
  final bool creative;
  final List<StoreShot> inStore;
  final List<String> Function(LibraryImage) issues;
  final int max;
  final String? hint;

  /// De qué otras ranuras se puede traer el borrador (otra tienda, la
  /// cabecera).
  final List<(ShotSlot, String)> sources;
}

class ShotsLocaleView extends StatefulWidget {
  const ShotsLocaleView({
    super.key,
    required this.app,
    required this.shots,
    required this.locales,
    required this.locale,
    required this.store,
    required this.apple,
    required this.google,
    required this.appleNotices,
    required this.googleNotices,
    required this.onLocale,
    required this.onStore,
    required this.onUpdate,
    required this.onAddImages,
    required this.onRemoveImage,
    this.initialSlot,
  });

  final LinkedApp app;
  final AppScreenshots shots;

  /// Idiomas en el orden de la matriz (para Anterior y Siguiente).
  final List<String> locales;
  final String locale;

  /// Tienda preferida; si el idioma no está en ella, se ve la otra.
  final Store store;

  /// Lectura de cada tienda; null si la app no está vinculada a ella.
  final AsyncValue<AppleShotsState?>? apple;
  final AsyncValue<GoogleShotsSnapshot?>? google;
  final List<Widget> appleNotices;
  final List<Widget> googleNotices;
  final ValueChanged<String> onLocale;
  final ValueChanged<Store> onStore;
  final ShotsUpdate onUpdate;
  final VoidCallback onAddImages;
  final ValueChanged<LibraryImage> onRemoveImage;

  /// La casilla que se abrió desde la matriz: su grupo empieza abierto y
  /// activo.
  final ShotSlot? initialSlot;

  /// Por debajo de este ancho, una sola columna.
  static const wideFrom = 1000.0;

  @override
  State<ShotsLocaleView> createState() => _ShotsLocaleViewState();
}

class _ShotsLocaleViewState extends State<ShotsLocaleView> {
  final _search = TextEditingController();

  /// Grupo activo: el último que se abrió o se tocó. Se guarda la ranura y
  /// la tienda, para seguir en el mismo dispositivo al cambiar de idioma.
  late Store? _activeStore = widget.initialSlot?.store;
  late String? _activeSlot = widget.initialSlot?.slot;

  AppScreenshots get shots => widget.shots;
  String get locale => widget.locale;
  AppleShotsState? get _apple => widget.apple?.valueOrNull;
  GoogleShotsSnapshot? get _google => widget.google?.valueOrNull;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _activate(Store store, String slot) {
    if (_activeStore == store && _activeSlot == slot) return;
    setState(() {
      _activeStore = store;
      _activeSlot = slot;
    });
  }

  // ------------------------------------------------------------ Borrador

  Future<void> _setSlot(ShotSlot slot, List<String>? ids) => widget.onUpdate(
      (s) => ids == null ? s.withoutSlot(slot) : s.withSlot(slot, ids));

  Future<void> _addToSlot(ShotSlot slot, String id) => widget.onUpdate((s) {
        final now = s.draft[slot] ?? const <String>[];
        return now.contains(id) ? s : s.withSlot(slot, [...now, id]);
      });

  Future<void> _move(ShotSlot slot, int from, int to) => widget.onUpdate((s) {
        final ids = [...?s.draft[slot]];
        if (to < 0 || to >= ids.length) return s;
        final x = ids.removeAt(from);
        ids.insert(to, x);
        return s.withSlot(slot, ids);
      });

  /// Pone la lista de [slot] en las mismas ranuras de los demás idiomas.
  Future<void> _copyToLocales(ShotSlot slot, List<String> locales) =>
      widget.onUpdate((s) {
        final ids = s.draft[slot] ?? const <String>[];
        var out = s;
        for (final loc in locales) {
          if (loc == slot.locale) continue;
          out = out.withSlot(ShotSlot(slot.store, loc, slot.slot), ids);
        }
        return out;
      });

  // ------------------------------------------------------------ Datos

  /// Idiomas de [store]: los de su lectura y los del borrador.
  List<String> _storeLocales(Store store) =>
      shotLocales(shots, apple: _apple, google: _google, stores: {store});

  /// Tiendas que se ven para este idioma: las vinculadas que lo tienen, que
  /// tienen borrador para él o que aún no se han leído.
  List<Store> _stores() {
    bool show(Store s, AsyncValue<Object?>? async, bool hasLocale) {
      if (async == null) return false;
      if (shots.draft.keys.any((k) => k.store == s && k.locale == locale)) {
        return true;
      }
      if (!async.hasValue) return true;
      return hasLocale;
    }

    final linked = [
      if (widget.apple != null) Store.apple,
      if (widget.google != null) Store.google,
    ];
    final out = [
      if (show(Store.apple, widget.apple,
          _apple?.localeIds.containsKey(locale) ?? false))
        Store.apple,
      if (show(Store.google, widget.google,
          _google?.shots.keys.any((k) => k.$1 == locale) ?? false))
        Store.google,
    ];
    return out.isEmpty ? linked : out;
  }

  ShotCellStatus _status(ShotSlot s) =>
      shotCellStatus(s, shots, apple: _apple, google: _google);

  /// Grupos de [store] en este idioma, en orden.
  List<_Group> _groups(Store store) {
    final l = context.l10n;
    if (store == Store.google) {
      final snap = _google;
      return [
        for (final t in kGoogleImageTypes)
          _Group(
            slot: ShotSlot(Store.google, locale, t),
            title: googleShotTypeLabel(l, t),
            subtitle: switch (kGooglePromoSizes[t]) {
              (final w, final h) => '$w×$h',
              _ => null,
            },
            inStore: [
              for (final s in snap?.of(locale, t) ?? const <GoogleShot>[])
                StoreShot(s.url, s.id)
            ],
            issues: (img) => googleImageIssues(img, t),
            max: googleMaxImages(t),
            hint: switch (t) {
              'featureGraphic' => l.shotsGoogleFeatureRules,
              'icon' => l.shotsGoogleIconRules,
              'tvBanner' => l.shotsGoogleTvBannerRules,
              _ => l.shotsGoogleRules,
            },
            sources: kGooglePromoTypes.contains(t)
                ? const []
                : [
                    for (final s in shots.draft.keys)
                      if (s.store == Store.apple &&
                          applePlacementTypeOf(s.slot) == kAppleScreenshot)
                        (s, l.shotsUseApple(s.locale, s.slot)),
                  ],
          ),
      ];
    }
    final state = _apple;
    if (state == null) return const [];
    final headers = [
      for (final k in shots.draft.keys)
        if (k.store == Store.apple &&
            applePlacementTypeOf(k.slot) == kAppleHeader)
          k
    ];
    _Group group(AppleShotGroup g) {
      final slot = ShotSlot(Store.apple, locale, g.slotId);
      final now = state.inSlot(locale, g.slotId);
      final used = now.isNotEmpty || shots.draft.containsKey(slot);
      return _Group(
        slot: slot,
        title: g.creative
            ? '${appleKindLabel(l, g.placementType)} · '
                '${appleDeviceName(l, g, g.id)}'
            : appleDeviceName(l, g, g.id),
        subtitle: appleGroupDetail(l, g),
        required: g.required,
        legacy: !g.creative && !g.main && !used,
        creative: g.creative,
        inStore: [
          for (final p in now)
            StoreShot(p.thumbUrl(300, 600), p.fileName ?? p.id)
        ],
        issues: (img) => appleImageIssues(img, g),
        max: g.maxCount,
        sources: g.placementType == kAppleSearch
            ? [for (final h in headers) (h, l.shotsUseHeader(h.locale))]
            : const [],
      );
    }

    return [
      for (final type in kApplePlacementTypes)
        for (final g in sortAppleShotGroups([
          for (final g in state.groups)
            if (g.placementType == type) g
        ]))
          group(g),
    ];
  }

  (DeskCellState, String?) _localeNote(String loc) {
    final l = context.l10n;
    final slots = <ShotSlot>{
      if (widget.apple != null)
        for (final g in _apple?.groups ?? const <AppleShotGroup>[])
          ShotSlot(Store.apple, loc, g.slotId),
      if (widget.google != null && _google != null)
        for (final t in kGoogleImageTypes) ShotSlot(Store.google, loc, t),
      for (final k in shots.draft.keys)
        if (k.locale == loc &&
            (k.store == Store.apple
                ? widget.apple != null
                : widget.google != null))
          k,
    };
    final cells = [for (final s in slots) _status(s)];
    final st = shotLocaleStatus(cells);
    if (st.hasProblems) {
      return (DeskCellState.problem, l.shotsLocaleProblems(st.problems));
    }
    if (st.incomplete) {
      return (DeskCellState.missing, l.shotsLocaleMissing(st.missing));
    }
    if (st.hasChanges) {
      return (DeskCellState.changed, l.shotsLocaleChanges(st.changed));
    }
    if (cells.every((c) => c.kind == ShotCellKind.absent)) {
      return (DeskCellState.absent, null);
    }
    return (DeskCellState.same, null);
  }

  // ------------------------------------------------------------ Vista

  @override
  Widget build(BuildContext context) {
    final stores = _stores();
    final store = stores.contains(widget.store) ? widget.store : stores.first;
    final groups = _groups(store);

    // Abiertos al empezar: con borrador, con un problema o con una
    // obligatoria vacía; y el activo.
    bool open(_Group g) {
      final k = _status(g.slot).kind;
      return shots.draft.containsKey(g.slot) ||
          k == ShotCellKind.problem ||
          k == ShotCellKind.missing;
    }

    final active =
        (_activeStore == store && groups.any((g) => g.slot.slot == _activeSlot))
            ? groups.firstWhere((g) => g.slot.slot == _activeSlot)
            : groups.where(open).firstOrNull;

    final centre = _centre(stores, store, groups, active, open);
    final library = ShotsLibraryPane(
      app: widget.app,
      shots: shots,
      target: active == null
          ? null
          : ShotLibraryTarget(
              label: active.title,
              inDraft: {...?shots.draft[active.slot]},
              issues: active.issues,
              onAdd: (id) => unawaited(_addToSlot(active.slot, id)),
            ),
      onAddImages: widget.onAddImages,
      onRemove: widget.onRemoveImage,
    );

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= ShotsLocaleView.wideFrom;
      final header = _header();
      if (!wide) {
        return Column(
          key: const ValueKey('shots-locale-view'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: DeskSpace.sm),
            _card(DeskCollapsibleGroup(
              title: context.l10n.shotsLocalesTitle,
              subtitle: locale,
              child: _localeList(),
            )),
            const SizedBox(height: DeskSpace.md),
            centre,
            const SizedBox(height: DeskSpace.lg),
            _card(Padding(
                padding: const EdgeInsets.all(DeskSpace.sm), child: library)),
          ],
        );
      }
      return Column(
        key: const ValueKey('shots-locale-view'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: DeskSpace.md),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 220, child: _card(_localeList())),
            const SizedBox(width: DeskSpace.md),
            Expanded(child: centre),
            const SizedBox(width: DeskSpace.md),
            SizedBox(
              width: 300,
              child: _card(Padding(
                  padding: const EdgeInsets.all(DeskSpace.sm), child: library)),
            ),
          ]),
        ],
      );
    });
  }

  Widget _card(Widget child) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(DeskRadius.md),
      ),
      child: child,
    );
  }

  Widget _header() {
    final l = context.l10n;
    final i = widget.locales.indexOf(locale);
    final prev = i > 0 ? widget.locales[i - 1] : null;
    final next =
        i >= 0 && i < widget.locales.length - 1 ? widget.locales[i + 1] : null;
    return Wrap(
      spacing: DeskSpace.md,
      runSpacing: DeskSpace.xs,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(locale,
            key: const ValueKey('shots-locale-title'),
            style: Theme.of(context).textTheme.headlineSmall),
        Wrap(spacing: DeskSpace.xs, children: [
          OutlinedButton.icon(
            key: const ValueKey('shots-prev'),
            onPressed: prev == null ? null : () => widget.onLocale(prev),
            icon: const Icon(Icons.chevron_left, size: DeskSize.smallIcon),
            label: Text(l.shotsPrevLocale),
          ),
          OutlinedButton.icon(
            key: const ValueKey('shots-next'),
            onPressed: next == null ? null : () => widget.onLocale(next),
            icon: const Icon(Icons.chevron_right, size: DeskSize.smallIcon),
            label: Text(l.shotsNextLocale),
          ),
        ]),
      ],
    );
  }

  Widget _localeList() {
    final l = context.l10n;
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final shown = [
      for (final loc in widget.locales)
        if (loc.toLowerCase().contains(query)) loc
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(DeskSpace.xs),
          child: TextField(
            key: const ValueKey('shots-locales-search'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              hintText: l.shotsSearchLabel,
              prefixIcon: const Icon(Icons.search, size: DeskSize.smallIcon),
            ),
          ),
        ),
        for (final loc in shown)
          Builder(builder: (context) {
            final (state, note) = _localeNote(loc);
            final current = loc == locale;
            return Material(
              color: current
                  ? theme.colorScheme.primaryContainer
                  : Colors.transparent,
              child: InkWell(
                key: ValueKey('shots-locale-$loc'),
                onTap: current ? null : () => widget.onLocale(loc),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: DeskSpace.sm, vertical: DeskSpace.xs),
                  child: Row(children: [
                    DeskStatusDot(state: state),
                    const SizedBox(width: DeskSpace.xs),
                    Flexible(
                      child: Text(loc,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall),
                    ),
                    if (note != null) ...[
                      const SizedBox(width: DeskSpace.xs),
                      Expanded(
                        child: Text(note,
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                      ),
                    ],
                  ]),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _centre(List<Store> stores, Store store, List<_Group> groups,
      _Group? active, bool Function(_Group) open) {
    final l = context.l10n;
    final main = [
      for (final g in groups)
        if (!g.legacy) g
    ];
    final legacy = [
      for (final g in groups)
        if (g.legacy) g
    ];
    Widget card(_Group g) => _groupCard(g,
        active: identical(g, active), open: open(g) || identical(g, active));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: DeskSpace.xs,
          runSpacing: DeskSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final s in stores)
              ChoiceChip(
                key: ValueKey('shots-store-${s.name}'),
                label: Text('${s.label} · ${_pendingLabel(s)}'),
                selected: s == store,
                onSelected: (_) => widget.onStore(s),
              ),
            if (store == Store.apple)
              DeskScopeTag(
                  scope: VersionScope.version, version: _apple?.versionString)
            else
              const DeskScopeTag(scope: VersionScope.app),
          ],
        ),
        const SizedBox(height: DeskSpace.sm),
        ...(store == Store.apple ? widget.appleNotices : widget.googleNotices),
        if (groups.isEmpty && (store == Store.google || _apple != null))
          Text(l.shotsNoLocales),
        for (final g in main) card(g),
        if (legacy.isNotEmpty)
          _card(DeskCollapsibleGroup(
            key: const ValueKey('shots-old-sizes'),
            title: l.shotsOldSizes,
            subtitle: l.shotsOldSizesNote(legacy.length),
            initiallyExpanded: legacy.any((g) => identical(g, active)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final g in legacy) card(g)],
            ),
          )),
      ],
    );
  }

  String _pendingLabel(Store s) {
    final l = context.l10n;
    final n = shots.draft.keys
        .where((k) => k.store == s && k.locale == locale)
        .length;
    return n == 0 ? l.shotsStoreUpToDate : l.shotsStorePending(n);
  }

  Widget _groupCard(_Group g, {required bool active, required bool open}) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final status = _status(g.slot);
    return Padding(
      padding: const EdgeInsets.only(bottom: DeskSpace.sm),
      child: Listener(
        onPointerDown: (_) => _activate(g.slot.store, g.slot.slot),
        child: DecoratedBox(
          key: ValueKey(
              'shots-group-${g.slot.store.name}-${g.slot.locale}-${g.slot.slot}'),
          decoration: BoxDecoration(
            border: Border.all(
                color: active ? scheme.primary : scheme.outlineVariant,
                width: active ? 2 : 1),
            borderRadius: BorderRadius.circular(DeskRadius.md),
          ),
          child: DeskCollapsibleGroup(
            title: g.title,
            subtitle: g.subtitle,
            initiallyExpanded: open,
            onExpansionChanged: (v) {
              if (v) _activate(g.slot.store, g.slot.slot);
            },
            trailing: [
              if (active)
                Flexible(
                  child: Text(l.shotsActiveGroup,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: scheme.primary)),
                ),
              DeskStatusPill(
                  state: shotCellState(status.kind),
                  label: shotCellLabel(l, status)),
            ],
            child: _groupBody(g),
          ),
        ),
      ),
    );
  }

  Widget _groupBody(_Group g) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final slot = g.slot;
    final ids = shots.draft[slot];
    final now = g.inStore;
    final others = [
      for (final s in shots.draft.keys)
        if (s.store == slot.store && s.slot == slot.slot && s.locale != locale)
          s.locale
    ]..sort();
    final emptyRequired = ids == null && now.isEmpty && g.required;

    final bring = <PopupMenuEntry<String>>[
      for (final loc in others)
        PopupMenuItem(value: 'locale|$loc', child: Text(l.shotsCopyFrom(loc))),
      for (final (from, label) in g.sources)
        PopupMenuItem(value: 'slot|${from.toKeyString()}', child: Text(label)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (g.hint != null)
          Padding(
            padding: const EdgeInsets.only(bottom: DeskSpace.xs),
            child: Text(g.hint!, style: theme.textTheme.bodySmall),
          ),
        if (g.creative) ShotNotice(l.shotsCreativeNote),
        Text(l.shotsInStore(now.length), style: theme.textTheme.labelLarge),
        const SizedBox(height: DeskSpace.xs),
        if (now.isEmpty)
          Text(l.shotsNone)
        else
          SizedBox(
            height: kShotStripHeight,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final s in now)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: DeskSpace.sm),
                  child: ShotStoreThumb(shot: s),
                ),
            ]),
          ),
        const SizedBox(height: DeskSpace.md),
        if (ids == null)
          Text(emptyRequired ? l.shotsEmptyGroup : l.shotsDraftNone)
        else ...[
          Text(l.shotsDraft(ids.length, g.max),
              style: theme.textTheme.labelLarge),
          const SizedBox(height: DeskSpace.xs),
          if (ids.isEmpty && now.isNotEmpty)
            ShotNotice(l.shotsWillRemoveAll(now.length), warning: true),
          if (ids.isEmpty)
            Text(l.shotsDraftEmpty)
          else
            Wrap(spacing: DeskSpace.sm, runSpacing: DeskSpace.sm, children: [
              for (final (i, id) in ids.indexed)
                _draftTile(g, i, id, ids.length),
            ]),
        ],
        const SizedBox(height: DeskSpace.sm),
        Wrap(
          spacing: DeskSpace.xs,
          runSpacing: DeskSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (ids == null) ...[
              if (emptyRequired && others.isNotEmpty)
                FilledButton(
                  key: ValueKey('shots-use-${others.first}'),
                  onPressed: () => _setSlot(slot, [
                    ...?shots
                        .draft[ShotSlot(slot.store, others.first, slot.slot)]
                  ]),
                  child: Text(l.shotsUseFrom(others.first)),
                ),
              OutlinedButton(
                key: const ValueKey('shots-start'),
                onPressed: () => _setSlot(slot, const []),
                child: Text(l.shotsStart),
              ),
            ] else
              OutlinedButton(
                key: const ValueKey('shots-copy-all'),
                onPressed: () =>
                    _copyToLocales(slot, _storeLocales(slot.store)),
                child: Text(l.shotsCopyToAll),
              ),
            if (bring.isNotEmpty)
              PopupMenuButton<String>(
                key: const ValueKey('shots-bring'),
                tooltip: l.shotsBringFrom,
                onSelected: (v) {
                  final i = v.indexOf('|');
                  final rest = v.substring(i + 1);
                  final from = v.startsWith('locale|')
                      ? ShotSlot(slot.store, rest, slot.slot)
                      : ShotSlot.parse(rest);
                  unawaited(_setSlot(slot, [...?shots.draft[from]]));
                },
                itemBuilder: (_) => bring,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: DeskSpace.sm, vertical: DeskSpace.xs),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(l.shotsBringFrom,
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: theme.colorScheme.primary)),
                    Icon(Icons.arrow_drop_down,
                        size: DeskSize.smallIcon,
                        color: theme.colorScheme.primary),
                  ]),
                ),
              ),
            if (ids != null)
              TextButton(
                key: const ValueKey('shots-leave'),
                onPressed: () => _setSlot(slot, null),
                child: Text(l.shotsLeaveAsStore),
              ),
          ],
        ),
      ],
    );
  }

  Widget _draftTile(_Group g, int i, String id, int count) {
    final l = context.l10n;
    final slot = g.slot;
    final img = shots.image(id);
    final problems = img == null ? const ['notInLibrary'] : g.issues(img);
    return ShotImageTile(
      key: ValueKey('shots-draft-$i'),
      app: widget.app,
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
          onPressed: () => widget.onUpdate((s) {
            final ids = [...?s.draft[slot]]..removeAt(i);
            return s.withSlot(slot, ids);
          }),
          icon: const Icon(Icons.close, size: DeskSize.smallIcon),
        ),
      ],
    );
  }
}
