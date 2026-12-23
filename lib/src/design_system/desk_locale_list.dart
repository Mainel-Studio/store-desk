import 'package:material_ui/material_ui.dart';

import '../l10n_locales.dart';
import 'desk_review_pieces.dart';
import 'store_theme.dart';

/// Un idioma de [DeskLocaleList]: su código, el color de su estado y una
/// nota corta («2 cambios», «1 aviso»).
class DeskLocaleItem {
  const DeskLocaleItem(this.locale, this.state, {this.note});
  final String locale;
  final DeskCellState state;
  final String? note;
}

/// Lista de idiomas de una vista por idioma (Capturas y Textos, rediseño):
/// buscador por código, lo que vaya debajo (filtros) y un idioma por fila
/// con su punto de estado y su nota. El elegido va marcado; tocar otro lo
/// elige.
class DeskLocaleList extends StatefulWidget {
  const DeskLocaleList({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    required this.searchHint,
    required this.searchKey,
    required this.itemKey,
    this.header,
    this.controller,
    this.showSearch = true,
  });

  final List<DeskLocaleItem> items;
  final String? selected;
  final ValueChanged<String> onSelected;
  final String searchHint;
  final Key searchKey;

  /// Clave de la fila de cada idioma.
  final Key Function(String locale) itemKey;

  /// Lo que va bajo el buscador (p. ej. filtros).
  final Widget? header;

  /// Texto del buscador, si debe sobrevivir a la lista (p. ej. dentro de un
  /// grupo plegable). Sin él, la lista guarda el suyo.
  final TextEditingController? controller;

  /// Sin buscador cuando los idiomas caben de un vistazo.
  final bool showSearch;

  @override
  State<DeskLocaleList> createState() => _DeskLocaleListState();
}

class _DeskLocaleListState extends State<DeskLocaleList> {
  TextEditingController? _own;
  TextEditingController get _search =>
      widget.controller ?? (_own ??= TextEditingController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  /// Nombre arriba; debajo, el código y la nota. Así el nombre tiene todo
  /// el ancho de la lista.
  Widget _row(BuildContext context, DeskLocaleItem item) {
    final theme = Theme.of(context);
    final name = localeName(context, item.locale);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final named = name != item.locale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (named)
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall),
        Row(children: [
          Text(item.locale,
              maxLines: 1, style: named ? muted : theme.textTheme.titleSmall),
          if (item.note != null) ...[
            const SizedBox(width: DeskSpace.xs),
            Expanded(
              child: Text(item.note!,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted),
            ),
          ],
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    // Se busca por código y por nombre: «es» o «españ».
    final shown = [
      for (final i in widget.items)
        if (i.locale.toLowerCase().contains(query) ||
            localeName(context, i.locale).toLowerCase().contains(query))
          i
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showSearch)
          Padding(
            padding: const EdgeInsets.all(DeskSpace.xs),
            child: TextField(
              key: widget.searchKey,
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                hintText: widget.searchHint,
                prefixIcon: const Icon(Icons.search, size: DeskSize.smallIcon),
              ),
            ),
          ),
        if (widget.header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xs, 0, DeskSpace.xs, DeskSpace.xs),
            child: widget.header,
          ),
        for (final item in shown)
          Builder(builder: (context) {
            final current = item.locale == widget.selected;
            return Material(
              color: current
                  ? theme.colorScheme.primaryContainer
                  : Colors.transparent,
              child: InkWell(
                key: widget.itemKey(item.locale),
                onTap: current ? null : () => widget.onSelected(item.locale),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: DeskSpace.sm, vertical: DeskSpace.xs),
                  child: Row(children: [
                    DeskStatusDot(state: item.state),
                    const SizedBox(width: DeskSpace.xs),
                    Expanded(child: _row(context, item)),
                  ]),
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Un idioma con su nombre y, debajo, su código: «Español (España)» y
/// «es-ES». El código va en su propio texto para poder buscarlo y copiarlo.
class DeskLocaleName extends StatelessWidget {
  const DeskLocaleName(this.locale, {super.key, this.codeKey, this.nameStyle});

  final String locale;

  /// Clave del texto del código.
  final Key? codeKey;
  final TextStyle? nameStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = localeName(context, locale);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (name != locale)
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: nameStyle ?? theme.textTheme.titleSmall),
        Text(locale,
            key: codeKey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: name == locale
                ? (nameStyle ?? theme.textTheme.titleSmall)
                : muted),
      ],
    );
  }
}
