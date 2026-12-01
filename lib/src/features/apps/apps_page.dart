import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/store_theme.dart';
import '../../design_system/desk_layout.dart';
import '../../domain/models.dart';
import '../../providers.dart';
import '../pricing/app_editor.dart';
import 'app_detail.dart';
import 'app_icon.dart';
import 'import_dialog.dart';
import '../../l10n.dart';

/// Pantalla principal: la lista de apps o, si hay una abierta, su ficha.
class AppsPage extends ConsumerWidget {
  const AppsPage({super.key, this.option = AppOption.pricing});

  /// Opción de la app abierta elegida en la barra lateral.
  final AppOption option;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(selectedAppProvider);
    return app == null
        ? const _AppList()
        : AppDetail(key: ValueKey(app.id), app: app, option: option);
  }
}

class _AppList extends ConsumerWidget {
  const _AppList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apps =
        ref.watch(localDataProvider).valueOrNull?.apps ?? const <LinkedApp>[];
    final creds = ref.watch(credentialsProvider).valueOrNull;
    final connected = creds?.apple != null || creds?.google != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              DeskSpace.xl, DeskSpace.xl, DeskSpace.xl, DeskSpace.xs),
          child: Row(children: [
            Expanded(
              child: DeskPageTitle(context.l10n.navApps),
            ),
            IconButton(
              tooltip: context.l10n.newApp,
              icon: const Icon(Icons.add),
              onPressed: () => showAppEditor(context, ref, null),
            ),
            const SizedBox(width: DeskSpace.xs),
            FilledButton.icon(
              onPressed:
                  connected ? () => showImportDialog(context, ref) : null,
              icon: const Icon(Icons.download_outlined),
              label: Text(context.l10n.fetchApps),
            ),
          ]),
        ),
        Expanded(
          child: apps.isEmpty
              ? _Empty(connected: connected)
              : ListView(
                  padding: const EdgeInsets.symmetric(horizontal: DeskSpace.md),
                  children: [
                    for (final a in apps)
                      ListTile(
                        leading: AppIconView(app: a, size: 32),
                        title: Text(a.name),
                        subtitle: Text(storeIds(a).join(' · '),
                            style: DeskType.technical),
                        trailing: StoreIcons(app: a),
                        onTap: () => selectAppAndProduct(ref, a.id, null),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.connected});
  final bool connected;
  @override
  Widget build(BuildContext context) => DeskEmptyState(
        message: connected
            ? context.l10n.noAppsConnected
            : context.l10n.noAppsDisconnected,
      );
}

/// Identificadores de la app en cada tienda, para mostrar.
List<String> storeIds(LinkedApp a) => [
      if (a.appleAppId != null) 'App Store: ${a.bundleId ?? a.appleAppId}',
      if (a.googlePackage != null && a.googlePackage!.isNotEmpty)
        'Google Play: ${a.googlePackage}',
    ];

/// Iconos de las tiendas en las que está la app.
class StoreIcons extends StatelessWidget {
  const StoreIcons({super.key, required this.app});
  final LinkedApp app;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (app.appleAppId != null)
            const Tooltip(message: 'App Store', child: Icon(Icons.apple)),
          if (app.googlePackage != null && app.googlePackage!.isNotEmpty)
            const Tooltip(message: 'Google Play', child: Icon(Icons.android)),
        ],
      );
}
