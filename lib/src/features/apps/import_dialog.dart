import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../local_repositories.dart';
import '../../providers.dart';
import '../pricing/app_editor.dart';
import '../../l10n.dart';
import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';

/// Recupera las apps de las tiendas conectadas y deja elegir cuáles entran.
/// Solo lee de las tiendas.
Future<void> showImportDialog(BuildContext context, WidgetRef ref) async {
  // Cada vez, la lista fresca.
  ref.invalidate(appleAppsProvider);
  ref.invalidate(googleAppsProvider);
  ref.invalidate(microsoftAppsProvider);
  await showDialog<void>(context: context, builder: (_) => const _Import());
}

class _Import extends ConsumerStatefulWidget {
  const _Import();
  @override
  ConsumerState<_Import> createState() => _ImportState();
}

String _key(ImportCandidate c) =>
    '${c.apple?.id ?? ''}|${c.google?.packageName ?? ''}|${c.microsoft?.id ?? ''}';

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
    await ref.read(appCatalogProvider).import(choices, newId);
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
    final microsoft = ref.watch(microsoftAppsProvider);
    final loading = apple.isLoading || google.isLoading || microsoft.isLoading;
    final cs = loading
        ? const <ImportCandidate>[]
        : buildCandidates(apps, apple.valueOrNull ?? const [],
            google.valueOrNull ?? const [], microsoft.valueOrNull ?? const []);
    final toAdd =
        cs.where((c) => !c.alreadyAdded && _selected.contains(_key(c)));
    final error = Theme.of(context).colorScheme.error;
    final l = context.l10n;

    Widget status(String store, bool connected, AsyncValue<List> v,
            {String? hint}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: !connected
              ? Text(l.importStoreNotConnected(store))
              : v.when(
                  loading: () => Row(children: [
                    const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 8),
                    Text(l.importStoreFetching(store)),
                  ]),
                  error: (e, _) => SelectableText(
                      l.importStoreError(store, errorText(l, e)) +
                          (hint == null ? '' : '\n$hint'),
                      style: TextStyle(color: error)),
                  data: (list) => Text(l.importStoreCount(store, list.length)),
                ),
        );

    return AlertDialog(
      title: Text(l.fetchApps),
      content: SizedBox(
        width: 620,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            status('App Store', creds?.apple != null, apple),
            status('Google Play', creds?.google != null, google,
                hint: l.importGoogleHint),
            // Microsoft solo cuando está conectada: es opcional.
            if (creds?.microsoft != null)
              status(Store.microsoft.label, true, microsoft),
            const SizedBox(height: DeskSpace.xs),
            Expanded(
              child: DeskListBox(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : cs.isEmpty
                        ? Center(child: Text(l.importNoApps))
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(
                                vertical: DeskSpace.xxs),
                            itemCount: cs.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1, indent: DeskSpace.md),
                            itemBuilder: (_, i) => _tile(cs[i]),
                          ),
              ),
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
          child: Text(l.addPackageManually),
        ),
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: toAdd.isEmpty ? null : () => _confirm(cs),
          child: Text(l.addCount(toAdd.length)),
        ),
      ],
    );
  }

  Widget _tile(ImportCandidate c) {
    final k = _key(c);
    final ids = [
      if (c.apple != null) 'App Store: ${c.apple!.bundleId}',
      if (c.google != null) 'Google Play: ${c.google!.packageName}',
      if (c.microsoft != null) '${Store.microsoft.label}: ${c.microsoft!.id}',
    ].join(' · ');
    final note = c.alreadyAdded
        ? context.l10n.alreadyInStoreDeskTitle
        : c.existing != null
            ? context.l10n.completesApp(c.existing!.name)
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
          controlAffinity: ListTileControlAffinity.leading,
          secondary: Row(mainAxisSize: MainAxisSize.min, children: [
            if (c.apple != null) const Icon(Icons.apple, size: DeskSize.icon),
            if (c.google != null)
              const Icon(Icons.android, size: DeskSize.icon),
            if (c.microsoft != null)
              const Icon(Icons.window, size: DeskSize.icon),
          ]),
        ),
        if (c.suggested && !c.alreadyAdded)
          Padding(
            padding: const EdgeInsets.only(left: 52, bottom: 8),
            child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(context.l10n.sameAppBothStores),
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                          value: true, label: Text(context.l10n.merge)),
                      ButtonSegment(
                          value: false, label: Text(context.l10n.separate)),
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
