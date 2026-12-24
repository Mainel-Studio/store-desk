import 'package:material_ui/material_ui.dart';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/desk_layout.dart';
import '../../data/local/local_store.dart';
import '../../design_system/store_theme.dart';
import '../../local_repositories.dart';
import '../../providers.dart';
import '../accounts/accounts_page.dart';
import 'view_only_banner.dart';
import 'rate_tables_page.dart';
import '../../l10n.dart';

enum _SettingsTab { accounts, general, tables }

/// Ajustes: preferencias generales, cuentas de las tiendas y tablas de
/// índices y tipos de cambio.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key, this.accountsRequest = 0});

  /// Cada vez que cambia, Ajustes salta a Cuentas (p. ej. al pulsar el estado
  /// de conexión de las tiendas). Si no, abre en General.
  final int accountsRequest;

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  // La primera sección de la columna, como en Ajustes del Sistema.
  _SettingsTab _tab = _SettingsTab.general;
  final _contentKey = GlobalKey();

  @override
  void didUpdateWidget(SettingsPage old) {
    super.didUpdateWidget(old);
    if (widget.accountsRequest != old.accountsRequest) {
      _tab = _SettingsTab.accounts;
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(demoModeProvider);
    final creds = ref.watch(credentialsProvider).value;
    final noKeys = creds != null && creds.apple == null && creds.google == null;
    final l = context.l10n;
    final theme = Theme.of(context);
    // Same order the person reads them in: general first, then accounts.
    final sections = <(_SettingsTab, IconData, IconData, String, bool)>[
      (_SettingsTab.general, Icons.tune_outlined, Icons.tune, l.general, false),
      (
        _SettingsTab.accounts,
        Icons.key_outlined,
        Icons.key,
        l.accounts,
        noKeys
      ),
      (
        _SettingsTab.tables,
        Icons.table_chart_outlined,
        Icons.table_chart,
        l.rateTables,
        false
      ),
    ];
    final title = switch (_tab) {
      _SettingsTab.general => l.general,
      _SettingsTab.accounts => l.accounts,
      _SettingsTab.tables => l.rateTables,
    };
    Widget content() =>
        IndexedStack(key: _contentKey, index: _tab.index, children: [
          if (demo)
            // Las cuentas de la demo se ven conectadas; cambiarlas no
            // toca el llavero.
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.xs),
                child: Text(l.demoAccountsUnavailable,
                    key: const ValueKey('demo-accounts-notice'),
                    style: theme.textTheme.bodySmall),
              ),
              const Expanded(child: AccountsPage()),
            ])
          else
            const AccountsPage(),
          const _GeneralSettings(),
          const RateTablesSettings(),
        ]);
    return LayoutBuilder(
      builder: (context, constraints) {
        final platform = theme.platform;
        final mobile = (platform == TargetPlatform.iOS ||
                platform == TargetPlatform.android) &&
            MediaQuery.sizeOf(context).width < 700;
        if (mobile) {
          return Column(children: [
            // The header carries the menu button, so it goes first.
            DeskPageHeader(title: title),
            SingleChildScrollView(
              key: const ValueKey('mobile-settings-sections'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: DeskSpace.md),
              child: Row(children: [
                for (final section in sections)
                  Padding(
                    padding:
                        const EdgeInsetsDirectional.only(end: DeskSpace.xs),
                    child: ChoiceChip(
                        label: Text(section.$4),
                        selected: _tab == section.$1,
                        onSelected: (_) => setState(() => _tab = section.$1)),
                  ),
              ]),
            ),
            const SizedBox(height: DeskSpace.sm),
            Expanded(child: content()),
          ]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: constraints.maxWidth < 820 ? 176 : DeskSize.sidebar,
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: DeskSpace.xs),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 8, 10),
                    child: Text(l.settings,
                        style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ),
                  for (final (tab, icon, selectedIcon, label, badge)
                      in sections)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 1),
                      child: ListTile(
                        key: ValueKey('settings-section-${tab.name}'),
                        selected: _tab == tab,
                        leading: Badge(
                          isLabelVisible: badge,
                          child: Icon(_tab == tab ? selectedIcon : icon,
                              size: DeskSize.icon),
                        ),
                        title: Text(label),
                        onTap: () => setState(() => _tab = tab),
                      ),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DeskPageHeader(title: title),
                  Expanded(
                    child: content(),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GeneralSettings extends ConsumerStatefulWidget {
  const _GeneralSettings();
  @override
  ConsumerState<_GeneralSettings> createState() => _GeneralSettingsState();
}

class _GeneralSettingsState extends ConsumerState<_GeneralSettings> {
  final _rv = TextEditingController();
  bool _filled = false;
  Timer? _rvSave;
  String Function(AppLocalizations)? _msg;

  SettingsStore? _settings;

  @override
  void dispose() {
    // Lo escrito en la pausa no se pierde al salir de Ajustes.
    if (_rvSave?.isActive ?? false) {
      _rvSave!.cancel();
      _saveRegionsVersion(_rv.text);
    }
    _rv.dispose();
    super.dispose();
  }

  void _saveRegionsVersion(String text) {
    final v = text.trim().isEmpty ? '2022/02' : text.trim();
    _settings?.setGoogleRegionsVersion(v).catchError((Object _) {});
  }

  /// La versión de regiones se guarda sola, tras una pausa corta al escribir.
  void _regionsVersionChanged(String text) {
    _rvSave?.cancel();
    _rvSave = Timer(
        const Duration(milliseconds: 600), () => _saveRegionsVersion(text));
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final demo = ref.watch(demoControlsProvider);
    final demoControl = demo == null
        ? null
        : DeskGroup(children: [
            DeskRow(
              title: strings.demoMode,
              subtitle: strings.demoModeHelp,
              trailing: DeskSwitch(
                key: const ValueKey('demo-mode-switch'),
                value: demo.active,
                onChanged: demo.change,
              ),
            ),
          ]);
    final localState = ref.watch(localDataProvider);
    final local = localState.value;
    if (local == null) {
      return Padding(
        padding: const EdgeInsets.all(DeskSpace.xl),
        child: Column(children: [
          if (demoControl != null) demoControl,
          if (localState.isLoading)
            const Expanded(child: Center(child: CircularProgressIndicator())),
        ]),
      );
    }
    if (!_filled) {
      _rv.text = local.googleRegionsVersion;
      _filled = true;
    }
    final settings = ref.read(settingsStoreProvider);
    _settings = settings;
    // Not lazy: the form is short and every row stays reachable.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DeskGroup(children: [
                    DeskRow(
                      title: strings.appearance,
                      trailing: _Choice<Appearance>(
                        label: strings.appearance,
                        value: local.appearance,
                        options: {
                          Appearance.system: strings.themeSystem,
                          Appearance.light: strings.themeLight,
                          Appearance.dark: strings.themeDark,
                        },
                        saveError: strings.appearanceSaveError,
                        onChanged: settings.setAppearance,
                      ),
                    ),
                    DeskRow(
                      title: strings.language,
                      trailing: _Choice<AppLanguage>(
                        label: strings.language,
                        value: local.language,
                        // Language names stay in their own language, so anyone
                        // can find theirs whatever the current one is.
                        options: {
                          AppLanguage.system: strings.languageSystem,
                          AppLanguage.es: 'Español',
                          AppLanguage.en: 'English',
                        },
                        saveError: strings.languageSaveError,
                        onChanged: settings.setLanguage,
                      ),
                    ),
                  ]),
                  const SizedBox(height: DeskSpace.xl),
                  DeskGroup(children: [
                    DeskRow(
                      title: strings.viewOnly,
                      subtitle: strings.viewOnlyHelp,
                      trailing: DeskSwitch(
                        key: const ValueKey('view-only-switch'),
                        value: local.viewOnly,
                        onChanged: (on) => setViewOnly(context, ref, on),
                      ),
                    ),
                  ]),
                  if (demoControl != null) ...[
                    const SizedBox(height: DeskSpace.xl),
                    demoControl,
                  ],
                  const SizedBox(height: DeskSpace.xl),
                  DeskGroup(children: [
                    DeskRow(
                      title: strings.useStoreFx,
                      subtitle: strings.useStoreFxHelp,
                      trailing: DeskSwitch(
                        value: local.useStoreFx,
                        onChanged: settings.setUseStoreFx,
                      ),
                    ),
                    DeskRow(
                      title: strings.preserveSubscribers,
                      subtitle: strings.preserveSubscribersHelp,
                      trailing: DeskSwitch(
                        value: local.preserveCurrentSubscribers,
                        onChanged: settings.setPreserveCurrentSubscribers,
                      ),
                    ),
                    DeskRow(
                      title: strings.googleRegionsVersion,
                      subtitle: strings.googleRegionsVersionHelp,
                      trailing: SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _rv,
                          onChanged: _regionsVersionChanged,
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                              hintText: strings.googleRegionsVersion),
                        ),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: DeskSpace.xl),
          Wrap(
              spacing: DeskSpace.xs,
              runSpacing: DeskSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: () async {
                    final json =
                        await ref.read(localStoreProvider).exportJson(local);
                    await Clipboard.setData(ClipboardData(text: json));
                    if (mounted) {
                      setState(() => _msg = (l) => l.backupCopied);
                    }
                  },
                  child: Text(strings.copyBackup),
                ),
                if (_msg != null)
                  Padding(
                    padding:
                        const EdgeInsetsDirectional.only(start: DeskSpace.xs),
                    child: Text(_msg!(strings),
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
              ]),
        ],
      ),
    );
  }
}

/// A labelled dropdown for one preference. Shows [saveError] when saving fails.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.value,
    required this.options,
    required this.saveError,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final String saveError;
  final Future<void> Function(T value) onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        child: DeskSelect<T>(
          width: 180,
          value: value,
          options: options,
          onChanged: (picked) async {
            try {
              await onChanged(picked);
            } catch (_) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(saveError)),
              );
            }
          },
        ),
      );
}
