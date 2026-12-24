import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';

/// La primera vez en Juegos: qué se ha leído de App Store y el dato que
/// falta para leer Google Play, sin salir de la pantalla.
class GamesSetup extends StatefulWidget {
  const GamesSetup({
    super.key,
    required this.playGamesId,
    required this.apple,
    required this.onSave,
    this.onBack,
  });

  /// El ID que ya tiene la app, para corregirlo.
  final String playGamesId;

  /// Lo leído de App Store; null si no se ha leído.
  final GameSnapshot? apple;
  final ValueChanged<String> onSave;
  final VoidCallback? onBack;

  @override
  State<GamesSetup> createState() => _GamesSetupState();
}

class _GamesSetupState extends State<GamesSetup> {
  late final _id = TextEditingController(text: widget.playGamesId);

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final apple = widget.apple;
    final id = _id.text.trim();
    void save() => widget.onSave(id);
    return ListView(
      key: const ValueKey('games-setup'),
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.xl),
      children: [
        Row(children: [
          if (widget.onBack != null)
            IconButton(
              tooltip: l.gamesAchievements,
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back, size: DeskSize.icon),
            ),
          Expanded(
            child: Semantics(
              header: true,
              child:
                  Text(l.gamesSetupTitle, style: theme.textTheme.headlineSmall),
            ),
          ),
        ]),
        const SizedBox(height: DeskSpace.xxs),
        Text(l.gamesSetupBody, style: muted),
        if (apple != null && apple.enabled) ...[
          const SizedBox(height: DeskSpace.lg),
          const DeskStoreLabel(Store.apple),
          const SizedBox(height: DeskSpace.xxs),
          Text(l.gamesSetupRead(apple.of(GameItemKind.achievement).length,
              apple.of(GameItemKind.leaderboard).length)),
          Text(l.gamesSetupAppleKey, style: muted),
        ],
        const SizedBox(height: DeskSpace.lg),
        const DeskStoreLabel(Store.google),
        const SizedBox(height: DeskSpace.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: DeskField(
              label: l.gamesPlayId,
              helper: l.gamesPlayIdHelp,
              child: TextField(
                key: const ValueKey('games-setup-id'),
                controller: _id,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                onSubmitted: id.isEmpty ? null : (_) => save(),
              ),
            ),
          ),
        ),
        const SizedBox(height: DeskSpace.md),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            key: const ValueKey('games-setup-save'),
            onPressed: id.isEmpty ? null : save,
            child: Text(l.gamesSetupSave),
          ),
        ),
      ],
    );
  }
}
