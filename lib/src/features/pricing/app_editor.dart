import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../local_repositories.dart';
import '../../providers.dart';
import '../../l10n.dart';
import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';

/// Crea o edita una app del registro local y la enlaza con cada tienda.
Future<void> showAppEditor(
    BuildContext context, WidgetRef ref, LinkedApp? existing) async {
  await showDialog<void>(
      context: context, builder: (_) => _AppEditor(existing: existing));
}

class _AppEditor extends ConsumerStatefulWidget {
  const _AppEditor({this.existing});
  final LinkedApp? existing;
  @override
  ConsumerState<_AppEditor> createState() => _AppEditorState();
}

class _AppEditorState extends ConsumerState<_AppEditor> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _pkg =
      TextEditingController(text: widget.existing?.googlePackage ?? '');
  late final _playGames =
      TextEditingController(text: widget.existing?.playGamesId ?? '');
  late bool _isGame = widget.existing?.isGame ?? false;
  late String? _appleId = widget.existing?.appleAppId;
  late String? _bundle = widget.existing?.bundleId;
  late String? _storeId = widget.existing?.microsoftStoreId;
  bool _confirmDelete = false;
  String? _pkgStatus;

  @override
  void dispose() {
    _name.dispose();
    _pkg.dispose();
    _playGames.dispose();
    super.dispose();
  }

  Future<void> _testPkg() async {
    final play = ref.read(playClientProvider);
    if (play == null) {
      setState(() => _pkgStatus = context.l10n.connectGoogleFirst);
      return;
    }
    setState(() => _pkgStatus = context.l10n.checking);
    try {
      await play.ping(_pkg.text.trim());
      if (mounted) setState(() => _pkgStatus = context.l10n.accessOk);
    } catch (e) {
      if (mounted) {
        setState(() =>
            _pkgStatus = context.l10n.noAccess(errorText(context.l10n, e)));
      }
    }
  }

  Future<void> _save() async {
    final name =
        _name.text.trim().isEmpty ? context.l10n.unnamed : _name.text.trim();
    final pkg = _pkg.text.trim();
    final base = widget.existing ??
        LinkedApp(
            id: 'a${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
            name: name);
    final playGames = _playGames.text.trim();
    // Vaciar el ID también es un cambio: se quita antes de poner el nuevo.
    final app = base.withoutPlayGames().copyWith(
          playGamesId: playGames.isEmpty ? null : playGames,
          isGame: _isGame,
          name: name,
          appleAppId: _appleId,
          bundleId: _bundle,
          googlePackage: pkg.isEmpty ? null : pkg,
          microsoftStoreId: _storeId,
          clearApple: _appleId == null,
          clearGoogle: pkg.isEmpty,
          clearMicrosoft: _storeId == null,
        );
    await ref.read(appCatalogProvider).save(app);
    selectAppAndProduct(ref, app.id, null);
    ref.invalidate(productsProvider);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    if (!_confirmDelete) {
      setState(() => _confirmDelete = true);
      return;
    }
    await ref.read(appCatalogProvider).remove(widget.existing!.id);
    selectAppAndProduct(ref, null, null);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final appleApps = ref.watch(appleAppsProvider);
    final hasApple = ref.watch(ascClientProvider) != null;
    return AlertDialog(
      scrollable: true,
      title: Text(
          widget.existing == null ? context.l10n.newApp : context.l10n.editApp),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DeskField(
              label: context.l10n.name,
              child: TextField(controller: _name, autofocus: true),
            ),
            const SizedBox(height: DeskSpace.md),
            if (!hasApple)
              Text(context.l10n.connectAppleToLink)
            else
              appleApps.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(
                    context.l10n.appleAppsError(errorText(context.l10n, e))),
                data: (list) => DeskField(
                  label: context.l10n.appInAppStoreConnect,
                  child: DeskSelect<String?>(
                    width: double.infinity,
                    value: list.any((a) => a.id == _appleId) ? _appleId : null,
                    options: {
                      null: context.l10n.notLinked,
                      for (final a in list) a.id: '${a.name} · ${a.bundleId}',
                    },
                    onChanged: (id) {
                      setState(() {
                        _appleId = id;
                        AppleApp? sel;
                        for (final a in list) {
                          if (a.id == id) sel = a;
                        }
                        _bundle = sel?.bundleId;
                        if (sel != null && _name.text.trim().isEmpty) {
                          _name.text = sel.name;
                        }
                        if (sel != null && _pkg.text.trim().isEmpty) {
                          _pkg.text = sel.bundleId;
                        }
                      });
                    },
                  ),
                ),
              ),
            const SizedBox(height: DeskSpace.md),
            DeskField(
              label: context.l10n.androidPackage,
              helper: context.l10n.androidPackageHelp,
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _pkg,
                    style: DeskType.technical,
                    decoration:
                        const InputDecoration(hintText: 'com.estudio.juego'),
                  ),
                ),
                const SizedBox(width: DeskSpace.xs),
                OutlinedButton(
                    onPressed: _testPkg, child: Text(context.l10n.test)),
              ]),
            ),
            if (_pkgStatus != null)
              Padding(
                  padding: const EdgeInsets.only(top: DeskSpace.xs),
                  child: Text(_pkgStatus!,
                      style: Theme.of(context).textTheme.bodySmall)),
            const SizedBox(height: DeskSpace.md),
            _microsoftField(context),
            const SizedBox(height: DeskSpace.md),
            Row(children: [
              Expanded(child: Text(context.l10n.gamesIsGame)),
              Semantics(
                label: context.l10n.gamesIsGame,
                child: DeskSwitch(
                  key: const ValueKey('app-is-game'),
                  value: _isGame,
                  onChanged: (v) => setState(() => _isGame = v),
                ),
              ),
            ]),
            if (_isGame || _playGames.text.isNotEmpty) ...[
              const SizedBox(height: DeskSpace.sm),
              DeskField(
                label: context.l10n.gamesPlayId,
                helper: context.l10n.gamesPlayIdHelp,
                child: TextField(
                  key: const ValueKey('app-play-games-id'),
                  controller: _playGames,
                  style: DeskType.technical,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(hintText: '123456789012'),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (widget.existing != null)
          TextButton(
            onPressed: _delete,
            child: Text(
                _confirmDelete
                    ? context.l10n.pressAgainToDelete
                    : context.l10n.delete,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel)),
        FilledButton(onPressed: _save, child: Text(context.l10n.save)),
      ],
    );
  }

  /// La app en Partner Center. Sin cuenta conectada, se conserva la que
  /// hubiera y se explica dónde conectarla.
  Widget _microsoftField(BuildContext context) {
    final l = context.l10n;
    if (ref.watch(msClientProvider) == null) {
      return Text(_storeId == null
          ? l.connectMicrosoftToLink
          : '${l.appInPartnerCenter}: $_storeId');
    }
    return ref.watch(microsoftAppsProvider).when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(l.microsoftAppsError(errorText(l, e))),
          data: (list) => DeskField(
            label: l.appInPartnerCenter,
            child: DeskSelect<String?>(
              key: const ValueKey('microsoft-app'),
              width: double.infinity,
              value: list.any((a) => a.id == _storeId) ? _storeId : null,
              options: {
                null: l.notLinked,
                for (final a in list) a.id: '${a.name} · ${a.id}',
              },
              onChanged: (id) => setState(() {
                _storeId = id;
                final sel = list.where((a) => a.id == id).firstOrNull;
                if (sel != null && _name.text.trim().isEmpty) {
                  _name.text = sel.name;
                }
              }),
            ),
          ),
        );
  }
}
