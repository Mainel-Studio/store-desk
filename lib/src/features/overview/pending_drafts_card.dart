import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../apps/app_icon.dart';

// «Pendiente de aplicar» (Resumen de todas las apps) y «Pendiente en esta
// app» (Resumen de una app), rediseño de pantallas, fase 6. Solo con lo
// guardado en este equipo (`pendingDrafts`); «Abrir» pide al marco la
// sección de la app donde se aplica.

/// Nombre corto del tipo de borrador, para su etiqueta.
String pendingDraftKindLabel(AppLocalizations l, PendingDraftKind kind) =>
    switch (kind) {
      PendingDraftKind.texts => l.pendingKindTexts,
      PendingDraftKind.screenshots => l.pendingKindScreenshots,
      PendingDraftKind.release => l.pendingKindRelease,
      PendingDraftKind.games => l.navGames,
      PendingDraftKind.pages => l.navPages,
    };

/// Una línea con lo que falta por aplicar de [d]: «App Store: 2 idiomas,
/// 3 campos · versión 2.4.0 nueva».
String pendingDraftSummary(AppLocalizations l, PendingDraft d) {
  final stores = [
    for (final s in Store.values)
      if (d.stores.contains(s)) s.label
  ].join(', ');
  String withStores(String text) => stores.isEmpty ? text : '$stores: $text';
  switch (d.kind) {
    case PendingDraftKind.texts:
      final parts = [
        if (d.locales > 0)
          [
            l.listingPendingLocales(d.locales),
            if (d.fields > 0) l.listingPendingFields(d.fields),
          ].join(', '),
        if (d.version != null) l.listingPendingVersion(d.version!),
      ];
      return withStores(parts.join(' · '));
    case PendingDraftKind.screenshots:
      return withStores([
        l.shotsPendingLocales(d.locales),
        l.shotsPendingSlots(d.slots),
        if (d.images > 0) l.shotsPendingImages(d.images),
      ].join(', '));
    case PendingDraftKind.release:
      final text = l.pendingReleaseSummary(d.version ?? '');
      return stores.isEmpty ? text : '$text: $stores';
    case PendingDraftKind.games:
      return withStores(l.gamesPendingItems(d.items));
    case PendingDraftKind.pages:
      return withStores(l.pagesPending(d.items));
  }
}

/// Abre la sección de la app de [d] donde se aplica: Textos, Capturas e
/// imágenes o Versiones.
void openPendingDraft(WidgetRef ref, PendingDraft d) {
  if (ref.read(selectedAppProvider)?.id != d.appId) {
    selectAppAndProduct(ref, d.appId, null);
  }
  switch (d.kind) {
    case PendingDraftKind.texts:
      ref.read(openTextsRequestProvider.notifier).value++;
    case PendingDraftKind.screenshots:
      openScreenshots(ref);
    case PendingDraftKind.release:
      ref.read(openVersionsRequestProvider.notifier).value++;
    case PendingDraftKind.games:
      ref.read(openGamesRequestProvider.notifier).value++;
    case PendingDraftKind.pages:
      ref.read(openPagesRequestProvider.notifier).value++;
  }
}

/// Tarjeta de lo pendiente. Sin [appId], de todas las apps, con el nombre
/// de cada una; con él, solo de esa app. No se ve si no hay nada.
class PendingDraftsCard extends ConsumerWidget {
  const PendingDraftsCard({super.key, this.appId});

  final String? appId;

  /// Por debajo de este ancho cada borrador ocupa varias líneas.
  static const stackBelow = 520.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(localDataProvider).value;
    if (data == null) return const SizedBox.shrink();
    final drafts = pendingDrafts(data, appId: appId);
    if (drafts.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final theme = Theme.of(context);
    final apps = {for (final a in data.apps) a.id: a};
    return Column(
      key: const ValueKey('pending-drafts'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              DeskSpace.xxs, 0, DeskSpace.xxs, DeskSpace.xs),
          child: Wrap(
            spacing: DeskSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                    appId == null ? l.pendingDraftsTitle : l.pendingAppTitle,
                    style: theme.textTheme.titleSmall),
              ),
              if (appId == null)
                Text(l.pendingDraftsCount(drafts.length),
                    style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(DeskRadius.lg),
          child: ColoredBox(
            color: theme.colorScheme.surfaceContainer,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, d) in drafts.indexed) ...[
                  if (i > 0)
                    const Divider(
                        height: 1, indent: DeskSpace.md, endIndent: 0),
                  _PendingRow(
                    key: ValueKey('pending-${d.appId}-${d.kind.name}'),
                    draft: d,
                    app: appId == null ? apps[d.appId] : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PendingRow extends ConsumerWidget {
  const _PendingRow({super.key, required this.draft, this.app});

  final PendingDraft draft;

  /// La app, para nombrarla; null en el Resumen de esa app.
  final LinkedApp? app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final kind = pendingDraftKindLabel(l, draft.kind);
    final named = app;
    final name = named == null
        ? null
        : Row(mainAxisSize: MainAxisSize.min, children: [
            AppIconView(app: named, size: 20),
            const SizedBox(width: DeskSpace.xs),
            Flexible(
              child: Text(named.name,
                  overflow: TextOverflow.ellipsis,
                  style: DeskType.semibold(13)),
            ),
          ]);
    final tag = DeskStatusPill(state: DeskCellState.changed, label: kind);
    final summary = Text(pendingDraftSummary(l, draft),
        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13));
    final open = Semantics(
      label: named == null
          ? l.pendingOpenKind(kind)
          : l.pendingOpenLabel(kind, named.name),
      excludeSemantics: true,
      button: true,
      child: TextButton(
        key: ValueKey('pending-open-${draft.appId}-${draft.kind.name}'),
        onPressed: () => openPendingDraft(ref, draft),
        child: Text(l.pendingOpen),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: DeskSpace.md, vertical: DeskSpace.xs),
      child: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < PendingDraftsCard.stackBelow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                if (name != null) ...[
                  Flexible(child: name),
                  const SizedBox(width: DeskSpace.xs),
                ],
                tag,
              ]),
              const SizedBox(height: DeskSpace.xxs),
              summary,
              Align(alignment: AlignmentDirectional.centerEnd, child: open),
            ],
          );
        }
        return Row(children: [
          if (name != null) ...[
            SizedBox(
                width: 180,
                child: Align(
                    alignment: AlignmentDirectional.centerStart, child: name)),
            const SizedBox(width: DeskSpace.sm),
          ],
          SizedBox(
            width: 96,
            child:
                Align(alignment: AlignmentDirectional.centerStart, child: tag),
          ),
          const SizedBox(width: DeskSpace.sm),
          Expanded(child: summary),
          const SizedBox(width: DeskSpace.sm),
          open,
        ]);
      }),
    );
  }
}
