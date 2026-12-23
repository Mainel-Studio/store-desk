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
import '../../providers.dart';
import '../pricing/app_editor.dart';
import 'game_editor.dart';
import 'games_controller.dart';
import 'games_dialogs.dart';
import 'games_labels.dart';

/// Filtros de la lista.
enum GameFilter { all, review, changed, archived }

/// «Juegos» de una app (spec juegos): los logros, leaderboards y grupos de
/// Game Center y Play Games, emparejados, con su borrador y Simular /
/// Aplicar. Nunca envía a revisión ni publica.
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

  /// El elemento que se edita.
  GameItemKey? _open;

  GamesController get _controller =>
      GamesController(ref, app, onSaveError: (e) {
        if (!mounted) return;
        _snack(context.l10n.listingSaveError(errorText(context.l10n, e)));
      });

  @override
  void didUpdateWidget(GamesPage old) {
    super.didUpdateWidget(old);
    if (old.app.id != app.id) {
      _open = null;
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
        await showGameResultDialog(context, result, warnings: [
          if (outcome.historyError != null)
            l.historySaveError('${outcome.historyError}'),
          if (outcome.draftError != null)
            l.listingSaveError(errorText(l, outcome.draftError!)),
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
    if (mounted) setState(() => _open = key);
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
    // Donde se puede crear: la tienda se ha leído y tiene juegos.
    final stores = [
      if (apple?.enabled ?? false) Store.apple,
      if (google?.enabled ?? false) Store.google,
    ];
    final rows = gameRows(_kind, apple: apple, google: google, draft: draft);
    final open = _open == null
        ? null
        : rows.where((r) => r.views.any((v) => v.key == _open)).firstOrNull;
    final appleViews = gameViews(Store.apple, _kind, apple, draft);
    final googleViews = gameViews(Store.google, _kind, google, draft);

    final count =
        draft.items.length + draft.order.length + draft.members.length;
    final empty = !draft.hasChanges;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(
          title: l.navGames,
          // Dentro de un elemento, el sitio es para sus campos.
          subtitle: open == null ? l.gamesSubtitle : null,
          actions: [
            if (open == null)
              TextButton.icon(
                key: const ValueKey('games-reload'),
                onPressed: () => _controller.reread(),
                icon: const Icon(Icons.refresh, size: DeskSize.smallIcon),
                label: Text(l.listingReload),
              ),
            if (open == null)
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
            if (open == null)
              PopupMenuButton<String>(
                key: const ValueKey('games-more'),
                tooltip: l.shotsMore,
                icon: const Icon(Icons.more_horiz, size: DeskSize.icon),
                onSelected: (v) {
                  switch (v) {
                    case 'order':
                      _reorder(apple!, draft);
                    case 'zip':
                      _zip(google, draft);
                    case 'reread':
                      _controller.reread();
                  }
                },
                itemBuilder: (_) => [
                  if (_hasApple)
                    PopupMenuItem(
                        key: const ValueKey('games-order'),
                        value: 'order',
                        enabled:
                            apple != null && apple.orderOf(_kind).length > 1,
                        child: Text(l.gamesReorder)),
                  if (_hasGoogle)
                    PopupMenuItem(
                        key: const ValueKey('games-zip'),
                        value: 'zip',
                        child: Text(l.gamesZip)),
                ],
              ),
          ],
        ),
        Expanded(
          child: open != null
              ? GameEditor(
                  key: ValueKey('game-editor-${_open!}'),
                  controller: _controller,
                  row: open,
                  draft: draft,
                  apple: appleViews,
                  google: googleViews,
                  stores: stores,
                  onBack: () => setState(() => _open = null),
                  onMessage: _snack,
                  onMembers: (v) => _members(v, apple, draft),
                )
              : _list(l, draft, rows, appleViews, googleViews, appleAsync,
                  googleAsync),
        ),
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
  }

  Widget _list(
      AppLocalizations l,
      GameDraft draft,
      List<GameRow> rows,
      List<GameView> apple,
      List<GameView> google,
      AsyncValue<GameSnapshot?>? appleAsync,
      AsyncValue<GameSnapshot?>? googleAsync) {
    int countOf(GameItemKind k) => gameRows(k,
            apple: appleAsync?.value, google: googleAsync?.value, draft: draft)
        .length;
    bool archived(GameRow r) =>
        r.views.every((v) => v.isNew ? false : v.flag(GameField.archived));
    bool review(GameRow r) => _notes(l, r, apple, google, draft).isNotEmpty;
    bool matches(GameFilter f, GameRow r) => switch (f) {
          // Lo archivado tiene su filtro: no estorba en los demás.
          GameFilter.all => !archived(r),
          GameFilter.review => !archived(r) && review(r),
          GameFilter.changed => r.views.any((v) => v.changed),
          GameFilter.archived => archived(r),
        };
    final shown = rows.where((r) => matches(_filter, r)).toList();
    final loading =
        (appleAsync?.isLoading ?? false) || (googleAsync?.isLoading ?? false);
    return ListView(
      key: const ValueKey('games-list'),
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, DeskSpace.sm, DeskSpace.xl, DeskSpace.xl),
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
                  onAction: () => showAppEditor(context, ref, app))
              : _notice(l, Store.google, googleAsync,
                  off: l.gamesNoPlayId,
                  retry: () => ref.invalidate(googleGamesProvider(app.id))),
        DeskFilterChips<GameItemKind>(
          options: [
            for (final k in GameItemKind.values)
              if (k != GameItemKind.set || _hasApple)
                DeskFilterOption(k, gameKindLabel(l, k), countOf(k),
                    key: ValueKey('games-kind-${k.name}')),
          ],
          selected: _kind,
          onSelected: (k) => setState(() {
            _kind = k;
            _filter = GameFilter.all;
          }),
        ),
        const SizedBox(height: DeskSpace.sm),
        DeskFilterChips<GameFilter>(
          options: [
            for (final f in GameFilter.values)
              DeskFilterOption(f, l.gamesFilter(f.name),
                  rows.where((r) => matches(f, r)).length,
                  key: ValueKey('games-filter-${f.name}')),
          ],
          selected: _filter,
          onSelected: (f) => setState(() => _filter = f),
        ),
        const SizedBox(height: DeskSpace.md),
        for (final (store, all) in [
          (Store.apple, apple),
          (Store.google, google)
        ])
          if (all.isNotEmpty) _totals(l, store, all),
        const SizedBox(height: DeskSpace.xs),
        if (shown.isNotEmpty)
          DeskGroup(children: [
            for (final r in shown)
              _GameRowTile(
                key: ValueKey('game-row-${r.id}'),
                row: r,
                notes: _notes(l, r, apple, google, draft),
                onTap: () => setState(() => _open = r.views.first.key),
              ),
          ])
        else if (!loading)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xl),
            child: DeskEmptyState(
                message: rows.isEmpty ? l.gamesEmpty : l.gamesNoneHere),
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
          onAction: retry);
    }
    if (value.value?.enabled ?? false) return const SizedBox.shrink();
    return _NoticeRow(store: store, text: off);
  }

  Widget _totals(AppLocalizations l, Store store, List<GameView> all) {
    final over = gameTotals(store, _kind, all,
        hasSets: ref
                .read(appleGamesProvider(app.id))
                .value
                ?.of(GameItemKind.set)
                .isNotEmpty ??
            false);
    final text = _kind == GameItemKind.achievement
        ? l.gamesTotalPoints(all.length, gamePoints(all),
            store == Store.apple ? kAppleMaxTotalPoints : kGoogleMaxTotalPoints)
        : '${all.length}';
    return Padding(
      padding: const EdgeInsets.only(bottom: DeskSpace.xxs),
      child: Wrap(
        spacing: DeskSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          DeskStoreLabel(store, suffix: text),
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
      if (diff.isNotEmpty)
        (
          DeskCellState.missing,
          l.gamesDifferent([for (final f in diff) gameFieldLabel(l, f)]
              .join(', ')
              .toLowerCase())
        ),
      // Solo se compara cuando hay algo leído de las dos.
      if (r.views.length == 1 &&
          _kind != GameItemKind.set &&
          apple.isNotEmpty &&
          google.isNotEmpty)
        (DeskCellState.absent, l.gamesOnlyIn(r.views.single.store.label)),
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
      this.busy = false});
  final Store store;
  final String text;
  final String? action;
  final VoidCallback? onAction;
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
          ],
        ),
      );
}

class _GameRowTile extends StatelessWidget {
  const _GameRowTile(
      {super.key, required this.row, required this.notes, required this.onTap});
  final GameRow row;
  final List<(DeskCellState, String)> notes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final points = <String>{
      if (row.views.first.kind == GameItemKind.achievement)
        for (final v in row.views)
          if (v.value(GameField.points).isNotEmpty) v.value(GameField.points)
    };
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: DeskSpace.md, vertical: DeskSpace.sm),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.title.isEmpty ? l.gamesUntitled : row.title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: DeskSpace.xxs),
                Wrap(
                  spacing: DeskSpace.sm,
                  runSpacing: DeskSpace.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final v in row.views) ...[
                      DeskStoreLabel(v.store,
                          suffix: gameStateLabel(l, v),
                          style: Theme.of(context).textTheme.bodySmall),
                      if (v.changed)
                        DeskStatusPill(
                            state: DeskCellState.changed,
                            label: l.gamesUnapplied),
                    ],
                    for (final (state, text) in notes)
                      DeskStatusPill(state: state, label: text),
                  ],
                ),
              ],
            ),
          ),
          if (points.isNotEmpty) ...[
            const SizedBox(width: DeskSpace.sm),
            Text(l.gamesPoints(points.join(' / '))),
          ],
          const SizedBox(width: DeskSpace.xs),
          const Icon(Icons.chevron_right, size: DeskSize.smallIcon),
        ]),
      ),
    );
  }
}
