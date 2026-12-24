import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import 'games_labels.dart';

// Los diálogos de Juegos. Enseñan lo que reciben y devuelven lo que la
// persona elige.

/// Los pasos de un plan con sus cambios, avisos y peticiones.
class GamePlanView extends StatelessWidget {
  const GamePlanView({super.key, required this.plan});
  final GamePlan plan;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final warning = TextStyle(color: DeskStatus.of(context).warning);
    final mono = DeskType.technical
        .copyWith(fontSize: 12, color: theme.colorScheme.onSurfaceVariant);
    Widget inset(Widget child) => Padding(
        padding: const EdgeInsetsDirectional.only(start: DeskSpace.sm),
        child: child);
    Widget step(GameStep s) => Padding(
          padding: const EdgeInsets.only(top: DeskSpace.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(gameStepTitle(l, s),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              for (final b in s.blocked)
                inset(Text(
                    gameProblemText(l, b, store: s.store, kind: s.itemKind),
                    style: TextStyle(color: theme.colorScheme.error))),
              for (final c in s.changes) inset(Text(gameChangeText(l, s, c))),
              for (final w in s.warnings)
                inset(Text(
                    gameProblemText(l, w, store: s.store, kind: s.itemKind),
                    style: warning)),
              for (final r in s.requests)
                inset(Text('${r.method} ${r.url}', style: mono)),
            ],
          ),
        );
    final ready = plan.steps.where((s) => s.ready).toList();
    final blocked = plan.steps.where((s) => !s.ready).toList();
    Widget heading(String t) => Padding(
        padding: const EdgeInsets.only(top: DeskSpace.md),
        child: Text(t, style: theme.textTheme.titleSmall));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (plan.steps.isEmpty) Text(l.listingNothingToSend),
        if (ready.isNotEmpty) heading(l.listingPlanSend),
        for (final s in ready) step(s),
        if (blocked.isNotEmpty) heading(l.listingPlanSkipped),
        for (final s in blocked) step(s),
      ],
    );
  }
}

/// Lo que se enviaría: no envía nada.
Future<void> showGamePlanDialog(BuildContext context, GamePlan plan) {
  final l = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('games-plan-dialog'),
      title: Text(l.releaseSimulateTitle),
      content: SizedBox(
        width: 720,
        height: 480,
        child: SelectionArea(
          child: ListView(children: [
            Text(l.simulationNothingSent),
            GamePlanView(plan: plan),
          ]),
        ),
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
      ],
    ),
  );
}

/// La confirmación antes de enviar: true solo si la persona acepta.
Future<bool> confirmGamePlan(
    BuildContext context, String appName, GamePlan plan) async {
  final l = context.l10n;
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const ValueKey('games-confirm-dialog'),
          title: Text(l.gamesConfirmTitle(appName)),
          content: SizedBox(
            width: 720,
            height: 520,
            child: SelectionArea(
              child: ListView(children: [
                for (final s in Store.values)
                  if (plan.steps.any((x) => x.ready && x.store == s))
                    Text(
                        s == Store.apple
                            ? l.gamesConfirmApple
                            : l.gamesConfirmGoogle,
                        style: TextStyle(color: DeskStatus.of(ctx).warning)),
                GamePlanView(plan: plan),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.cancel)),
            FilledButton(
                key: const ValueKey('games-confirm-apply'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l.apply)),
          ],
        ),
      ) ??
      false;
}

/// El resultado, paso a paso, y lo que queda por hacer en cada tienda.
/// Devuelve true si se quiere seguir con la revisión de App Store.
Future<bool> showGameResultDialog(BuildContext context, GameApplyResult result,
    {List<String> warnings = const []}) async {
  final l = context.l10n;
  final theme = Theme.of(context);
  final status = DeskStatus.of(context);
  final done = {
    for (final r in result.results)
      if (r.ok || r.createdId != null) r.step.store
  };
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const ValueKey('games-result-dialog'),
          title: Text(l.releaseResultTitle),
          content: SizedBox(
            width: 720,
            height: 420,
            child: SelectionArea(
              child: ListView(children: [
                for (final r in result.results) ...[
                  Text(
                      '${gameStepTitle(l, r.step)}: '
                      '${r.ok ? l.listingStatusApplied : r.unknown ? l.gamesUnknown(errorText(l, r.error!)) : l.listingStatusFailed(errorText(l, r.error!))}',
                      style: TextStyle(
                          color: r.ok
                              ? status.success
                              : r.unknown
                                  ? status.warning
                                  : theme.colorScheme.error)),
                  if (r.iconsLost.isNotEmpty)
                    Text(l.gamesIconsLost(r.iconsLost.join(', ')),
                        style: TextStyle(color: status.warning)),
                  const SizedBox(height: DeskSpace.xxs),
                ],
                for (final w in warnings)
                  Text(w, style: TextStyle(color: theme.colorScheme.error)),
                const SizedBox(height: DeskSpace.sm),
                if (done.contains(Store.apple)) Text(l.gamesNextApple),
                if (done.contains(Store.google)) Text(l.gamesNextGoogle),
                if (!result.ok) Text(l.gamesDraftKept),
              ]),
            ),
          ),
          actions: [
            if (result.ok && done.contains(Store.apple))
              TextButton(
                  key: const ValueKey('games-result-review'),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.gamesReviewMenu)),
            FilledButton(
                onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
          ],
        ),
      ) ??
      false;
}

/// Ordena [items] (id → nombre). Con [selected], además se marcan: es la
/// lista de leaderboards de un grupo. Devuelve los ids, o null si se cancela.
Future<List<String>?> showGameListDialog(BuildContext context,
        {required String title,
        required Map<String, String> items,
        List<String>? selected}) =>
    showDialog<List<String>>(
        context: context,
        builder: (_) => _GameListDialog(title, items, selected));

class _GameListDialog extends StatefulWidget {
  const _GameListDialog(this.title, this.items, this.selected);
  final String title;
  final Map<String, String> items;
  final List<String>? selected;

  @override
  State<_GameListDialog> createState() => _GameListDialogState();
}

class _GameListDialogState extends State<_GameListDialog> {
  late final List<String> _ids = [
    ...?widget.selected?.where(widget.items.containsKey),
    for (final id in widget.items.keys)
      if (widget.selected?.contains(id) != true) id,
  ];
  late final Set<String>? _on = widget.selected?.toSet();

  void _move(int from, int to) =>
      setState(() => _ids.insert(to, _ids.removeAt(from)));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final on = _on;
    return AlertDialog(
      key: const ValueKey('games-list-dialog'),
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        height: 420,
        child: DeskListBox(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemCount: _ids.length,
            onReorderItem: _move,
            itemBuilder: (_, i) {
              final id = _ids[i];
              final name = widget.items[id]!;
              return ListTile(
                key: ValueKey('games-list-$id'),
                dense: true,
                leading: on == null
                    ? ReorderableDragStartListener(
                        index: i,
                        child: const Icon(Icons.drag_indicator,
                            size: DeskSize.icon))
                    : Checkbox(
                        value: on.contains(id),
                        semanticLabel: name,
                        onChanged: (v) => setState(
                            () => v == true ? on.add(id) : on.remove(id))),
                title: Text(name),
                // También con teclado y lector de pantalla.
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      key: ValueKey('games-up-$id'),
                      tooltip: l.gamesMoveUp(name),
                      onPressed: i == 0 ? null : () => _move(i, i - 1),
                      icon: const Icon(Icons.arrow_upward,
                          size: DeskSize.smallIcon)),
                  IconButton(
                      tooltip: l.gamesMoveDown(name),
                      onPressed:
                          i == _ids.length - 1 ? null : () => _move(i, i + 1),
                      icon: const Icon(Icons.arrow_downward,
                          size: DeskSize.smallIcon)),
                ]),
              );
            },
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
            key: const ValueKey('games-list-save'),
            onPressed: () => Navigator.pop(context, [
                  for (final id in _ids)
                    if (on == null || on.contains(id)) id
                ]),
            child: Text(l.save)),
      ],
    );
  }
}

/// En qué tiendas crear un elemento nuevo.
Future<List<Store>?> pickGameStores(
    BuildContext context, String title, List<Store> stores) {
  final l = context.l10n;
  return showDialog<List<Store>>(
    context: context,
    builder: (ctx) => SimpleDialog(
      key: const ValueKey('games-stores-dialog'),
      title: Text(title),
      children: [
        for (final option in [
          if (stores.length > 1) stores,
          for (final s in stores) [s],
        ])
          SimpleDialogOption(
            key: ValueKey('games-in-${option.map((s) => s.name).join('-')}'),
            onPressed: () => Navigator.pop(ctx, option),
            child: Text(option.length > 1
                ? l.gamesInBoth
                : l.gamesOnlyIn(option.single.label)),
          ),
      ],
    ),
  );
}

/// Qué logros van en el ZIP de Play Console. Devuelve el plan si se acepta.
Future<GameZipPlan?> showGameZipDialog(BuildContext context, GameDraft draft,
    GameSnapshot? google, String locale) {
  final locales = <String>{
    locale,
    for (final v
        in gameViews(Store.google, GameItemKind.achievement, google, draft))
      if (v.isNew) ...v.locales,
  }.toList()
    ..sort();
  var pick = locale;
  return showDialog<GameZipPlan>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setInner) {
      final l = ctx.l10n;
      final plan = planGameZip(draft, google, defaultLocale: pick);
      return AlertDialog(
        key: const ValueKey('games-zip-dialog'),
        title: Text(l.gamesZip),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.gamesZipIntro),
                const SizedBox(height: DeskSpace.md),
                DeskField(
                  label: l.gamesZipLocale,
                  child: DeskSelect<String>(
                    width: double.infinity,
                    value: pick,
                    options: {for (final x in locales) x: x},
                    onChanged: (v) => setInner(() => pick = v),
                  ),
                ),
                const SizedBox(height: DeskSpace.md),
                Text(l.gamesZipReady(plan.ready.length),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                for (final v in plan.ready)
                  Text(v.draft?.icons[''] == null
                      ? '${v.title} · ${l.gamesZipNoIcon}'
                      : v.title),
                for (final (v, issue) in plan.skipped)
                  Text('${v.title}: ${l.gamesZipIssue(issue.name)}',
                      style: TextStyle(color: DeskStatus.of(ctx).warning)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
          FilledButton(
              key: const ValueKey('games-zip-save'),
              onPressed:
                  plan.ready.isEmpty ? null : () => Navigator.pop(ctx, plan),
              child: Text(l.gamesZipSave)),
        ],
      );
    }),
  );
}
