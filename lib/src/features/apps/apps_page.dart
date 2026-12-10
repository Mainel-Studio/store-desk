import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../design_system/desk_layout.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../providers.dart';
import '../overview/all_apps_overview_page.dart';
import '../pricing/app_editor.dart';
import 'app_detail.dart';
import 'app_icon.dart';
import 'import_dialog.dart';
import '../../l10n.dart';

/// Opciones de la barra lateral sin app elegida («Todas las apps»).
enum HomeOption { overview, apps }

extension HomeOptionView on HomeOption {
  String label(AppLocalizations l) => switch (this) {
        HomeOption.overview => l.navOverview,
        HomeOption.apps => l.navApps,
      };
  IconData get icon => switch (this) {
        HomeOption.overview => Icons.dashboard_outlined,
        HomeOption.apps => Icons.grid_view_outlined,
      };
  IconData get selectedIcon => switch (this) {
        HomeOption.overview => Icons.dashboard,
        HomeOption.apps => Icons.grid_view,
      };
}

/// Pantalla principal: sin app elegida, el Resumen de todas las apps o su
/// lista; con una abierta, su ficha.
class AppsPage extends ConsumerWidget {
  const AppsPage(
      {super.key,
      this.option = AppOption.pricing,
      this.home = HomeOption.apps});

  /// Opción de la app abierta elegida en la barra lateral.
  final AppOption option;

  /// Opción elegida en la barra lateral cuando no hay app abierta.
  final HomeOption home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(selectedAppProvider);
    if (app != null) {
      return AppDetail(key: ValueKey(app.id), app: app, option: option);
    }
    return switch (home) {
      HomeOption.overview => const AllAppsOverviewPage(),
      HomeOption.apps => const _AppList(),
    };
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
    final strings = context.l10n;
    // Borradores sin aplicar por app: lo mismo que «Pendiente de aplicar».
    final data = ref.watch(localDataProvider).valueOrNull;
    final pending = <String, int>{};
    for (final d
        in data == null ? const <PendingDraft>[] : pendingDrafts(data)) {
      pending[d.appId] = (pending[d.appId] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(
          title: strings.navApps,
          subtitle: apps.isEmpty ? null : strings.appCount(apps.length),
          actions: [
            OutlinedButton.icon(
              onPressed: () => showAppEditor(context, ref, null),
              icon: const Icon(Icons.add),
              label: Text(strings.newApp),
            ),
            FilledButton.icon(
              onPressed:
                  connected ? () => showImportDialog(context, ref) : null,
              icon: const Icon(Icons.download_outlined),
              label: Text(strings.fetchApps),
            ),
          ],
        ),
        Expanded(
          child: apps.isEmpty
              ? AppsEmptyState(connected: connected)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                      DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.xl),
                  children: [
                    DeskGroup(children: [
                      for (final a in apps)
                        _AppRow(
                            key: ValueKey('app-row-${a.id}'),
                            app: a,
                            pending: pending[a.id] ?? 0),
                    ]),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Una app de la lista: icono, nombre, identificadores, borradores sin
/// aplicar y en qué tiendas está vinculada. Pulsarla la abre.
class _AppRow extends ConsumerWidget {
  const _AppRow({super.key, required this.app, required this.pending});
  final LinkedApp app;
  final int pending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final linked = {
      Store.apple: app.appleAppId != null,
      Store.google: (app.googlePackage ?? '').isNotEmpty,
    };
    final ids = storeIds(app).join(' · ');
    return MergeSemantics(
      child: InkWell(
        onTap: () => selectAppAndProduct(ref, app.id, null),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: DeskSpace.md, vertical: DeskSpace.sm),
          child: Row(children: [
            AppIconView(app: app, size: DeskSize.button),
            const SizedBox(width: DeskSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(app.name,
                      style: DeskType.semibold(14),
                      overflow: TextOverflow.ellipsis),
                  if (ids.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(ids,
                          style: theme.textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis),
                    ),
                  const SizedBox(height: DeskSpace.xs),
                  Wrap(
                    spacing: DeskSpace.xs,
                    runSpacing: DeskSpace.xxs,
                    children: [
                      pending > 0
                          ? DeskStatusPill(
                              state: DeskCellState.changed,
                              label: l.appsPendingDrafts(pending))
                          : DeskStatusPill(
                              state: DeskCellState.same, label: l.appsUpToDate),
                      for (final MapEntry(key: store, value: on)
                          in linked.entries)
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          if (on) ...[
                            const DeskStatusDot(state: DeskCellState.same),
                            const SizedBox(width: DeskSpace.xxs),
                          ],
                          Flexible(
                            child: DeskStatusPill(
                                state: on
                                    ? DeskCellState.same
                                    : DeskCellState.absent,
                                label: on
                                    ? store.label
                                    : l.appsStoreNotLinked(store.label)),
                          ),
                        ]),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: DeskSpace.xs),
            Icon(Icons.chevron_right,
                size: DeskSize.icon, color: theme.colorScheme.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

/// Sin apps: invita a crearlas o a traerlas de las tiendas.
class AppsEmptyState extends StatelessWidget {
  const AppsEmptyState({super.key, required this.connected});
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
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: DeskSpace.xxs,
      children: [
        if (app.appleAppId != null)
          Tooltip(
              message: 'App Store',
              child: Icon(Icons.apple, size: DeskSize.icon, color: color)),
        if (app.googlePackage != null && app.googlePackage!.isNotEmpty)
          Tooltip(
              message: 'Google Play',
              child: Icon(Icons.android, size: DeskSize.icon, color: color)),
      ],
    );
  }
}
