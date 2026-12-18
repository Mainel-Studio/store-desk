import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart' show Store, StoreLabel;

import 'store_theme.dart';

// Identidad visual de cada tienda y el selector único de tienda. Es el único
// sitio de la interfaz que decide cómo se ve una tienda: las pantallas piden
// [StoreIdentity.of] y no eligen color ni icono por su cuenta.

/// Nombre, color e icono de una tienda. El color es de la tienda y de nada
/// más: no se usa para estados ni para alcances.
class StoreIdentity {
  const StoreIdentity({
    required this.store,
    required this.name,
    required this.icon,
    required this.color,
    required this.onColor,
  });

  final Store store;
  final String name;
  final IconData icon;

  /// Color de la tienda sobre el fondo de la app.
  final Color color;

  /// Texto e iconos encima de [color].
  final Color onColor;

  static StoreIdentity of(BuildContext context, Store store) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (icon, color) = switch (store) {
      Store.apple => (
          Icons.apple,
          dark ? DeskBrand.primary : DeskBrand.blue,
        ),
      Store.google => (
          Icons.shop,
          dark ? DeskBrand.accent : const Color(0xff1f7a34),
        ),
      // El azul de Microsoft; en oscuro, el claro de Fluent para que se lea.
      Store.microsoft => (
          Icons.window,
          dark ? const Color(0xff60cdff) : const Color(0xff0067b8),
        ),
    };
    return StoreIdentity(
      store: store,
      name: store.label,
      icon: icon,
      color: color,
      onColor: dark ? DeskBrand.onPrimaryDark : Colors.white,
    );
  }
}

/// El nombre de una tienda con su icono y su color: «App Store · iOS».
class DeskStoreLabel extends StatelessWidget {
  const DeskStoreLabel(this.store, {super.key, this.suffix, this.style});

  final Store store;

  /// Lo que sigue al nombre: plataforma, pista…
  final String? suffix;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final id = StoreIdentity.of(context, store);
    final text = suffix == null ? id.name : '${id.name} · $suffix';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      ExcludeSemantics(
          child: Icon(id.icon, size: DeskSize.smallIcon, color: id.color)),
      const SizedBox(width: DeskSpace.xxs),
      Flexible(
        child: Text(text,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
      ),
    ]);
  }
}

/// Una tienda del [DeskStoreSelector].
class DeskStoreOption {
  const DeskStoreOption(this.store, {this.note, this.mark, this.key});

  final Store store;

  /// Lo pendiente de esa tienda: «al día», «3 pendientes».
  final String? note;

  /// Aviso junto al nombre (no se pudo leer, hay avisos).
  final Widget? mark;
  final Key? key;
}

/// Selector de tienda: el mismo en todas las pantallas. La elegida se pinta
/// con el color de la tienda; lo de debajo es solo de esa tienda.
class DeskStoreSelector extends StatelessWidget {
  const DeskStoreSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.semanticLabel,
  });

  final List<DeskStoreOption> options;
  final Store selected;
  final ValueChanged<Store> onSelected;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = theme.colorScheme.outlineVariant;
    return Semantics(
      container: true,
      label: semanticLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(DeskRadius.md),
          border: Border.all(color: border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(DeskRadius.md - 1),
          child: Wrap(children: [
            for (final o in options) _segment(context, o),
          ]),
        ),
      ),
    );
  }

  Widget _segment(BuildContext context, DeskStoreOption o) {
    final theme = Theme.of(context);
    final id = StoreIdentity.of(context, o.store);
    final on = o.store == selected;
    final ink = on ? id.onColor : theme.colorScheme.onSurfaceVariant;
    final note = o.note;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? id.color : Colors.transparent,
        child: InkWell(
          key: o.key,
          onTap: on ? null : () => onSelected(o.store),
          canRequestFocus: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: DeskSize.button),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: DeskSpace.sm, vertical: DeskSpace.xxs),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ExcludeSemantics(
                  child: Icon(id.icon,
                      size: DeskSize.smallIcon, color: on ? ink : id.color),
                ),
                const SizedBox(width: DeskSpace.xs),
                Flexible(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: id.name,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (note != null)
                        TextSpan(
                            text: ' · $note',
                            style: const TextStyle(fontSize: 12)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: ink),
                  ),
                ),
                if (o.mark != null) ...[
                  const SizedBox(width: DeskSpace.xxs),
                  o.mark!,
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
