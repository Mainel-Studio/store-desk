import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/icon_cache.dart';
import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../providers.dart';
import '../../l10n.dart';

/// Iconos de una app en cada tienda.
class AppIcons {
  const AppIcons({this.apple, this.google, this.differ = false});

  final Uint8List? apple, google;

  /// Las dos tiendas tienen icono y no se parecen: el usuario elige.
  final bool differ;

  Uint8List? of(Store store) => store == Store.apple ? apple : google;

  /// El icono a mostrar según la elección guardada.
  Uint8List? pick(Store? choice) => switch (choice) {
        Store.google => google ?? apple,
        _ => apple ?? google,
      };
}

final iconCacheProvider = Provider<IconCache>((ref) => IconCache());

final iconDownloaderProvider = Provider<IconDownloader>((ref) {
  final d = IconDownloader();
  ref.onDispose(d.close);
  return d;
});

/// Iconos de la app [appId]: primero la copia local, si falta se piden a
/// las tiendas conectadas y se guardan. Un fallo deja ese icono vacío.
final appIconsProvider =
    FutureProvider.family<AppIcons, String>((ref, appId) async {
  final ids = ref.watch(localDataProvider.select((s) {
    final a = s.valueOrNull?.apps.where((x) => x.id == appId).firstOrNull;
    final pkg = a?.googlePackage;
    return (
      apple: a?.appleAppId,
      google: pkg == null || pkg.isEmpty ? null : pkg
    );
  }));
  final cache = ref.watch(iconCacheProvider);
  final download = ref.watch(iconDownloaderProvider);
  final asc = ref.watch(ascClientProvider);
  final play = ref.watch(playClientProvider);

  Future<Uint8List?> load(Store store, String? storeId,
      Future<String?> Function(String id)? urlOf) async {
    if (storeId == null) return null;
    final cached = await cache.read(appId, store);
    if (cached != null || urlOf == null) return cached;
    try {
      final url = await urlOf(storeId);
      final bytes = url == null ? null : await download(url);
      if (bytes != null) await cache.write(appId, store, bytes);
      return bytes;
    } catch (_) {
      return null;
    }
  }

  final (apple, google) = await (
    load(Store.apple, ids.apple, asc?.appIconUrl),
    load(Store.google, ids.google, play?.appIconUrl),
  ).wait;
  final differ =
      apple != null && google != null && !await iconsLookAlike(apple, google);
  return AppIcons(apple: apple, google: google, differ: differ);
});

/// Borra la copia local y vuelve a pedir los iconos a las tiendas.
Future<void> refreshAppIcons(WidgetRef ref, String appId) async {
  if (ref.read(demoModeProvider)) return;
  await ref.read(iconCacheProvider).clear(appId);
  ref.invalidate(appIconsProvider(appId));
}

/// Compara dos iconos reducidos a 16 × 16: las tiendas recomprimen la
/// imagen, así que el mismo icono casi nunca tiene los mismos bytes.
Future<bool> iconsLookAlike(Uint8List a, Uint8List b,
    {double tolerance = 0.06}) async {
  if (_sameBytes(a, b)) return true;
  final pa = await _thumbnail(a);
  final pb = await _thumbnail(b);
  if (pa == null || pb == null) return false;
  var diff = 0;
  for (var i = 0; i < pa.length; i++) {
    diff += (pa[i] - pb[i]).abs();
  }
  return diff / (pa.length * 255) <= tolerance;
}

bool _sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

Future<Uint8List?> _thumbnail(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes,
        targetWidth: 16, targetHeight: 16);
    final frame = await codec.getNextFrame();
    final data =
        await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
    frame.image.dispose();
    codec.dispose();
    return data?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

/// Icono de la app (el de la tienda elegida) o su inicial si no hay.
class AppIconView extends ConsumerWidget {
  const AppIconView({super.key, required this.app, this.size = 40});

  final LinkedApp app;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes =
        ref.watch(appIconsProvider(app.id)).valueOrNull?.pick(app.iconStore);
    final fallback = DeskAppMonogram(name: app.name, size: size);
    if (bytes == null) return fallback;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .22),
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => fallback,
        ),
      ),
    );
  }
}

/// Deja elegir el icono cuando cada tienda tiene uno distinto.
Future<void> showIconChoiceDialog(
    BuildContext context, WidgetRef ref, LinkedApp app, AppIcons icons) async {
  final choice = await showDialog<Store>(
    context: context,
    builder: (_) => _IconChoiceDialog(
        app: app, icons: icons, initial: app.iconStore ?? Store.apple),
  );
  if (choice == null) return;
  // Sobre la versión guardada en este momento, no sobre la que se pintó.
  await ref.read(localDataProvider.notifier).mutate((d) => d.copyWith(apps: [
        for (final a in d.apps)
          if (a.id == app.id) a.copyWith(iconStore: choice) else a
      ]));
}

class _IconChoiceDialog extends StatefulWidget {
  const _IconChoiceDialog(
      {required this.app, required this.icons, required this.initial});
  final LinkedApp app;
  final AppIcons icons;
  final Store initial;
  @override
  State<_IconChoiceDialog> createState() => _IconChoiceDialogState();
}

class _IconChoiceDialogState extends State<_IconChoiceDialog> {
  late Store _choice = widget.initial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget option(Store store, String label) {
      final bytes = widget.icons.of(store);
      final selected = _choice == store;
      return Semantics(
        selected: selected,
        button: true,
        label: label,
        child: InkWell(
          onTap: bytes == null ? null : () => setState(() => _choice = store),
          borderRadius: BorderRadius.circular(DeskRadius.lg),
          child: Container(
            width: 160,
            padding: const EdgeInsets.all(DeskSpace.md),
            decoration: BoxDecoration(
              color: selected
                  ? theme.colorScheme.primaryContainer
                  : theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(DeskRadius.lg),
              border: Border.all(
                color:
                    selected ? theme.colorScheme.primary : Colors.transparent,
                width: 2,
              ),
            ),
            child: Column(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: bytes == null
                    ? DeskAppMonogram(name: widget.app.name, size: 96)
                    : Image.memory(bytes,
                        width: 96, height: 96, fit: BoxFit.cover),
              ),
              const SizedBox(height: DeskSpace.sm),
              ExcludeSemantics(child: Text(label)),
            ]),
          ),
        ),
      );
    }

    return AlertDialog(
      title: Text(context.l10n.iconOfApp(widget.app.name)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.iconChoiceBody),
          const SizedBox(height: DeskSpace.md),
          Wrap(spacing: DeskSpace.md, runSpacing: DeskSpace.md, children: [
            option(Store.apple, 'App Store'),
            option(Store.google, 'Google Play'),
          ]),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel)),
        FilledButton(
            onPressed: () => Navigator.pop(context, _choice),
            child: Text(context.l10n.useThisIcon)),
      ],
    );
  }
}
