import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../domain/listing_queries.dart';
import '../../l10n.dart';
import '../../providers.dart';

/// «Textos» de una app: la ficha de cada tienda, por idioma y campo. Se lee
/// de la tienda; lo que se escribe es un borrador local que no se envía.
class ListingPage extends ConsumerStatefulWidget {
  const ListingPage({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<ListingPage> createState() => _ListingPageState();
}

class _ListingPageState extends ConsumerState<ListingPage> {
  LinkedApp get app => widget.app;

  /// Plataforma de App Store que se ve; null: la que elige el cliente.
  String? _platform;

  ListingKey get _key => (app.id, _platform);

  /// Cambia el borrador de la app sobre lo guardado en este momento. Si no se
  /// puede guardar, vuelve a lo de antes y se avisa (principio 9).
  Future<void> _update(ListingDraft Function(ListingDraft) change) async {
    try {
      await ref.read(localDataProvider.notifier).mutateOrRevert((d) {
        final next = change(d.listingDrafts[app.id] ?? ListingDraft());
        final drafts = {...d.listingDrafts};
        if (next.isEmpty) {
          drafts.remove(app.id);
        } else {
          drafts[app.id] = next;
        }
        return d.copyWith(listingDrafts: drafts);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(context.l10n.listingSaveError(errorText(context.l10n, e)))));
    }
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: SizedBox(width: 420, child: Text(body)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(context.l10n.cancel)),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(context.l10n.listingDiscardAction)),
          ],
        ),
      ) ??
      false;

  Future<void> _discardApp() async {
    final l = context.l10n;
    if (!await _confirm(
        l.listingDiscardAppTitle(app.name), l.listingDiscardAppBody)) {
      return;
    }
    await _update((_) => ListingDraft());
  }

  Future<void> _discardLocale(
      Store store, String? platform, String locale) async {
    final l = context.l10n;
    if (!await _confirm(l.listingDiscardLocaleTitle(locale),
        l.listingDiscardLocaleBody(store.label))) {
      return;
    }
    await _update((d) => store == Store.google
        ? d.discardLocale(store, locale)
        // Con varias plataformas, solo la que se ve.
        : d.copyWith(
            edits: Map.of(d.edits)
              ..removeWhere((k, _) =>
                  k.store == store &&
                  k.locale == locale &&
                  k.platform == platform)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final apple = ref.watch(appleListingProvider(_key));
    final google = ref.watch(googleListingProvider(app.id));
    final draft = ref.watch(localDataProvider
            .select((a) => a.valueOrNull?.listingDrafts[app.id])) ??
        ListingDraft();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              DeskSpace.xl, DeskSpace.md, DeskSpace.xl, DeskSpace.xs),
          child: Row(children: [
            Expanded(child: DeskPageTitle(l.navTexts)),
            TextButton.icon(
              onPressed: () {
                ref.invalidate(appleListingProvider(_key));
                ref.invalidate(googleListingProvider(app.id));
              },
              icon: const Icon(Icons.refresh, size: DeskSize.smallIcon),
              label: Text(l.listingReload),
            ),
            const SizedBox(width: DeskSpace.xs),
            TextButton(
              onPressed: draft.isEmpty ? null : _discardApp,
              child: Text(l.listingDiscardApp),
            ),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.xl),
            children: [
              if (google.valueOrNull?.cacheError != null)
                _Notice(
                    l.listingCacheError(
                        errorText(l, google.valueOrNull!.cacheError!)),
                    warning: true),
              _asyncSection(apple,
                  (s) => _appleSection(s, google.valueOrNull?.google, draft)),
              const SizedBox(height: DeskSpace.lg),
              _asyncSection(google,
                  (s) => _googleSection(s, apple.valueOrNull?.apple, draft)),
            ],
          ),
        ),
      ],
    );
  }

  /// Cada tienda carga y falla por su cuenta: cambiar de plataforma en Apple no
  /// tapa la ficha de Google.
  Widget _asyncSection(AsyncValue<ListingSnapshots> v,
          Widget Function(ListingSnapshots) section) =>
      v.when(
        loading: () => const Padding(
            padding: EdgeInsets.all(DeskSpace.xl),
            child: Center(child: CircularProgressIndicator())),
        error: (e, _) => Padding(
            padding: const EdgeInsets.all(DeskSpace.sm),
            child: Text(errorText(context.l10n, e))),
        data: section,
      );

  // ---------------------------------------------------------------- Secciones

  Widget _appleSection(
      ListingSnapshots s, GoogleListingSnapshot? google, ListingDraft draft) {
    final l = context.l10n;
    final apple = s.apple;
    final validation =
        validateListing(apple: apple, google: google, draft: draft);
    final pending = draft.pendingVersion != null;
    final children = <Widget>[];
    if (app.appleAppId == null) {
      children.add(_Notice(l.listingNotLinked));
    } else if (s.appleError != null) {
      children.add(_Notice(
          l.listingStoreError(Store.apple.label, errorText(l, s.appleError!)),
          error: true));
    } else if (apple == null) {
      children.add(_Notice(l.listingNotConnected));
    } else {
      if (apple.platforms.length > 1) {
        children.add(Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.only(bottom: DeskSpace.sm),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(l.listingPlatform),
              const SizedBox(width: DeskSpace.sm),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final p in apple.platforms)
                    ButtonSegment(value: p, label: Text(_platformName(p))),
                ],
                selected: {apple.platform ?? apple.platforms.first},
                onSelectionChanged: (v) => setState(() => _platform = v.first),
              ),
            ]),
          ),
        ));
      }
      final shown = apple.editableVersion ?? apple.liveVersion;
      if (shown != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: Text(l.listingVersionShown(
              shown.versionString,
              shown.state ?? '',
              apple.versionEditable ? l.listingEditable : l.listingReadOnly)),
        ));
      }
      if (!pending && !apple.infoEditable) {
        children.add(_Notice(l.listingReadOnlyInfo));
      }
      if (!pending && !apple.versionEditable) {
        children.add(_Notice(l.listingReadOnlyVersion));
      }
      final locales = apple.locales.keys.toList()..sort();
      if (locales.isEmpty) children.add(_Notice(l.listingNoLocales));
      for (final loc in locales) {
        children.add(_localeBlock(
          store: Store.apple,
          platform: apple.platform,
          locale: loc,
          values: apple.locales[loc]!.values,
          draft: draft,
          validation: validation,
          editable: (f) => fieldEditable(f, apple, draft),
        ));
      }
    }
    return KeyedSubtree(
      key: const ValueKey('store-apple'),
      child: DeskSection(
        title: Store.apple.label,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }

  Widget _googleSection(
      ListingSnapshots s, AppleListingSnapshot? apple, ListingDraft draft) {
    final l = context.l10n;
    final google = s.google;
    final validation =
        validateListing(apple: apple, google: google, draft: draft);
    final children = <Widget>[];
    final linked = app.googlePackage?.isNotEmpty == true;
    if (!linked) {
      children.add(_Notice(l.listingNotLinked));
    } else if (s.googleError != null) {
      children.add(_Notice(
          l.listingStoreError(Store.google.label, errorText(l, s.googleError!)),
          error: true));
    } else if (google == null) {
      children.add(_Notice(l.listingNotConnected));
    } else {
      children.add(_Notice(l.listingGoogleNote));
      final readAt = s.googleReadAt?.toLocal();
      if (readAt != null) {
        final m = MaterialLocalizations.of(context);
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: DeskSpace.sm),
          child: Text(
              l.listingGoogleReadAt(
                  '${m.formatShortDate(readAt)} ${m.formatTimeOfDay(TimeOfDay.fromDateTime(readAt))}'),
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ));
      }
      final locales = google.locales.keys.toList()
        ..sort((a, b) {
          if (a == google.defaultLanguage) return -1;
          if (b == google.defaultLanguage) return 1;
          return a.compareTo(b);
        });
      if (locales.isEmpty) children.add(_Notice(l.listingNoLocales));
      for (final loc in locales) {
        children.add(_localeBlock(
          store: Store.google,
          platform: null,
          locale: loc,
          values: google.locales[loc]!,
          draft: draft,
          validation: validation,
          editable: (_) => true,
        ));
      }
    }
    return KeyedSubtree(
      key: const ValueKey('store-google'),
      child: DeskSection(
        title: Store.google.label,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }

  Widget _localeBlock({
    required Store store,
    required String? platform,
    required String locale,
    required Map<ListingField, String> values,
    required ListingDraft draft,
    required Map<DraftKey, List<ListingIssue>> validation,
    required bool Function(ListingField) editable,
  }) {
    final l = context.l10n;
    DraftKey keyOf(ListingField f) =>
        DraftKey(store: store, platform: platform, locale: locale, field: f);
    final edited = draft.edits.keys.any((k) =>
        k.store == store && k.locale == locale && k.platform == platform);
    return Container(
      key: ValueKey('locale-${store.name}-$locale'),
      margin: const EdgeInsets.only(bottom: DeskSpace.sm),
      padding: const EdgeInsets.all(DeskSpace.sm),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(DeskRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
                child: Semantics(
                    header: true,
                    child: Text(locale,
                        style: Theme.of(context).textTheme.titleSmall))),
            if (edited)
              TextButton(
                onPressed: () => _discardLocale(store, platform, locale),
                child: Text(l.listingDiscardLocale),
              ),
          ]),
          for (final f in ListingField.forStore(store))
            _FieldCell(
              key: ValueKey('cell-${store.name}-$locale-${f.name}'),
              label: _fieldLabel(l, f),
              limit: f.limit,
              storeValue: values[f] ?? '',
              draftValue: draft.edits[keyOf(f)]?.value,
              editable: editable(f),
              issues: validation[keyOf(f)] ?? const [],
              // Se quita solo al igualar lo que la tienda tiene ahora; la base
              // es la de la primera edición (T012 ve el cambio de la consola).
              onChanged: (v) => _update((d) => d.withEdit(
                  keyOf(f), d.edits[keyOf(f)]?.base ?? (values[f] ?? ''), v,
                  current: values[f] ?? '')),
              onDiscard: () => _update((d) => d.discardField(keyOf(f))),
            ),
        ],
      ),
    );
  }
}

String _platformName(String p) => switch (p) {
      'IOS' => 'iOS',
      'MAC_OS' => 'macOS',
      'TV_OS' => 'tvOS',
      'VISION_OS' => 'visionOS',
      _ => p,
    };

String _fieldLabel(AppLocalizations l, ListingField f) => switch (f) {
      ListingField.appleName => l.listingFieldAppleName,
      ListingField.appleSubtitle => l.listingFieldAppleSubtitle,
      ListingField.appleDescription => l.listingFieldAppleDescription,
      ListingField.appleKeywords => l.listingFieldAppleKeywords,
      ListingField.applePromotionalText => l.listingFieldApplePromotionalText,
      ListingField.appleWhatsNew => l.listingFieldAppleWhatsNew,
      ListingField.googleTitle => l.listingFieldGoogleTitle,
      ListingField.googleShortDescription =>
        l.listingFieldGoogleShortDescription,
      ListingField.googleFullDescription => l.listingFieldGoogleFullDescription,
    };

String _issueText(AppLocalizations l, ListingIssue i) {
  final d = i.detail ?? '';
  return switch (i.kind) {
    ListingIssueKind.overLimit => l.listingOverLimit(d),
    ListingIssueKind.missingRequired => l.listingMissingRequired(d),
    ListingIssueKind.duplicateKeyword => l.listingDuplicateKeyword(d),
    ListingIssueKind.keywordInNameOrSubtitle => l.listingKeywordInTitle(d),
    ListingIssueKind.spaceAfterComma => l.listingSpaceAfterComma,
  };
}

/// Aviso en línea; `error` lo pinta como fallo, `warning` como aviso.
class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.error = false, this.warning = false});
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

/// Un campo de un idioma: valor, contador, marca de borrador y avisos.
class _FieldCell extends StatefulWidget {
  const _FieldCell({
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
  final VoidCallback onDiscard;

  @override
  State<_FieldCell> createState() => _FieldCellState();
}

class _FieldCellState extends State<_FieldCell> {
  late final TextEditingController _controller =
      TextEditingController(text: _value);

  String get _value => widget.draftValue ?? widget.storeValue;

  @override
  void didUpdateWidget(_FieldCell old) {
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
            Text(widget.label, style: theme.textTheme.labelLarge),
            const SizedBox(width: DeskSpace.xs),
            if (isDraft)
              Text(l.listingDraftMark,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: DeskStatus.of(context).warning)),
            if (!widget.editable)
              Padding(
                padding: const EdgeInsets.only(left: DeskSpace.xs),
                child: Text(l.listingReadOnly,
                    style:
                        TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              ),
            const Spacer(),
            Text('$length/${widget.limit}',
                style: DeskType.numeric.copyWith(
                    color: length > widget.limit
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant)),
            if (isDraft)
              IconButton(
                tooltip: l.listingDiscardField,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.undo, size: DeskSize.smallIcon),
                onPressed: widget.onDiscard,
              ),
          ]),
          const SizedBox(height: DeskSpace.xxs),
          if (widget.editable)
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
              child: Text(_issueText(l, i),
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
