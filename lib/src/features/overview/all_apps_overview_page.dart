import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../apps/app_icon.dart';
import '../apps/apps_page.dart' show AppsEmptyState;
import 'overview_page.dart' show OverviewCards;
import 'overview_provider.dart';

/// Resumen de todas las apps, cuando no hay ninguna elegida: una entrada por
/// app con su icono, su nombre y las mismas tarjetas del Resumen de la app.
///
/// No suma nada entre apps: cada tienda de cada app tiene su propia fecha de
/// datos.
class AllAppsOverviewPage extends ConsumerStatefulWidget {
  const AllAppsOverviewPage({super.key});

  @override
  ConsumerState<AllAppsOverviewPage> createState() =>
      _AllAppsOverviewPageState();
}

class _AllAppsOverviewPageState extends ConsumerState<AllAppsOverviewPage> {
  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  /// Al abrir: cada app se refresca si su foto falta o tiene más de una hora,
  /// la misma regla que el Resumen de una app (CA-15). [force] las pide todas.
  void _refreshAll({bool force = false}) {
    ref.read(localDataProvider.future).then((data) {
      if (!mounted) return;
      for (final app in data.apps) {
        ref.read(overviewProvider(app.id).future).then((_) {
          if (mounted) {
            ref.read(overviewProvider(app.id).notifier).refresh(force: force);
          }
        }, onError: (_) {});
      }
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // Volver desde Ajustes o Historial cuenta como abrir.
    ref.listen(workspaceVisitProvider, (_, __) => _refreshAll());
    // Un acceso a informes nuevo o cambiado vuelve a pedir las cifras.
    ref.listen(
        localDataProvider.select((d) => (
              d.valueOrNull?.appleVendorNumber,
              d.valueOrNull?.googleReportsBucket,
            )), (previous, next) {
      if (previous != null && previous != next) _refreshAll(force: true);
    });
    final apps =
        ref.watch(localDataProvider).valueOrNull?.apps ?? const <LinkedApp>[];
    final creds = ref.watch(credentialsProvider).valueOrNull;
    final refreshing =
        apps.any((a) => ref.watch(overviewRefreshingProvider(a.id)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(
          title: l.navOverview,
          subtitle: apps.isEmpty ? null : l.appCount(apps.length),
          actions: [
            if (refreshing)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox.square(
                  dimension: DeskSize.smallIcon,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: DeskSpace.xs),
                Text(l.overviewRefreshing),
              ])
            else if (apps.isNotEmpty)
              TextButton.icon(
                onPressed: () => _refreshAll(force: true),
                icon: const Icon(Icons.refresh, size: DeskSize.icon),
                label: Text(l.overviewRefreshAll),
              ),
          ],
        ),
        Expanded(
          child: apps.isEmpty
              ? AppsEmptyState(
                  connected: creds?.apple != null || creds?.google != null)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                      DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.xl),
                  itemCount: apps.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: DeskSpace.xl),
                  itemBuilder: (_, i) => _AppEntry(
                      key: ValueKey('overview-app-${apps[i].id}'),
                      app: apps[i]),
                ),
        ),
      ],
    );
  }
}

/// Una app del listado: cabecera con icono y nombre (abre la app) y sus
/// tarjetas, o el estado de carga si aún no hay foto.
class _AppEntry extends ConsumerWidget {
  const _AppEntry({super.key, required this.app});
  final LinkedApp app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final overview = ref.watch(overviewProvider(app.id)).valueOrNull;
    final refreshing = ref.watch(overviewRefreshingProvider(app.id));
    final error = ref.watch(overviewRefreshErrorProvider(app.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            button: true,
            header: true,
            label: l.overviewOpenApp(app.name),
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(DeskRadius.md),
              onTap: () => selectAppAndProduct(ref, app.id, null),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: DeskSpace.xxs, horizontal: DeskSpace.xxs),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AppIconView(app: app, size: 32),
                  const SizedBox(width: DeskSpace.sm),
                  Flexible(
                    child: Text(app.name,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: DeskSpace.xxs),
                  Icon(Icons.chevron_right,
                      size: DeskSize.icon,
                      color: theme.colorScheme.onSurfaceVariant),
                  if (refreshing) ...[
                    const SizedBox(width: DeskSpace.xs),
                    const SizedBox.square(
                      dimension: DeskSize.smallIcon,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xxs),
            child: Text(l.overviewRefreshFailed(errorText(l, error)),
                style: TextStyle(color: theme.colorScheme.error)),
          ),
        const SizedBox(height: DeskSpace.sm),
        if (overview == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: DeskSpace.md),
            child: Row(children: [
              const SizedBox.square(
                dimension: DeskSize.smallIcon,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: DeskSpace.sm),
              Text(l.overviewLoading),
            ]),
          )
        else
          OverviewCards(overview: overview),
      ],
    );
  }
}
