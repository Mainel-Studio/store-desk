import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/app_catalog.dart';
import '../../domain/models.dart';
import '../../providers.dart';
import '../pricing/app_editor.dart';

/// Recupera las apps de las tiendas conectadas y deja elegir cuáles entran.
/// Solo lee de las tiendas.
Future<void> showImportDialog(BuildContext context, WidgetRef ref) async {
  // Cada vez, la lista fresca.
  ref.invalidate(appleAppsProvider);
  ref.invalidate(googleAppsProvider);
  await showDialog<void>(context: context, builder: (_) => const _Import());
}

class _Import extends ConsumerStatefulWidget {
  const _Import();
  @override
  ConsumerState<_Import> createState() => _ImportState();
}

String _key(ImportCandidate c) =>
    '${c.apple?.id ?? ''}|${c.google?.packageName ?? ''}';

class _ImportState extends ConsumerState<_Import> {
  final Set<String> _selected = {};
  final Set<String> _rejectedMerge = {};

  Future<void> _confirm(List<ImportCandidate> cs) async {
    var n = 0;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    String newId() => 'a$stamp${n++}';
    final choices = [
      for (final c in cs)
        ImportChoice(c,
            selected: _selected.contains(_key(c)),
            acceptMerge: !_rejectedMerge.contains(_key(c))),
    ];
    await ref
        .read(localDataProvider.notifier)
        .mutate((d) => d.copyWith(apps: applyImport(d.apps, choices, newId)));
    ref.invalidate(productsProvider);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final creds = ref.watch(credentialsProvider).valueOrNull;
    final apps =
        ref.watch(localDataProvider).valueOrNull?.apps ?? const <LinkedApp>[];
    final apple = ref.watch(appleAppsProvider);
    final google = ref.watch(googleAppsProvider);
    final loading = apple.isLoading || google.isLoading;
    final cs = loading
        ? const <ImportCandidate>[]
        : buildCandidates(apps, apple.valueOrNull ?? const [],
            google.valueOrNull ?? const []);
    final toAdd =
        cs.where((c) => !c.alreadyAdded && _selected.contains(_key(c)));
    final error = Theme.of(context).colorScheme.error;

    Widget status(String store, bool connected, AsyncValue<List> v,
            {String? hint}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: !connected
              ? Text('$store: no conectada.')
              : v.when(
                  loading: () => Row(children: [
                    const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 8),
                    Text('$store: recuperando…'),
                  ]),
                  error: (e, _) => SelectableText(
                      '$store: no se pudo recuperar la lista. $e'
                      '${hint == null ? '' : '\n$hint'}',
                      style: TextStyle(color: error)),
                  data: (l) => Text('$store: ${l.length} apps.'),
                ),
        );

    return AlertDialog(
      title: const Text('Recuperar apps'),
      content: SizedBox(
        width: 620,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            status('App Store', creds?.apple != null, apple),
            status('Google Play', creds?.google != null, google,
                hint: 'Para listar apps, Google pide activar la Google Play '
                    'Developer Reporting API en el proyecto de Google Cloud de '
                    'la cuenta de servicio, y que esa cuenta tenga acceso a las '
                    'apps en Play Console. Mientras, puedes añadir el paquete a '
                    'mano.'),
            const Divider(),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : cs.isEmpty
                      ? const Center(child: Text('No se encontraron apps.'))
                      : ListView(children: [
                          for (final c in cs) _tile(c),
                        ]),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            showAppEditor(context, ref, null);
          },
          child: const Text('Añadir paquete a mano'),
        ),
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(
          onPressed: toAdd.isEmpty ? null : () => _confirm(cs),
          child: Text('Añadir (${toAdd.length})'),
        ),
      ],
    );
  }

  Widget _tile(ImportCandidate c) {
    final k = _key(c);
    final ids = [
      if (c.apple != null) 'App Store: ${c.apple!.bundleId}',
      if (c.google != null) 'Google Play: ${c.google!.packageName}',
    ].join(' · ');
    final note = c.alreadyAdded
        ? 'Ya en Store Desk'
        : c.existing != null
            ? 'Completa «${c.existing!.name}»'
            : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          value: c.alreadyAdded || _selected.contains(k),
          onChanged: c.alreadyAdded
              ? null
              : (v) => setState(
                  () => v == true ? _selected.add(k) : _selected.remove(k)),
          title: Text(c.name),
          subtitle: Text(note == null ? ids : '$ids\n$note'),
          secondary: Row(mainAxisSize: MainAxisSize.min, children: [
            if (c.apple != null) const Icon(Icons.apple),
            if (c.google != null) const Icon(Icons.android),
          ]),
        ),
        if (c.suggested && !c.alreadyAdded)
          Padding(
            padding: const EdgeInsets.only(left: 72, bottom: 8),
            child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Misma app en las dos tiendas'),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Unir')),
                      ButtonSegment(value: false, label: Text('Separadas')),
                    ],
                    selected: {!_rejectedMerge.contains(k)},
                    onSelectionChanged: (s) => setState(() => s.first
                        ? _rejectedMerge.remove(k)
                        : _rejectedMerge.add(k)),
                  ),
                ]),
          ),
      ],
    );
  }
}
