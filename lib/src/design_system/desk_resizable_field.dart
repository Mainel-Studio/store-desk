import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import 'store_theme.dart';

/// Por encima de este máximo de caracteres un campo cuenta como texto largo
/// (las URL, de 255, no lo son).
const kLongFieldLimit = 255;

/// Un campo de texto largo con un tirador abajo para darle la altura que se
/// quiera. Mientras no se arrastra, el campo crece solo con el texto
/// (`height` null en [builder]); al arrastrar, toma la altura elegida y el
/// campo debe ocuparla entera (`expands`). Doble clic en el tirador vuelve a
/// la altura automática.
class DeskResizableField extends StatefulWidget {
  const DeskResizableField({
    super.key,
    required this.builder,
    this.minHeight = 56,
    this.maxHeight = 900,
  });

  /// Construye el campo. Con `height` null va a su aire; con una altura,
  /// tiene que llenarla.
  final Widget Function(BuildContext context, double? height) builder;
  final double minHeight;
  final double maxHeight;

  @override
  State<DeskResizableField> createState() => _DeskResizableFieldState();
}

class _DeskResizableFieldState extends State<DeskResizableField> {
  final _field = GlobalKey();
  double? _height;

  void _start(DragStartDetails _) {
    if (_height != null) return;
    // Se parte de la altura que el campo tiene ahora.
    final box = _field.currentContext?.findRenderObject() as RenderBox?;
    setState(() => _height = box?.size.height ?? widget.minHeight);
  }

  void _drag(DragUpdateDetails d) => _resize(d.delta.dy);

  void _resize(double delta) =>
      setState(() => _height = ((_height ?? widget.minHeight) + delta)
          .clamp(widget.minHeight, widget.maxHeight));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final height = _height;
    final field =
        KeyedSubtree(key: _field, child: widget.builder(context, height));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (height == null) field else SizedBox(height: height, child: field),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Tooltip(
            message: l.fieldResizeHint,
            child: Semantics(
              label: l.fieldResizeHint,
              slider: true,
              onIncrease: () {
                _start(DragStartDetails());
                _resize(40);
              },
              onDecrease: () {
                _start(DragStartDetails());
                _resize(-40);
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeUpDown,
                child: GestureDetector(
                  key: const ValueKey('field-resize-handle'),
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: _start,
                  onVerticalDragUpdate: _drag,
                  onDoubleTap: () => setState(() => _height = null),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: DeskSpace.xs, vertical: 2),
                    child: Icon(Icons.drag_handle,
                        size: DeskSize.smallIcon,
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
