import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_review_pieces.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';

// Piezas de «Versiones» como centro de la versión (rediseño de pantallas,
// fase 4): lista de versiones, una tarjeta por tienda, contenido de la
// versión por idioma e idiomas que piden atención. Solo enseñan lo que ya
// está leído y guardado.

/// Nombre de una plataforma de App Store para la pantalla.
String versionPlatformLabel(String p) => switch (p) {
      'IOS' => 'iOS',
      'MAC_OS' => 'macOS',
      'TV_OS' => 'tvOS',
      'VISION_OS' => 'visionOS',
      _ => p,
    };

String versionStatusLabel(AppLocalizations l, ReleaseStatus s, String? raw) =>
    switch (s) {
      ReleaseStatus.draft => l.versionsStatusDraft,
      ReleaseStatus.inReview => l.versionsStatusInReview,
      ReleaseStatus.rejected => l.versionsStatusRejected,
      ReleaseStatus.readyToRelease => l.versionsStatusReadyToRelease,
      ReleaseStatus.releasing => l.versionsStatusReleasing,
      ReleaseStatus.paused => l.versionsStatusPaused,
      ReleaseStatus.released => l.versionsStatusReleased,
      ReleaseStatus.replaced => l.versionsStatusReplaced,
      ReleaseStatus.other => raw ?? '—',
    };

String versionTrackLabel(AppLocalizations l, String track) => switch (track) {
      'production' => l.versionsTrackProduction,
      'beta' => l.versionsTrackBeta,
      'alpha' => l.versionsTrackAlpha,
      'internal' => l.versionsTrackInternal,
      _ => track,
    };

Color versionStatusColor(BuildContext context, ReleaseStatus s) {
  final scheme = Theme.of(context).colorScheme;
  final status = DeskStatus.of(context);
  return switch (s) {
    ReleaseStatus.released => status.success,
    ReleaseStatus.releasing || ReleaseStatus.readyToRelease => status.info,
    ReleaseStatus.inReview => status.warning,
    ReleaseStatus.paused || ReleaseStatus.rejected => scheme.error,
    _ => scheme.onSurfaceVariant,
  };
}

/// Si una fila es una versión que se está preparando: editable en App Store
/// o borrador en Google Play.
bool versionInPreparation(VersionRow r) =>
    r.apple.any((v) => isEditableState(v.state)) ||
    r.google.any((g) => g.statusKind == ReleaseStatus.draft);

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      );
}

BoxDecoration _cardDecoration(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return BoxDecoration(
    color: scheme.surface,
    border: Border.all(color: scheme.outlineVariant),
    borderRadius: BorderRadius.circular(DeskRadius.md),
  );
}

// ------------------------------------------------------------ Lista

/// Cuántas versiones se ven antes de «Ver las N anteriores».
const kVersionsShown = 5;

/// Lista de versiones: número y una línea de estado por tienda.
class VersionList extends StatelessWidget {
  const VersionList({
    super.key,
    required this.rows,
    required this.selected,
    required this.showApple,
    required this.showGoogle,
    required this.showOlder,
    required this.onSelect,
    required this.onShowOlder,
  });

  final List<VersionRow> rows;
  final VersionRow? selected;
  final bool showApple;
  final bool showGoogle;
  final bool showOlder;
  final ValueChanged<VersionRow> onSelect;
  final VoidCallback onShowOlder;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final visible = showOlder || rows.length <= kVersionsShown
        ? rows
        : [
            for (var i = 0; i < rows.length; i++)
              if (i < kVersionsShown || identical(rows[i], selected)) rows[i]
          ];
    final hidden = rows.length - visible.length;

    Widget line(Store store, List<(ReleaseStatus, String, String)> entries) {
      // (estado, etiqueta, plataforma o pista)
      final text = entries.length == 1
          ? entries.single.$2
          : entries.map((e) => '${e.$3} · ${e.$2}').join(', ');
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: _Dot(versionStatusColor(context, entries.first.$1)),
        ),
        const SizedBox(width: DeskSpace.xs),
        Expanded(
            child: Text('${store.label}: $text',
                style: theme.textTheme.bodySmall)),
      ]);
    }

    return DecoratedBox(
      decoration: _cardDecoration(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: DeskSpace.md, vertical: DeskSpace.sm),
          child: Text(l.versionsListTitle,
              style: theme.textTheme.labelMedium
                  ?.copyWith(color: scheme.onSurfaceVariant)),
        ),
        for (final r in visible) ...[
          Divider(height: 1, color: scheme.outlineVariant),
          Material(
            color: identical(r, selected)
                ? scheme.primaryContainer
                : Colors.transparent,
            child: InkWell(
              key: ValueKey('versions-item-${r.version ?? ''}'),
              onTap: () => onSelect(r),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: DeskSpace.md, vertical: DeskSpace.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.version ?? l.versionsNoName,
                        style: theme.textTheme.titleSmall),
                    if (showApple && r.apple.isNotEmpty)
                      line(Store.apple, [
                        for (final v in r.apple)
                          (
                            v.status,
                            versionStatusLabel(l, v.status, v.state),
                            versionPlatformLabel(v.platform)
                          )
                      ]),
                    if (showGoogle && r.google.isNotEmpty)
                      line(Store.google, [
                        for (final g in r.google)
                          (
                            g.statusKind,
                            versionStatusLabel(l, g.statusKind, g.status),
                            versionTrackLabel(l, g.track)
                          )
                      ]),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (hidden > 0) ...[
          Divider(height: 1, color: scheme.outlineVariant),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.all(DeskSpace.xs),
              child: TextButton(
                key: const ValueKey('versions-show-older'),
                onPressed: onShowOlder,
                child: Text(l.versionsShowOlder(hidden)),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

// ------------------------------------------------------------ Tiendas

/// Una tarjeta por tienda (y por plataforma o pista) de la versión elegida,
/// con lo que enseñaba la tabla: estado, build, tipo de publicación,
/// despliegue, pista, códigos y notas.
class VersionStoreCards extends StatelessWidget {
  const VersionStoreCards({
    super.key,
    required this.row,
    required this.showApple,
    required this.showGoogle,
    required this.canPrepare,
    required this.onPrepare,
  });

  final VersionRow row;
  final bool showApple;
  final bool showGoogle;

  /// Si esta versión es la que abre «Preparar versión».
  final bool canPrepare;
  final VoidCallback onPrepare;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cards = <Widget>[
      if (showApple && row.apple.isEmpty)
        _StoreCard(
          key: const ValueKey('versions-card-apple'),
          store: Store.apple,
          absent: l.versionsNotInStore,
          action: canPrepare
              ? (l.versionsPrepareStore, 'versions-prepare-apple', onPrepare)
              : null,
        ),
      if (showApple)
        for (final v in row.apple)
          _StoreCard(
            key: ValueKey('versions-card-apple-${v.platform}'),
            store: Store.apple,
            suffix: versionPlatformLabel(v.platform),
            status: v.status,
            statusLabel: versionStatusLabel(l, v.status, v.state),
            details: _appleDetails(l, v),
            action: canPrepare && isEditableState(v.state)
                ? (l.edit, 'versions-edit-apple-${v.platform}', onPrepare)
                : null,
          ),
      if (showGoogle && row.google.isEmpty)
        _StoreCard(
          key: const ValueKey('versions-card-google'),
          store: Store.google,
          absent: l.versionsNotInStore,
          action: canPrepare
              ? (l.versionsPrepareStore, 'versions-prepare-google', onPrepare)
              : null,
        ),
      if (showGoogle)
        for (final r in row.google)
          _StoreCard(
            key: ValueKey('versions-card-google-${r.track}'),
            store: Store.google,
            suffix: versionTrackLabel(l, r.track),
            status: r.statusKind,
            statusLabel: versionStatusLabel(l, r.statusKind, r.status),
            details: _googleDetails(l, r),
            action: canPrepare && r.statusKind == ReleaseStatus.draft
                ? (l.edit, 'versions-edit-google-${r.track}', onPrepare)
                : null,
          ),
    ];
    return LayoutBuilder(builder: (context, c) {
      const gap = DeskSpace.md;
      final two = c.maxWidth >= 560;
      final width = two ? (c.maxWidth - gap) / 2 : c.maxWidth;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final card in cards) SizedBox(width: width, child: card)
        ],
      );
    });
  }

  static List<String> _appleDetails(AppLocalizations l, AppleStoreVersion v) =>
      [
        if (v.build != null) l.versionsBuild(v.build!.version),
        if (v.rolloutPercent != null && v.rolloutPercent! < 100)
          l.versionsRollout(v.rolloutPercent!),
        if (v.phasedRelease?.currentDayNumber != null &&
            (v.status == ReleaseStatus.releasing ||
                v.status == ReleaseStatus.paused))
          l.versionsPhasedDay(v.phasedRelease!.currentDayNumber!),
        if (v.status == ReleaseStatus.draft ||
            v.status == ReleaseStatus.inReview ||
            v.status == ReleaseStatus.readyToRelease)
          ...switch (v.releaseType) {
            'MANUAL' => [l.versionsReleaseManual],
            'AFTER_APPROVAL' => [l.versionsReleaseAfterApproval],
            'SCHEDULED' => [l.versionsReleaseScheduled],
            _ => const <String>[],
          },
      ];

  static List<String> _googleDetails(AppLocalizations l, GoogleTrackRelease r) {
    final percent = r.rolloutPercent;
    return [
      if (r.versionCodes.isNotEmpty) l.versionsCodes(r.versionCodes.join(', ')),
      if (percent != null && percent < 100) l.versionsRollout(percent),
      if (r.releaseNotes.isNotEmpty)
        l.versionsNotesCount(r.releaseNotes.length),
    ];
  }
}

class _StoreCard extends StatelessWidget {
  const _StoreCard({
    super.key,
    required this.store,
    this.suffix,
    this.status,
    this.statusLabel,
    this.details = const [],
    this.absent,
    this.action,
  });

  final Store store;

  /// Plataforma o pista, tras el nombre de la tienda.
  final String? suffix;
  final ReleaseStatus? status;
  final String? statusLabel;
  final List<String> details;

  /// Texto si la tienda no tiene esta versión.
  final String? absent;

  /// (texto, clave, acción) del botón de la tarjeta.
  final (String, String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final a = action;
    return DecoratedBox(
      decoration: _cardDecoration(context),
      child: Padding(
        padding: const EdgeInsets.all(DeskSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                  child: DeskStoreLabel(store,
                      suffix: suffix,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700))),
              if (a != null)
                TextButton(
                    key: ValueKey(a.$2), onPressed: a.$3, child: Text(a.$1)),
            ]),
            const SizedBox(height: DeskSpace.xxs),
            if (absent != null)
              Text(absent!, style: muted)
            else
              Row(children: [
                _Dot(versionStatusColor(context, status!)),
                const SizedBox(width: DeskSpace.xs),
                Flexible(
                    child: Text(statusLabel!,
                        style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            if (details.isNotEmpty) Text(details.join(' · '), style: muted),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ Contenido

/// Lo de una tienda en una fila del contenido: alcance y resumen (null si
/// no se sabe).
class VersionContentCell {
  const VersionContentCell(this.scope, this.summary, {this.locales});
  final VersionScope scope;
  final String? summary;

  /// Idiomas de la tienda, si se saben.
  final int? locales;
}

/// Una fila de «Contenido de la versión por idioma».
class VersionContentRow {
  const VersionContentRow({
    required this.id,
    required this.title,
    required this.note,
    this.apple,
    this.google,
    this.action,
  });

  final String id;
  final String title;
  final String note;
  final VersionContentCell? apple;
  final VersionContentCell? google;

  /// (texto, clave, acción); null si no hay a dónde ir.
  final (String, String, VoidCallback)? action;
}

/// Tarjeta «Contenido de la versión por idioma»: por fila, el alcance de
/// cada tienda (de [kVersionScope]), su resumen y a dónde ir.
class VersionContentCard extends StatelessWidget {
  const VersionContentCard(
      {super.key, required this.version, required this.rows});

  final String? version;
  final List<VersionContentRow> rows;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted =
        theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    Widget legend(VersionScope scope, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DeskScopeTag(scope: scope),
            const SizedBox(width: DeskSpace.xxs),
            Flexible(child: Text(text, style: theme.textTheme.bodySmall)),
          ],
        );
    Widget cell(String id, Store store, VersionContentCell c) => Column(
          key: ValueKey('versions-content-$id-${store.name}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DeskStoreLabel(store,
                suffix: c.locales == null
                    ? null
                    : l.versionsLocalesCount(c.locales!),
                style: muted),
            const SizedBox(height: DeskSpace.xxs),
            Wrap(
              spacing: DeskSpace.xs,
              runSpacing: DeskSpace.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DeskScopeTag(scope: c.scope, version: version),
                if (c.summary != null) Text(c.summary!),
              ],
            ),
          ],
        );

    return DecoratedBox(
      key: const ValueKey('versions-content'),
      decoration: _cardDecoration(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.all(DeskSpace.md),
          child: Wrap(
            spacing: DeskSpace.md,
            runSpacing: DeskSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                  version == null
                      ? l.versionsContentTitleNone
                      : l.versionsContentTitle(version!),
                  style: theme.textTheme.titleMedium),
              legend(VersionScope.version, l.versionsLegendVersion),
              legend(VersionScope.app, l.versionsLegendListing),
            ],
          ),
        ),
        for (final r in rows) ...[
          Divider(height: 1, color: scheme.outlineVariant),
          Padding(
            padding: const EdgeInsets.all(DeskSpace.md),
            child: LayoutBuilder(builder: (context, c) {
              final name = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.title,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(r.note, style: muted),
                ],
              );
              final a = r.action;
              final button = a == null
                  ? null
                  : OutlinedButton(
                      key: ValueKey(a.$2), onPressed: a.$3, child: Text(a.$1));
              final cells = [
                if (r.apple != null) cell(r.id, Store.apple, r.apple!),
                if (r.google != null) cell(r.id, Store.google, r.google!),
              ];
              if (c.maxWidth < 640) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    name,
                    for (final x in cells) ...[
                      const SizedBox(height: DeskSpace.xs),
                      x,
                    ],
                    if (button != null) ...[
                      const SizedBox(height: DeskSpace.xs),
                      button,
                    ],
                  ],
                );
              }
              return Row(children: [
                Expanded(flex: 3, child: name),
                for (final x in cells) ...[
                  const SizedBox(width: DeskSpace.md),
                  Expanded(flex: 3, child: x),
                ],
                const SizedBox(width: DeskSpace.md),
                SizedBox(
                  width: 160,
                  child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: button ?? const SizedBox.shrink()),
                ),
              ]);
            }),
          ),
        ],
      ]),
    );
  }
}

// ------------------------------------------------------------ Atención

/// Tarjeta «Idiomas que piden atención»: un idioma por fila con lo que le
/// pasa en cada tienda y «Abrir».
class VersionAttentionCard extends StatelessWidget {
  const VersionAttentionCard(
      {super.key, required this.items, required this.onOpen});

  final List<VersionShotsAttention> items;
  final void Function(String locale, Store store) onOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final warning = DeskStatus.of(context).warning;
    final byLocale = <String, List<VersionShotsAttention>>{};
    for (final a in items) {
      byLocale.putIfAbsent(a.locale, () => []).add(a);
    }
    return DecoratedBox(
      key: const ValueKey('versions-attention'),
      decoration: _cardDecoration(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.all(DeskSpace.md),
          child: Text('${l.versionsAttentionTitle} · ${byLocale.length}',
              style: theme.textTheme.titleMedium),
        ),
        for (final e in byLocale.entries) ...[
          Divider(height: 1, color: scheme.outlineVariant),
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: DeskSpace.md, vertical: DeskSpace.xs),
            child: Wrap(
              spacing: DeskSpace.md,
              runSpacing: DeskSpace.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 120,
                  child: Text(e.key,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                for (final a in e.value)
                  Text(
                    '${a.store.label}: ${[
                      if (a.missing > 0) l.versionsAttentionMissing(a.missing),
                      if (a.problems > 0)
                        l.versionsAttentionProblems(a.problems),
                    ].join(' · ')}',
                    style: TextStyle(
                        color: a.problems > 0 ? scheme.error : warning),
                  ),
                TextButton(
                  key: ValueKey('versions-attention-${e.key}'),
                  onPressed: () => onOpen(e.key, e.value.first.store),
                  child: Text(l.versionsAttentionOpen),
                ),
              ],
            ),
          ),
        ],
      ]),
    );
  }
}
