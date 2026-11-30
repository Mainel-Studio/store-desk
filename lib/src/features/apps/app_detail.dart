import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/app_catalog.dart';
import '../../domain/models.dart';
import '../../providers.dart';
import '../pricing/app_editor.dart';
import '../pricing/pricing_page.dart';
import 'apps_page.dart';

/// Opciones disponibles para una app. Hoy solo precios.
enum AppOption { pricing }

extension on AppOption {
  String get label => switch (this) { AppOption.pricing => 'Precios' };
  IconData get icon =>
      switch (this) { AppOption.pricing => Icons.sell_outlined };
}

/// Ficha de una app: sus tiendas, sus acciones y sus opciones.
class AppDetail extends ConsumerStatefulWidget {
  const AppDetail({super.key, required this.app});
  final LinkedApp app;
  @override
  ConsumerState<AppDetail> createState() => _AppDetailState();
}

class _AppDetailState extends ConsumerState<AppDetail> {
  AppOption _option = AppOption.pricing;

  LinkedApp get app => widget.app;

  String _newId() =>
      'a${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  Future<void> _split() async {
    final ok = await _confirm(
        'Separar «${app.name}»',
        'Quedarán dos apps: esta con App Store y una nueva con Google Play. '
            'Los precios base de Google se van con la nueva.',
        'Separar');
    if (!ok) return;
    final newId = _newId();
    // Sobre la versión guardada en este momento, no sobre la que se pintó.
    await ref.read(localDataProvider.notifier).mutate((d) {
      final current = d.apps.where((a) => a.id == app.id).firstOrNull;
      if (current == null) return d;
      return d.copyWith(
          apps: replaceAfterSplit(d.apps, splitApp(current, newId)));
    });
    ref.invalidate(productsProvider);
  }

  Future<void> _remove() async {
    final ok = await _confirm(
        'Quitar «${app.name}»',
        'Desaparece de Store Desk. Las tiendas no cambian y su historial se '
            'conserva. Puedes volver a añadirla al recuperar apps.',
        'Quitar');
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
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final both = app.appleAppId != null &&
        app.googlePackage != null &&
        app.googlePackage!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
          child: Row(children: [
            IconButton(
              tooltip: 'Volver a las apps',
              icon: const Icon(Icons.arrow_back),
              onPressed: () => selectAppAndProduct(ref, null, null),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(app.name,
                      style: Theme.of(context).textTheme.titleLarge,
                      overflow: TextOverflow.ellipsis),
                  Text(storeIds(app).join(' · '),
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            StoreIcons(app: app),
            PopupMenuButton<String>(
              tooltip: 'Acciones de la app',
              onSelected: (v) => switch (v) {
                'edit' => showAppEditor(context, ref, app),
                'merge' => showMergeDialog(context, ref, app),
                'split' => _split(),
                _ => _remove(),
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Editar')),
                if (!both)
                  PopupMenuItem(
                      value: 'merge',
                      child: Text(app.appleAppId != null
                          ? 'Unir con una app de Google Play…'
                          : 'Unir con una app de App Store…')),
                if (both)
                  const PopupMenuItem(value: 'split', child: Text('Separar')),
                const PopupMenuItem(
                    value: 'remove', child: Text('Quitar de Store Desk')),
              ],
            ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 180,
                child: ListView(children: [
                  for (final o in AppOption.values)
                    ListTile(
                      leading: Icon(o.icon),
                      title: Text(o.label),
                      selected: o == _option,
                      onTap: () => setState(() => _option = o),
                    ),
                ]),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: switch (_option) {
                  AppOption.pricing => PricingPage(app: app),
                },
              ),
            ],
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
            title: const Text('Ajustes distintos'),
            content: Text(
                '«${other.name}» tiene sus propios ajustes de cálculo. Se '
                'conservan los de «${app.name}» y se pierden los de «${other.name}». '
                'Los precios base de las dos se conservan.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancelar')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Unir')),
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
        return d.copyWith(
            apps: replaceAfterMerge(
                d.apps, mergeApps(origin, second), second.id));
      });
      ref.invalidate(productsProvider);
      if (context.mounted) Navigator.pop(context);
    }

    return AlertDialog(
      title: Text('Unir «${app.name}»'),
      content: SizedBox(
        width: 460,
        height: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (fetched.isLoading) const LinearProgressIndicator(),
            if (fetched.hasError)
              Text('No se pudo leer la lista de la tienda: ${fetched.error}',
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            Expanded(
              child: options.isEmpty
                  ? const Center(child: Text('No hay apps para unir.'))
                  : ListView(children: [
                      for (final o in options)
                        ListTile(
                          title: Text(o.name),
                          subtitle: Text([
                            ...storeIds(o),
                            if (o.id.isNotEmpty) 'ya en Store Desk'
                          ].join(' · ')),
                          onTap: () => merge(o),
                        ),
                    ]),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
      ],
    );
  }
}
