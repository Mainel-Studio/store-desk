import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'prepare_release.dart';
import 'screenshots_panel.dart';
import 'versions_overview.dart';

export 'versions_overview.dart' show versionPlatformLabel;

/// «Versiones» de una app (spec gestion-de-versiones, fase 1; rediseño de
/// pantallas, fase 4): a la izquierda la lista de versiones de App Store y
/// Google Play agrupadas por número; a la derecha, la versión elegida con una
/// tarjeta por tienda, su contenido por idioma y los idiomas que piden
/// atención. Prepara, pero nunca envía a revisión ni publica.
class VersionsPage extends ConsumerStatefulWidget {
  const VersionsPage({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<VersionsPage> createState() => _VersionsPageState();
}

class _VersionsPageState extends ConsumerState<VersionsPage> {
  LinkedApp get app => widget.app;
  bool get _hasApple => app.appleAppId != null;
  bool get _hasGoogle => app.googlePackage?.isNotEmpty ?? false;

  /// Plataforma de App Store que se ve; null: todas.
  String? _platform;

  /// Si se ve el panel «Preparar versión» (fase 2).
  bool _preparing = false;

  /// Si se ve el panel «Capturas» (fase 5) y con qué se abre.
  bool _shots = false;
  String? _shotsKind;
  String? _shotsLocale;
  Store? _shotsStore;

  /// Versión elegida en la lista; sin elegir, la que se prepara o la más
  /// nueva.
  bool _picked = false;
  String? _pickedVersion;

  /// Se ven también las versiones antiguas.
  bool _showOlder = false;

  void _reload() {
    ref.invalidate(appleVersionsProvider(app.id));
    ref.invalidate(googleTracksProvider(app.id));
    ref.invalidate(appleShotsProvider);
    ref.invalidate(appleListingProvider);
    ref.invalidate(googleListingProvider);
    ref.invalidate(googleShotsProvider);
  }

  void _openShots({String? kind, String? locale, Store? store}) => setState(() {
        _shots = true;
        _shotsKind = kind;
        _shotsLocale = locale;
        _shotsStore = store;
      });

  void _prepare() => setState(() => _preparing = true);

  void _goTexts() => ref.read(openTextsRequestProvider.notifier).state++;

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
          linked: _hasApple, connected: ref.watch(ascClientProvider) != null),
      ..._storeNotices(Store.google, google, (s) => s.googleError,
          linked: _hasGoogle, connected: ref.watch(playClientProvider) != null),
      if (g?.cacheError != null)
        _Notice(l.versionsCacheError(errorText(l, g!.cacheError!)),
            warning: true),
      if (g?.googleReadAt != null) _readAt(g!.googleReadAt!),
    ];

    if (_shots) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeskPageHeader(title: l.navVersions, subtitle: l.versionsSubtitle),
          Expanded(
            child: ScreenshotsPanel(
              app: app,
              initialKind: _shotsKind,
              initialLocale: _shotsLocale,
              initialStore: _shotsStore,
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
          DeskPageHeader(title: l.navVersions, subtitle: l.versionsSubtitle),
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

    final defaultRow =
        rows.where(versionInPreparation).firstOrNull ?? rows.firstOrNull;
    final selected = _picked
        ? rows.where((r) => r.version == _pickedVersion).firstOrNull ??
            defaultRow
        : defaultRow;
    final suggested = _suggestedVersion(rows);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(
          title: l.navVersions,
          subtitle: l.versionsSubtitle,
          actions: [
            TextButton.icon(
              key: const ValueKey('versions-reload'),
              onPressed: loading ? null : _reload,
              icon: const Icon(Icons.refresh, size: DeskSize.smallIcon),
              label: Text(l.versionsReload),
            ),
            FilledButton.icon(
              key: const ValueKey('versions-prepare'),
              onPressed: _prepare,
              icon: const Icon(Icons.edit_note, size: DeskSize.smallIcon),
              label: Text(l.versionsPrepareNew),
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
                  child: Wrap(
                      spacing: DeskSpace.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // El filtro es solo de App Store: lo dice su etiqueta.
                        const DeskStoreLabel(Store.apple),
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
              else ...[
                if (rows.isEmpty) _Notice(l.versionsEmpty),
                _body(
                  rows: rows,
                  selected: selected,
                  current: selected != null && identical(selected, defaultRow),
                  suggested: suggested,
                  applePlatform: platform ?? platforms.firstOrNull,
                  appleRead: a != null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Lista a la izquierda (arriba en un iPhone) y la versión elegida.
  Widget _body({
    required List<VersionRow> rows,
    required VersionRow? selected,
    required bool current,
    required String suggested,
    required String? applePlatform,
    required bool appleRead,
  }) {
    final detail = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected != null) ...[
          VersionStoreCards(
            row: selected,
            showApple: _hasApple,
            showGoogle: _hasGoogle,
            canPrepare:
                selected.version != null && selected.version == suggested,
            onPrepare: _prepare,
          ),
          const SizedBox(height: DeskSpace.lg),
        ],
        ..._content(selected, current,
            applePlatform: applePlatform, appleRead: appleRead),
      ],
    );
    if (rows.isEmpty) return detail;
    final list = VersionList(
      rows: rows,
      selected: selected,
      showApple: _hasApple,
      showGoogle: _hasGoogle,
      showOlder: _showOlder,
      onSelect: (r) => setState(() {
        _picked = true;
        _pickedVersion = r.version;
      }),
      onShowOlder: () => setState(() => _showOlder = true),
    );
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 760) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [list, const SizedBox(height: DeskSpace.lg), detail],
        );
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 280, child: list),
        const SizedBox(width: DeskSpace.lg),
        Expanded(child: detail),
      ]);
    });
  }

  /// «Contenido de la versión por idioma» e «Idiomas que piden atención».
  /// Las cifras solo salen en la versión que se prepara (o la más nueva) y
  /// con lo ya leído: App Store se lee aquí (solo lectura); Google Play no,
  /// porque leer sus capturas o su ficha abre una edición, así que de Google
  /// solo se mira el borrador local y las notas del lanzamiento ya leídas.
  List<Widget> _content(VersionRow? selected, bool current,
      {required String? applePlatform, required bool appleRead}) {
    if (!_hasApple && !_hasGoogle) return const [];
    final l = context.l10n;
    final version = selected?.version;
    final local = ref.watch(localDataProvider).valueOrNull;
    final shots = local?.screenshots[app.id] ?? AppScreenshots();
    final texts = local?.listingDrafts[app.id] ?? ListingDraft();
    final release = local?.releaseDrafts[app.id];

    AppleShotsState? appleShots;
    AppleListingSnapshot? appleListing;
    if (_hasApple && appleRead) {
      final s =
          ref.watch(appleShotsProvider((app.id, applePlatform))).valueOrNull;
      final t = ref
          .watch(appleListingProvider((app.id, applePlatform)))
          .valueOrNull
          ?.apple;
      // Solo valen si son de esta versión.
      if (current && version != null && s?.versionString == version) {
        appleShots = s;
      }
      final tv = t?.editableVersion ?? t?.liveVersion;
      if (current && version != null && tv?.versionString == version) {
        appleListing = t;
      }
    }
    final appleLocales =
        appleShots?.localeIds.length ?? appleListing?.locales.length;

    String pending(VersionTextsSummary s) => s.draftFields == 0
        ? l.versionsSummaryNoDraft
        : l.versionsSummaryDraftFields(s.draftFields);

    String shotsText(VersionShotsSummary s) => [
          if (s.read) ...[
            l.versionsSummaryComplete(s.complete, s.locales),
            if (s.changed > 0) l.versionsSummaryChanged(s.changed),
          ] else
            s.withDraft == 0
                ? l.versionsSummaryNoDraft
                : l.versionsSummaryDraftLocales(s.withDraft),
          if (s.problems > 0) l.versionsSummaryProblems(s.problems),
        ].join(' · ');

    VersionContentCell? appleCell(VersionDatum d, String? summary) => _hasApple
        ? VersionContentCell(kVersionScope[d]!.$1, current ? summary : null,
            locales: current ? appleLocales : null)
        : null;
    VersionContentCell? googleCell(VersionDatum d, String? summary) =>
        _hasGoogle ? VersionContentCell(kVersionScope[d]!.$2, summary) : null;

    // Novedades.
    final whatsNew = versionTextsSummary(texts, {ListingField.appleWhatsNew},
        apple: appleListing);
    final appleWhatsNew = whatsNew.withText == null
        ? pending(whatsNew)
        : [
            l.versionsSummaryWithText(whatsNew.withText!, whatsNew.locales!),
            if (whatsNew.draftFields > 0) pending(whatsNew),
          ].join(' · ');
    final notes = selected?.google
        .where((r) => r.releaseNotes.isNotEmpty)
        .firstOrNull
        ?.releaseNotes;
    final draftNotes = current &&
            release != null &&
            release.google &&
            release.versionString == version
        ? release.googleNotes.length
        : 0;
    final googleWhatsNew = [
      if (notes != null) l.versionsNotesCount(notes.length),
      if (draftNotes > 0) l.versionsSummaryDraftLocales(draftNotes),
    ].join(' · ');

    String shotsSummary(Store store, VersionShotKind kind) =>
        shotsText(versionShotsSummary(shots, store, kind,
            apple: store == Store.apple ? appleShots : null));

    final appleTexts = versionTextsSummary(
        texts, {ListingField.appleDescription, ListingField.appleKeywords});
    final googleTexts = versionTextsSummary(texts, {
      ListingField.googleFullDescription,
      ListingField.googleShortDescription,
    });

    final rows = [
      VersionContentRow(
        id: 'whatsNew',
        title: l.versionsRowWhatsNew,
        note: l.versionsRowWhatsNewNote,
        apple: appleCell(VersionDatum.whatsNew, appleWhatsNew),
        google: googleCell(VersionDatum.whatsNew,
            googleWhatsNew.isEmpty ? null : googleWhatsNew),
        action: (l.versionsGoTexts, 'versions-go-texts-whatsnew', _goTexts),
      ),
      VersionContentRow(
        id: 'shots',
        title: l.versionsRowShots,
        note: l.versionsRowShotsNote,
        apple: appleCell(VersionDatum.screenshots,
            shotsSummary(Store.apple, VersionShotKind.screenshots)),
        google: googleCell(
            VersionDatum.screenshots,
            current
                ? shotsSummary(Store.google, VersionShotKind.screenshots)
                : null),
        action: (l.versionsOpenShots, 'versions-screenshots', _openShots),
      ),
      VersionContentRow(
        id: 'promo',
        title: l.versionsRowPromo,
        note: l.versionsRowPromoNote,
        apple: appleCell(VersionDatum.screenshots,
            shotsSummary(Store.apple, VersionShotKind.promo)),
        google: googleCell(VersionDatum.screenshots,
            current ? shotsSummary(Store.google, VersionShotKind.promo) : null),
        action: (
          l.versionsOpenPromo,
          'versions-promo',
          () => _openShots(kind: _hasGoogle ? 'featureGraphic' : kAppleHeader),
        ),
      ),
      VersionContentRow(
        id: 'texts',
        title: l.versionsRowTexts,
        note: l.versionsRowTextsNote,
        apple: appleCell(VersionDatum.description, pending(appleTexts)),
        google: googleCell(
            VersionDatum.description, current ? pending(googleTexts) : null),
        action: (l.versionsGoTexts, 'versions-go-texts', _goTexts),
      ),
    ];

    final attention = current
        ? versionShotsAttention(
            shots,
            {
              if (_hasApple) Store.apple,
              if (_hasGoogle) Store.google,
            },
            apple: appleShots)
        : const <VersionShotsAttention>[];

    return [
      VersionContentCard(version: version, rows: rows),
      if (attention.isNotEmpty) ...[
        const SizedBox(height: DeskSpace.lg),
        VersionAttentionCard(
          items: attention,
          onOpen: (locale, store) => _openShots(locale: locale, store: store),
        ),
      ],
    ];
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
