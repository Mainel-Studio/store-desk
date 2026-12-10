import 'package:material_ui/material_ui.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final shown = [
      for (final i in widget.items)
        if (i.locale.toLowerCase().contains(query)) i
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                    Flexible(
                      child: Text(item.locale,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall),
                    ),
                    if (item.note != null) ...[
                      const SizedBox(width: DeskSpace.xs),
                      Expanded(
                        child: Text(item.note!,
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                      ),
                    ],
                  ]),
                ),
              ),
            );
          }),
      ],
    );
  }
}
