import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../design_system/write_progress_view.dart';
import '../../l10n.dart';
import '../../local_repositories.dart';
import '../../providers.dart';
import 'game_editor.dart';
import 'games_controller.dart';
import 'games_dialogs.dart';
import 'games_file_import.dart';
import 'games_labels.dart';
import 'games_review.dart';
import 'games_setup.dart';

/// Filtros de la lista.
enum GameFilter { all, review, changed, archived }

/// «Juegos» de una app (spec juegos): los logros, leaderboards y grupos de
/// Game Center y Play Games, emparejados, con su borrador y Simular /
/// Aplicar. Puede añadir a un borrador de envío, pero nunca lo envía a revisión ni
/// publica.
class GamesPage extends ConsumerStatefulWidget {
  const GamesPage({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends ConsumerState<GamesPage> {
  LinkedApp get app => widget.app;
  bool get _hasApple => app.appleAppId?.isNotEmpty ?? false;
  bool get _hasGoogle => app.googlePackage?.isNotEmpty ?? false;
  bool get _hasPlayGames => app.playGamesId?.isNotEmpty ?? false;

  GameItemKind _kind = GameItemKind.achievement;
  GameFilter _filter = GameFilter.all;

  /// El elemento elegido.
  GameItemKey? _open;

  /// El que se enseña al lado de la lista cuando no se ha elegido ninguno.
  GameItemKey? _auto;

  /// Se está poniendo el ID de Play Games.
  bool _setup = false;

  /// Con este ancho, la lista y la ficha van juntas.
  static const _splitFrom = 760.0;

  GamesController get _controller =>
      GamesController(ref, app, onSaveError: (e) {
        if (!mounted) return;
        _snack(context.l10n.listingSaveError(errorText(context.l10n, e)));
      });

  @override
  void didUpdateWidget(GamesPage old) {
    super.didUpdateWidget(old);
    if (old.app.id != app.id) {
      _open = _auto = null;
      _setup = false;
      _kind = GameItemKind.achievement;
      _filter = GameFilter.all;
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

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

  // ------------------------------------------------------------ Plan

  Future<void> _simulate() async {
    final l = context.l10n;
    final GamePlan plan;
    try {
      (plan, _) = await _progress(l.releaseReading, _controller.computeFresh);
    } catch (e) {
      _snack(errorText(l, e));
      return;
    }
    if (!mounted) return;
    await showGamePlanDialog(context, plan);
  }

  Future<void> _apply() async {
    final l = context.l10n;
    final controller = _controller;
    final ApplyOutcome<(GamePlan, GameDraft), GameApplyResult> outcome;
    try {
      outcome = await controller.applyFlow(l).run(
            reading: (work) => _progress(l.releaseReading, work),
            confirm: (p) async =>
                mounted &&
                await confirmGamePlan(context, app.name, p.$1) &&
                mounted,
            sending: (_, work) => runWithWriteProgress(
              context,
              title: l.gamesSending,
              units: l.writeProgressRequests,
              work: work,
            ),
          );
    } catch (e) {
      _snack(errorText(l, e));
      return;
    }
    if (!mounted) return;
    switch (outcome) {
      case ApplyDeclined():
        return;
      case ApplyNothingToSend(:final plan):
        await showGamePlanDialog(context, plan.$1);
        // Lo que ya estaba igual en la tienda deja de estar pendiente.
        await controller.update(
            (d) => gamesAfterApply(d, plan.$1, const GameApplyResult([])));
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
        // Primero se relee: al cerrar el resultado la lista ya es la nueva.
        controller.reread();
        final review = await showGameResultDialog(context, result, warnings: [
          if (outcome.historyError != null)
            l.historySaveError('${outcome.historyError}'),
          if (outcome.draftError != null)
            l.listingSaveError(errorText(l, outcome.draftError!)),
        ]);
        if (review && mounted) await _review();
    }
  }

  /// Añade lo que está listo a un borrador de envío de App Store.
  Future<void> _review() async {
    final l = context.l10n;
    final controller = _controller;
    final demo = ref.read(demoModeProvider);
    GameReviewChoice? choice;
    final ApplyOutcome<GameReviewPlan, List<GameReviewStep>> outcome;
    try {
      outcome = await controller.reviewFlow(l, () => choice).run(
            reading: (work) => _progress(l.releaseReading, work),
            confirm: (p) async {
              if (!mounted) return false;
              choice = await showGameReviewDialog(context, app.appleAppId!, p,
                  canSend: !demo);
              return choice != null && mounted;
            },
            sending: (_, work) => runWithWriteProgress(
              context,
              title: l.gamesReviewSending,
              units: l.writeProgressRequests,
              work: work,
            ),
          );
    } catch (e) {
      _snack(errorText(l, e));
      return;
    }
    if (!mounted) return;
    switch (outcome) {
      case ApplyDeclined():
        return;
      case ApplyNothingToSend():
        _snack(l.gamesReviewNothing);
      case ApplyStoreChanged():
        controller.reread();
        _snack(l.releaseStoreChanged);
      case ApplySent(:final plan, :final result):
        controller.reread();
        await showGameReviewResult(context, result,
            needsAppVersion: plan.needsAppVersion(choice!),
            warnings: [
              if (outcome.historyError != null)
                l.historySaveError('${outcome.historyError}'),
            ]);
    }
  }

  Future<void> _discard() async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l.gamesDiscardTitle),
            content: Text(l.gamesDiscardBody),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l.cancel)),
              FilledButton(
                  key: const ValueKey('games-discard-confirm'),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.gamesDiscardChanges)),
            ],
          ),
        ) ??
        false;
    if (ok) await _controller.update((d) => d.discarded());
  }

  // ------------------------------------------------------------ Acciones

  Future<void> _create(List<Store> stores) async {
    final l = context.l10n;
    final allowed = _kind == GameItemKind.set ? const [Store.apple] : stores;
    final pick = allowed.length == 1
        ? allowed
        : await pickGameStores(context, l.gamesNew(_kind.name), allowed);
    if (pick == null || !mounted) return;
    final key = await _controller.create(_kind, pick);
    if (mounted) {
      setState(() {
        _open = key;
        _setup = false;
        _filter = GameFilter.all;
      });
    }
  }

  /// Guarda el ID de proyecto de Play Games: los logros se leen solos.
  Future<void> _savePlayId(String id) async {
    try {
      await ref
          .read(appCatalogProvider)
          .save(app.withoutPlayGames().copyWith(playGamesId: id, isGame: true));
    } catch (e) {
      if (mounted) _snack(errorText(context.l10n, e));
      return;
    }
    if (!mounted) return;
    _controller.reread();
    setState(() => _setup = false);
  }

  Future<void> _importFile(List<GameView> existing) async {
    final l = context.l10n;
    final before = _controller.draft().items;
    final file = await showGameFileImport(context, app, existing);
    if (file == null || !mounted) return;
    try {
      await _controller.importFile(file);
    } catch (e) {
      _snack(errorText(l, e));
      return;
    }
    // Si no se pudo guardar, el aviso ya ha salido.
    final changed = [
      for (final e in _controller.draft().items.entries)
        if (!identical(before[e.key], e.value)) e.key
    ];
    if (changed.isEmpty || !mounted) return;
    setState(() {
      _filter = GameFilter.all;
      _open = changed.first;
      _setup = false;
    });
    _snack(l.gamesFileAdded(changed.length));
  }

  Future<void> _reorder(GameSnapshot apple, GameDraft draft) async {
    final kind = _kind;
    final base = apple.orderOf(kind);
    final views = {
      for (final v in gameViews(Store.apple, kind, apple, draft)) v.key.id: v
    };
    final now = draft.order[kind]?.value ?? base;
    final ids = await showGameListDialog(context,
        title: context.l10n.gamesReorder,
        items: {
          for (final id in [
            for (final id in now)
              if (base.contains(id)) id,
            for (final id in base)
              if (!now.contains(id)) id,
          ])
            id: views[id]?.title ?? id
        });
    if (ids == null) return;
    await _controller.update((d) => d.withOrder(kind, base, ids));
  }

  Future<void> _members(
      GameView set, GameSnapshot? apple, GameDraft draft) async {
    final base = apple?.members[set.key.id] ?? const <String>[];
    final change = draft.members[set.key.id];
    final ids = await showGameListDialog(context,
        title: context.l10n.gamesMembersOf(set.title),
        selected: change?.value ?? base,
        items: {
          for (final v
              in gameViews(Store.apple, GameItemKind.leaderboard, apple, draft))
            v.key.id: v.title
        });
    if (ids == null) return;
    // La base es lo que hay ahora: elegir otra vez resuelve un conflicto.
    await _controller.update((d) => d.withMembers(set.key.id, base, ids));
  }

  Future<void> _zip(GameSnapshot? google, GameDraft draft) async {
    final l = context.l10n;
    final plan = await showGameZipDialog(
        context, draft, google, commonGameLocale(draft, google) ?? 'en-US');
    if (plan == null || !mounted) return;
    final library = ref.read(shotLibraryProvider);
    try {
      final bytes = await buildGameZip(plan, draft,
          bytesOf: (img) => library.bytes(app.id, img));
      final path = await ref.read(gameZipSaverProvider)(
          'play-games-${app.googlePackage ?? app.id}.zip', bytes);
      if (path != null) _snack(l.gamesZipSaved(path));
    } catch (e) {
      _snack(errorText(l, e));
    }
  }

  // ------------------------------------------------------------ Vista

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final draft = ref.watch(
            localDataProvider.select((d) => d.value?.gameDrafts[app.id])) ??
        GameDraft();
    final appleAsync = _hasApple ? ref.watch(appleGamesProvider(app.id)) : null;
    final googleAsync =
        _hasPlayGames ? ref.watch(googleGamesProvider(app.id)) : null;
    final apple = appleAsync?.value, google = googleAsync?.value;
    final viewOnly = ref.watch(viewOnlyProvider);
    // Donde se puede crear: la tienda se ha leído y tiene juegos.
    final stores = [
      if (apple?.enabled ?? false) Store.apple,
      if (google?.enabled ?? false) Store.google,
    ];
    final rows = gameRows(_kind, apple: apple, google: google, draft: draft);
    final appleViews = gameViews(Store.apple, _kind, apple, draft);
    final googleViews = gameViews(Store.google, _kind, google, draft);

    final count =
        draft.items.length + draft.order.length + draft.members.length;
    final empty = !draft.hasChanges;
    final matching = {
      for (final f in GameFilter.values)
        f: [
          for (final r in rows)
            if (_matches(l, f, r, appleViews, googleViews, draft)) r
        ],
    };
    final shown = matching[_filter]!;
    GameRow? rowOf(GameItemKey? k, List<GameRow> of) => k == null
        ? null
        : of.where((r) => r.views.any((v) => v.key == k)).firstOrNull;
    final chosen = rowOf(_open, rows);

    GameEditor editor(GameRow row, GameItemKey key, {VoidCallback? onBack}) =>
        GameEditor(
          key: ValueKey('game-editor-$key'),
          controller: _controller,
          row: row,
          draft: draft,
          apple: appleViews,
          google: googleViews,
          stores: stores,
          onBack: onBack,
          onMessage: _snack,
          onMembers: (v) => _members(v, apple, draft),
          viewOnly: viewOnly,
        );
    GamesSetup setup({VoidCallback? onBack}) => GamesSetup(
          key: ValueKey('games-setup-${app.id}'),
          playGamesId: app.playGamesId ?? '',
          apple: apple,
          onSave: _savePlayId,
          onBack: onBack,
        );

    return LayoutBuilder(builder: (context, c) {
      final split = c.maxWidth >= _splitFrom;
      final list = _list(l, draft, shown, matching, appleViews, googleViews,
          appleAsync, googleAsync,
          selected: split ? (chosen?.id ?? rowOf(_auto, shown)?.id) : null);
      final Widget content;
      // En estrecho, la ficha ocupa el sitio de la lista y de la cabecera.
      var alone = false;
      if (split) {
        final Widget detail;
        if (_setup || (chosen == null && _hasGoogle && !_hasPlayGames)) {
          // Hasta que se elige algo, el sitio es para lo que falta.
          detail = setup();
        } else {
          final row = chosen ?? rowOf(_auto, shown) ?? shown.firstOrNull;
          if (chosen == null) {
            if (rowOf(_auto, shown) == null) {
              _auto = row?.views.first.key;
            }
          }
          detail = row == null
              ? const SizedBox.shrink()
              : editor(row, chosen == null ? _auto! : _open!);
        }
        content = Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 340, child: list),
            const VerticalDivider(width: 1),
            Expanded(child: detail),
          ],
        );
      } else if (_setup) {
        content = setup(onBack: () => setState(() => _setup = false));
        alone = true;
      } else if (chosen != null) {
        content =
            editor(chosen, _open!, onBack: () => setState(() => _open = null));
        alone = true;
      } else {
        content = list;
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (alone)
            const SizedBox(height: DeskSpace.sm)
          else
            DeskPageHeader(
              title: l.navGames,
              actions: [
                if (!viewOnly)
                  FilledButton.icon(
                    key: const ValueKey('games-new'),
                    onPressed: stores.isEmpty ||
                            (_kind == GameItemKind.set &&
                                !stores.contains(Store.apple))
                        ? null
                        : () => _create(stores),
                    icon: const Icon(Icons.add, size: DeskSize.smallIcon),
                    label: Text(l.gamesNew(_kind.name)),
                  ),
                PopupMenuButton<VoidCallback>(
                  key: const ValueKey('games-more'),
                  tooltip: l.shotsMore,
                  icon: const Icon(Icons.more_horiz, size: DeskSize.icon),
                  onSelected: (run) => run(),
                  itemBuilder: (_) => [
                    if (!viewOnly &&
                        _hasApple &&
                        _kind == GameItemKind.achievement) ...[
                      PopupMenuItem(
                          key: const ValueKey('games-file'),
                          value: () => _importFile(appleViews),
                          // Sin leer la tienda no se sabe cuáles ya existen.
                          enabled: stores.contains(Store.apple),
                          child: Text(l.gamesFileMenu)),
                      const PopupMenuDivider(),
                    ],
                    for (final f in GameFilter.values)
                      CheckedPopupMenuItem(
                          key: ValueKey('games-filter-${f.name}'),
                          checked: f == _filter,
                          value: () => setState(() {
                                _filter = f;
                                _open = null;
                              }),
                          child: Text(
                              '${l.gamesFilter(f.name)} · ${matching[f]!.length}')),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                        key: const ValueKey('games-reload'),
                        value: _controller.reread,
                        child: Text(l.listingReload)),
                    if (_hasApple && !viewOnly)
                      PopupMenuItem(
                          key: const ValueKey('games-review'),
                          value: _review,
                          enabled: stores.contains(Store.apple),
                          child: Text(l.gamesReviewMenu)),
                    if (_hasApple && !viewOnly)
                      PopupMenuItem(
                          key: const ValueKey('games-order'),
                          value: () => _reorder(apple!, draft),
                          enabled:
                              apple != null && apple.orderOf(_kind).length > 1,
                          child: Text(l.gamesReorder)),
                    if (_hasGoogle && !viewOnly)
                      PopupMenuItem(
                          key: const ValueKey('games-zip'),
                          value: () => _zip(google, draft),
                          child: Text(l.gamesZip)),
                  ],
                ),
              ],
            ),
          Expanded(child: content),
          if (!viewOnly)
            DeskPendingBar(
              summary: empty ? null : l.gamesPendingItems(count),
              byStore: {
                for (final s in draft.stores)
                  s: l.gamesPendingItems(s == Store.apple
                      ? draft.items.keys.where((k) => k.store == s).length +
                          draft.order.length +
                          draft.members.length
                      : draft.items.keys.where((k) => k.store == s).length),
              },
              emptyText: l.gamesPendingNone,
              onDiscard: empty ? null : _discard,
              onSimulate: empty ? null : _simulate,
              // En la demo no se envía nada a las tiendas.
              onApply: empty || ref.watch(demoModeProvider) ? null : _apply,
              discardKey: const ValueKey('games-discard'),
              simulateKey: const ValueKey('games-simulate'),
              applyKey: const ValueKey('games-apply'),
            ),
        ],
      );
    });
  }

  bool _matches(AppLocalizations l, GameFilter f, GameRow r,
      List<GameView> apple, List<GameView> google, GameDraft draft) {
    final archived =
        r.views.every((v) => !v.isNew && v.flag(GameField.archived));
    return switch (f) {
      // Lo archivado tiene su filtro: no estorba en los demás.
      GameFilter.all => !archived,
      GameFilter.review =>
        !archived && _notes(l, r, apple, google, draft).isNotEmpty,
      GameFilter.changed => r.views.any((v) => v.changed),
      GameFilter.archived => archived,
    };
  }

  Widget _list(
      AppLocalizations l,
      GameDraft draft,
      List<GameRow> shown,
      Map<GameFilter, List<GameRow>> matching,
      List<GameView> apple,
      List<GameView> google,
      AsyncValue<GameSnapshot?>? appleAsync,
      AsyncValue<GameSnapshot?>? googleAsync,
      {required String? selected}) {
    int countOf(GameItemKind k) => gameRows(k,
            apple: appleAsync?.value, google: googleAsync?.value, draft: draft)
        .length;
    final loading =
        (appleAsync?.isLoading ?? false) || (googleAsync?.isLoading ?? false);
    final totals = [
      for (final (store, all) in [(Store.apple, apple), (Store.google, google)])
        if (all.isNotEmpty)
          if (_totals(l, store, all) case final t?) t,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DeskSpace.xl),
          child: _KindTabs(
            counts: {
              for (final k in GameItemKind.values)
                if (k != GameItemKind.set || _hasApple) k: countOf(k),
            },
            selected: _kind,
            onSelected: (k) => setState(() {
              _kind = k;
              _filter = GameFilter.all;
              _open = _auto = null;
            }),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            key: const ValueKey('games-list'),
            padding: const EdgeInsets.symmetric(
                horizontal: DeskSpace.sm, vertical: DeskSpace.sm),
            children: [
              if (_hasApple)
                _notice(l, Store.apple, appleAsync!,
                    off: l.gamesAppleOff,
                    retry: () => ref.invalidate(appleGamesProvider(app.id))),
              if (_hasGoogle)
                googleAsync == null
                    ? _NoticeRow(
                        key: const ValueKey('games-no-play-id'),
                        store: Store.google,
                        text: l.gamesNoPlayId,
                        action: l.gamesAddPlayId,
                        onAction: () => setState(() => _setup = true))
                    : _notice(l, Store.google, googleAsync,
                        off: l.gamesNoPlayId,
                        retry: () =>
                            ref.invalidate(googleGamesProvider(app.id))),
              if (_filter != GameFilter.all)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: InputChip(
                    key: const ValueKey('games-filter-on'),
                    label: Text(
                        '${l.gamesFilter(_filter.name)} · ${matching[_filter]!.length}'),
                    deleteButtonTooltipMessage: l.gamesFilterClear,
                    onDeleted: () => setState(() => _filter = GameFilter.all),
                  ),
                ),
              for (final r in shown)
                _GameRowTile(
                  key: ValueKey('game-row-${r.id}'),
                  row: r,
                  selected: r.id == selected && !_setup,
                  notes: _notes(l, r, apple, google, draft),
                  onTap: () => setState(() {
                    _open = r.views.first.key;
                    _setup = false;
                  }),
                ),
              if (shown.isEmpty && !loading)
                Padding(
                  padding: const EdgeInsets.only(top: DeskSpace.xl),
                  child: DeskEmptyState(
                      message: matching.values.every((x) => x.isEmpty)
                          ? l.gamesEmpty
                          : l.gamesNoneHere),
                ),
            ],
          ),
        ),
        if (totals.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.sm),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: totals),
          ),
      ],
    );
  }

  /// Lo que se lee de una tienda, o por qué no se puede.
  Widget _notice(
      AppLocalizations l, Store store, AsyncValue<GameSnapshot?> value,
      {required String off, required VoidCallback retry}) {
    if (value.isLoading) {
      return _NoticeRow(store: store, text: l.releaseReading, busy: true);
    }
    final error = value.error;
    if (error is StateError) {
      return _NoticeRow(
          store: store,
          text: l.overviewNoAccount,
          action: l.gamesOpenAccounts,
          onAction: () =>
              ref.read(openAccountsRequestProvider.notifier).value++);
    }
    if (error != null) {
      return _NoticeRow(
          key: ValueKey('games-error-${store.name}'),
          store: store,
          text: errorText(l, error),
          action: l.retry,
          onAction: retry,
          // Un ID mal copiado se corrige aquí mismo.
          second: store == Store.google ? l.gamesChangePlayId : null,
          onSecond: () => setState(() => _setup = true));
    }
    if (value.value?.enabled ?? false) return const SizedBox.shrink();
    return _NoticeRow(store: store, text: off);
  }

  /// Los puntos que se llevan y lo que se pasa del máximo.
  Widget? _totals(AppLocalizations l, Store store, List<GameView> all) {
    final over = gameTotals(store, _kind, all,
        hasSets: ref
                .read(appleGamesProvider(app.id))
                .value
                ?.of(GameItemKind.set)
                .isNotEmpty ??
            false);
    final points = _kind == GameItemKind.achievement;
    if (!points && over.isEmpty) return null;
    final id = StoreIdentity.of(context, store);
    return Padding(
      padding: const EdgeInsets.only(top: DeskSpace.xxs),
      child: Wrap(
        spacing: DeskSpace.xs,
        runSpacing: DeskSpace.xxs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(id.icon,
              size: DeskSize.smallIcon,
              color: id.color,
              semanticLabel: id.name),
          if (points)
            Text(
                l.gamesTotalPoints(
                    all.length,
                    gamePoints(all),
                    store == Store.apple
                        ? kAppleMaxTotalPoints
                        : kGoogleMaxTotalPoints),
                style: Theme.of(context).textTheme.bodySmall),
          for (final p in over)
            DeskStatusPill(
                state: DeskCellState.problem, label: gameProblemText(l, p)),
        ],
      ),
    );
  }

  /// Lo que hay que mirar de una fila.
  List<(DeskCellState, String)> _notes(AppLocalizations l, GameRow r,
      List<GameView> apple, List<GameView> google, GameDraft draft) {
    final diff = gameDifferences(r);
    return [
      for (final v in r.views) ...[
        if (gameProblems(v, v.store == Store.apple ? apple : google, draft)
            case final p when v.changed && p.isNotEmpty)
          (
            DeskCellState.problem,
            '${v.store.label}: ${l.gamesProblems(p.length)}'
          ),
        if (missingGameLocales(v, v.store == Store.apple ? apple : google)
            case final m when m.isNotEmpty)
          (
            DeskCellState.missing,
            l.gamesMissingLocales(v.store.label, m.join(', '))
          ),
      ],
      for (final v in r.views)
        if (v.item?.state == GameItemState.rejected)
          (DeskCellState.problem, l.gamesRejected(v.store.label)),
      for (final v in r.views)
        for (final w in gameWarnings(v, draft))
          if (w.issue == GameIssue.noImage)
            (DeskCellState.missing, gameMissingIconText(l, w)),
      if (diff.isNotEmpty)
        (
          DeskCellState.missing,
          l.gamesDifferent([for (final f in diff) gameFieldLabel(l, f)]
              .join(', ')
              .toLowerCase())
        ),
    ];
  }
}

/// Aviso de una tienda, con su botón.
class _NoticeRow extends StatelessWidget {
  const _NoticeRow(
      {super.key,
      required this.store,
      required this.text,
      this.action,
      this.onAction,
      this.second,
      this.onSecond,
      this.busy = false});
  final Store store;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final String? second;
  final VoidCallback? onSecond;
  final bool busy;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: DeskSpace.sm),
        child: Wrap(
          spacing: DeskSpace.sm,
          runSpacing: DeskSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DeskStoreLabel(store),
            if (busy)
              const SizedBox(
                  width: DeskSize.smallIcon,
                  height: DeskSize.smallIcon,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            Text(text),
            if (action != null)
              OutlinedButton(onPressed: onAction, child: Text(action!)),
            if (second != null)
              TextButton(onPressed: onSecond, child: Text(second!)),
          ],
        ),
      );
}

/// Logros, leaderboards y grupos, con cuántos hay.
class _KindTabs extends StatelessWidget {
  const _KindTabs(
      {required this.counts, required this.selected, required this.onSelected});
  final Map<GameItemKind, int> counts;
  final GameItemKind selected;
  final ValueChanged<GameItemKind> onSelected;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      spacing: DeskSpace.md,
      children: [
        for (final MapEntry(key: k, value: n) in counts.entries)
          Semantics(
            button: true,
            selected: k == selected,
            child: InkWell(
              key: ValueKey('games-kind-${k.name}'),
              onTap: k == selected ? null : () => onSelected(k),
              child: Container(
                constraints: const BoxConstraints(minHeight: DeskSize.button),
                padding: const EdgeInsets.symmetric(vertical: DeskSpace.xs),
                decoration: BoxDecoration(
                  border: Border(
                      bottom: BorderSide(
                          width: 2,
                          color: k == selected
                              ? colors.primary
                              : Colors.transparent)),
                ),
                child: Text.rich(TextSpan(children: [
                  TextSpan(
                      text: k == GameItemKind.set
                          ? l.gamesSetsShort
                          : gameKindLabel(l, k),
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: k == selected
                              ? colors.onSurface
                              : colors.onSurfaceVariant)),
                  TextSpan(
                      text: ' $n',
                      style: TextStyle(color: colors.onSurfaceVariant)),
                ])),
              ),
            ),
          ),
      ],
    );
  }
}

class _GameRowTile extends StatelessWidget {
  const _GameRowTile(
      {super.key,
      required this.row,
      required this.notes,
      required this.selected,
      required this.onTap});
  final GameRow row;
  final List<(DeskCellState, String)> notes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final points = <String>{
      if (row.views.first.kind == GameItemKind.achievement)
        for (final v in row.views)
          if (v.value(GameField.points).isNotEmpty) v.value(GameField.points)
    };
    final problem = notes.any((n) => n.$1 == DeskCellState.problem);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color:
            selected ? theme.colorScheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(DeskRadius.sm),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: DeskSpace.sm, vertical: DeskSpace.sm - 2),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(
                            row.title.isEmpty ? l.gamesUntitled : row.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      if (row.views.any((v) => v.changed)) ...[
                        const SizedBox(width: DeskSpace.xs),
                        const DeskStatusDot(state: DeskCellState.changed),
                      ],
                    ]),
                    const SizedBox(height: DeskSpace.xxs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final v in row.views)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                                end: DeskSpace.xxs),
                            child: Icon(StoreIdentity.of(context, v.store).icon,
                                size: DeskSize.smallIcon,
                                color: StoreIdentity.of(context, v.store).color,
                                semanticLabel: v.store.label),
                          ),
                        if (notes.isNotEmpty)
                          Expanded(
                            child: Text(notes.map((n) => n.$2).join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: small?.copyWith(
                                    color: problem
                                        ? theme.colorScheme.error
                                        : DeskStatus.of(context).warning)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (points.isNotEmpty) ...[
                const SizedBox(width: DeskSpace.sm),
                Text(l.gamesPoints(points.join(' / ')),
                    style: small?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
