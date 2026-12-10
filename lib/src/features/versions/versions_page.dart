import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'prepare_release.dart';
import 'screenshots_panel.dart';

/// «Versiones» de una app (spec gestion-de-versiones, fase 1): las versiones
/// de App Store y los lanzamientos de Google Play agrupados por número, con
/// su estado, build y despliegue. Solo lee.
class VersionsPage extends ConsumerStatefulWidget {
  const VersionsPage({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<VersionsPage> createState() => _VersionsPageState();
}

class _VersionsPageState extends ConsumerState<VersionsPage> {
  LinkedApp get app => widget.app;

  /// Plataforma de App Store que se ve; null: todas.
  String? _platform;

  /// Si se ve el panel «Preparar versión» (fase 2).
  bool _preparing = false;

  /// Si se ve el panel «Capturas» (fase 5).
  bool _shots = false;

  void _reload() {
    ref.invalidate(appleVersionsProvider(app.id));
    ref.invalidate(googleTracksProvider(app.id));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final apple = ref.watch(appleVersionsProvider(app.id));
    final google = ref.watch(googleTracksProvider(app.id));
    final loading = apple.isLoading || google.isLoading;
    final a = apple.valueOrNull;
    final g = google.valueOrNull;
    final platforms = a?.applePlatforms ?? const <String>[];
    final platform = platforms.contains(_platform) ? _platform : null;
    final rows = buildVersionRows(
      apple: a?.apple ?? const [],
      google: g?.google?.releases ?? const [],
      applePlatform: platform,
    );

    final notices = <Widget>[
      ..._storeNotices(Store.apple, apple, (s) => s.appleError,
          linked: app.appleAppId != null,
          connected: ref.watch(ascClientProvider) != null),
      ..._storeNotices(Store.google, google, (s) => s.googleError,
          linked: app.googlePackage?.isNotEmpty ?? false,
          connected: ref.watch(playClientProvider) != null),
      if (g?.cacheError != null)
        _Notice(l.versionsCacheError(errorText(l, g!.cacheError!)),
            warning: true),
      if (g?.googleReadAt != null) _readAt(g!.googleReadAt!),
    ];

    if (_shots) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeskPageHeader(title: l.navVersions, subtitle: l.versionsReadOnly),
          Expanded(
            child: ScreenshotsPanel(
              app: app,
              onClose: () => setState(() => _shots = false),
            ),
          ),
        ],
      );
    }

    if (_preparing) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeskPageHeader(title: l.navVersions, subtitle: l.versionsReadOnly),
          Expanded(
            child: PrepareReleasePanel(
              app: app,
              suggestedVersion: _suggestedVersion(rows),
              onClose: () => setState(() => _preparing = false),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(
          title: l.navVersions,
          subtitle: l.versionsReadOnly,
          actions: [
            FilledButton.icon(
              key: const ValueKey('versions-prepare'),
              onPressed: () => setState(() => _preparing = true),
              icon: const Icon(Icons.edit_note, size: DeskSize.smallIcon),
              label: Text(l.versionsPrepare),
            ),
            OutlinedButton.icon(
              key: const ValueKey('versions-screenshots'),
              onPressed: () => setState(() => _shots = true),
              icon: const Icon(Icons.photo_library_outlined,
                  size: DeskSize.smallIcon),
              label: Text(l.versionsScreenshots),
            ),
            TextButton.icon(
              key: const ValueKey('versions-reload'),
              onPressed: loading ? null : _reload,
              icon: const Icon(Icons.refresh, size: DeskSize.smallIcon),
              label: Text(l.versionsReload),
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, DeskSpace.sm, DeskSpace.xl, DeskSpace.xl),
            children: [
              ...notices,
              if (platforms.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: DeskSpace.md),
                  child: Wrap(spacing: DeskSpace.xs, children: [
                    ChoiceChip(
                      label: Text(l.versionsPlatformAll),
                      selected: platform == null,
                      onSelected: (_) => setState(() => _platform = null),
                    ),
                    for (final p in platforms)
                      ChoiceChip(
                        label: Text(versionPlatformLabel(p)),
                        selected: platform == p,
                        onSelected: (_) => setState(() => _platform = p),
                      ),
                  ]),
                ),
              if (loading && rows.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(DeskSpace.xl),
                    child: Center(child: CircularProgressIndicator()))
              else if (rows.isEmpty)
                _Notice(l.versionsEmpty)
              else
                _VersionsTable(
                  rows: rows,
                  showApple: app.appleAppId != null,
                  showGoogle: app.googlePackage?.isNotEmpty ?? false,
                ),
              const SizedBox(height: DeskSpace.xl),
              const _ScopeCard(),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _storeNotices(
    Store store,
    AsyncValue<ReleaseSnapshots> v,
    Object? Function(ReleaseSnapshots) error, {
    required bool linked,
    required bool connected,
  }) {
    final l = context.l10n;
    if (!linked) return const [];
    if (!connected) {
      return [_Notice('${store.label}: ${l.listingNotConnected}')];
    }
    final data = v.valueOrNull;
    final e = v.hasError ? v.error : (data == null ? null : error(data));
    if (e == null) return const [];
    return [
      _Notice(l.versionsStoreError(store.label, errorText(l, e)), error: true)
    ];
  }

  /// La más alta si App Store aún la tiene en preparación; si no, la
  /// siguiente (1.4.2 -> 1.4.3).
  String _suggestedVersion(List<VersionRow> rows) {
    final top = rows.where((r) => r.version != null).firstOrNull;
    if (top == null) return '';
    if (top.apple.any((v) => isEditableState(v.state))) return top.version!;
    return nextVersionString(top.version!);
  }

  Widget _readAt(DateTime at) {
    final m = MaterialLocalizations.of(context);
    final local = at.toLocal();
    return _Notice(
        '${Store.google.label}: ${context.l10n.listingGoogleReadAt('${m.formatShortDate(local)} ${m.formatTimeOfDay(TimeOfDay.fromDateTime(local))}')}');
  }
}

/// Nombre de una plataforma de App Store para la pantalla.
String versionPlatformLabel(String p) => switch (p) {
      'IOS' => 'iOS',
      'MAC_OS' => 'macOS',
      'TV_OS' => 'tvOS',
      'VISION_OS' => 'visionOS',
      _ => p,
    };

String _statusLabel(AppLocalizations l, ReleaseStatus s, String? raw) =>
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

String _trackLabel(AppLocalizations l, String track) => switch (track) {
      'production' => l.versionsTrackProduction,
      'beta' => l.versionsTrackBeta,
      'alpha' => l.versionsTrackAlpha,
      'internal' => l.versionsTrackInternal,
      _ => track,
    };

Color _statusColor(BuildContext context, ReleaseStatus s) {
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

/// Una fila por número de versión y una columna por tienda.
class _VersionsTable extends StatelessWidget {
  const _VersionsTable(
      {required this.rows, required this.showApple, required this.showGoogle});
  final List<VersionRow> rows;
  final bool showApple;
  final bool showGoogle;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final head = Theme.of(context)
        .textTheme
        .labelMedium
        ?.copyWith(color: scheme.onSurfaceVariant);
    Widget cell(Widget child, {int flex = 3}) => Expanded(
        flex: flex,
        child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: DeskSpace.xs, vertical: DeskSpace.sm),
            child: child));
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(DeskRadius.md),
      ),
      child: Column(children: [
        Row(children: [
          cell(Text(l.versionsColVersion, style: head), flex: 2),
          if (showApple) cell(Text(Store.apple.label, style: head)),
          if (showGoogle) cell(Text(Store.google.label, style: head)),
        ]),
        for (final r in rows) ...[
          Divider(height: 1, color: scheme.outlineVariant),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            cell(
                Text(r.version ?? l.versionsNoName,
                    style: Theme.of(context).textTheme.titleSmall),
                flex: 2),
            if (showApple)
              cell(Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final v in r.apple) _AppleEntry(v)],
              )),
            if (showGoogle)
              cell(Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final g in r.google) _GoogleEntry(g)],
              )),
          ]),
        ],
      ]),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine(this.status, this.label, this.prefix);
  final ReleaseStatus status;
  final String label;
  final String? prefix;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(context, status);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
      const SizedBox(width: DeskSpace.xs),
      Flexible(
          child: Text(prefix == null ? label : '$prefix · $label',
              style: const TextStyle(fontWeight: FontWeight.w600))),
    ]);
  }
}

class _AppleEntry extends StatelessWidget {
  const _AppleEntry(this.v);
  final AppleStoreVersion v;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted =
        TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final details = <String>[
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
    return Padding(
      padding: const EdgeInsets.only(bottom: DeskSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _StatusLine(v.status, _statusLabel(l, v.status, v.state),
            versionPlatformLabel(v.platform)),
        if (details.isNotEmpty) Text(details.join(' · '), style: muted),
      ]),
    );
  }
}

class _GoogleEntry extends StatelessWidget {
  const _GoogleEntry(this.r);
  final GoogleTrackRelease r;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted =
        TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final percent = r.rolloutPercent;
    final details = <String>[
      if (r.versionCodes.isNotEmpty) l.versionsCodes(r.versionCodes.join(', ')),
      if (percent != null && percent < 100) l.versionsRollout(percent),
      if (r.releaseNotes.isNotEmpty)
        l.versionsNotesCount(r.releaseNotes.length),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: DeskSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _StatusLine(r.statusKind, _statusLabel(l, r.statusKind, r.status),
            _trackLabel(l, r.track)),
        if (details.isNotEmpty) Text(details.join(' · '), style: muted),
      ]),
    );
  }
}

/// Tabla fija de qué es de la versión y qué es de toda la app (CA-6).
class _ScopeCard extends StatelessWidget {
  const _ScopeCard();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    String datum(VersionDatum d) => switch (d) {
          VersionDatum.binary => l.versionsDatumBinary,
          VersionDatum.whatsNew => l.versionsDatumWhatsNew,
          VersionDatum.description => l.versionsDatumDescription,
          VersionDatum.keywords => l.versionsDatumKeywords,
          VersionDatum.nameAndSubtitle => l.versionsDatumNameAndSubtitle,
          VersionDatum.screenshots => l.versionsDatumScreenshots,
          VersionDatum.reviewDetails => l.versionsDatumReviewDetails,
          VersionDatum.rollout => l.versionsDatumRollout,
        };
    Widget scope(VersionScope s) {
      final (text, color) = switch (s) {
        VersionScope.version => (l.versionsScopeVersion, scheme.primary),
        VersionScope.app => (
            l.versionsScopeApp,
            DeskStatus.of(context).warning
          ),
        VersionScope.none => (l.versionsScopeNone, scheme.onSurfaceVariant),
      };
      return Text(text, style: TextStyle(color: color));
    }

    final head = Theme.of(context)
        .textTheme
        .labelMedium
        ?.copyWith(color: scheme.onSurfaceVariant);
    TableRow row(List<Widget> cells) => TableRow(children: [
          for (final c in cells)
            Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: DeskSpace.xxs, horizontal: DeskSpace.xs),
                child: c),
        ]);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(DeskRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(DeskSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.versionsScopeTitle,
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: DeskSpace.xxs),
          Text(l.versionsScopeHelp,
              style: TextStyle(color: scheme.onSurfaceVariant)),
          const SizedBox(height: DeskSpace.sm),
          Table(
            columnWidths: const {
              0: FlexColumnWidth(2),
              1: FlexColumnWidth(1.4),
              2: FlexColumnWidth(1.4),
            },
            children: [
              row([
                const SizedBox.shrink(),
                Text(Store.apple.label, style: head),
                Text(Store.google.label, style: head),
              ]),
              for (final e in kVersionScope.entries)
                row([Text(datum(e.key)), scope(e.value.$1), scope(e.value.$2)]),
            ],
          ),
        ]),
      ),
    );
  }
}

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
