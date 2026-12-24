import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_locale_list.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import 'listing_flow.dart';
import 'listing_widgets.dart';

// Las piezas de la página de Textos: la barra con el selector de tienda, la
// lista de idiomas con el idioma elegido, y los campos de ese idioma. Solo
// pintan lo que reciben y avisan a la página de lo que la persona hace.

/// Cambia el borrador de textos de la app.
typedef ListingDraftUpdate = Future<void> Function(
    ListingDraft Function(ListingDraft) change);

/// Filtro de la lista de idiomas de Textos.
enum ListingLocaleFilter { all, changed, issues }

/// Selector de tienda con lo pendiente de cada una y las acciones: añadir
/// idioma, importar borrador y copiar URL.
class ListingToolbar extends StatelessWidget {
  const ListingToolbar({
    super.key,
    required this.appleRead,
    required this.googleRead,
    this.microsoftRead = const AsyncValue.data(ListingSnapshots()),
    required this.draft,
    required this.pending,
    required this.shownStore,
    required this.mobile,
    required this.onStore,
    required this.onAddLocale,
    required this.onImport,
    required this.onCopyUrls,
    this.viewOnly = false,
  });

  /// Modo consulta: sin acciones, solo el selector de tienda.
  final bool viewOnly;

  final AsyncValue<ListingSnapshots> appleRead;
  final AsyncValue<ListingSnapshots> googleRead;
  final AsyncValue<ListingSnapshots> microsoftRead;
  final ListingDraft draft;
  final Map<Store, ListingStorePending> pending;

  /// La tienda que se ve.
  final Store shownStore;
  final bool mobile;
  final ValueChanged<Store> onStore;
  final ValueChanged<Store> onAddLocale;

  /// null: no se puede importar (modo demo).
  final VoidCallback? onImport;
  final void Function(
          AppleListingSnapshot apple, ListingDraft draft, List<String> locales)
      onCopyUrls;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final draft = this.draft;
    final apple = appleRead.value?.apple;
    final google = googleRead.value?.google;
    final microsoft = microsoftRead.value?.microsoft;
    final validation = validateListing(
        apple: apple, google: google, microsoft: microsoft, draft: draft);
    final applePlatform = draft.pendingVersion?.platform ?? apple?.platform;
    bool shown(DraftKey k) =>
        k.platform == (k.store == Store.apple ? applePlatform : null);
    bool hasIssues(Store s) => validation.entries
        .any((e) => e.key.store == s && shown(e.key) && e.value.isNotEmpty);
    bool readFailed(Store s) => switch (s) {
          Store.apple =>
            appleRead.hasError || appleRead.value?.appleError != null,
          Store.google =>
            googleRead.hasError || googleRead.value?.googleError != null,
          Store.microsoft => microsoftRead.hasError ||
              microsoftRead.value?.microsoftError != null,
        };

    DeskStoreOption storeOption(Store s) {
      final p = pending[s]!;
      final mark = readFailed(s)
          ? Tooltip(
              message: l.listingStoreReadFailed,
              child: Icon(Icons.error_outline,
                  size: DeskSize.smallIcon,
                  semanticLabel: l.listingStoreReadFailed,
                  color: s == shownStore
                      ? StoreIdentity.of(context, s).onColor
                      : Theme.of(context).colorScheme.error))
          : hasIssues(s)
              ? Tooltip(
                  message: l.listingStoreHasIssues,
                  child: Icon(Icons.warning_amber_rounded,
                      size: DeskSize.smallIcon,
                      semanticLabel: l.listingStoreHasIssues,
                      color: s == shownStore
                          ? StoreIdentity.of(context, s).onColor
                          : DeskStatus.of(context).warning))
              : null;
      return DeskStoreOption(s,
          note: p.isEmpty ? l.shotsStoreUpToDate : l.shotsStorePending(p.count),
          mark: mark,
          key: ValueKey('listing-store-${s.name}'));
    }

    final store = shownStore;
    final read = switch (store) {
      Store.apple => apple != null,
      Store.google => google != null,
      Store.microsoft => microsoft?.editable ?? false,
    };
    final appleLocales = apple == null
        ? 0
        : {
            ...apple.locales.keys,
            for (final k in draft.newLocales.keys)
              if (k.$1 == Store.apple) k.$2,
          }.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DeskSpace.xl),
      child: Wrap(
        spacing: DeskSpace.md,
        runSpacing: DeskSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          DeskStoreSelector(
            key: mobile
                ? const ValueKey('mobile-listing-stores')
                : const ValueKey('listing-stores'),
            semanticLabel: l.listingStoreMenu,
            selected: shownStore,
            onSelected: (s) => onStore(s),
            options: [
              for (final s in Store.values)
                if (pending.containsKey(s)) storeOption(s)
            ],
          ),
          if (!viewOnly)
            Wrap(
              spacing: DeskSpace.xs,
              runSpacing: DeskSpace.xs,
              children: [
                if (read)
                  TextButton.icon(
                    key: ValueKey('add-locale-${store.name}'),
                    onPressed: () => onAddLocale(store),
                    icon: const Icon(Icons.add, size: DeskSize.smallIcon),
                    label: Text(l.listingAddLocale),
                  ),
                TextButton.icon(
                  key: const ValueKey('listing-import'),
                  onPressed: onImport,
                  icon: const Icon(Icons.file_download_outlined,
                      size: DeskSize.smallIcon),
                  label: Text(l.draftImport),
                ),
                if (store == Store.apple && apple != null && appleLocales > 1)
                  TextButton.icon(
                    key: const ValueKey('copy-urls'),
                    onPressed: () => onCopyUrls(
                        apple,
                        draft,
                        [
                          ...{
                            ...apple.locales.keys,
                            for (final k in draft.newLocales.keys)
                              if (k.$1 == Store.apple) k.$2,
                          }
                        ]..sort()),
                    icon: const Icon(Icons.link, size: DeskSize.smallIcon),
                    label: Text(l.listingCopyUrls),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Lista de idiomas a la izquierda (arriba en un iPhone) y el idioma
/// elegido en el centro.
class ListingLocalePanes extends StatelessWidget {
  const ListingLocalePanes({
    super.key,
    required this.store,
    required this.platform,
    required this.locales,
    required this.fresh,
    required this.values,
    required this.draft,
    required this.validation,
    required this.editable,
    required this.version,
    required this.chosen,
    required this.filter,
    required this.onSelected,
    required this.onFilter,
    required this.onUpdate,
    required this.onDiscardLocale,
    required this.onEditNotes,
    this.viewOnly = false,
  });

  /// Modo consulta: los campos se leen y no hay nada que descartar.
  final bool viewOnly;

  final Store store;
  final String? platform;
  final List<String> locales;
  final Set<String> fresh;
  final Map<ListingField, String> Function(String) values;
  final ListingDraft draft;
  final Map<DraftKey, List<ListingIssue>> validation;
  final bool Function(ListingField) editable;
  final String? version;

  /// El idioma elegido en esta tienda; si ya no está, se ve el primero.
  final String? chosen;
  final ListingLocaleFilter filter;
  final ValueChanged<String> onSelected;
  final ValueChanged<ListingLocaleFilter> onFilter;
  final ListingDraftUpdate onUpdate;
  final ValueChanged<String> onDiscardLocale;

  /// Las novedades se escriben en Versiones.
  final VoidCallback onEditNotes;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final status = {
      for (final loc in locales)
        loc: listingLocaleStatus(
          store: store,
          platform: platform,
          locale: loc,
          values: values(loc),
          draft: draft,
          validation: validation,
          isNew: fresh.contains(loc),
        ),
    };
    final selected = locales.contains(chosen) ? chosen! : locales.first;
    bool keep(String loc) => switch (filter) {
          ListingLocaleFilter.all => true,
          ListingLocaleFilter.changed => status[loc]!.hasChanges,
          ListingLocaleFilter.issues => status[loc]!.hasIssues,
        };
    DeskCellState state(ListingLocaleStatus s) => s.blocking
        ? DeskCellState.problem
        : s.hasIssues
            ? DeskCellState.missing
            : s.hasChanges
                ? DeskCellState.changed
                : DeskCellState.same;
    String? note(ListingLocaleStatus s) {
      final parts = [
        if (s.isNew) l.listingLocaleNoteNew,
        if (s.changes > 0) l.listingLocaleChanges(s.changes),
        if (s.issues > 0) l.listingLocaleIssues(s.issues),
      ];
      return parts.isEmpty ? null : parts.join(' · ');
    }

    final list = KeyedSubtree(
      key: ValueKey('listing-locales-${store.name}'),
      child: DeskLocaleList(
        items: [
          for (final loc in locales)
            if (keep(loc))
              DeskLocaleItem(loc, state(status[loc]!),
                  note: note(status[loc]!)),
        ],
        selected: selected,
        onSelected: (loc) => onSelected(loc),
        searchHint: l.shotsSearchLabel,
        searchKey: ValueKey('listing-locales-search-${store.name}'),
        itemKey: (loc) => ValueKey('locale-header-${store.name}-$loc'),
        header: DeskFilterChips<ListingLocaleFilter>(
          options: [
            DeskFilterOption(
                ListingLocaleFilter.all, l.listingFilterAll, locales.length,
                key: const ValueKey('listing-filter-all')),
            DeskFilterOption(
                ListingLocaleFilter.changed,
                l.listingFilterChanged,
                locales.where((x) => status[x]!.hasChanges).length,
                key: const ValueKey('listing-filter-changed')),
            DeskFilterOption(ListingLocaleFilter.issues, l.listingFilterIssues,
                locales.where((x) => status[x]!.hasIssues).length,
                key: const ValueKey('listing-filter-issues')),
          ],
          selected: filter,
          onSelected: (f) => onFilter(f),
        ),
      ),
    );
    final i = locales.indexOf(selected);
    final centre = ListingLocaleBlock(
      store: store,
      platform: platform,
      locale: selected,
      status: status[selected]!,
      values: values(selected),
      draft: draft,
      validation: validation,
      editable: editable,
      version: version,
      prev: i > 0 ? locales[i - 1] : null,
      next: i < locales.length - 1 ? locales[i + 1] : null,
      onUpdate: onUpdate,
      onDiscardLocale: () => onDiscardLocale(selected),
      onSelected: onSelected,
      onEditNotes: onEditNotes,
      viewOnly: viewOnly,
    );
    final scheme = Theme.of(context).colorScheme;
    Widget card(Widget child) => DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(DeskRadius.md),
          ),
          child: child,
        );
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 760) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            card(DeskCollapsibleGroup(
              key: ValueKey('listing-locales-group-${store.name}'),
              title: l.shotsLocalesTitle,
              subtitle: selected,
              child: list,
            )),
            const SizedBox(height: DeskSpace.md),
            centre,
          ],
        );
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 240, child: card(list)),
        const SizedBox(width: DeskSpace.lg),
        Expanded(child: centre),
      ]);
    });
  }
}

/// El idioma elegido: título con su nombre en la ficha, Anterior y
/// Siguiente, y sus campos en dos grupos según su alcance.
class ListingLocaleBlock extends StatelessWidget {
  const ListingLocaleBlock({
    super.key,
    required this.store,
    required this.platform,
    required this.locale,
    required this.status,
    required this.values,
    required this.draft,
    required this.validation,
    required this.editable,
    required this.version,
    required this.prev,
    required this.next,
    required this.onUpdate,
    required this.onDiscardLocale,
    required this.onSelected,
    required this.onEditNotes,
    this.viewOnly = false,
  });

  /// Modo consulta: los campos se leen y no hay nada que descartar.
  final bool viewOnly;

  final Store store;
  final String? platform;
  final String locale;
  final ListingLocaleStatus status;
  final Map<ListingField, String> values;
  final ListingDraft draft;
  final Map<DraftKey, List<ListingIssue>> validation;
  final bool Function(ListingField) editable;
  final String? version;
  final String? prev;
  final String? next;
  final ListingDraftUpdate onUpdate;
  final VoidCallback onDiscardLocale;
  final ValueChanged<String> onSelected;
  final VoidCallback onEditNotes;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final version = this.version;
    final theme = Theme.of(context);
    DraftKey keyOf(ListingField f) =>
        DraftKey(store: store, platform: platform, locale: locale, field: f);
    // Las novedades se escriben en Versiones; aquí solo se leen.
    Widget whatsNew(ListingField f) => ListingWhatsNewCell(
          key: ValueKey('cell-${store.name}-$locale-${f.name}'),
          label: listingFieldLabel(l, f),
          storeValue: values[f] ?? '',
          draftValue: draft.edits[keyOf(f)]?.value,
          onEdit: viewOnly ? null : onEditNotes,
        );
    Widget cell(ListingField f) => f == ListingField.appleWhatsNew
        ? whatsNew(f)
        : ListingFieldCell(
            key: ValueKey('cell-${store.name}-$locale-${f.name}'),
            label: listingFieldLabel(l, f),
            limit: f.limit,
            storeValue: values[f] ?? '',
            draftValue: draft.edits[keyOf(f)]?.value,
            editable: !viewOnly && editable(f),
            issues: validation[keyOf(f)] ?? const [],
            // Se quita solo al igualar lo que la tienda tiene ahora; la base
            // es la de la primera edición (T012 ve el cambio de la consola).
            onChanged: (v) => onUpdate((d) => d.withEdit(
                keyOf(f), d.edits[keyOf(f)]?.base ?? (values[f] ?? ''), v,
                current: values[f] ?? '')),
            onDiscard: viewOnly
                ? null
                : () => onUpdate((d) => d.discardField(keyOf(f))),
          );

    Widget group(String id, String title, VersionScope scope,
        List<ListingField> fields) {
      final drafts = fields
          .where((f) =>
              draft.edits[keyOf(f)] != null &&
              draft.edits[keyOf(f)]!.value != (values[f] ?? ''))
          .length;
      final issues = [for (final f in fields) ...?validation[keyOf(f)]].length;
      final subtitle = [
        if (drafts > 0) l.listingGroupDrafts(drafts),
        if (issues > 0) l.listingLocaleIssues(issues),
      ].join(' · ');
      return DecoratedBox(
        key: ValueKey('listing-group-$id-${store.name}'),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(DeskRadius.md),
        ),
        child: Padding(
          padding: const EdgeInsets.all(DeskSpace.xs),
          child: DeskCollapsibleGroup(
            title: title,
            subtitle: subtitle.isEmpty ? null : subtitle,
            trailing: [DeskScopeTag(scope: scope, version: version)],
            initiallyExpanded: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final f in fields) cell(f)],
            ),
          ),
        ),
      );
    }

    final fields = ListingField.forStore(store);
    final ofVersion = [
      if (store == Store.apple) ...fields.where(listingFieldOfVersion)
    ];
    final ofListing = [
      for (final f in fields)
        if (!ofVersion.contains(f)) f
    ];
    final warning = DeskStatus.of(context).warning;
    return Column(
      key: ValueKey('locale-${store.name}-$locale'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          key: const ValueKey('listing-locale-header'),
          spacing: DeskSpace.md,
          runSpacing: DeskSpace.xs,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: DeskLocaleName(locale,
                  codeKey: const ValueKey('listing-locale-title'),
                  nameStyle: theme.textTheme.headlineSmall),
            ),
            Wrap(
              spacing: DeskSpace.xs,
              runSpacing: DeskSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (status.isNew)
                  Text(l.listingNewLocaleMark,
                      style: TextStyle(
                          fontWeight: FontWeight.w600, color: warning)),
                if (status.hasChanges && !viewOnly)
                  TextButton(
                      onPressed: onDiscardLocale,
                      child: Text(l.listingDiscardLocale)),
                OutlinedButton.icon(
                  key: const ValueKey('listing-prev'),
                  onPressed: prev == null ? null : () => onSelected(prev!),
                  icon:
                      const Icon(Icons.chevron_left, size: DeskSize.smallIcon),
                  label: Text(l.shotsPrevLocale),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('listing-next'),
                  onPressed: next == null ? null : () => onSelected(next!),
                  icon:
                      const Icon(Icons.chevron_right, size: DeskSize.smallIcon),
                  label: Text(l.shotsNextLocale),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: DeskSpace.md),
        if (ofVersion.isNotEmpty) ...[
          group(
              'version',
              version == null
                  ? l.listingGroupVersionNone
                  : l.listingGroupVersion(version),
              VersionScope.version,
              ofVersion),
          const SizedBox(height: DeskSpace.md),
        ],
        group('listing', l.listingGroupListing, VersionScope.app, ofListing),
      ],
    );
  }
}
