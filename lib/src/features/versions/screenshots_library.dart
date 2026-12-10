import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import 'screenshots_pieces.dart';

// Biblioteca de imágenes de la vista de un idioma (rediseño, fase 2):
// siempre a la vista, con «Solo las que sirven» para el grupo activo y
// «añadir» a ese grupo.

/// Problemas de medida (lo que decide si una imagen sirve para un grupo);
/// formato, peso o transparencia se ven después en el borrador.
bool isShotSizeIssue(String code) =>
    code.startsWith('appleSize') ||
    code.startsWith('exactSize') ||
    code == 'googleSize' ||
    code == 'googleRatio';

/// El grupo al que se añaden las imágenes de la biblioteca.
class ShotLibraryTarget {
  const ShotLibraryTarget({
    required this.label,
    required this.inDraft,
    required this.issues,
    required this.onAdd,
  });

  /// Nombre del grupo: «iPhone 6,9"», «Tablet de 7"».
  final String label;

  /// Imágenes que ya están en su borrador.
  final Set<String> inDraft;

  /// Problemas de una imagen en ese grupo.
  final List<String> Function(LibraryImage) issues;
  final ValueChanged<String> onAdd;

  bool fits(LibraryImage img) => !issues(img).any(isShotSizeIssue);
}

class ShotsLibraryPane extends StatefulWidget {
  const ShotsLibraryPane({
    super.key,
    required this.app,
    required this.shots,
    required this.target,
    required this.onAddImages,
    required this.onRemove,
  });

  final LinkedApp app;
  final AppScreenshots shots;

  /// null si no hay grupo activo (se ve todo y no se puede añadir).
  final ShotLibraryTarget? target;
  final VoidCallback onAddImages;
  final ValueChanged<LibraryImage> onRemove;

  @override
  State<ShotsLibraryPane> createState() => _ShotsLibraryPaneState();
}

class _ShotsLibraryPaneState extends State<ShotsLibraryPane> {
  /// «Solo las que sirven para…».
  var _onlyFitting = true;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final target = widget.target;
    final library = widget.shots.library;
    final filter = target != null && _onlyFitting;
    final shown = [
      for (final img in library)
        if (!filter || target.fits(img)) img
    ];

    return Column(
      key: const ValueKey('shots-library'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: DeskSpace.sm,
          runSpacing: DeskSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(l.shotsLibrary, style: theme.textTheme.titleSmall),
            OutlinedButton.icon(
              key: const ValueKey('shots-add-images'),
              onPressed: widget.onAddImages,
              icon: const Icon(Icons.add_photo_alternate_outlined,
                  size: DeskSize.smallIcon),
              label: Text(l.shotsAddImages),
            ),
          ],
        ),
        const SizedBox(height: DeskSpace.xs),
        Text(
          target == null ? l.shotsNoActiveGroup : l.shotsAddsTo(target.label),
          style: theme.textTheme.bodySmall?.copyWith(
              color: target == null
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.primary,
              fontWeight: FontWeight.w600),
        ),
        if (target != null && library.isNotEmpty)
          MergeSemantics(
            child: InkWell(
              key: const ValueKey('shots-lib-fits'),
              borderRadius: BorderRadius.circular(DeskRadius.sm),
              onTap: () => setState(() => _onlyFitting = !_onlyFitting),
              child: Row(children: [
                Checkbox(
                  value: _onlyFitting,
                  onChanged: (v) => setState(() => _onlyFitting = v ?? false),
                ),
                Expanded(child: Text(l.shotsLibraryFits(target.label))),
              ]),
            ),
          ),
        if (filter)
          Text(l.shotsLibraryShown(shown.length, library.length),
              style: theme.textTheme.bodySmall),
        const SizedBox(height: DeskSpace.sm),
        if (library.isEmpty)
          Text(l.shotsLibraryEmpty)
        else if (shown.isEmpty)
          Text(l.shotsLibraryNoFit)
        else
          Wrap(spacing: DeskSpace.sm, runSpacing: DeskSpace.sm, children: [
            for (final img in shown) _tile(context, img, target),
          ]),
      ],
    );
  }

  Widget _tile(BuildContext context, LibraryImage img, ShotLibraryTarget? t) {
    final l = context.l10n;
    final inDraft = t?.inDraft.contains(img.id) ?? false;
    return ShotImageTile(
      key: ValueKey('shots-lib-${img.id}'),
      app: widget.app,
      image: img,
      highlight: inDraft,
      note: inDraft ? l.shotsInDraftAlready : null,
      actions: [
        IconButton(
          key: ValueKey('shots-lib-add-${img.id}'),
          tooltip: t == null ? l.shotsNoActiveGroup : l.shotsAddTo(t.label),
          onPressed: t == null || inDraft ? null : () => t.onAdd(img.id),
          icon: const Icon(Icons.add, size: DeskSize.smallIcon),
        ),
        IconButton(
          key: ValueKey('shots-lib-remove-${img.id}'),
          tooltip: l.shotsRemove,
          onPressed: () => widget.onRemove(img),
          icon: const Icon(Icons.delete_outline, size: DeskSize.smallIcon),
        ),
      ],
    );
  }
}
