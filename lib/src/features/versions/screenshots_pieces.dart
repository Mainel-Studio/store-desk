import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../providers.dart';

// Piezas pequeñas de la pantalla Capturas que comparten la vista de un
// idioma y la biblioteca: avisos y miniaturas.

/// Una captura que ya está en la tienda: miniatura (URL pública) y nombre.
class StoreShot {
  const StoreShot(this.url, this.label);
  final String? url;
  final String label;
}

/// Aviso de una línea: normal, de cuidado o de error.
class ShotNotice extends StatelessWidget {
  const ShotNotice(this.text,
      {super.key, this.error = false, this.warning = false});
  final String text;
  final bool error;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = error
        ? scheme.error
        : warning
            ? DeskStatus.of(context).warning
            : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: DeskSpace.sm),
      child: Text(text, style: TextStyle(color: color)),
    );
  }
}

const double _thumbW = 110;
const double _thumbH = 150;

/// Alto de una fila de miniaturas de la tienda.
const double kShotStripHeight = _thumbH + 30;

Widget _placeholder(BuildContext context) => Container(
      width: _thumbW,
      height: _thumbH,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined),
    );

/// Miniatura de una captura que ya está en la tienda (URL pública, sin token).
class ShotStoreThumb extends StatelessWidget {
  const ShotStoreThumb({super.key, required this.shot});
  final StoreShot shot;

  @override
  Widget build(BuildContext context) {
    final u = shot.url;
    return SizedBox(
      width: _thumbW,
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: u == null
              ? _placeholder(context)
              // Las del modo demo son ficheros locales, sin red.
              : u.startsWith('file:')
                  ? Image.file(File.fromUri(Uri.parse(u)),
                      width: _thumbW,
                      height: _thumbH,
                      fit: BoxFit.contain,
                      errorBuilder: (c, _, __) => _placeholder(c))
                  : Image.network(u,
                      width: _thumbW,
                      height: _thumbH,
                      fit: BoxFit.contain,
                      errorBuilder: (c, _, __) => _placeholder(c)),
        ),
        Text(shot.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}

/// Miniatura de una imagen de la biblioteca, con sus medidas, sus
/// problemas, una nota y sus acciones.
class ShotImageTile extends ConsumerWidget {
  const ShotImageTile({
    super.key,
    required this.app,
    required this.image,
    this.actions = const [],
    this.problems = const [],
    this.note,
    this.highlight = false,
  });
  final LinkedApp app;
  final LibraryImage? image;
  final List<Widget> actions;
  final List<String> problems;

  /// Texto bajo las medidas («Ya en el borrador»).
  final String? note;

  /// Marco de color (ya está en el borrador del grupo activo).
  final bool highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final img = image;
    final theme = Theme.of(context);
    return SizedBox(
      width: _thumbW + 40,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
                width: 2,
                color:
                    highlight ? theme.colorScheme.primary : Colors.transparent),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: img == null
                ? _placeholder(context)
                : FutureBuilder<File>(
                    future: ref.read(shotLibraryProvider).file(app.id, img),
                    builder: (c, snap) => snap.data == null
                        ? _placeholder(c)
                        : Image.file(snap.data!,
                            width: _thumbW,
                            height: _thumbH,
                            fit: BoxFit.contain,
                            cacheWidth: 300,
                            errorBuilder: (c, _, __) => _placeholder(c)),
                  ),
          ),
        ),
        Text(img?.fileName ?? '?',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall),
        if (img != null)
          Text('${img.width}×${img.height} · ${_kb(img.fileSize)}',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        if (note != null)
          Text(note!,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.primary)),
        for (final p in problems)
          Text(p,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.error)),
        Row(mainAxisSize: MainAxisSize.min, children: actions),
      ]),
    );
  }
}

String _kb(int bytes) => bytes >= 1024 * 1024
    ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
    : '${(bytes / 1024).ceil()} KB';
