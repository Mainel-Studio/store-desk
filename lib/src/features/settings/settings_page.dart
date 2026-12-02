import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/desk_layout.dart';
import '../../core/countries.dart';
import '../../data/local/local_store.dart';
import '../../design_system/store_theme.dart';
import '../../providers.dart';
import '../accounts/accounts_page.dart';
import '../../l10n.dart';

enum _SettingsTab { accounts, general }

/// Ajustes: las cuentas de las tiendas y las preferencias generales.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  _SettingsTab _tab = _SettingsTab.accounts;

  @override
  Widget build(BuildContext context) {
    final creds = ref.watch(credentialsProvider).valueOrNull;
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
    ];
    final title = switch (_tab) {
      _SettingsTab.general => l.general,
      _SettingsTab.accounts => l.accounts,
    };
    return LayoutBuilder(
      builder: (context, constraints) => Row(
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
                for (final (tab, icon, selectedIcon, label, badge) in sections)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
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
                  child: IndexedStack(index: _tab.index, children: const [
                    AccountsPage(),
                    _GeneralSettings(),
                  ]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GeneralSettings extends ConsumerStatefulWidget {
  const _GeneralSettings();
  @override
  ConsumerState<_GeneralSettings> createState() => _GeneralSettingsState();
}

class _GeneralSettingsState extends ConsumerState<_GeneralSettings> {
  final _plr = TextEditingController();
  final _fx = TextEditingController();
  final _rv = TextEditingController();
  bool _filled = false;
  String Function(AppLocalizations)? _msg;

  @override
  void dispose() {
    _plr.dispose();
    _fx.dispose();
    _rv.dispose();
    super.dispose();
  }

  void _fill(LocalData d) {
    _plr.text = kCountries
        .map((c) => '${c.iso2};${d.plrOverrides[c.iso2] ?? c.plr}')
        .join('\n');
    final fx = {...kFallbackFx, ...d.fxOverrides};
    _fx.text = (fx.keys.toList()..sort())
        .where((k) => k != 'USD')
        .map((k) => '$k;${fx[k]}')
        .join('\n');
    _rv.text = d.googleRegionsVersion;
    _filled = true;
  }

  Map<String, double> _parse(String text) {
    final out = <String, double>{};
    for (final line in text.split('\n')) {
      final parts = line.split(';');
      if (parts.length < 2) continue;
      final v = double.tryParse(parts[1].trim().replaceAll(',', '.'));
      if (v != null && v > 0) out[parts[0].trim().toUpperCase()] = v;
    }
    return out;
  }

  Future<void> _saveData() async {
    final plr = _parse(_plr.text);
    final fx = _parse(_fx.text);
    final plrOverrides = <String, double>{};
    for (final c in kCountries) {
      final v = plr[c.iso2];
      if (v != null && (v - c.plr).abs() > 1e-9) plrOverrides[c.iso2] = v;
    }
    final fxOverrides = <String, double>{};
    fx.forEach((k, v) {
      if (kFallbackFx[k] == null || (kFallbackFx[k]! - v).abs() > 1e-9) {
        fxOverrides[k] = v;
      }
    });
    await ref.read(localDataProvider.notifier).mutate((d) => d.copyWith(
          plrOverrides: plrOverrides,
          fxOverrides: fxOverrides,
          googleRegionsVersion:
              _rv.text.trim().isEmpty ? '2022/02' : _rv.text.trim(),
        ));
    if (!mounted) return;
    setState(() => _msg =
        (l) => l.savedOverrides(plrOverrides.length, fxOverrides.length));
  }

  @override
  Widget build(BuildContext context) {
    final local = ref.watch(localDataProvider).valueOrNull;
    if (local == null) return const Center(child: CircularProgressIndicator());
    if (!_filled) _fill(local);
    final notifier = ref.read(localDataProvider.notifier);
    final strings = context.l10n;
    const mono = DeskType.technical;

    Widget dataEditor(String title, String format, TextEditingController c) =>
        SizedBox(
          width: 320,
          child: DeskGroup(
            header: title,
            footer: format,
            children: [
              TextField(
                controller: c,
                maxLines: 18,
                style: mono,
                decoration: const InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.all(DeskSpace.md),
                ),
              ),
            ],
          ),
        );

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
                        onChanged: (value) => notifier
                            .mutate((d) => d.copyWith(appearance: value)),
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
                        onChanged: (value) =>
                            notifier.mutate((d) => d.copyWith(language: value)),
                      ),
                    ),
                  ]),
                  const SizedBox(height: DeskSpace.xl),
                  DeskGroup(children: [
                    DeskRow(
                      title: strings.useStoreFx,
                      subtitle: strings.useStoreFxHelp,
                      trailing: DeskSwitch(
                        value: local.useStoreFx,
                        onChanged: (v) =>
                            notifier.mutate((d) => d.copyWith(useStoreFx: v)),
                      ),
                    ),
                    DeskRow(
                      title: strings.preserveSubscribers,
                      subtitle: strings.preserveSubscribersHelp,
                      trailing: DeskSwitch(
                        value: local.preserveCurrentSubscribers,
                        onChanged: (v) => notifier.mutate(
                            (d) => d.copyWith(preserveCurrentSubscribers: v)),
                      ),
                    ),
                    DeskRow(
                      title: strings.googleRegionsVersion,
                      subtitle: strings.googleRegionsVersionHelp,
                      trailing: SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _rv,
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
          Wrap(spacing: DeskSpace.xl, runSpacing: DeskSpace.xl, children: [
            dataEditor(strings.plrTitle, strings.plrFormat, _plr),
            dataEditor(strings.fxTitle, strings.fxFormat, _fx),
          ]),
          const SizedBox(height: DeskSpace.lg),
          Wrap(
              spacing: DeskSpace.xs,
              runSpacing: DeskSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: () => setState(() => _fill(const LocalData())),
                  child: Text(strings.restoreDefaults),
                ),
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
                FilledButton(
                    onPressed: _saveData, child: Text(strings.saveData)),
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
