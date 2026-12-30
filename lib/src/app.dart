import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import 'design_system/desk_layout.dart';
import 'design_system/store_theme.dart';
import 'features/apps/app_detail.dart';
import 'features/apps/app_icon.dart';
import 'features/accounts/mcp_server.dart' show McpStatus, mcpServerProvider;
import 'features/accounts/accounts_page.dart' show kConnectionUis;
import 'features/apps/apps_page.dart';
import 'features/about/about_page.dart';
import 'features/help/help_page.dart';
import 'features/history/history_page.dart';
import 'features/local_data/local_data_notice.dart';
import 'features/settings/settings_page.dart';
import 'l10n.dart';
import 'providers.dart';
import 'widget_bridge.dart';

class StoreDeskApp extends ConsumerWidget {
  const StoreDeskApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(localDataProvider.select(
      (state) => state.value?.appearance ?? Appearance.system,
    ));
    final language = ref.watch(localDataProvider.select(
      (state) => state.value?.language ?? AppLanguage.system,
    ));
    return MaterialApp(
      title: 'Store Desk',
      // System language falls back to the first entry (English) when macOS
      // uses a language the app does not ship.
      locale: switch (language) {
        AppLanguage.system => null,
        AppLanguage.es => const Locale('es'),
        AppLanguage.en => const Locale('en'),
      },
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: deskLocalizationsDelegates,
      debugShowCheckedModeBanner: false,
      theme: storeTheme(Brightness.light),
      darkTheme: storeTheme(Brightness.dark),
      themeMode: switch (appearance) {
        Appearance.system => ThemeMode.system,
        Appearance.light => ThemeMode.light,
        Appearance.dark => ThemeMode.dark,
      },
      themeAnimationDuration: WidgetsBinding.instance.platformDispatcher
              .accessibilityFeatures.disableAnimations
          ? Duration.zero
          : DeskMotion.standard,
      home: const _Shell(),
    );
  }
}

class _Shell extends ConsumerStatefulWidget {
  const _Shell();
  @override
  ConsumerState<_Shell> createState() => _ShellState();
}

/// Top-level places in the shell. [workspace] shows the open app's option,
/// or the app list when no app is open.
enum _Page { workspace, history, settings, help, about }

/// Commands from the native macOS menu bar (macos/Runner/AppDelegate.swift).
const menuChannel = MethodChannel('store_desk/menu');

class _ShellState extends ConsumerState<_Shell> {
  _Page _page = _Page.workspace;
  int _accountsRequest = 0;
  // Al elegir una app se abre su Resumen (CA-1).
  AppOption _option = AppOption.overview;
  // Sin app elegida se abre el Resumen de todas las apps.
  HomeOption _home = HomeOption.overview;
  bool _expanded = true;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  static _ShellState? _menuOwner;
  // The bundle's version once the macOS menu has sent it; until then (and
  // on every other platform) the one built in from pubspec.yaml.
  DeskVersion _version = deskAppVersion;

  @override
  void initState() {
    super.initState();
    // Store Desk › Settings… (⌘,) opens Ajustes; About Store Desk, the
    // Acerca de page with the bundle's version.
    _menuOwner = this;
    menuChannel.setMethodCallHandler((call) async {
      if (!mounted) return;
      switch (call.method) {
        case 'openSettings':
          setState(() => _page = _Page.settings);
        case 'openHelp':
          setState(() => _page = _Page.help);
        case 'openAbout':
          final sent = DeskVersion.fromArguments(call.arguments);
          setState(() {
            if (sent.label.isNotEmpty) _version = sent;
            _page = _Page.about;
          });
      }
    });
  }

  /// Vuelve al espacio de la app; si se venía de otro sitio, lo avisa.
  void _enterWorkspace() {
    if (_page != _Page.workspace) {
      ref.read(workspaceVisitProvider.notifier).value++;
    }
    _page = _Page.workspace;
  }

  void _openNavigation() => _scaffoldKey.currentState?.openDrawer();

  @override
  void dispose() {
    if (identical(_menuOwner, this)) {
      _menuOwner = null;
      menuChannel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Los widgets del escritorio siguen al histórico local.
    ref.watch(widgetSyncProvider);
    ref.watch(metricsAutoRefreshProvider);
    // El refresco propio de cada conexión que lo tenga (AdMob).
    for (final ui in kConnectionUis) {
      if (ui.keepAlive case final keep?) ref.watch(keep);
    }
    ref.listen(selectedAppIdProvider, (previous, next) {
      if (next != null && next != previous) {
        setState(() => _option = AppOption.overview);
      }
    });
    // Versiones o lo pendiente del Resumen piden abrir Textos de la app.
    ref.listen(openTextsRequestProvider, (_, __) {
      setState(() {
        _enterWorkspace();
        _option = AppOption.texts;
      });
    });
    // Versiones o lo pendiente del Resumen piden abrir Capturas e imágenes.
    ref.listen(openScreenshotsRequestProvider, (_, __) {
      setState(() {
        _enterWorkspace();
        _option = AppOption.screenshots;
      });
    });
    // Lo pendiente del Resumen pide abrir Versiones de una app.
    ref.listen(openVersionsRequestProvider, (_, __) {
      setState(() {
        _enterWorkspace();
        _option = AppOption.versions;
      });
    });
    // Lo pendiente del Resumen pide abrir Páginas de una app.
    ref.listen(openPagesRequestProvider, (_, __) {
      setState(() {
        _enterWorkspace();
        _option = AppOption.pages;
      });
    });
    // Lo pendiente del Resumen pide abrir Juegos de una app.
    ref.listen(openGamesRequestProvider, (_, __) {
      setState(() {
        _enterWorkspace();
        _option = AppOption.games;
      });
    });
    // El Resumen pide abrir Ajustes › Cuentas cuando falta un acceso.
    ref.listen(openAccountsRequestProvider, (_, __) {
      setState(() {
        _page = _Page.settings;
        _accountsRequest++;
      });
    });
    final creds = ref.watch(credentialsProvider);
    final noKeys = creds.hasValue &&
        creds.value!.apple == null &&
        creds.value!.google == null;
    final app = ref.watch(selectedAppProvider);
    // Under the switcher: the open app's options, or the app list.
    // Juegos solo se ve en juegos, o si es lo que se tiene abierto o a medias.
    final usesGames = app != null && ref.watch(usesGamesProvider(app.id));
    // Secciones de la app abierta con algún borrador sin aplicar. Un
    // registro (no un Set) para que select solo reconstruya si cambia.
    final (
      textsPending,
      shotsPending,
      versionsPending,
      gamesPending,
      pagesPending
    ) = app == null
        ? (false, false, false, false, false)
        : ref.watch(localDataProvider.select((d) {
            final data = d.value;
            final kinds = {
              if (data != null)
                for (final p in pendingDrafts(data, appId: app.id)) p.kind,
            };
            return (
              kinds.contains(PendingDraftKind.texts),
              kinds.contains(PendingDraftKind.screenshots),
              kinds.contains(PendingDraftKind.release),
              kinds.contains(PendingDraftKind.games),
              kinds.contains(PendingDraftKind.pages),
            );
          }));
    final pendingSections = {
      if (textsPending) AppOption.texts,
      if (shotsPending) AppOption.screenshots,
      if (versionsPending) AppOption.versions,
      if (gamesPending) AppOption.games,
      if (pagesPending) AppOption.pages,
    };
    final appOptions = [
      if (app != null)
        for (final o in AppOption.values)
          if (switch (o) {
            AppOption.games =>
              usesGames || gamesPending || _option == AppOption.games,
            // Solo existen en App Store.
            AppOption.pages => app.appleAppId?.isNotEmpty ?? false,
            _ => true,
          })
            o
    ];
    // Sin apps no hay nada que resumir: solo Apps, para crearlas o traerlas.
    final noApps = ref
        .watch(localDataProvider.select((d) => d.value?.apps.isEmpty ?? true));
    final homeOptions = noApps ? const [HomeOption.apps] : HomeOption.values;
    // Ya cargado y sin apps se está en Apps: al traer las primeras, la vista
    // sigue ahí y no salta al Resumen sin pedirlo.
    if (ref.watch(
        localDataProvider.select((d) => d.value?.apps.isEmpty == true))) {
      _home = HomeOption.apps;
    }
    final home = homeOptions.contains(_home) ? _home : homeOptions.first;
    final workspaceCount = app == null ? homeOptions.length : appOptions.length;
    // Ajustes lives in the sidebar foot, outside the rail destinations.
    final selectedIndex = switch (_page) {
      _Page.workspace =>
        app == null ? homeOptions.indexOf(home) : appOptions.indexOf(_option),
      _Page.history => workspaceCount,
      _Page.settings || _Page.help || _Page.about => null,
    };
    final strings = context.l10n;
    final target = Theme.of(context).platform;
    final touchPlatform =
        target == TargetPlatform.iOS || target == TargetPlatform.android;
    final mobile = touchPlatform && MediaQuery.sizeOf(context).width < 700;
    void closeMobileNavigation() {
      if (mobile) _scaffoldKey.currentState?.closeDrawer();
    }

    final navigation = SideNav(
      expanded: mobile || _expanded,
      selectedIndex: selectedIndex,
      onSelected: (i) {
        closeMobileNavigation();
        setState(() {
          if (i < workspaceCount) {
            _enterWorkspace();
            if (app == null) {
              _home = homeOptions[i];
            } else {
              _option = appOptions[i];
            }
          } else {
            _page = _Page.history;
          }
        });
      },
      header: Column(children: [
        if (!mobile)
          _SidebarHeader(
            expanded: _expanded,
            tooltip:
                _expanded ? strings.collapseSidebar : strings.expandSidebar,
            onToggle: () => setState(() => _expanded = !_expanded),
          ),
        _AppSwitcher(
          expanded: mobile || _expanded,
          // Elegir en el selector abre el Resumen, también si es la
          // app que ya estaba abierta (CA-1).
          onPicked: () {
            closeMobileNavigation();
            setState(() {
              _enterWorkspace();
              _option = AppOption.overview;
              _home = HomeOption.overview;
            });
          },
        ),
      ]),
      footer: Column(children: [
        _ConnectionStatus(
          expanded: mobile || _expanded,
          // El estado de las tiendas lleva directo a Cuentas.
          onOpen: () {
            closeMobileNavigation();
            setState(() {
              _page = _Page.settings;
              _accountsRequest++;
            });
          },
        ),
        _NavItem(
          key: const ValueKey('nav-help'),
          expanded: mobile || _expanded,
          selected: _page == _Page.help,
          icon: Icons.help_outline,
          selectedIcon: Icons.help,
          label: strings.help,
          // ⌘? only exists on macOS, in the Help menu.
          tooltip: Platform.isMacOS ? strings.helpShortcut : strings.help,
          onTap: () {
            closeMobileNavigation();
            setState(() => _page = _Page.help);
          },
        ),
        _NavItem(
          key: const ValueKey('nav-about'),
          expanded: mobile || _expanded,
          selected: _page == _Page.about,
          icon: Icons.info_outline,
          selectedIcon: Icons.info,
          label: strings.about,
          tooltip: strings.about,
          onTap: () {
            closeMobileNavigation();
            setState(() => _page = _Page.about);
          },
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.xxs),
          child: _NavItem(
            expanded: mobile || _expanded,
            selected: _page == _Page.settings,
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings,
            label: strings.settings,
            // ⌘, only exists on macOS; Windows and iOS show the plain name.
            tooltip:
                Platform.isMacOS ? strings.settingsShortcut : strings.settings,
            badge: noKeys,
            onTap: () {
              closeMobileNavigation();
              setState(() => _page = _Page.settings);
            },
          ),
        ),
      ]),
      items: [
        if (app == null)
          for (final option in homeOptions)
            SideNavItem(option.icon, option.selectedIcon, option.label(strings))
        else
          for (final option in appOptions)
            SideNavItem(option.icon, option.selectedIcon, option.label(strings),
                pending: pendingSections.contains(option),
                pendingKey: ValueKey('nav-pending-${option.name}'),
                group: option.inListing ? strings.navListing : null),
        SideNavItem(Icons.history, Icons.history, strings.navHistory),
      ],
    );
    return Scaffold(
      key: _scaffoldKey,
      // One colour from edge to edge, safe areas included.
      drawer: mobile
          ? Drawer(
              backgroundColor: DeskSurfaces.of(context).sidebar,
              child: SafeArea(child: navigation))
          : null,
      body: SafeArea(
        top: touchPlatform,
        bottom: touchPlatform,
        child: Row(
          children: [
            if (!mobile) navigation,
            if (!mobile) const VerticalDivider(width: 1),
            Expanded(
              child: Material(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: Column(children: [
                  if (ref.watch(demoBannerProvider))
                    Material(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: DeskSpace.md, vertical: DeskSpace.xxs),
                        child: Center(
                          child: Text(strings.demoMode,
                              style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSecondaryContainer)),
                        ),
                      ),
                    ),
                  const LocalDataNotice(),
                  Expanded(
                    // No top bar on a phone: each page header opens the menu.
                    child: DeskNavigationMenu(
                      onOpen: mobile ? _openNavigation : null,
                      child: IndexedStack(index: _page.index, children: [
                        AppsPage(option: _option, home: home),
                        const HistoryPage(),
                        SettingsPage(accountsRequest: _accountsRequest),
                        const HelpPage(),
                        AboutPage(version: _version),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarHeader extends StatelessWidget {
  const _SidebarHeader(
      {required this.expanded, required this.tooltip, required this.onToggle});

  final bool expanded;
  final String tooltip;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: DeskSpace.xs, vertical: DeskSpace.xxs),
        child: Row(
          mainAxisAlignment: expanded
              ? MainAxisAlignment.spaceBetween
              : MainAxisAlignment.center,
          children: [
            if (expanded)
              Flexible(
                child: Padding(
                  padding:
                      const EdgeInsetsDirectional.only(start: DeskSpace.xs),
                  child: Text('Store Desk',
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
              ),
            IconButton(
              tooltip: tooltip,
              onPressed: onToggle,
              icon:
                  const Icon(Icons.view_sidebar_outlined, size: DeskSize.icon),
            ),
          ],
        ),
      );
}

/// Card at the top of the sidebar that shows the open app and switches it.
class _AppSwitcher extends ConsumerWidget {
  const _AppSwitcher({required this.expanded, required this.onPicked});

  final bool expanded;
  final VoidCallback onPicked;

  static const _allApps = '';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apps =
        ref.watch(localDataProvider).value?.apps ?? const <LinkedApp>[];
    final current = ref.watch(selectedAppProvider);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final strings = context.l10n;
    final name = current?.name ?? strings.allApps;
    final subtitle = current == null
        ? strings.appCount(apps.length)
        : (current.bundleId ??
            current.googlePackage ??
            current.appleAppId ??
            '');
    final tile = current == null
        ? Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: DeskSurfaces.of(context).section,
              borderRadius: BorderRadius.circular(DeskRadius.md),
            ),
            child: Icon(Icons.apps, size: DeskSize.icon, color: muted),
          )
        : AppIconView(app: current, size: 32);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xs, DeskSpace.xxs, DeskSpace.xs, DeskSpace.sm),
      child: PopupMenuButton<String>(
        tooltip: strings.switchApp,
        enabled: apps.isNotEmpty,
        position: PopupMenuPosition.under,
        onSelected: (id) {
          selectAppAndProduct(ref, id == _allApps ? null : id, null);
          onPicked();
        },
        itemBuilder: (_) => [
          PopupMenuItem(value: _allApps, child: Text(strings.allApps)),
          const PopupMenuDivider(),
          for (final a in apps)
            PopupMenuItem(
              value: a.id,
              child: Row(children: [
                AppIconView(app: a, size: 20),
                const SizedBox(width: DeskSpace.xs),
                Flexible(child: Text(a.name, overflow: TextOverflow.ellipsis)),
              ]),
            ),
        ],
        child: expanded
            ? Container(
                padding: const EdgeInsets.all(DeskSpace.xs),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: .6),
                  borderRadius: BorderRadius.circular(DeskRadius.lg),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: Row(children: [
                  tile,
                  const SizedBox(width: DeskSpace.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            overflow: TextOverflow.ellipsis,
                            style: DeskType.semibold(13)),
                        if (subtitle.isNotEmpty)
                          Text(subtitle,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: muted)),
                      ],
                    ),
                  ),
                  Icon(Icons.unfold_more,
                      size: DeskSize.smallIcon, color: muted),
                ]),
              )
            : Padding(
                padding: const EdgeInsets.all(DeskSpace.xxs),
                child: tile,
              ),
      ),
    );
  }
}

enum AccountState { connected, notConnected, failing, serving }

/// The accounts listed at the foot of the sidebar, one per connection of the
/// registry. A store is listed even when it is not connected, unless its
/// [ConnectionUi.listedWhenOff] is false (Microsoft Store). A service (AdMob) only appears once
/// it is connected: green while it works, red when its id is in [failing].
/// The MCP server only appears while it is switched on: green while it
/// serves, red when it could not start (spec mcp-en-ajustes).
List<({String label, AccountState state})> accountStatusRows(Credentials? creds,
        {Set<String> failing = const {}, McpStatus mcp = McpStatus.off}) =>
    [
      for (final ui in kConnectionUis)
        if (creds != null && ui.connected(creds))
          (
            label: ui.connection.name,
            state: ui.connection.kind == ConnectionKind.service &&
                    failing.contains(ui.connection.id)
                ? AccountState.failing
                : AccountState.connected
          )
        else if (ui.connection.kind == ConnectionKind.store && ui.listedWhenOff)
          (label: ui.connection.name, state: AccountState.notConnected),
      if (mcp == McpStatus.listening)
        (label: 'MCP', state: AccountState.serving)
      else if (mcp == McpStatus.failed)
        (label: 'MCP', state: AccountState.failing),
    ];

/// Store connection status at the foot of the sidebar.
class _ConnectionStatus extends ConsumerWidget {
  const _ConnectionStatus({required this.expanded, required this.onOpen});

  final bool expanded;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final creds = ref.watch(credentialsProvider).value;
    final strings = context.l10n;
    final theme = Theme.of(context);
    final ok = DeskStatus.of(context).success;
    final off = theme.colorScheme.onSurfaceVariant;
    final bad = theme.colorScheme.error;
    final rows = accountStatusRows(creds,
        failing: {
          for (final ui in kConnectionUis)
            if (ui.failing != null && ref.watch(ui.failing!)) ui.connection.id,
        },
        mcp: ref.watch(mcpServerProvider).status);
    String word(AccountState s) => switch (s) {
          AccountState.connected => strings.connected,
          AccountState.notConnected => strings.notConnected,
          AccountState.failing => strings.accountFailing,
          AccountState.serving => strings.mcpOn,
        };
    Widget dot(AccountState s) => Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: switch (s) {
              AccountState.connected || AccountState.serving => ok,
              AccountState.failing => bad,
              AccountState.notConnected => null,
            },
            border:
                s == AccountState.notConnected ? Border.all(color: off) : null,
          ),
        );
    final status = expanded
        ? Container(
            padding: const EdgeInsets.symmetric(
                horizontal: DeskSpace.sm, vertical: DeskSpace.xs),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(DeskRadius.lg),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Column(children: [
              for (final (:label, state: on) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: DeskSpace.xxs),
                  child: Row(children: [
                    dot(on),
                    const SizedBox(width: DeskSpace.xs),
                    Expanded(
                        child: Text(label,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12))),
                    Text(word(on),
                        style: TextStyle(
                            fontSize: 11,
                            color: on == AccountState.failing ? bad : off)),
                  ]),
                ),
            ]),
          )
        : Column(children: [
            for (final (:label, state: on) in rows)
              Tooltip(
                message: '$label: ${word(on)}',
                child: Padding(
                  padding: const EdgeInsets.all(DeskSpace.xxs),
                  child: dot(on),
                ),
              ),
          ]);
    return Padding(
      padding: const EdgeInsets.all(DeskSpace.xs),
      child: Tooltip(
        message: strings.openStoreAccounts,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(DeskRadius.lg),
          child: status,
        ),
      ),
    );
  }
}

/// One destination of the sidebar list.
class SideNavItem {
  const SideNavItem(this.icon, this.selectedIcon, this.label,
      {this.pending = false, this.pendingKey, this.group});
  final IconData icon, selectedIcon;
  final String label;

  /// Grupo al que pertenece («Ficha»): su nombre se pone encima del primero
  /// del grupo y una línea lo cierra. Null: va suelta.
  final String? group;

  /// La sección tiene un borrador sin aplicar: lleva un punto azul.
  final bool pending;
  final Key? pendingKey;
}

/// The source-list sidebar: [header], the [items] and a [footer] pinned to
/// the bottom. Every row, Ajustes included, is the same [_NavItem], so the
/// list and the foot share one look.
class SideNav extends StatelessWidget {
  const SideNav({
    super.key,
    required this.expanded,
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
    required this.header,
    required this.footer,
  });

  final bool expanded;
  final int? selectedIndex;
  final ValueChanged<int> onSelected;
  final List<SideNavItem> items;
  final Widget header, footer;

  @override
  Widget build(BuildContext context) => Material(
        color: DeskSurfaces.of(context).sidebar,
        child: SizedBox(
          width: expanded ? DeskSize.sidebar : DeskSize.collapsedSidebar,
          child: Column(children: [
            header,
            Expanded(
              child: SingleChildScrollView(
                child: Column(children: [
                  for (final (i, item) in items.indexed) ...[
                    if (item.group != (i == 0 ? null : items[i - 1].group))
                      _NavGroupMark(
                          key: ValueKey('nav-group-${item.group ?? 'end'}-$i'),
                          label: item.group,
                          expanded: expanded),
                    Padding(
                      padding: const EdgeInsets.only(bottom: DeskSpace.xxs),
                      child: _NavItem(
                        expanded: expanded,
                        selected: i == selectedIndex,
                        icon: item.icon,
                        selectedIcon: item.selectedIcon,
                        label: item.label,
                        pending: item.pending,
                        pendingKey: item.pendingKey,
                        onTap: () => onSelected(i),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
            footer,
          ]),
        ),
      );
}

/// Where a group of sidebar rows starts (its name) or ends (a thin line).
/// Collapsed, there is no room for the name: both are a line.
class _NavGroupMark extends StatelessWidget {
  const _NavGroupMark({super.key, required this.label, required this.expanded});
  final String? label;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = label;
    if (name == null || !expanded) {
      return const Padding(
        padding: EdgeInsets.symmetric(
            horizontal: DeskSpace.md, vertical: DeskSpace.xs),
        child: Divider(height: 1),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.lg, DeskSpace.sm, DeskSpace.md, DeskSpace.xxs),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          header: true,
          child: Text(name,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ),
      ),
    );
  }
}

/// A sidebar row: icon and label, a selection pill when selected, and only
/// the icon (with its label as tooltip) when the sidebar is collapsed. Only
/// rows given [badge] carry the attention dot.
class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.expanded,
    required this.selected,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.onTap,
    this.tooltip,
    this.badge,
    this.pending = false,
    this.pendingKey,
  });

  final bool expanded, selected;

  /// Punto azul de «con borrador sin aplicar» (rediseño, fase 6).
  final bool pending;
  final Key? pendingKey;
  final IconData icon, selectedIcon;
  final String label;
  final String? tooltip;
  final bool? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final glyph = Icon(selected ? selectedIcon : icon,
        size: DeskSize.icon,
        color: selected ? primary : theme.colorScheme.onSurfaceVariant);
    final badged =
        badge == null ? glyph : Badge(isLabelVisible: badge!, child: glyph);
    final pendingDot = Semantics(
      key: pendingKey,
      label: context.l10n.pendingNavMark,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(shape: BoxShape.circle, color: primary),
      ),
    );
    // Plegada, el punto va sobre el icono; abierta, al final de la fila.
    final mark = pending && !expanded
        ? Stack(clipBehavior: Clip.none, children: [
            badged,
            PositionedDirectional(top: -2, end: -2, child: pendingDot),
          ])
        : badged;
    final radius = BorderRadius.circular(DeskRadius.md);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DeskSpace.xs),
      child: Semantics(
        selected: selected,
        button: true,
        child: Tooltip(
          // Expanded, the label is already on screen: only a hint (Ajustes'
          // shortcut) earns a tooltip, so readers do not hear it twice.
          message: tooltip ?? (expanded ? '' : label),
          child: Material(
            color: selected
                ? DeskSurfaces.of(context).selection
                : Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: DeskSpace.sm, vertical: DeskSpace.xs),
                child: expanded
                    ? Row(children: [
                        mark,
                        const SizedBox(width: DeskSpace.sm),
                        Expanded(
                          child: Text(label,
                              overflow: TextOverflow.ellipsis,
                              style: selected
                                  ? DeskType.semibold(14)
                                      .copyWith(color: primary)
                                  : TextStyle(
                                      fontSize: 14,
                                      color: theme.colorScheme.onSurface)),
                        ),
                        if (pending) ...[
                          const SizedBox(width: DeskSpace.xs),
                          pendingDot,
                        ],
                      ])
                    : Center(child: mark),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
