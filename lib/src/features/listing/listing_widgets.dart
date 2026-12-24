import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_resizable_field.dart';
import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';

// Piezas de «Textos» (rediseño de pantallas, fase 5): un campo con su
// contador, marca de borrador y avisos; avisos en línea y los diálogos de
// añadir idioma, copiar URL y preparar versión.

String listingPlatformName(String p) => switch (p) {
      'IOS' => 'iOS',
      'MAC_OS' => 'macOS',
      'TV_OS' => 'tvOS',
      'VISION_OS' => 'visionOS',
      _ => p,
    };

String listingIssueText(AppLocalizations l, ListingIssue i) {
  final d = i.detail ?? '';
  return switch (i.kind) {
    ListingIssueKind.overLimit => l.listingOverLimit(d),
    ListingIssueKind.missingRequired => l.listingMissingRequired(d),
    ListingIssueKind.duplicateKeyword => l.listingDuplicateKeyword(d),
    ListingIssueKind.keywordInNameOrSubtitle => l.listingKeywordInTitle(d),
    ListingIssueKind.spaceAfterComma => l.listingSpaceAfterComma,
    ListingIssueKind.missingUrl => l.listingMissingUrl,
    ListingIssueKind.tooManyLines => l.listingTooManyLines(d),
    ListingIssueKind.lineTooLong => l.listingLineTooLong(d),
    ListingIssueKind.tooManyWords => l.listingTooManyWords(d),
  };
}

/// Aviso en línea; `error` lo pinta como fallo, `warning` como aviso.
class ListingNotice extends StatelessWidget {
  const ListingNotice(this.text,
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

/// Las novedades en Textos: solo se leen. Se escriben en Versiones, al
/// preparar la versión, para que haya un único sitio donde editarlas.
class ListingWhatsNewCell extends StatelessWidget {
  const ListingWhatsNewCell({
    super.key,
    required this.label,
    required this.storeValue,
    required this.draftValue,
    required this.onEdit,
  });
  final String label;
  final String storeValue;
  final String? draftValue;

  /// Lleva a Versiones; null en modo consulta.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final isDraft = draftValue != null && draftValue != storeValue;
    final value = draftValue ?? storeValue;
    return Padding(
      padding: const EdgeInsets.only(top: DeskSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: DeskSpace.xs,
            runSpacing: DeskSpace.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(label, style: theme.textTheme.labelLarge),
              if (isDraft)
                Text(l.listingDraftMark,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: DeskStatus.of(context).warning)),
              if (onEdit != null) ...[
                Text(l.listingWhatsNewInVersions,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                TextButton.icon(
                  key: const ValueKey('listing-whatsnew-versions'),
                  onPressed: onEdit,
                  icon:
                      const Icon(Icons.arrow_forward, size: DeskSize.smallIcon),
                  label: Text(l.listingWhatsNewEdit),
                ),
              ],
            ],
          ),
          const SizedBox(height: DeskSpace.xxs),
          Text(
            value.trim().isEmpty ? l.listingWhatsNewEmpty : value,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
                color: value.trim().isEmpty
                    ? theme.colorScheme.onSurfaceVariant
                    : null),
          ),
        ],
      ),
    );
  }
}

/// Un campo de un idioma: valor, contador, marca de borrador y avisos.
class ListingFieldCell extends StatefulWidget {
  const ListingFieldCell({
    super.key,
    required this.label,
    required this.limit,
    required this.storeValue,
    required this.draftValue,
    required this.editable,
    required this.issues,
    required this.onChanged,
    required this.onDiscard,
  });
  final String label;
  final int limit;
  final String storeValue;
  final String? draftValue;
  final bool editable;
  final List<ListingIssue> issues;
  final ValueChanged<String> onChanged;

  /// null: no se puede descartar (modo consulta), y tampoco hace falta decir
  /// en cada campo que es de solo lectura.
  final VoidCallback? onDiscard;

  @override
  State<ListingFieldCell> createState() => _ListingFieldCellState();
}

class _ListingFieldCellState extends State<ListingFieldCell> {
  late final TextEditingController _controller =
      TextEditingController(text: _value);

  String get _value => widget.draftValue ?? widget.storeValue;

  @override
  void didUpdateWidget(ListingFieldCell old) {
    super.didUpdateWidget(old);
    // Cambió por fuera (descartar, recargar, guardado revertido).
    if (_controller.text != _value) {
      _controller.value = TextEditingValue(
          text: _value,
          selection: TextSelection.collapsed(offset: _value.length));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    // Borrador: lo escrito difiere de lo que la tienda tiene ahora.
    final isDraft =
        widget.draftValue != null && widget.draftValue != widget.storeValue;
    final length = listingLength(_value);
    return Padding(
      padding: const EdgeInsets.only(top: DeskSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
                child: Row(children: [
              Flexible(
                child: Text(widget.label,
                    style: theme.textTheme.labelLarge,
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: DeskSpace.xs),
              if (isDraft)
                Text(l.listingDraftMark,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: DeskStatus.of(context).warning)),
              if (!widget.editable && widget.onDiscard != null)
                Padding(
                  padding: const EdgeInsets.only(left: DeskSpace.xs),
                  child: Text(l.listingReadOnly,
                      style:
                          TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                ),
            ])),
            Text('$length/${widget.limit}',
                style: DeskType.numeric.copyWith(
                    color: length > widget.limit
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant)),
            if (isDraft && widget.onDiscard != null)
              IconButton(
                tooltip: l.listingDiscardField,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.undo, size: DeskSize.smallIcon),
                onPressed: widget.onDiscard,
              ),
          ]),
          const SizedBox(height: DeskSpace.xxs),
          if (widget.editable)
            // Los textos largos llevan tirador para darles altura.
            if (widget.limit > kLongFieldLimit)
              DeskResizableField(
                builder: (context, height) => TextField(
                  controller: _controller,
                  minLines: height == null ? 1 : null,
                  maxLines: height == null ? 6 : null,
                  expands: height != null,
                  textAlignVertical: TextAlignVertical.top,
                  onChanged: widget.onChanged,
                ),
              )
            else
              TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 6,
                onChanged: widget.onChanged,
              )
          else
            SelectableText(_value),
          for (final i in widget.issues)
            Padding(
              padding: const EdgeInsets.only(top: DeskSpace.xxs),
              child: Text(listingIssueText(l, i),
                  style: TextStyle(
                      color: i.kind.blocking
                          ? theme.colorScheme.error
                          : DeskStatus.of(context).warning)),
            ),
        ],
      ),
    );
  }
}

/// Elegir el idioma nuevo y, si se quiere, de cuál copiar los textos.
class ListingAddLocaleDialog extends StatefulWidget {
  const ListingAddLocaleDialog(
      {super.key,
      required this.store,
      required this.options,
      required this.sources});
  final Store store;
  final List<String> options;
  final List<String> sources;

  @override
  State<ListingAddLocaleDialog> createState() => _AddLocaleDialogState();
}

class _AddLocaleDialogState extends State<ListingAddLocaleDialog> {
  late String _locale = widget.options.first;
  String _copy = '';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.listingAddLocaleTitle(widget.store.label)),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.listingAddLocaleLabel),
            const SizedBox(height: DeskSpace.xs),
            DeskSelect<String>(
              key: const ValueKey('add-locale-pick'),
              width: 220,
              value: _locale,
              options: {for (final o in widget.options) o: o},
              onChanged: (v) => setState(() => _locale = v),
            ),
            if (widget.sources.isNotEmpty) ...[
              const SizedBox(height: DeskSpace.md),
              Text(l.listingAddLocaleCopy),
              const SizedBox(height: DeskSpace.xs),
              DeskSelect<String>(
                key: const ValueKey('add-locale-copy'),
                width: 220,
                value: _copy,
                options: {
                  '': l.listingAddLocaleCopyNone,
                  for (final s in widget.sources) s: s,
                },
                onChanged: (v) => setState(() => _copy = v),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('add-locale-confirm'),
          onPressed: () => Navigator.pop(context,
              (locale: _locale, copyFrom: _copy.isEmpty ? null : _copy)),
          child: Text(l.listingAddLocaleAction),
        ),
      ],
    );
  }
}

/// Elige de qué idioma se copian las URL y a cuáles.
class ListingCopyUrlsDialog extends StatefulWidget {
  const ListingCopyUrlsDialog(
      {super.key, required this.sources, required this.preview});
  final List<String> sources;
  final List<String> Function(String locale) preview;

  @override
  State<ListingCopyUrlsDialog> createState() => _CopyUrlsDialogState();
}

class _CopyUrlsDialogState extends State<ListingCopyUrlsDialog> {
  late String _from = widget.sources.first;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted =
        TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final urls = widget.preview(_from);
    return AlertDialog(
      title: Text(l.listingCopyUrlsTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.listingCopyUrlsFrom),
            const SizedBox(height: DeskSpace.xs),
            DeskSelect<String>(
              key: const ValueKey('copy-urls-from'),
              width: 220,
              value: _from,
              options: {for (final s in widget.sources) s: s},
              onChanged: (v) => setState(() => _from = v),
            ),
            const SizedBox(height: DeskSpace.sm),
            Text(
                '${l.listingFieldApplePrivacyUrl}: '
                '${urls[0].isEmpty ? '—' : urls[0]}',
                style: muted),
            Text(
                '${l.listingFieldAppleSupportUrl}: '
                '${urls[1].isEmpty ? '—' : urls[1]}',
                style: muted),
            const SizedBox(height: DeskSpace.md),
            RadioGroup<bool>(
              groupValue: _all,
              onChanged: (v) => setState(() => _all = v ?? false),
              child: Column(children: [
                RadioListTile<bool>(
                  key: const ValueKey('copy-urls-missing'),
                  contentPadding: EdgeInsets.zero,
                  value: false,
                  title: Text(l.listingCopyUrlsMissing),
                ),
                RadioListTile<bool>(
                  key: const ValueKey('copy-urls-all'),
                  contentPadding: EdgeInsets.zero,
                  value: true,
                  title: Text(l.listingCopyUrlsAll),
                ),
              ]),
            ),
            Text(l.listingCopyUrlsNote, style: muted),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('copy-urls-confirm'),
          onPressed: () => Navigator.pop(context, (from: _from, all: _all)),
          child: Text(l.listingCopyUrlsAction),
        ),
      ],
    );
  }
}

/// Número de la versión de App Store que se crea al aplicar.
class ListingPrepareVersionDialog extends StatefulWidget {
  const ListingPrepareVersionDialog({super.key, required this.initial});
  final String initial;

  @override
  State<ListingPrepareVersionDialog> createState() =>
      _PrepareVersionDialogState();
}

class _PrepareVersionDialogState extends State<ListingPrepareVersionDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.listingPrepareTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.listingPrepareBody),
            const SizedBox(height: DeskSpace.md),
            TextField(
              key: const ValueKey('prepare-version-field'),
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(labelText: l.listingPrepareField),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) Navigator.pop(context, v);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (_, v, __) => FilledButton(
            key: const ValueKey('prepare-version-confirm'),
            onPressed: v.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, v.text),
            child: Text(l.listingPrepareAction),
          ),
        ),
      ],
    );
  }
}
