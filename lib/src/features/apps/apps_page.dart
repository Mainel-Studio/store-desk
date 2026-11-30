import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models.dart';
import '../../providers.dart';
import '../pricing/app_editor.dart';
import 'app_detail.dart';
import 'import_dialog.dart';

/// Pantalla principal: la lista de apps o, si hay una abierta, su ficha.
class AppsPage extends ConsumerWidget {
  const AppsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(selectedAppProvider);
    if (app != null) return AppDetail(key: ValueKey(app.id), app: app);
    return const _AppList();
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
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Row(children: [
            Expanded(
              child: Text('Apps',
                  style: Theme.of(context).textTheme.headlineMedium),
            ),
            IconButton(
              tooltip: 'Nueva app',
              icon: const Icon(Icons.add),
              onPressed: () => showAppEditor(context, ref, null),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed:
                  connected ? () => showImportDialog(context, ref) : null,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Recuperar apps'),
            ),
          ]),
        ),
        Expanded(
          child: apps.isEmpty
              ? _Empty(connected: connected)
              : ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final a in apps)
                      ListTile(
                        title: Text(a.name),
                        subtitle: Text(storeIds(a).join(' · ')),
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
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            connected
                ? 'Sin apps todavía. Pulsa «Recuperar apps» para traerlas de las tiendas.'
                : 'Sin apps todavía. Conecta App Store Connect o Google Play en «Cuentas» y recupera tus apps.',
            textAlign: TextAlign.center,
          ),
        ),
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
