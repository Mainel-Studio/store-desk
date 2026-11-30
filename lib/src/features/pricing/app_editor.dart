import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models.dart';
import '../../providers.dart';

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
  late String? _appleId = widget.existing?.appleAppId;
  late String? _bundle = widget.existing?.bundleId;
  bool _confirmDelete = false;
  String? _pkgStatus;

  @override
  void dispose() {
    _name.dispose();
    _pkg.dispose();
    super.dispose();
  }

  Future<void> _testPkg() async {
    final play = ref.read(playClientProvider);
    if (play == null) {
      setState(() => _pkgStatus = 'Primero conecta Google Play en Cuentas.');
      return;
    }
    setState(() => _pkgStatus = 'Comprobando…');
    try {
      await play.ping(_pkg.text.trim());
      if (mounted) setState(() => _pkgStatus = 'Acceso correcto.');
    } catch (e) {
      if (mounted) setState(() => _pkgStatus = 'Sin acceso: $e');
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim().isEmpty ? 'Sin nombre' : _name.text.trim();
    final pkg = _pkg.text.trim();
    final base = widget.existing ??
        LinkedApp(
            id: 'a${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
            name: name);
    final app = base.copyWith(
      name: name,
      appleAppId: _appleId,
      bundleId: _bundle,
      googlePackage: pkg.isEmpty ? null : pkg,
      clearApple: _appleId == null,
      clearGoogle: pkg.isEmpty,
    );
    await ref.read(localDataProvider.notifier).upsertApp(app);
    selectAppAndProduct(ref, app.id, null);
    ref.invalidate(productsProvider);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    if (!_confirmDelete) {
      setState(() => _confirmDelete = true);
      return;
    }
    await ref.read(localDataProvider.notifier).deleteApp(widget.existing!.id);
    selectAppAndProduct(ref, null, null);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final appleApps = ref.watch(appleAppsProvider);
    final hasApple = ref.watch(ascClientProvider) != null;
    return AlertDialog(
      title: Text(widget.existing == null ? 'Nueva app' : 'Editar app'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nombre')),
            const SizedBox(height: 16),
            if (!hasApple)
              const Text(
                  'Conecta App Store Connect en Cuentas para enlazar la app de iOS.')
            else
              appleApps.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) =>
                    Text('No se pudieron leer las apps de Apple: $e'),
                data: (list) => DropdownButtonFormField<String?>(
                  initialValue:
                      list.any((a) => a.id == _appleId) ? _appleId : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'App en App Store Connect'),
                  items: [
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('Sin enlazar')),
                    for (final a in list)
                      DropdownMenuItem<String?>(
                          value: a.id,
                          child: Text('${a.name} · ${a.bundleId}',
                              overflow: TextOverflow.ellipsis)),
                  ],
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
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _pkg,
                  decoration: const InputDecoration(
                    labelText: 'Package de Android',
                    hintText: 'com.estudio.juego',
                    helperText:
                        'Si «Recuperar apps» no puede listar las de Google, escríbelo aquí.',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: _testPkg, child: const Text('Probar')),
            ]),
            if (_pkgStatus != null)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_pkgStatus!)),
          ],
        ),
      ),
      actions: [
        if (widget.existing != null)
          TextButton(
            onPressed: _delete,
            child: Text(
                _confirmDelete ? 'Pulsa otra vez para borrar' : 'Borrar',
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
