import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../local_repositories.dart';
import '../../providers.dart';
import '../games/games_page.dart';
import '../listing/listing_page.dart';
import '../versions/screenshots_page.dart';
import '../versions/versions_page.dart';
import '../overview/overview_page.dart';
import '../pages/pages_page.dart';
import '../pricing/app_editor.dart';
import '../pricing/pricing_page.dart';
import '../settings/view_only_banner.dart';
import 'app_icon.dart';
import 'apps_page.dart';
import '../../l10n.dart';
import '../../design_system/desk_layout.dart';

/// Opciones disponibles para una app. La barra lateral las lista bajo el
/// selector de app.
enum AppOption { overview, pricing, texts, screenshots, pages, versions, games }

extension AppOptionView on AppOption {
  /// Parte de la ficha de la tienda (textos e imágenes): en el menú van
  /// juntas bajo «Ficha».
  bool get inListing =>
      this == AppOption.texts ||
      this == AppOption.screenshots ||
      this == AppOption.pages;

  String label(AppLocalizations l) => switch (this) {
        AppOption.overview => l.navOverview,
        AppOption.pricing => l.navPricing,
        AppOption.texts => l.navTexts,
        AppOption.screenshots => l.navScreenshots,
        AppOption.pages => l.navPages,
        AppOption.versions => l.navVersions,
        AppOption.games => l.navGames,
      };
  IconData get icon => switch (this) {
        AppOption.overview => Icons.dashboard_outlined,
        AppOption.pricing => Icons.sell_outlined,
        AppOption.texts => Icons.article_outlined,
        AppOption.screenshots => Icons.photo_library_outlined,
        AppOption.pages => Icons.auto_awesome_motion_outlined,
        AppOption.versions => Icons.new_releases_outlined,
        AppOption.games => Icons.emoji_events_outlined,
      };
  IconData get selectedIcon => switch (this) {
        AppOption.overview => Icons.dashboard,
        AppOption.pricing => Icons.sell,
        AppOption.texts => Icons.article,
        AppOption.screenshots => Icons.photo_library,
        AppOption.pages => Icons.auto_awesome_motion,
        AppOption.versions => Icons.new_releases,
        AppOption.games => Icons.emoji_events,
      };
}

/// Ficha de una app: sus tiendas, sus acciones y sus opciones.
class AppDetail extends ConsumerStatefulWidget {
  const AppDetail({super.key, required this.app, required this.option});
  final LinkedApp app;
  final AppOption option;
  @override
  ConsumerState<AppDetail> createState() => _AppDetailState();
}

class _AppDetailState extends ConsumerState<AppDetail> {
  LinkedApp get app => widget.app;

  String _newId() =>
      'a${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  Future<void> _split(Store store) async {
    final rest = [
      for (final s in app.linkedStores)
        if (s != store) s.label
    ].join(', ');
    final ok = await _confirm(context.l10n.splitStoreTitle(store.label),
        context.l10n.splitStoreBody(rest, store.label), context.l10n.split);
    if (!ok) return;
    final newId = _newId();
    await ref.read(appCatalogProvider).split(app.id, newId, store);
    ref.invalidate(productsProvider);
  }

  Future<void> _remove() async {
    final ok = await _confirm(context.l10n.removeAppTitle(app.name),
        context.l10n.removeAppBody, context.l10n.remove);
    if (!ok) return;
    await ref.read(appCatalogProvider).remove(app.id);
    if (mounted) selectAppAndProduct(ref, null, null);
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: SizedBox(width: 420, child: Text(body)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(context.l10n.cancel)),
            FilledButton(
                onPressed: () => Navigator.pop(c, true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final icons = ref.watch(appIconsProvider(app.id)).value;
    final linked = app.linkedStores;
    // On a phone the menu button takes the back button's place (the app
    // list is in the menu) and the header is compact.
    final phone = DeskNavigationMenu.of(context) != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(DeskSpace.xs,
              phone ? DeskSpace.sm : DeskSpace.lg, DeskSpace.md, DeskSpace.sm),
          child: Row(children: [
            if (phone)
              const DeskMenuButton()
            else
              IconButton(
                tooltip: context.l10n.backToApps,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => selectAppAndProduct(ref, null, null),
              ),
            const SizedBox(width: DeskSpace.xxs),
            AppIconView(app: app, size: phone ? DeskSpace.s40 : DeskSpace.s64),
            SizedBox(width: phone ? DeskSpace.sm : DeskSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(app.name,
                        style: phone
                            ? Theme.of(context).textTheme.titleLarge
                            : Theme.of(context).textTheme.headlineMedium,
                        overflow: TextOverflow.ellipsis),
                  ),
                  if (!phone) const SizedBox(height: DeskSpace.xxs),
                  Text(storeIds(app).join(' · '),
                      style: DeskType.technical.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant),
                      overflow: TextOverflow.ellipsis),
                  // Iconos distintos y sin elegir: se ofrece la elección.
                  if (icons != null && icons.differ && app.iconStore == null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () =>
                            showIconChoiceDialog(context, ref, app, icons),
                        icon: const Icon(Icons.image_outlined,
                            size: DeskSize.smallIcon),
                        label: Text(context.l10n.iconsDifferChoose),
                      ),
                    ),
                ],
              ),
            ),
            StoreIcons(app: app),
            PopupMenuButton<String>(
              tooltip: context.l10n.appActions,
              onSelected: (v) => switch (v) {
                _ when v.startsWith('split:') =>
                  _split(Store.values.byName(v.substring(6))),
                'edit' => showAppEditor(context, ref, app),
                'icon' => showIconChoiceDialog(context, ref, app, icons!),
                'refreshIcon' => refreshAppIcons(ref, app.id),
                'merge' => showMergeDialog(context, ref, app),
                _ => _remove(),
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(context.l10n.edit)),
                if (icons != null && icons.differ)
                  PopupMenuItem(
                      value: 'icon', child: Text(context.l10n.chooseIcon)),
                if (!ref.read(demoModeProvider))
                  PopupMenuItem(
                      value: 'refreshIcon',
                      child: Text(context.l10n.refreshIcon)),
                if (missingStores(app).isNotEmpty)
                  PopupMenuItem(
                      value: 'merge', child: Text(context.l10n.mergeWithOther)),
                if (linked.length > 1)
                  for (final s in linked)
                    PopupMenuItem(
                        value: 'split:${s.name}',
                        child: Text(context.l10n.splitStore(s.label))),
                PopupMenuItem(
                    value: 'remove',
                    child: Text(context.l10n.removeFromStoreDesk)),
              ],
            ),
          ]),
        ),
        const Divider(height: 1),
        // El Resumen solo se lee: la franja sobra.
        if (widget.option != AppOption.overview) const ViewOnlyBanner(),
        Expanded(
          // The menu button is already in this header, not in the option's.
          child: DeskNavigationMenu(
            onOpen: null,
            child: switch (widget.option) {
              AppOption.overview => OverviewPage(app: app),
              AppOption.pricing => PricingPage(app: app),
              AppOption.texts => ListingPage(app: app),
              AppOption.screenshots => ScreenshotsPage(app: app),
              AppOption.pages => CustomPagesPage(app: app),
              AppOption.versions => VersionsPage(app: app),
              AppOption.games => GamesPage(app: app),
            },
          ),
        ),
      ],
    );
  }
}

/// Une [app] con otra de cualquier tienda en la que no esté: una ya
/// registrada o una de la cuenta de esa tienda.
Future<void> showMergeDialog(
    BuildContext context, WidgetRef ref, LinkedApp app) async {
  await showDialog<void>(
      context: context, builder: (_) => _MergeDialog(app: app));
}

class _MergeDialog extends ConsumerWidget {
  const _MergeDialog({required this.app});
  final LinkedApp app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apps =
        ref.watch(localDataProvider).value?.apps ?? const <LinkedApp>[];
    // Se busca en todas las tiendas a las que esta app aún no está
    // enlazada, sean las que sean.
    final fetched = [
      for (final s in missingStores(app)) ref.watch(storeAppsProvider(s))
    ];
    final loading = fetched.any((f) => f.isLoading);
    final error = fetched.where((f) => f.hasError).firstOrNull?.error;

    final options = <LinkedApp>[
      for (final a in apps)
        if (canMerge(app, a)) a,
    ];
    bool registered(LinkedApp a) =>
        apps.any((x) => a.linkedStores.any((s) => x.idIn(s) == a.idIn(s)));
    for (final f in fetched) {
      for (final candidate in f.value ?? const <LinkedApp>[]) {
        if (!registered(candidate)) options.add(candidate);
      }
    }
    options
        .sort((x, y) => x.name.toLowerCase().compareTo(y.name.toLowerCase()));

    Future<void> merge(LinkedApp other) async {
      if (mergeLosesSettings(app, other)) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(context.l10n.differentSettings),
            content:
                Text(context.l10n.mergeLosesSettingsBody(other.name, app.name)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(context.l10n.cancel)),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(context.l10n.merge)),
            ],
          ),
        );
        if (ok != true) return;
      }
      await ref.read(appCatalogProvider).merge(app, other);
      ref.invalidate(productsProvider);
      if (context.mounted) Navigator.pop(context);
    }

    return AlertDialog(
      title: Text(context.l10n.mergeAppTitle(app.name)),
      content: SizedBox(
        width: 460,
        height: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (loading) const LinearProgressIndicator(),
            if (error != null)
              Text(context.l10n.storeListError(errorText(context.l10n, error)),
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            Expanded(
              child: DeskListBox(
                child: options.isEmpty
                    ? Center(child: Text(context.l10n.noAppsToMerge))
                    : ListView.separated(
                        itemCount: options.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1, indent: DeskSpace.md),
                        itemBuilder: (_, i) {
                          final o = options[i];
                          return ListTile(
                            shape: const RoundedRectangleBorder(),
                            title: Text(o.name),
                            subtitle: Text([
                              ...storeIds(o),
                              if (o.id.isNotEmpty)
                                context.l10n.alreadyInStoreDesk
                            ].join(' · ')),
                            trailing: const Icon(Icons.chevron_right,
                                size: DeskSize.icon),
                            onTap: () => merge(o),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel)),
      ],
    );
  }
}
