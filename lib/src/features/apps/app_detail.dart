import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../providers.dart';
import '../listing/listing_page.dart';
import '../versions/screenshots_page.dart';
import '../versions/versions_page.dart';
import '../overview/overview_page.dart';
import '../pricing/app_editor.dart';
import '../pricing/pricing_page.dart';
import 'app_icon.dart';
import 'apps_page.dart';
import '../../l10n.dart';
import '../../design_system/desk_layout.dart';

/// Opciones disponibles para una app. La barra lateral las lista bajo el
/// selector de app.
enum AppOption { overview, pricing, texts, screenshots, versions }

extension AppOptionView on AppOption {
  /// Parte de la ficha de la tienda (textos e imágenes): en el menú van
  /// juntas bajo «Ficha».
  bool get inListing =>
      this == AppOption.texts || this == AppOption.screenshots;

  String label(AppLocalizations l) => switch (this) {
        AppOption.overview => l.navOverview,
        AppOption.pricing => l.navPricing,
        AppOption.texts => l.navTexts,
        AppOption.screenshots => l.navScreenshots,
        AppOption.versions => l.navVersions,
      };
  IconData get icon => switch (this) {
        AppOption.overview => Icons.dashboard_outlined,
        AppOption.pricing => Icons.sell_outlined,
        AppOption.texts => Icons.article_outlined,
        AppOption.screenshots => Icons.photo_library_outlined,
        AppOption.versions => Icons.new_releases_outlined,
      };
  IconData get selectedIcon => switch (this) {
        AppOption.overview => Icons.dashboard,
        AppOption.pricing => Icons.sell,
        AppOption.texts => Icons.article,
        AppOption.screenshots => Icons.photo_library,
        AppOption.versions => Icons.new_releases,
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

  Future<void> _split() async {
    final ok = await _confirm(context.l10n.splitAppTitle(app.name),
        context.l10n.splitAppBody, context.l10n.split);
    if (!ok) return;
    final newId = _newId();
    // Sobre la versión guardada en este momento, no sobre la que se pintó.
    await ref.read(localDataProvider.notifier).mutate((d) {
      final current = d.apps.where((a) => a.id == app.id).firstOrNull;
      if (current == null) return d;
      return d
          .copyWith(apps: replaceAfterSplit(d.apps, splitApp(current, newId)))
          // Borrador y caché de Google viajan con su tienda.
          .splitListingData(current.id, newId);
    });
    ref.invalidate(productsProvider);
  }

  Future<void> _remove() async {
    final ok = await _confirm(context.l10n.removeAppTitle(app.name),
        context.l10n.removeAppBody, context.l10n.remove);
    if (!ok) return;
    await ref.read(localDataProvider.notifier).deleteApp(app.id);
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
    final icons = ref.watch(appIconsProvider(app.id)).valueOrNull;
    final both = app.appleAppId != null &&
        app.googlePackage != null &&
        app.googlePackage!.isNotEmpty;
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
                'edit' => showAppEditor(context, ref, app),
                'icon' => showIconChoiceDialog(context, ref, app, icons!),
                'refreshIcon' => refreshAppIcons(ref, app.id),
                'merge' => showMergeDialog(context, ref, app),
                'split' => _split(),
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
                if (!both)
                  PopupMenuItem(
                      value: 'merge',
                      child: Text(app.appleAppId != null
                          ? context.l10n.mergeWithGoogle
                          : context.l10n.mergeWithApple)),
                if (both)
                  PopupMenuItem(
                      value: 'split', child: Text(context.l10n.split)),
                PopupMenuItem(
                    value: 'remove',
                    child: Text(context.l10n.removeFromStoreDesk)),
              ],
            ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          // The menu button is already in this header, not in the option's.
          child: DeskNavigationMenu(
            onOpen: null,
            child: switch (widget.option) {
              AppOption.overview => OverviewPage(app: app),
              AppOption.pricing => PricingPage(app: app),
              AppOption.texts => ListingPage(app: app),
              AppOption.screenshots => ScreenshotsPage(app: app),
              AppOption.versions => VersionsPage(app: app),
            },
          ),
        ),
      ],
    );
  }
}

/// Une [app] con otra de la otra tienda: una ya registrada o una recuperada.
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
        ref.watch(localDataProvider).valueOrNull?.apps ?? const <LinkedApp>[];
    final wantGoogle = app.appleAppId != null;
    final fetched = wantGoogle
        ? ref.watch(googleAppsProvider)
        : ref.watch(appleAppsProvider);

    final options = <LinkedApp>[
      for (final a in apps)
        if (canMerge(app, a)) a,
    ];
    bool registered(LinkedApp a) => apps.any((x) =>
        (a.appleAppId != null && x.appleAppId == a.appleAppId) ||
        (a.googlePackage != null && x.googlePackage == a.googlePackage));
    for (final f in fetched.valueOrNull ?? const []) {
      final candidate = f is GoogleApp
          ? LinkedApp(
              id: '',
              name: f.displayName.isEmpty ? f.packageName : f.displayName,
              googlePackage: f.packageName)
          : LinkedApp(
              id: '',
              name: (f as AppleApp).name,
              appleAppId: f.id,
              bundleId: f.bundleId);
      if (!registered(candidate)) options.add(candidate);
    }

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
      // Sobre las versiones guardadas en este momento, no las que se pintaron.
      await ref.read(localDataProvider.notifier).mutate((d) {
        LinkedApp? now(LinkedApp a) =>
            a.id.isEmpty ? a : d.apps.where((x) => x.id == a.id).firstOrNull;
        final origin = now(app);
        final second = now(other);
        if (origin == null || second == null || !canMerge(origin, second)) {
          return d;
        }
        return d
            .copyWith(
                apps: replaceAfterMerge(
                    d.apps, mergeApps(origin, second), second.id))
            .mergeListingData(origin.id, second.id);
      });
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
            if (fetched.isLoading) const LinearProgressIndicator(),
            if (fetched.hasError)
              Text(
                  context.l10n
                      .storeListError(errorText(context.l10n, fetched.error!)),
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
