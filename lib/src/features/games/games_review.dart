// «Añadir a revisión en App Store…» de Juegos (spec juegos): se elige qué va y
// a qué borrador de envío. Nunca lo envía a revisión.

import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../listing/listing_widgets.dart' show listingPlatformName;
import 'games_labels.dart';

/// Devuelve lo elegido, o null si se cancela. Sin [canSend] (demo) solo se
/// mira.
Future<GameReviewChoice?> showGameReviewDialog(
        BuildContext context, String appleAppId, GameReviewPlan plan,
        {required bool canSend}) =>
    showDialog<GameReviewChoice>(
        context: context,
        builder: (_) => _GameReviewDialog(appleAppId, plan, canSend));

class _GameReviewDialog extends StatefulWidget {
  const _GameReviewDialog(this.appleAppId, this.plan, this.canSend);
  final String appleAppId;
  final GameReviewPlan plan;
  final bool canSend;

  @override
  State<_GameReviewDialog> createState() => _GameReviewDialogState();
}

class _GameReviewDialogState extends State<_GameReviewDialog> {
  late final List<GameReviewTarget> _options = widget.plan.options;
  late final List<GameReviewCandidate> _ready = [
    for (final c in widget.plan.candidates)
      if (c.block == null) c
  ];
  late GameReviewTarget _target = _options.first;
  late final Set<GameItemKey> _chosen = {for (final c in _ready) c.key};

  String _targetName(AppLocalizations l, GameReviewTarget t) {
    final platform = t.platform.isEmpty
        ? l.gamesReviewAnyPlatform
        : listingPlatformName(t.platform);
    final d = t.draft;
    return d == null
        ? l.gamesReviewCreate(platform)
        : l.gamesReviewExisting(platform, d.appVersion ?? 'none', d.itemCount);
  }

  void _toggle(Iterable<GameReviewCandidate> all, bool on) => setState(() {
        for (final c in all) {
          on ? _chosen.add(c.key) : _chosen.remove(c.key);
        }
      });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final warning = TextStyle(color: DeskStatus.of(context).warning);
    final choice = GameReviewChoice(_target, [
      for (final c in _ready)
        if (_chosen.contains(c.key)) c
    ]);
    final count = choice.items.length;
    final tooMany = count > _target.room;
    return AlertDialog(
      key: const ValueKey('games-review-dialog'),
      title: Text(l.gamesReviewTitle),
      content: SizedBox(
        width: 560,
        height: 520,
        child: ListView(children: [
          Text(l.gamesReviewIntro),
          const SizedBox(height: DeskSpace.sm),
          Row(children: [
            Text(l.gamesReviewTarget),
            const SizedBox(width: DeskSpace.sm),
            Expanded(
              child: _options.length == 1
                  ? Text(_targetName(l, _target))
                  : DropdownButton<String>(
                      key: const ValueKey('games-review-target'),
                      isExpanded: true,
                      value: _target.id,
                      items: [
                        for (final o in _options)
                          DropdownMenuItem(
                              value: o.id,
                              child: Text(_targetName(l, o),
                                  overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (id) => setState(() =>
                          _target = _options.firstWhere((o) => o.id == id)),
                    ),
            ),
          ]),
          if (widget.plan.needsAppVersion(choice)) ...[
            const SizedBox(height: DeskSpace.xs),
            Text(l.gamesReviewFirst,
                key: const ValueKey('games-review-first'), style: warning),
          ],
          const SizedBox(height: DeskSpace.sm),
          if (_ready.length > 1)
            CheckboxListTile(
              key: const ValueKey('games-review-all'),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              tristate: true,
              value: count == 0
                  ? false
                  : count == _ready.length
                      ? true
                      : null,
              onChanged: (_) => _toggle(_ready, count != _ready.length),
              title: Text(l.gamesReviewAll(_ready.length)),
            ),
          for (final kind in GameItemKind.values)
            if (widget.plan.candidates.where((c) => c.key.kind == kind).toList()
                case final list when list.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: DeskSpace.sm),
                child: Text(gameKindLabel(l, kind),
                    style: theme.textTheme.titleSmall),
              ),
              for (final c in list)
                CheckboxListTile(
                  key: ValueKey('games-review-${c.key}'),
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _chosen.contains(c.key),
                  onChanged: c.block == null
                      ? (on) => _toggle([c], on ?? false)
                      : null,
                  title: Text(c.view.title),
                  subtitle: c.block == null
                      ? null
                      : Text(l.gamesReviewBlock(c.block!.name), style: warning),
                ),
            ],
          if (count > 0)
            ExpansionTile(
              key: const ValueKey('games-review-requests'),
              tilePadding: EdgeInsets.zero,
              title: Text(l.gamesReviewRequests,
                  style: theme.textTheme.bodyMedium),
              children: [
                SelectableText(
                    [
                      for (final r in gameReviewRequests(
                          widget.appleAppId, choice, kGameRequests.apple))
                        r.toText(),
                    ].join('\n\n'),
                    style: DeskType.technical.copyWith(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
        ]),
      ),
      actions: [
        if (tooMany)
          Text(l.gamesReviewTooMany(_target.room),
              style: TextStyle(color: theme.colorScheme.error)),
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
            key: const ValueKey('games-review-add'),
            onPressed: count == 0 || tooMany || !widget.canSend
                ? null
                : () => Navigator.pop(context, choice),
            child: Text(l.gamesReviewAdd(count))),
      ],
    );
  }
}

/// Qué se añadió, qué no y lo que queda por hacer.
Future<void> showGameReviewResult(
    BuildContext context, List<GameReviewStep> steps,
    {required bool needsAppVersion, List<String> warnings = const []}) {
  final l = context.l10n;
  final theme = Theme.of(context);
  final status = DeskStatus.of(context);
  final added = steps.where((s) => s.ok).length;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('games-review-result'),
      title: Text(l.releaseResultTitle),
      content: SizedBox(
        width: 560,
        child: SelectionArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.gamesReviewDone(added)),
                for (final s in steps)
                  if (!s.ok)
                    Text(
                        '${s.item?.view.title ?? l.gamesReviewNewDraft}: '
                        '${s.unknown ? l.gamesUnknown(errorText(l, s.error!)) : l.listingStatusFailed(errorText(l, s.error!))}',
                        style: TextStyle(
                            color: s.unknown
                                ? status.warning
                                : theme.colorScheme.error)),
                for (final w in warnings)
                  Text(w, style: TextStyle(color: theme.colorScheme.error)),
                if (added > 0) ...[
                  const SizedBox(height: DeskSpace.sm),
                  if (needsAppVersion)
                    Text(l.gamesReviewFirst,
                        style: TextStyle(color: status.warning)),
                  Text(l.gamesReviewNext),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
      ],
    ),
  );
}
