import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../local_repositories.dart';
import '../../providers.dart';

/// Activa o desactiva el modo consulta y avisa si no se pudo guardar.
Future<void> setViewOnly(BuildContext context, WidgetRef ref, bool on) async {
  try {
    await ref.read(settingsStoreProvider).setViewOnly(on);
  } catch (e) {
    if (!context.mounted) return;
    final l = context.l10n;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.listingSaveError(errorText(l, e)))));
  }
}

/// Franja de las secciones que editan: dice por qué no se puede y deja
/// activar la edición sin ir a Ajustes. No se ve con la edición activada.
class ViewOnlyBanner extends ConsumerWidget {
  const ViewOnlyBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(viewOnlyProvider)) return const SizedBox.shrink();
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      key: const ValueKey('view-only-banner'),
      color: scheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: DeskSpace.xl, vertical: DeskSpace.xxs),
        child: Row(children: [
          Icon(Icons.visibility_outlined,
              size: DeskSize.smallIcon, color: scheme.onSurfaceVariant),
          const SizedBox(width: DeskSpace.xs),
          Expanded(child: Text(l.viewOnly)),
          TextButton(
            key: const ValueKey('view-only-edit'),
            onPressed: () => setViewOnly(context, ref, false),
            child: Text(l.viewOnlyEnableEditing),
          ),
        ]),
      ),
    );
  }
}
