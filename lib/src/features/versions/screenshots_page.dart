import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'screenshots_panel.dart';

/// «Capturas e imágenes» de una app: una sección propia de la ficha, al
/// lado de Textos. Versiones solo enlaza aquí.
class ScreenshotsPage extends ConsumerWidget {
  const ScreenshotsPage({super.key, required this.app});
  final LinkedApp app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    // Una petición nueva (desde Versiones o desde lo pendiente) vuelve a
    // abrir el panel en lo que pide.
    final request = ref.watch(openScreenshotsRequestProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(
            title: l.navScreenshots, subtitle: l.screenshotsSubtitle),
        Expanded(
          child: ScreenshotsPanel(
            key: ValueKey('screenshots-${app.id}-${request.serial}'),
            app: app,
            initialKind: request.kind,
            initialLocale: request.locale,
            initialStore: request.store,
          ),
        ),
      ],
    );
  }
}
