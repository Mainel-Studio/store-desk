import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_locale_list.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../l10n_locales.dart';
import '../../providers.dart';
import '../listing/listing_widgets.dart' show ListingAddLocaleDialog;
import 'games_controller.dart';
import 'games_labels.dart';

/// El lado del icono.
const _iconSide = 112.0;

/// Un logro, leaderboard o grupo: sus datos y sus textos en cada tienda.
class GameEditor extends StatefulWidget {
  const GameEditor({
    super.key,
    required this.controller,
    required this.row,
    required this.draft,
    required this.apple,
    required this.google,
    required this.stores,
    required this.onBack,
    required this.onMessage,
    required this.onMembers,
    this.viewOnly = false,
  });

  /// Modo consulta: los textos y los datos se ven, pero no se tocan.
  final bool viewOnly;

  final GamesController controller;
  final GameRow row;
  final GameDraft draft;
  final List<GameView> apple;
  final List<GameView> google;

  /// Tiendas en las que se puede crear.
  final List<Store> stores;

  /// Vuelve a la lista; null si la lista ya está al lado.
  final VoidCallback? onBack;

  final ValueChanged<String> onMessage;

  /// Edita los leaderboards de un grupo.
  final ValueChanged<GameView> onMembers;

  @override
  State<GameEditor> createState() => _GameEditorState();
}

class _GameEditorState extends State<GameEditor> {
  Store? _store;

  /// El idioma que se ve.
  String? _locale;
  final _localeMenu = MenuController();

  GamesController get _c => widget.controller;

  /// Los datos, abiertos para editar. Sin tocar, se abren solos cuando hay
  /// algo que rellenar o corregir en ellos.
  bool? _dataOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final row = widget.row;
    final view = (_store == null ? null : row.of(_store!)) ?? row.views.first;
    final all = view.store == Store.apple ? widget.apple : widget.google;
    final problems = gameProblems(view, all, widget.draft);
    final warnings = gameWarnings(view, widget.draft);
    final other = view.store == Store.apple ? Store.google : Store.apple;
    final viewOnly = widget.viewOnly;
    final canCopy = !viewOnly &&
        view.kind != GameItemKind.set &&
        row.of(other) == null &&
        widget.stores.contains(other);
    final locale =
        view.locales.contains(_locale) ? _locale : view.locales.firstOrNull;
    final warningColor = DeskStatus.of(context).warning;
    return ListView(
      key: const ValueKey('game-editor'),
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.xl),
      children: [
        Row(children: [
          if (widget.onBack != null)
            IconButton(
              key: const ValueKey('game-back'),
              tooltip: gameKindLabel(l, view.kind),
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back, size: DeskSize.icon),
            ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(row.title.isEmpty ? l.gamesUntitled : row.title,
                  style: Theme.of(context).textTheme.headlineSmall),
            ),
          ),
          if (!viewOnly) _menu(l, view),
        ]),
        const SizedBox(height: DeskSpace.xs),
        Wrap(
          spacing: DeskSpace.sm,
          runSpacing: DeskSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (row.views.length > 1)
              DeskStoreSelector(
                options: [
                  for (final v in row.views)
                    DeskStoreOption(v.store,
                        note: gameStateLabel(l, v),
                        key: ValueKey('game-store-${v.store.name}')),
                ],
                selected: view.store,
                onSelected: (s) => setState(() {
                  _store = s;
                  _dataOpen = null;
                }),
              )
            else
              DeskStoreLabel(view.store, suffix: gameStateLabel(l, view)),
            if (canCopy)
              TextButton.icon(
                key: const ValueKey('game-copy'),
                onPressed: () async {
                  final key = await _c.copyTo(view, other,
                      other == Store.apple ? widget.apple : widget.google);
                  if (!mounted) return;
                  setState(() {
                    _store = key.store;
                    _dataOpen = null;
                  });
                },
                icon: const Icon(Icons.add, size: DeskSize.smallIcon),
                label: Text(l.gamesCreateIn(other.label)),
              ),
          ],
        ),
        const SizedBox(height: DeskSpace.md),
        for (final p in problems)
          if (p.field == null && p.locale == null)
            _Line(gameProblemText(l, p), Theme.of(context).colorScheme.error),
        for (final w in warnings)
          // La versión nueva se cuenta al simular; lo de un idioma, en él.
          if (w.locale == null && w.issue != GameIssue.newVersion)
            _Line(gameProblemText(l, w, store: view.store, kind: view.kind),
                warningColor),
        if (view.kind == GameItemKind.set && !viewOnly)
          Padding(
            padding: const EdgeInsets.only(bottom: DeskSpace.md),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: const ValueKey('game-members'),
                onPressed: () => widget.onMembers(view),
                icon: const Icon(Icons.playlist_add_check,
                    size: DeskSize.smallIcon),
                label: Text(l.gamesEditMembers),
              ),
            ),
          ),
        if (locale == null) ...[
          if (!viewOnly)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: const ValueKey('game-add-locale'),
                onPressed: () => _addLocale(view, row.of(other), all),
                icon: const Icon(Icons.add, size: DeskSize.smallIcon),
                label: Text(l.listingAddLocale),
              ),
            )
        ] else ...[
          _localePicker(l, view, locale, problems, warnings,
              onAdd: () => _addLocale(view, row.of(other), all)),
          const SizedBox(height: DeskSpace.sm),
          DeskInert(
              inert: viewOnly,
              child: _texts(l, view, locale, problems, warnings)),
        ],
        const SizedBox(height: DeskSpace.lg),
        const Divider(height: 1),
        const SizedBox(height: DeskSpace.sm),
        _data(l, view, problems),
      ],
    );
  }

  /// Lo que se usa de vez en cuando.
  Widget _menu(AppLocalizations l, GameView view) {
    final apple = widget.row.apple;
    final canPair = apple != null &&
        view.kind != GameItemKind.set &&
        widget.google.isNotEmpty;
    final canArchive = view.store == Store.apple && !view.isNew;
    if (!canPair && !canArchive && !view.changed) {
      return const SizedBox.shrink();
    }
    return PopupMenuButton<VoidCallback>(
      key: const ValueKey('game-more'),
      tooltip: l.shotsMore,
      icon: const Icon(Icons.more_horiz, size: DeskSize.icon),
      onSelected: (run) => run(),
      itemBuilder: (_) => [
        if (canPair)
          PopupMenuItem(
              key: const ValueKey('game-pair'),
              value: _pair,
              child: Text(l.gamesPairMenu)),
        if (canArchive)
          CheckedPopupMenuItem(
              key: const ValueKey('game-archived'),
              checked: view.flag(GameField.archived),
              value: () => _c.setData(view, GameField.archived,
                  '${!view.flag(GameField.archived)}'),
              child: Text(l.gamesArchived)),
        if (view.changed)
          PopupMenuItem(
              key: const ValueKey('game-discard'),
              value: () {
                _c.update((d) => d.withoutItem(view.key));
                if (view.isNew && widget.row.views.length == 1) {
                  widget.onBack?.call();
                }
              },
              child:
                  Text(view.isNew ? l.gamesDiscardNew : l.gamesDiscardChanges)),
      ],
    );
  }

  /// Con qué elemento de Google Play se ve junto.
  Future<void> _pair() async {
    final l = context.l10n;
    final apple = widget.row.apple!;
    final id = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l.gamesPair),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.sm),
            child: Text(l.gamesPairHelp),
          ),
          for (final (id, title) in [
            ('', l.gamesNoPair),
            for (final v in widget.google) (v.key.id, v.title),
          ])
            SimpleDialogOption(
              key: ValueKey('game-pair-$id'),
              onPressed: () => Navigator.pop(ctx, id),
              child: Row(children: [
                Expanded(child: Text(title)),
                if (id == (widget.row.google?.key.id ?? ''))
                  const Icon(Icons.check, size: DeskSize.smallIcon),
              ]),
            ),
        ],
      ),
    );
    if (id != null) await _c.pair(apple, id.isEmpty ? null : id);
  }

  Future<void> _addLocale(
      GameView view, GameView? other, List<GameView> all) async {
    final options = [
      for (final x in gameStoreLocales(view.store))
        if (!view.locales.contains(x)) x
    ];
    if (options.isEmpty) return;
    // Primero los que ya usa el juego y el inglés; después, los demás.
    final likely = {
      for (final o in other?.locales ?? const <String>[])
        if (gameLocaleFor(view.store, o) case final x?) x,
      for (final v in all) ...v.locales,
      'en-US',
    };
    final pick = await showDialog<({String locale, String? copyFrom})>(
      context: context,
      builder: (_) => ListingAddLocaleDialog(
        store: view.store,
        options: [
          for (final x in likely)
            if (options.contains(x)) x,
          for (final x in options)
            if (!likely.contains(x)) x,
        ],
        sources: view.locales,
      ),
    );
    if (pick == null || !mounted) return;
    final locale = pick.locale;
    final copy = pick.copyFrom;
    // Sin copiar de otro idioma, se parte de los textos de la otra tienda.
    final from = other?.locales
        .where((o) => gameLocaleFor(view.store, o) == locale)
        .firstOrNull;
    final texts = copy != null
        ? gameTextsFor(view, copy, view.store)
        : from == null
            ? const <GameField, String>{}
            : gameTextsFor(other!, from, view.store);
    setState(() => _locale = locale);
    await _c.update((d) => d.withItem(view.key, (i) {
          var next = i.copyWith(texts: {
            ...i.texts,
            // Vacío a propósito: es un idioma nuevo por rellenar.
            (locale, GameField.name): const DraftValue(base: '', value: ''),
          });
          for (final t in texts.entries) {
            next = next.withText(locale, t.key, '', t.value);
          }
          return next;
        }));
  }

  static const _recurrence = {
    GameField.recurrenceStart,
    GameField.recurrenceDuration,
    GameField.recurrenceRule,
  };

  Widget _data(AppLocalizations l, GameView v, List<GameProblem> problems) {
    final locked = lockedGameFields(v);
    final format = v.value(GameField.numberFormat);
    bool shown(GameField f) => switch (f) {
          // Archivar va en el menú «⋯».
          GameField.archived => false,
          GameField.steps => v.flag(GameField.incremental),
          GameField.currency => format == 'CURRENCY',
          GameField.decimals => format != 'TIME_DURATION',
          _ => !_recurrence.contains(f),
        };
    final broken = problems.any((p) => p.field != null && p.locale == null);
    final open = _dataOpen ?? (v.isNew || broken);
    final rows = [
      for (final f in gameFields(v.store, v.kind))
        if (!f.localized && shown(f))
          _GameFieldRow(
            key: ValueKey('game-${v.key}-${f.name}'),
            view: v,
            field: f,
            locked: locked.contains(f),
            problems: [
              for (final p in problems)
                if (p.field == f && p.locale == null) p
            ],
            onChanged: (x) => _c.setData(v, f, x),
          ),
      if (v.store == Store.apple && v.kind == GameItemKind.leaderboard)
        _GameRecurrenceRow(
          key: ValueKey('game-${v.key}-recurrence'),
          view: v,
          problems: [
            for (final p in problems)
              if (_recurrence.contains(p.field)) p
          ],
          onChanged: (values) => _c.update((d) => d.withItem(
              v.key,
              (i) => values.entries.fold(
                  i,
                  (x, e) => x.withData(e.key,
                      x.data[e.key]?.base ?? v.stored(e.key), e.value)))),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.gamesData,
                    style: Theme.of(context).textTheme.labelLarge),
                if (!open)
                  Text(gameDataSummary(l, v),
                      style: TextStyle(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          TextButton(
            key: const ValueKey('game-data-toggle'),
            onPressed: () => setState(() => _dataOpen = !open),
            child: Text(open
                ? l.gamesDataDone
                : widget.viewOnly
                    ? l.gamesDataView
                    : l.gamesDataEdit),
          ),
        ]),
        if (open)
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) const Divider(height: 1),
            DeskInert(inert: widget.viewOnly, child: r),
          ],
      ],
    );
  }

  /// El idioma que se edita. Al abrirlo salen todos con su estado, y lo que
  /// se puede hacer con ellos.
  Widget _localePicker(AppLocalizations l, GameView v, String selected,
      List<GameProblem> problems, List<GameProblem> warnings,
      {required VoidCallback onAdd}) {
    final locales = v.locales;
    int changes(String x) => [
          for (final e in v.draft?.texts.entries ??
              const <MapEntry<(String, GameField), DraftValue>>[])
            if (e.key.$1 == x && e.value.value != v.storedText(x, e.key.$2)) e,
          if (v.draft?.icons.containsKey(x) ?? false) x,
        ].length;
    int errors(String x) => problems.where((p) => p.locale == x).length;
    int notes(String x) =>
        errors(x) + warnings.where((p) => p.locale == x).length;
    bool isNew(String x) => v.item?.locales[x] == null;
    DeskCellState state(String x) => errors(x) > 0
        ? DeskCellState.problem
        : notes(x) > 0
            ? DeskCellState.missing
            : changes(x) > 0
                ? DeskCellState.changed
                : DeskCellState.same;
    final touched = v.draft?.locales.contains(selected) ?? false;
    final flagged = locales.where((x) => notes(x) > 0).length;
    return Wrap(
      spacing: DeskSpace.sm,
      runSpacing: DeskSpace.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        MenuAnchor(
          controller: _localeMenu,
          menuChildren: [
            SizedBox(
              width: 300,
              child: DeskLocaleList(
                items: [
                  for (final x in locales)
                    DeskLocaleItem(x, state(x),
                        note: [
                          if (isNew(x)) l.listingLocaleNoteNew,
                          if (changes(x) > 0)
                            l.listingLocaleChanges(changes(x)),
                          if (notes(x) > 0) l.listingLocaleIssues(notes(x)),
                        ].join(' · ')),
                ],
                selected: selected,
                onSelected: (x) {
                  _localeMenu.close();
                  setState(() => _locale = x);
                },
                // Con pocos idiomas se ven todos: buscar sobra.
                showSearch: locales.length > 8,
                searchHint: l.shotsSearchLabel,
                searchKey: const ValueKey('game-locales-search'),
                itemKey: (x) => ValueKey('game-locale-$x'),
              ),
            ),
            if (!widget.viewOnly) ...[
              const Divider(height: 1),
              MenuItemButton(
                key: const ValueKey('game-add-locale'),
                onPressed: onAdd,
                child: Text(l.listingAddLocale),
              ),
              if (isNew(selected) || touched)
                MenuItemButton(
                  key: ValueKey('game-remove-$selected'),
                  onPressed: () => _c.update((d) =>
                      d.withItem(v.key, (i) => i.withoutLocale(selected))),
                  child: Text(isNew(selected)
                      ? l.gamesRemoveLocale
                      : l.listingDiscardLocale),
                ),
            ],
          ],
          builder: (context, menu, _) => OutlinedButton(
            key: const ValueKey('game-locale-menu'),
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
        Text(
          [
            l.gamesLocaleCount(locales.length),
            if (flagged > 0) l.gamesLocalesFlagged(flagged),
          ].join(' · '),
          style:
              TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  /// Los textos del idioma y, al lado, su icono.
  Widget _texts(AppLocalizations l, GameView v, String locale,
      List<GameProblem> problems, List<GameProblem> warnings) {
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final f in gameFields(v.store, v.kind))
          if (f.localized && f != GameField.formatterOverride)
            _GameTextField(
              key: ValueKey('game-${v.key}-$locale-${f.name}'),
              label: gameFieldLabel(l, f, store: v.store, kind: v.kind),
              value: v.text(locale, f),
              stored: v.storedText(locale, f),
              limit: v.store != Store.google
                  ? null
                  : f == GameField.name
                      ? kGoogleGameNameMax
                      : f == GameField.description
                          ? kGoogleGameDescriptionMax
                          : null,
              problems: [
                for (final p in problems)
                  if (p.field == f && p.locale == locale) p
              ],
              onChanged: (x) => _c.setText(v, locale, f, x),
            ),
      ],
    );
    // El icono de Apple es de cada idioma; el de Google, del logro entero.
    final iconLocale = v.store == Store.apple
        ? locale
        : v.kind == GameItemKind.achievement
            ? ''
            : null;
    if (iconLocale == null) return fields;
    final icon = _icon(l, v, iconLocale,
        missing: warnings.any(
            (w) => w.issue == GameIssue.noImage && w.locale == iconLocale));
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 480) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [fields, const SizedBox(height: DeskSpace.md), icon],
        );
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: fields),
        const SizedBox(width: DeskSpace.xl),
        icon,
      ]);
    });
  }

  Widget _icon(AppLocalizations l, GameView v, String locale,
      {required bool missing}) {
    final id = v.draft?.icons[locale];
    final img = id == null ? null : widget.draft.image(id);
    final url = img == null ? v.item?.locales[locale]?.imageUrl : null;
    // Google solo deja elegirlo para el ZIP de los logros nuevos.
    final editable = !widget.viewOnly && (v.store == Store.apple || v.isNew);
    final size =
        v.store == Store.apple ? kAppleGameImageSize : kGoogleGameIconSize;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final warning = DeskStatus.of(context).warning;
    final has = img != null || v.item?.locales[locale]?.imageId != null;
    Future<void> pick() async {
      final bad = await _c.pickIcon(l, v, [locale]);
      if (bad != null) widget.onMessage(bad);
    }

    return SizedBox(
      width: _iconSide,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: DeskSpace.sm),
          Text(l.gamesIcon, style: theme.textTheme.labelLarge),
          const SizedBox(height: DeskSpace.xs),
          Semantics(
            button: editable,
            label: editable ? '${l.gamesIcon}: ${l.gamesIconPick}' : null,
            child: Material(
              color: theme.colorScheme.surfaceContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(DeskRadius.lg),
                side: BorderSide(
                    color:
                        missing ? warning : theme.colorScheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('game-icon-pick-$locale'),
                onTap: editable ? pick : null,
                child: SizedBox(
                  height: _iconSide,
                  child: img != null || url != null
                      ? _GameIcon(app: _c.app, image: img, url: url)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.emoji_events_outlined,
                                size: DeskSize.largeIcon,
                                color: missing
                                    ? warning
                                    : theme.colorScheme.onSurfaceVariant),
                            if (editable) ...[
                              const SizedBox(height: DeskSpace.xxs),
                              ExcludeSemantics(
                                child: Text(l.gamesIconPick,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: missing
                                            ? warning
                                            : theme.colorScheme.primary)),
                              ),
                            ],
                          ],
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: DeskSpace.xxs),
          Text(
              !editable && !widget.viewOnly
                  ? l.gamesGoogleIconNote
                  : missing
                      ? l.gamesIconMissing
                      : img?.fileName ??
                          (has ? l.gamesIconInStore : l.gamesIconNone(size)),
              style: missing ? muted?.copyWith(color: warning) : muted),
          if (img != null && !widget.viewOnly) ...[
            TextButton(
                key: ValueKey('game-icon-clear-$locale'),
                onPressed: () => _c.update(
                    (d) => d.withItem(v.key, (i) => i.withIcon(locale, null))),
                child: Text(l.gamesIconUndo)),
            if (v.store == Store.apple && v.locales.length > 1)
              TextButton(
                  key: ValueKey('game-icon-all-$locale'),
                  onPressed: () => _c.update((d) => d.withItem(
                      v.key,
                      (i) => v.locales
                          .fold(i, (x, loc) => x.withIcon(loc, img.id)))),
                  child: Text(l.gamesIconAll, textAlign: TextAlign.center)),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: DeskSpace.xs),
        child: Text(text, style: TextStyle(color: color)),
      );
}

/// Miniatura del icono elegido o del que hay en la tienda.
class _GameIcon extends ConsumerWidget {
  const _GameIcon({required this.app, this.image, this.url});
  final LinkedApp app;
  final LibraryImage? image;
  final String? url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final empty = Icon(Icons.emoji_events_outlined,
        size: DeskSize.largeIcon,
        color: Theme.of(context).colorScheme.onSurfaceVariant);
    final img = image;
    final u = url;
    return ExcludeSemantics(
      child: SizedBox(
        width: _iconSide,
        height: _iconSide,
        child: img != null
            ? FutureBuilder<File>(
                future: ref.read(shotLibraryProvider).file(app.id, img),
                builder: (_, s) => s.data == null
                    ? empty
                    : Image.file(s.data!, errorBuilder: (_, __, ___) => empty))
            : u != null
                ? Image.network(u, errorBuilder: (_, __, ___) => empty)
                : empty,
      ),
    );
  }
}

/// Un dato: interruptor, lista o texto.
class _GameFieldRow extends StatelessWidget {
  const _GameFieldRow({
    super.key,
    required this.view,
    required this.field,
    required this.locked,
    required this.problems,
    required this.onChanged,
  });
  final GameView view;
  final GameField field;
  final bool locked;
  final List<GameProblem> problems;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final label = gameFieldLabel(l, field, store: view.store, kind: view.kind);
    final value = view.value(field);
    final help = problems.isNotEmpty
        ? problems.map((p) => l.gamesIssue(p.issue.name, '${p.limit ?? ''}'))
        : [if (locked) l.gamesLocked];
    final options = switch (field) {
      GameField.formatter => kAppleGameFormatters,
      GameField.numberFormat => kGoogleGameFormats,
      GameField.submission => const ['BEST_SCORE', 'MOST_RECENT_SCORE'],
      GameField.sort => const ['desc', 'asc'],
      _ => null,
    };
    final control = switch (field) {
      // Lo que ya no se puede cambiar se lee: no parece un campo.
      _ when locked => ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Text(gameValueText(l, field, value),
              textAlign: TextAlign.end,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
      GameField.hidden ||
      GameField.repeatable ||
      GameField.archived ||
      GameField.incremental ||
      GameField.visible =>
        Semantics(
          label: label,
          child: DeskSwitch(
              value: value == 'true', onChanged: (v) => onChanged('$v')),
        ),
      _ when options != null => DeskSelect<String>(
          value: value,
          width: 240,
          options: {
            // Un valor que Store Desk no conoce se enseña tal cual.
            for (final o in {...options, value}) o: l.gamesOption(o),
          },
          onChanged: onChanged),
      _ => SizedBox(
          width: 240,
          child: _ValueField(value: value, label: label, onChanged: onChanged)),
    };
    return DeskRow(
      title: label,
      subtitle: help.isEmpty ? null : help.join(' · '),
      titleStyle: problems.isEmpty
          ? null
          : TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.error),
      trailing: control,
    );
  }
}

/// Un campo de texto que sigue al valor guardado sin mover el cursor
/// mientras se escribe.
class _ValueField extends StatefulWidget {
  const _ValueField(
      {super.key,
      required this.value,
      required this.onChanged,
      required this.label,
      this.maxLines = 1,
      this.hint});
  final String value;
  final String label;
  final String? hint;
  final int maxLines;
  final ValueChanged<String> onChanged;

  @override
  State<_ValueField> createState() => _ValueFieldState();
}

class _ValueFieldState extends State<_ValueField> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_ValueField old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.label,
        child: TextField(
          controller: _text,
          minLines: 1,
          maxLines: widget.maxLines,
          onChanged: widget.onChanged,
          decoration: InputDecoration(isDense: true, hintText: widget.hint),
        ),
      );
}

/// Un texto de un idioma, con la forma de los campos de Textos.
class _GameTextField extends StatelessWidget {
  const _GameTextField({
    super.key,
    required this.label,
    required this.value,
    required this.stored,
    required this.limit,
    required this.problems,
    required this.onChanged,
  });
  final String label;
  final String value;
  final String stored;
  final int? limit;
  final List<GameProblem> problems;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final length = listingLength(value);
    final max = limit;
    final isDraft = value != stored;
    return Padding(
      padding: const EdgeInsets.only(top: DeskSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
                child: Row(children: [
              Flexible(
                child: Text(label,
                    style: theme.textTheme.labelLarge,
                    overflow: TextOverflow.ellipsis),
              ),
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
            // En un idioma nuevo no hay nada a lo que volver.
            if (isDraft && stored.isNotEmpty)
              IconButton(
                tooltip: l.listingDiscardField,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.undo, size: DeskSize.smallIcon),
                onPressed: () => onChanged(stored),
              ),
          ]),
          const SizedBox(height: DeskSpace.xxs),
          _ValueField(
              value: value, label: label, maxLines: 6, onChanged: onChanged),
          for (final p in problems)
            Padding(
              padding: const EdgeInsets.only(top: DeskSpace.xxs),
              child: Text(l.gamesIssue(p.issue.name, '${p.limit ?? ''}'),
                  style: TextStyle(color: theme.colorScheme.error)),
            ),
        ],
      ),
    );
  }
}

/// Cuándo empieza un leaderboard periódico, cuánto dura y cada cuánto se
/// repite. Los tres datos van juntos.
class _GameRecurrenceRow extends StatelessWidget {
  const _GameRecurrenceRow(
      {super.key,
      required this.view,
      required this.problems,
      required this.onChanged});
  final GameView view;
  final List<GameProblem> problems;
  final ValueChanged<Map<GameField, String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    String v(GameField f) => view.value(f);
    final rule = v(GameField.recurrenceRule);
    final duration = v(GameField.recurrenceDuration);
    final on = rule.isNotEmpty ||
        duration.isNotEmpty ||
        v(GameField.recurrenceStart).isNotEmpty;
    final parsed = GameRecurrence.parse(rule);
    final length = parseIsoDuration(duration);
    // La unidad más grande que da un número entero.
    final (int, String) amount = length == null
        ? (0, 'days')
        : length.inMinutes % 1440 == 0
            ? (length.inDays, 'days')
            : length.inMinutes % 60 == 0
                ? (length.inHours, 'hours')
                : (length.inMinutes, 'minutes');
    Duration of(int n, String unit) => switch (unit) {
          'days' => Duration(days: n),
          'hours' => Duration(hours: n),
          _ => Duration(minutes: n),
        };
    void setDuration(int n, String unit) => onChanged(
        {GameField.recurrenceDuration: n < 1 ? '' : isoDuration(of(n, unit))});
    Widget number(String key, int value, String label, void Function(int) f) =>
        SizedBox(
          width: 72,
          child: _ValueField(
              key: ValueKey(key),
              value: value < 1 ? '' : '$value',
              label: label,
              onChanged: (x) => f(int.tryParse(x.trim()) ?? 0)),
        );
    final error = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DeskSpace.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeskRow(
            title: l.gamesRecurring,
            subtitle: l.gamesRecurringHelp,
            trailing: Semantics(
              label: l.gamesRecurring,
              child: DeskSwitch(
                key: const ValueKey('game-recurring'),
                value: on,
                onChanged: (x) {
                  final tomorrow = DateTime.now().toUtc();
                  onChanged(x
                      ? {
                          GameField.recurrenceStart: gameDateText(DateTime.utc(
                              tomorrow.year, tomorrow.month, tomorrow.day + 1)),
                          GameField.recurrenceDuration: 'P7D',
                          GameField.recurrenceRule:
                              const GameRecurrence(GameRecurrenceUnit.weekly, 1)
                                  .rule,
                        }
                      : {
                          GameField.recurrenceStart: '',
                          GameField.recurrenceDuration: '',
                          GameField.recurrenceRule: '',
                        });
                },
              ),
            ),
          ),
          if (on) ...[
            DeskRow(
              title: l.gamesField(GameField.recurrenceStart.name),
              trailing: SizedBox(
                width: 240,
                child: _ValueField(
                    value: v(GameField.recurrenceStart),
                    label: l.gamesField(GameField.recurrenceStart.name),
                    hint: '2027-01-01T00:00:00Z',
                    onChanged: (x) =>
                        onChanged({GameField.recurrenceStart: x.trim()})),
              ),
            ),
            DeskRow(
              title: l.gamesField(GameField.recurrenceDuration.name),
              trailing: Wrap(spacing: DeskSpace.xs, children: [
                number(
                    'game-duration',
                    amount.$1,
                    l.gamesField(GameField.recurrenceDuration.name),
                    (n) => setDuration(n, amount.$2)),
                DeskSelect<String>(
                  value: amount.$2,
                  options: {
                    for (final u in const ['minutes', 'hours', 'days'])
                      u: l.gamesOption(u)
                  },
                  onChanged: (u) => setDuration(amount.$1, u),
                ),
              ]),
            ),
            // Una regla que no conocemos se conserva: solo se enseña.
            if (rule.isNotEmpty && parsed == null)
              DeskRow(
                  title: l.gamesField(GameField.recurrenceRule.name),
                  subtitle: rule)
            else
              DeskRow(
                title: l.gamesField(GameField.recurrenceRule.name),
                trailing: Wrap(spacing: DeskSpace.xs, children: [
                  number(
                      'game-every',
                      parsed?.interval ?? 0,
                      l.gamesField(GameField.recurrenceRule.name),
                      (n) => onChanged({
                            GameField.recurrenceRule: n < 1
                                ? ''
                                : GameRecurrence(
                                        parsed?.unit ??
                                            GameRecurrenceUnit.weekly,
                                        n)
                                    .rule
                          })),
                  DeskSelect<GameRecurrenceUnit>(
                    value: parsed?.unit ?? GameRecurrenceUnit.weekly,
                    options: {
                      for (final u in GameRecurrenceUnit.values)
                        u: l.gamesOption(u.name)
                    },
                    onChanged: (u) => onChanged({
                      GameField.recurrenceRule:
                          GameRecurrence(u, parsed?.interval ?? 1).rule
                    }),
                  ),
                ]),
              ),
            for (final p in problems)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: DeskSpace.md),
                child:
                    Text(gameProblemText(l, p), style: TextStyle(color: error)),
              ),
          ],
        ],
      ),
    );
  }
}

/// `2027-01-01T00:00:00Z`, sin milisegundos.
String gameDateText(DateTime d) =>
    '${d.toUtc().toIso8601String().split('.').first}Z';
