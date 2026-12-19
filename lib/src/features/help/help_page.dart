import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart' show ValueState;
import 'help_content.dart';

/// Temas de la guía en un idioma, leídos del asset.
final helpTopicsProvider =
    FutureProvider.family<List<HelpTopic>, String>((ref, language) async {
  return parseHelp(await rootBundle.loadString(helpAssetFor(language)));
});

/// Tema abierto en la ayuda; null, el primero. Otras pantallas pueden
/// ponerlo para abrir la ayuda en un tema concreto.
final helpTopicProvider =
    NotifierProvider<ValueState<String?>, String?>(() => ValueState(null));

/// Ayuda: guía de uso de Store Desk, con temas a la izquierda, búsqueda y
/// el tema elegido a la derecha. En una ventana estrecha, primero la lista
/// y luego el tema.
class HelpPage extends ConsumerStatefulWidget {
  const HelpPage({super.key});

  /// Por debajo de este ancho, lista y tema no caben uno al lado del otro.
  static const splitBelow = 640.0;

  @override
  ConsumerState<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends ConsumerState<HelpPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  /// En una ventana estrecha, si se ve el tema (y no la lista).
  bool _showTopic = false;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _open(String id) {
    ref.read(helpTopicProvider.notifier).value = id;
    setState(() => _showTopic = true);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final language = Localizations.localeOf(context).languageCode;
    final topics = ref.watch(helpTopicsProvider(language));
    final selectedId = ref.watch(helpTopicProvider);
    // Abrir la ayuda en un tema desde fuera también lo enseña en estrecho.
    ref.listen(helpTopicProvider, (_, next) {
      if (next != null) setState(() => _showTopic = true);
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(title: l.helpTitle, subtitle: l.helpSubtitle),
        Expanded(
          child: topics.when(
            // Sin animación: leer el asset es casi inmediato y un indicador
            // girando impediría que la pantalla quedara quieta.
            loading: () => const SizedBox.shrink(),
            error: (e, _) => DeskEmptyState(message: l.helpLoadError),
            data: (all) {
              if (all.isEmpty) {
                return DeskEmptyState(message: l.helpLoadError);
              }
              final selected = all.firstWhere((t) => t.id == selectedId,
                  orElse: () => all.first);
              final shown = [
                for (final t in all)
                  if (t.matches(_search.text)) t
              ];
              return LayoutBuilder(builder: (context, c) {
                final split = c.maxWidth >= HelpPage.splitBelow;
                final list = _TopicList(
                  search: _search,
                  topics: shown,
                  selected: split ? selected.id : null,
                  onSearch: () => setState(() {}),
                  onOpen: _open,
                );
                final index = all.indexOf(selected);
                final view = _TopicView(
                  key: ValueKey('help-topic-${selected.id}'),
                  topic: selected,
                  controller: _scroll,
                  next: index + 1 < all.length ? all[index + 1] : null,
                  onOpen: _open,
                  onBack:
                      split ? null : () => setState(() => _showTopic = false),
                );
                if (!split) return _showTopic ? view : list;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 260, child: list),
                    const VerticalDivider(width: 1),
                    Expanded(child: view),
                  ],
                );
              });
            },
          ),
        ),
      ],
    );
  }
}

class _TopicList extends StatelessWidget {
  const _TopicList({
    required this.search,
    required this.topics,
    required this.selected,
    required this.onSearch,
    required this.onOpen,
  });

  final TextEditingController search;
  final List<HelpTopic> topics;
  final String? selected;
  final VoidCallback onSearch;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              DeskSpace.md, 0, DeskSpace.md, DeskSpace.sm),
          child: TextField(
            key: const ValueKey('help-search'),
            controller: search,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search, size: DeskSize.smallIcon),
                hintText: l.helpSearch,
                isDense: true),
            onChanged: (_) => onSearch(),
          ),
        ),
        Expanded(
          child: topics.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(DeskSpace.md),
                  child:
                      Text(l.helpNoMatches, style: theme.textTheme.bodySmall),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                      DeskSpace.xs, 0, DeskSpace.xs, DeskSpace.md),
                  children: [
                    for (final t in topics)
                      ListTile(
                        key: ValueKey('help-item-${t.id}'),
                        dense: true,
                        selected: t.id == selected,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(DeskRadius.md)),
                        title: Text(t.title),
                        onTap: () => onOpen(t.id),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _TopicView extends StatelessWidget {
  const _TopicView({
    super.key,
    required this.topic,
    required this.controller,
    required this.next,
    required this.onOpen,
    required this.onBack,
  });

  final HelpTopic topic;
  final ScrollController controller;
  final HelpTopic? next;
  final ValueChanged<String> onOpen;

  /// En una ventana estrecha, volver a la lista de temas.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return SelectionArea(
      child: ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(
            DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.xxl),
        children: [
          Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onBack != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        key: const ValueKey('help-back'),
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back,
                            size: DeskSize.smallIcon),
                        label: Text(l.helpTopics),
                      ),
                    ),
                  Semantics(
                    header: true,
                    child:
                        Text(topic.title, style: theme.textTheme.headlineSmall),
                  ),
                  const SizedBox(height: DeskSpace.sm),
                  for (final block in topic.blocks) _Block(block),
                  if (next != null) ...[
                    const SizedBox(height: DeskSpace.lg),
                    const Divider(),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        key: const ValueKey('help-next'),
                        onPressed: () => onOpen(next!.id),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.arrow_forward,
                            size: DeskSize.smallIcon),
                        label: Text(l.helpNext(next!.title)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block(this.block);
  final HelpBlock block;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyMedium?.copyWith(height: 1.45);
    switch (block) {
      case HelpHeading(:final text):
        return Padding(
          padding:
              const EdgeInsets.only(top: DeskSpace.lg, bottom: DeskSpace.xs),
          child: Semantics(
            header: true,
            child: Text(stripInline(text), style: theme.textTheme.titleMedium),
          ),
        );
      case HelpParagraph(:final text):
        return Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: _Rich(text, style: body),
        );
      case HelpList(:final items, :final ordered):
        return Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, item) in items.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: DeskSpace.xxs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(ordered ? '${i + 1}.' : '•',
                            style: body?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                      ),
                      Expanded(child: _Rich(item, style: body)),
                    ],
                  ),
                ),
            ],
          ),
        );
      case HelpNote(:final text):
        return Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(DeskRadius.md),
              border: BorderDirectional(
                  start:
                      BorderSide(color: theme.colorScheme.primary, width: 3)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(DeskSpace.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline,
                      size: DeskSize.icon, color: theme.colorScheme.primary),
                  const SizedBox(width: DeskSpace.xs),
                  Expanded(child: _Rich(text, style: body)),
                ],
              ),
            ),
          ),
        );
      case HelpCode(:final text):
        return Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(DeskRadius.md),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(DeskSpace.sm),
              child: Text(text,
                  style: const TextStyle(
                      fontFamily: 'JetBrains Mono', fontSize: 12, height: 1.4)),
            ),
          ),
        );
    }
  }
}

/// Texto con `**negrita**` y `` `código` ``.
class _Rich extends StatelessWidget {
  const _Rich(this.text, {this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(TextSpan(style: style, children: [
      for (final s in parseInline(text))
        switch (s.kind) {
          HelpSpanKind.plain => TextSpan(text: s.text),
          HelpSpanKind.bold => TextSpan(
              text: s.text,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          HelpSpanKind.code => TextSpan(
              text: s.text,
              style: TextStyle(
                  fontFamily: 'JetBrains Mono',
                  fontSize: (style?.fontSize ?? 14) - 1,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest)),
        },
    ]));
  }
}
