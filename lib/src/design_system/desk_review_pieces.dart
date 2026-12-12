import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart' show Store, VersionScope;

import '../l10n.dart';
import 'desk_store.dart';
import 'store_theme.dart';

// Piezas comunes de las pantallas de revisión (rediseño, fase 0): etiqueta
// de alcance, filtros con contador, estado de una casilla, barra de lo
// pendiente y grupo plegable. Colores y medidas del sistema de diseño.

/// Píldora de texto corto sobre un fondo suave.
class _Pill extends StatelessWidget {
  const _Pill(
      {required this.text, required this.color, this.background, this.style});
  final String text;
  final Color color;

  /// Letra propia (tamaño, peso); el color es siempre el del estado.
  final TextStyle? style;

  /// Sin fondo, el texto va en peso normal.
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(DeskRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: DeskSpace.xs, vertical: DeskSpace.xxs / 2),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: background != null ? FontWeight.w600 : FontWeight.w400,
            fontFeatures: const [FontFeature.tabularFigures()],
          ).merge(style).copyWith(color: color),
        ),
      ),
    );
  }
}

/// Alcance de un dato: «Versión 2.4.0» (sale con la versión) o «Toda la
/// ficha» (cambia para todos al aprobarse). Mismo sentido que
/// [VersionScope] en el cuadro «Qué cambia con cada versión».
class DeskScopeTag extends StatelessWidget {
  const DeskScopeTag({super.key, required this.scope, this.version});

  final VersionScope scope;

  /// Número de versión, para «Versión 2.4.0»; sin él, «De la versión».
  final String? version;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    // Gris en los dos alcances: el color queda para la tienda y los estados.
    final text = switch (scope) {
      VersionScope.version =>
        version == null ? l.versionsScopeVersion : l.scopeTagVersion(version!),
      VersionScope.app => l.scopeTagListing,
      VersionScope.none => l.versionsScopeNone,
    };
    final color =
        scope == VersionScope.none ? scheme.onSurfaceVariant : scheme.onSurface;
    final background = scheme.surfaceContainer;
    return _Pill(text: text, color: color, background: background);
  }
}

/// Una opción de [DeskFilterChips]: valor, etiqueta y cuántos hay.
class DeskFilterOption<T> {
  const DeskFilterOption(this.value, this.label, this.count, {this.key});
  final T value;
  final String label;
  final int count;
  final Key? key;
}

/// Fila de filtros de una sola elección: «Con cambios · 4».
class DeskFilterChips<T> extends StatelessWidget {
  const DeskFilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<DeskFilterOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: DeskSpace.xs,
      runSpacing: DeskSpace.xs,
      children: [
        for (final o in options)
          ChoiceChip(
            key: o.key,
            label: Text('${o.label} · ${o.count}'),
            selected: o.value == selected,
            onSelected: (_) => onSelected(o.value),
          ),
      ],
    );
  }
}

/// Estados de una casilla de revisión.
enum DeskCellState {
  /// Igual que en la tienda.
  same,

  /// Borrador sin aplicar.
  changed,

  /// Obligatoria vacía.
  missing,

  /// Algo del borrador no sirve.
  problem,

  /// No existe en esa tienda.
  absent,
}

(Color text, Color? background) _cellColors(
    BuildContext context, DeskCellState state) {
  final scheme = Theme.of(context).colorScheme;
  // Solo «Falta» usa el color de aviso del tema de Store Desk.
  Color warning() => DeskStatus.of(context).warning;
  return switch (state) {
    DeskCellState.same => (scheme.onSurface, null),
    DeskCellState.changed => (scheme.primary, scheme.primaryContainer),
    DeskCellState.missing => (warning(), warning().withValues(alpha: .14)),
    DeskCellState.problem => (
        scheme.error,
        scheme.error.withValues(alpha: .12)
      ),
    DeskCellState.absent => (scheme.onSurfaceVariant, null),
  };
}

/// Texto de una casilla con el color de su estado: «6», «6 → 8», «Falta».
class DeskStatusPill extends StatelessWidget {
  const DeskStatusPill(
      {super.key, required this.state, required this.label, this.style});

  final DeskCellState state;
  final String label;

  /// Letra propia, p. ej. la de las cifras de una tabla; el color no cambia.
  final TextStyle? style;

  /// Relleno a cada lado del texto, para medir columnas que la llevan.
  static const horizontalPadding = DeskSpace.xs;

  @override
  Widget build(BuildContext context) {
    final (color, background) = _cellColors(context, state);
    return _Pill(
        text: label, color: color, background: background, style: style);
  }
}

/// Punto de color de un estado, para listas de idiomas.
class DeskStatusDot extends StatelessWidget {
  const DeskStatusDot({super.key, required this.state});

  final DeskCellState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (state) {
      DeskCellState.same => DeskStatus.of(context).success,
      DeskCellState.changed => scheme.primary,
      DeskCellState.missing => DeskStatus.of(context).warning,
      DeskCellState.problem => scheme.error,
      DeskCellState.absent => scheme.onSurfaceVariant,
    };
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

/// Barra de lo pendiente, para dejarla siempre a la vista al pie de una
/// pantalla: «Pendiente de aplicar: …» y Descartar / Simular / Aplicar.
/// Un callback null desactiva su botón.
class DeskPendingBar extends StatelessWidget {
  const DeskPendingBar({
    super.key,
    required this.summary,
    required this.emptyText,
    required this.onDiscard,
    required this.onSimulate,
    required this.onApply,
    this.discardKey,
    this.simulateKey,
    this.applyKey,
    this.showDiscard = true,
    this.simulateLabel,
    this.applyLabel,
    this.stackWidth = stackBelow,
    this.byStore = const {},
  });

  /// Qué falta por aplicar; null si no hay nada (se ve [emptyText]).
  final String? summary;

  /// Lo pendiente de cada tienda, cada una con su icono y su color; con algo
  /// aquí, se enseña esto y no [summary]. Una tienda sin nada pendiente no
  /// entra.
  final Map<Store, String> byStore;
  final String emptyText;
  final VoidCallback? onDiscard;
  final VoidCallback? onSimulate;
  final VoidCallback? onApply;
  final Key? discardKey;
  final Key? simulateKey;
  final Key? applyKey;

  /// false quita Descartar, para pantallas sin borrador que descartar.
  final bool showDiscard;

  /// Textos propios de Simular y Aplicar («Aplicar 2 cambios»); sin ellos,
  /// «Simular» y «Aplicar».
  final String? simulateLabel;
  final String? applyLabel;

  /// Por debajo de este ancho los botones van bajo el texto.
  static const stackBelow = 560.0;

  /// Ancho por debajo del que se apila; más que [stackBelow] si los botones
  /// llevan textos largos.
  final double stackWidth;

  /// «App Store: 2 idiomas, 3 campos», con el icono y el color de la tienda.
  Widget _storePending(BuildContext context, Store store, String what) {
    final id = StoreIdentity.of(context, store);
    return Text.rich(
      key: ValueKey('pending-bar-store-${store.name}'),
      TextSpan(children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: DeskSpace.xxs),
            child: ExcludeSemantics(
                child:
                    Icon(id.icon, size: DeskSize.smallIcon, color: id.color)),
          ),
        ),
        TextSpan(
            text: '${id.name}: ',
            style: TextStyle(fontWeight: FontWeight.w600, color: id.color)),
        TextSpan(text: what),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final text = summary == null && byStore.isEmpty
        ? Text(emptyText, style: theme.textTheme.bodySmall)
        : byStore.isNotEmpty
            ? Wrap(
                spacing: DeskSpace.md,
                runSpacing: DeskSpace.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(l.pendingBarTitle,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  for (final e in byStore.entries)
                    _storePending(context, e.key, e.value),
                ],
              )
            : Text.rich(TextSpan(children: [
                TextSpan(
                    text: '${l.pendingBarTitle} ',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(text: summary),
              ]));
    final buttons = [
      if (showDiscard)
        TextButton(
            key: discardKey,
            onPressed: onDiscard,
            child: Text(l.pendingDiscard)),
      OutlinedButton(
          key: simulateKey,
          onPressed: onSimulate,
          child: Text(simulateLabel ?? l.simulate)),
      FilledButton(
          key: applyKey,
          onPressed: onApply,
          child: Text(applyLabel ?? l.apply)),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        border:
            Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: DeskSpace.xl, vertical: DeskSpace.sm),
        child: LayoutBuilder(builder: (context, c) {
          if (c.maxWidth < stackWidth) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                text,
                const SizedBox(height: DeskSpace.xs),
                Wrap(
                    spacing: DeskSpace.xs,
                    runSpacing: DeskSpace.xs,
                    children: buttons),
              ],
            );
          }
          return Row(children: [
            Expanded(child: text),
            for (final b in buttons) ...[
              const SizedBox(width: DeskSpace.xs),
              b,
            ],
          ]);
        }),
      ),
    );
  }
}

/// Grupo plegable: cabecera con flecha, título y lo que vaya a la derecha;
/// el cuerpo solo se ve abierto. Se abre con clic, Intro o Espacio.
class DeskCollapsibleGroup extends StatefulWidget {
  const DeskCollapsibleGroup({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing = const [],
    required this.child,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
  });

  final String title;
  final String? subtitle;
  final List<Widget> trailing;
  final Widget child;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  @override
  State<DeskCollapsibleGroup> createState() => _DeskCollapsibleGroupState();
}

class _DeskCollapsibleGroupState extends State<DeskCollapsibleGroup> {
  late bool _open = widget.initiallyExpanded;

  void _toggle() {
    setState(() => _open = !_open);
    widget.onExpansionChanged?.call(_open);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = Semantics(
      button: true,
      expanded: _open,
      child: InkWell(
        onTap: _toggle,
        borderRadius: BorderRadius.circular(DeskRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: DeskSpace.xs, vertical: DeskSpace.xs),
          child: Row(children: [
            Icon(_open ? Icons.expand_more : Icons.chevron_right,
                size: DeskSize.icon, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: DeskSpace.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.title, style: theme.textTheme.titleSmall),
                  if (widget.subtitle != null)
                    Text(widget.subtitle!, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            for (final t in widget.trailing) ...[
              const SizedBox(width: DeskSpace.xs),
              t,
            ],
          ]),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        header,
        if (_open)
          Padding(
            padding: const EdgeInsetsDirectional.only(
                start: DeskSpace.xl, end: DeskSpace.xs, bottom: DeskSpace.sm),
            child: widget.child,
          ),
      ],
    );
  }
}
