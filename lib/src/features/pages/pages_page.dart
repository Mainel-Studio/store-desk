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
import 'page_editor.dart';
import 'pages_controller.dart';
import 'pages_dialogs.dart';
import 'pages_labels.dart';

/// «Páginas» de una app (spec paginas-personalizadas): sus páginas de producto
/// personalizadas de App Store, con su borrador y Simular / Aplicar. Puede
/// añadir una a un borrador de envío, pero nunca lo envía a revisión.
class CustomPagesPage extends ConsumerStatefulWidget {
  const CustomPagesPage({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<CustomPagesPage> createState() => _CustomPagesPageState();
}

class _CustomPagesPageState extends ConsumerState<CustomPagesPage> {
  LinkedApp get app => widget.app;

  /// La página elegida.
  String? _open;

  /// Con este ancho, la lista y la ficha van juntas.
  static const _splitFrom = 760.0;

  PagesController get _controller =>
      PagesController(ref, app, onSaveError: (e) {
        if (!mounted) return;
        _snack(context.l10n.listingSaveError(errorText(context.l10n, e)));
      });

  @override
  void didUpdateWidget(CustomPagesPage old) {
    super.didUpdateWidget(old);
    if (old.app.id != app.id) _open = null;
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

  // ------------------------------------------------------------ Borrador

  Future<void> _simulate() async {
    final l = context.l10n;
    final controller = _controller;
    final PagesPlan plan;
    try {
      (plan, _) = await _progress(l.releaseReading, controller.computeFresh);
    } catch (e) {
      _snack(errorText(l, e));
      return;
    }
    if (mounted) await showPagesPlan(context, plan, controller.shots());
  }

  List<String> _saveWarnings(
          AppLocalizations l, ApplySent<Object?, Object?> o) =>
      [
        if (o.historyError != null) l.historySaveError('${o.historyError}'),
        if (o.draftError != null)
          l.listingSaveError(errorText(l, o.draftError!)),
      ];

  Future<void> _apply() async {
    final l = context.l10n;
    final controller = _controller;
    final ApplyOutcome<(PagesPlan, PagesDraft), PagesApplyResult> outcome;
    try {
      outcome = await controller.applyFlow(l).run(
            reading: (work) => _progress(l.releaseReading, work),
            confirm: (p) async =>
                mounted &&
                await confirmPagesPlan(
                    context, app.name, p.$1, controller.shots()) &&
                mounted,
            sending: (_, work) => runWithWriteProgress(
              context,
              title: l.pagesSending,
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
        await showPagesPlan(context, plan.$1, controller.shots());
        // Lo que ya estaba igual en la tienda deja de estar pendiente.
        await controller.update((d) =>
            pagesAfterApply(d, plan.$2, plan.$1, const PagesApplyResult([])));
      case ApplyStoreChanged():
        controller.reread();
        _snack(l.releaseStoreChanged);
      case ApplySent(:final result):
        controller.reread();
        await showPagesResult(context, result.steps,
            next: l.pagesResultNext, warnings: _saveWarnings(l, outcome));
    }
  }

  Future<void> _discard() async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l.pagesDiscardTitle),
            content: Text(l.pagesDiscardBody),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l.cancel)),
              FilledButton(
                  key: const ValueKey('pages-discard-confirm'),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.gamesDiscardChanges)),
            ],
          ),
        ) ??
        false;
    if (ok) await _controller.update((_) => PagesDraft());
  }

  // ------------------------------------------------------ Acciones sueltas

  /// Una acción con su confirmación. [blocked] dice por qué no se puede.
  Future<PageActionResult?> _run<P>(
    ApplyFlow<P, PageActionResult> Function() flow, {
    required Future<bool> Function(P) confirm,
    required String Function(P) blocked,
    String? next,
  }) async {
    final l = context.l10n;
    final controller = _controller;
    final ApplyOutcome<P, PageActionResult> outcome;
    try {
      outcome = await flow().run(
        reading: (work) => _progress(l.releaseReading, work),
        confirm: (p) async => mounted && await confirm(p) && mounted,
        sending: (_, work) => _progress(l.pagesSending, () => work((_) {})),
      );
    } catch (e) {
      _snack(errorText(l, e));
      return null;
    }
    if (!mounted) return null;
    switch (outcome) {
      case ApplyDeclined():
        return null;
      case ApplyNothingToSend(:final plan):
        controller.reread();
        _snack(blocked(plan));
        return null;
      case ApplyStoreChanged():
        controller.reread();
        _snack(l.pagesChanged);
        return null;
      case ApplySent(:final result):
        controller.reread();
        await showPagesResult(context, result.steps,
            next: next, warnings: _saveWarnings(l, outcome));
        return result;
    }
  }

  bool get _canSend => !ref.read(demoModeProvider);

  Future<void> _create() async {
    final l = context.l10n;
    PageCreateChoice? choice;
    final r = await _run<PageCreateInfo>(
      () => _controller.createFlow(l, () => choice),
      confirm: (info) async {
        choice = await showCreatePage(context, app.appleAppId!, info,
            canSend: _canSend);
        return choice != null;
      },
      blocked: (_) => l.pagesFull(kAppleMaxCustomPages),
      next: l.pagesResultNext,
    );
    if (r?.pageId != null && mounted) setState(() => _open = r!.pageId);
  }

  Future<void> _newVersion(CustomPage page) {
    final l = context.l10n;
    return _run<CustomPage?>(
      () => _controller.versionFlow(l, page),
      confirm: (p) => confirmPageAction(context,
          title: l.pagesVersionTitle(p!.name),
          body: [l.pagesVersionBody, l.pagesVersionCompletes],
          action: l.pagesNewVersion,
          plan: newVersionAction(p, kPageRequests),
          canSend: _canSend),
      blocked: (_) => l.pagesChanged,
      next: l.pagesResultNext,
    );
  }

  Future<void> _visibility(CustomPage page) {
    final l = context.l10n;
    final show = !page.visible;
    return _run<CustomPage?>(
      () => _controller.visibilityFlow(l, page, show),
      confirm: (p) => confirmPageAction(context,
          title: show ? l.pagesShowTitle(p!.name) : l.pagesHideTitle(p!.name),
          body: [if (show && p.live == null) l.pagesHiddenUntilApproved],
          warning: p.live == null
              ? null
              : l.pagesLiveWarning(show ? 'show' : 'hide'),
          action: show ? l.pagesShowAction : l.pagesHideAction,
          plan: visibilityAction(p, show, kPageRequests),
          canSend: _canSend),
      blocked: (_) => l.pagesChanged,
    );
  }

  Future<void> _review(CustomPage page) {
    final l = context.l10n;
    GameReviewTarget? target;
    return _run<PageReviewInfo>(
      () => _controller.reviewFlow(l, page, () => target),
      confirm: (i) async {
        target = await showPageReview(
            context, app.appleAppId!, i.page!, pageReviewOptions(i.targets),
            canSend: _canSend);
        return target != null;
      },
      blocked: (i) => l.pagesReviewBlocked(i.block!.name),
      next: l.pagesReviewNext,
    );
  }

  // --------------------------------------------------------------- Vista

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final draft = ref.watch(
            localDataProvider.select((d) => d.value?.pageDrafts[app.id])) ??
        PagesDraft();
    final async = ref.watch(customPagesProvider(app.id));
    final pages = async.value ?? const <CustomPage>[];
    final viewOnly = ref.watch(viewOnlyProvider);
    final chosen = pages.where((p) => p.id == _open).firstOrNull;
    final empty = draft.isEmpty;

    PageEditor editor(CustomPage p, {VoidCallback? onBack}) => PageEditor(
          key: ValueKey('page-editor-${p.id}'),
          app: app,
          controller: _controller,
          page: p,
          edit: draft.of(p.id),
          viewOnly: viewOnly,
          onBack: onBack,
          onMessage: _snack,
          onNewVersion: () => _newVersion(p),
          onVisibility: () => _visibility(p),
          onReview: () => _review(p),
        );

    return LayoutBuilder(builder: (context, c) {
      final split = c.maxWidth >= _splitFrom;
      final shown = chosen ?? (split ? pages.firstOrNull : null);
      final Widget content;
      if (async.hasError || pages.isEmpty) {
        content = _nothing(l, async);
      } else if (split) {
        content = Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 300, child: _list(l, pages, draft, shown?.id)),
            const VerticalDivider(width: 1),
            Expanded(child: editor(shown!)),
          ],
        );
      } else if (shown != null) {
        content = editor(shown, onBack: () => setState(() => _open = null));
      } else {
        content = _list(l, pages, draft, null);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!split && shown != null)
            const SizedBox(height: DeskSpace.sm)
          else
            DeskPageHeader(
              title: l.pagesTitle,
              subtitle: async.hasValue && !async.hasError
                  ? l.pagesCount(pages.length, kAppleMaxCustomPages)
                  : null,
              actions: [
                if (!viewOnly)
                  FilledButton.icon(
                    key: const ValueKey('pages-new'),
                    onPressed:
                        async.hasValue && !async.hasError ? _create : null,
                    icon: const Icon(Icons.add, size: DeskSize.smallIcon),
                    label: Text(l.pagesNew),
                  ),
                IconButton(
                  key: const ValueKey('pages-reload'),
                  tooltip: l.listingReload,
                  onPressed: _controller.reread,
                  icon: const Icon(Icons.refresh, size: DeskSize.icon),
                ),
              ],
            ),
          Expanded(child: content),
          if (!viewOnly)
            DeskPendingBar(
              summary: empty ? null : l.pagesPending(draft.pages.length),
              emptyText: l.gamesPendingNone,
              onDiscard: empty ? null : _discard,
              onSimulate: empty ? null : _simulate,
              // En la demo no se envía nada a las tiendas.
              onApply: empty || ref.watch(demoModeProvider) ? null : _apply,
              discardKey: const ValueKey('pages-discard'),
              simulateKey: const ValueKey('pages-simulate'),
              applyKey: const ValueKey('pages-apply'),
            ),
        ],
      );
    });
  }

  /// Sin páginas que enseñar: leyendo, por qué no se puede o que no hay.
  Widget _nothing(AppLocalizations l, AsyncValue<List<CustomPage>> async) {
    if (async.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = async.error;
    if (error == null) return DeskEmptyState(message: l.pagesEmpty);
    final noAccount = error is StateError;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DeskSpace.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(noAccount ? l.overviewNoAccount : errorText(l, error),
              key: const ValueKey('pages-error'), textAlign: TextAlign.center),
          const SizedBox(height: DeskSpace.md),
          OutlinedButton(
            onPressed: noAccount
                ? () => ref.read(openAccountsRequestProvider.notifier).value++
                : _controller.reread,
            child: Text(noAccount ? l.gamesOpenAccounts : l.retry),
          ),
        ]),
      ),
    );
  }

  Widget _list(AppLocalizations l, List<CustomPage> pages, PagesDraft draft,
      String? selected) {
    final theme = Theme.of(context);
    return ListView(
      key: const ValueKey('pages-list'),
      padding: const EdgeInsets.all(DeskSpace.sm),
      children: [
        for (final p in pages)
          Semantics(
            selected: p.id == selected,
            button: true,
            child: Material(
              key: ValueKey('page-row-${p.id}'),
              color: p.id == selected
                  ? theme.colorScheme.primaryContainer
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(DeskRadius.sm),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => setState(() => _open = p.id),
                child: Padding(
                  padding: const EdgeInsets.all(DeskSpace.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(draft.of(p.id).name?.value ?? p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        if (!draft.of(p.id).isEmpty) ...[
                          const SizedBox(width: DeskSpace.xs),
                          const DeskStatusDot(state: DeskCellState.changed),
                        ],
                      ]),
                      Text(pageStateLabel(l, p),
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: p.latest?.state == 'REJECTED'
                                  ? theme.colorScheme.error
                                  : theme.colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
