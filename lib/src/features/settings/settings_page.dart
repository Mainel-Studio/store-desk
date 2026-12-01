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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              DeskSpace.xl, DeskSpace.xl, DeskSpace.xl, DeskSpace.xs),
          child: Wrap(
            spacing: DeskSpace.md,
            runSpacing: DeskSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DeskPageTitle(context.l10n.settings),
              SegmentedButton<_SettingsTab>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: _SettingsTab.accounts,
                    icon: Badge(
                      isLabelVisible: noKeys,
                      child: const Icon(Icons.key_outlined,
                          size: DeskSize.smallIcon),
                    ),
                    label: Text(context.l10n.accounts),
                  ),
                  ButtonSegment(
                    value: _SettingsTab.general,
                    icon: const Icon(Icons.tune_outlined,
                        size: DeskSize.smallIcon),
                    label: Text(context.l10n.general),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (v) => setState(() => _tab = v.single),
              ),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(index: _tab.index, children: const [
            AccountsPage(),
            _GeneralSettings(),
          ]),
        ),
      ],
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

    return ListView(
      padding: const EdgeInsets.all(DeskSpace.xl),
      children: [
        Wrap(spacing: DeskSpace.md, runSpacing: DeskSpace.md, children: [
          _Choice<Appearance>(
            label: strings.appearance,
            value: local.appearance,
            options: {
              Appearance.system: strings.themeSystem,
              Appearance.light: strings.themeLight,
              Appearance.dark: strings.themeDark,
            },
            saveError: strings.appearanceSaveError,
            onChanged: (value) =>
                notifier.mutate((d) => d.copyWith(appearance: value)),
          ),
          _Choice<AppLanguage>(
            label: strings.language,
            value: local.language,
            // Language names stay in their own language, so anyone can
            // find theirs whatever the current one is.
            options: {
              AppLanguage.system: strings.languageSystem,
              AppLanguage.es: 'Español',
              AppLanguage.en: 'English',
            },
            saveError: strings.languageSaveError,
            onChanged: (value) =>
                notifier.mutate((d) => d.copyWith(language: value)),
          ),
        ]),
        const SizedBox(height: DeskSpace.md),
        SwitchListTile(
          title: Text(strings.useStoreFx),
          subtitle: Text(strings.useStoreFxHelp),
          value: local.useStoreFx,
          onChanged: (v) => notifier.mutate((d) => d.copyWith(useStoreFx: v)),
        ),
        SwitchListTile(
          title: Text(strings.preserveSubscribers),
          subtitle: Text(strings.preserveSubscribersHelp),
          value: local.preserveCurrentSubscribers,
          onChanged: (v) =>
              notifier.mutate((d) => d.copyWith(preserveCurrentSubscribers: v)),
        ),
        const SizedBox(height: DeskSpace.md),
        SizedBox(
          width: 320,
          child: TextField(
            controller: _rv,
            decoration: InputDecoration(
              labelText: strings.googleRegionsVersion,
              helperText: strings.googleRegionsVersionHelp,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Wrap(spacing: 24, runSpacing: 24, children: [
          SizedBox(
            width: 320,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(strings.plrTitle,
                  style: Theme.of(context).textTheme.titleMedium),
              Text(strings.plrFormat),
              const SizedBox(height: 8),
              TextField(
                  controller: _plr,
                  maxLines: 18,
                  style: mono,
                  decoration:
                      const InputDecoration(border: OutlineInputBorder())),
            ]),
          ),
          SizedBox(
            width: 320,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(strings.fxTitle,
                  style: Theme.of(context).textTheme.titleMedium),
              Text(strings.fxFormat),
              const SizedBox(height: 8),
              TextField(
                  controller: _fx,
                  maxLines: 18,
                  style: mono,
                  decoration:
                      const InputDecoration(border: OutlineInputBorder())),
            ]),
          ),
        ]),
        const SizedBox(height: DeskSpace.md),
        Wrap(spacing: 12, children: [
          FilledButton(onPressed: _saveData, child: Text(strings.saveData)),
          OutlinedButton(
            onPressed: () => setState(() => _fill(const LocalData())),
            child: Text(strings.restoreDefaults),
          ),
          OutlinedButton(
            onPressed: () async {
              final json = await ref.read(localStoreProvider).exportJson(local);
              await Clipboard.setData(ClipboardData(text: json));
              if (mounted) {
                setState(() => _msg = (l) => l.backupCopied);
              }
            },
            child: Text(strings.copyBackup),
          ),
        ]),
        if (_msg != null)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_msg!(strings))),
      ],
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
  Widget build(BuildContext context) => SizedBox(
        width: 260,
        child: Semantics(
          label: label,
          child: InputDecorator(
            decoration: InputDecoration(labelText: label),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                isExpanded: true,
                value: value,
                items: [
                  for (final MapEntry(:key, value: text) in options.entries)
                    DropdownMenuItem(value: key, child: Text(text)),
                ],
                onChanged: (picked) async {
                  if (picked == null) return;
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
            ),
          ),
        ),
      );
}
