import '../core/local_data.dart';
import '../core/models.dart';
import 'screenshot_status.dart';

// Borradores locales por aplicar, por app (rediseño de pantallas, fase 6).
// Solo leen lo guardado en este equipo; no miran la tienda ni cambian lo que
// se simula o se aplica. Precios no está: no guarda borrador, lo propuesto se
// calcula al abrir la pantalla con los ajustes del producto.

/// Tipo de borrador local.
enum PendingDraftKind {
  /// Textos de la ficha (`ListingDraft`).
  texts,

  /// Capturas e imágenes (`AppScreenshots.draft`).
  screenshots,

  /// Versión en preparación (`ReleaseDraft`).
  release,

  /// Logros y leaderboards (`GameDraft`).
  games,

  /// Páginas personalizadas (`PagesDraft`).
  pages,
}

/// Un borrador sin aplicar de una app, con sus cifras cortas.
class PendingDraft {
  const PendingDraft({
    required this.appId,
    required this.kind,
    this.stores = const {},
    this.locales = 0,
    this.fields = 0,
    this.newLocales = 0,
    this.slots = 0,
    this.images = 0,
    this.items = 0,
    this.version,
  });

  final String appId;
  final PendingDraftKind kind;

  /// Tiendas a las que iría.
  final Set<Store> stores;

  /// Idiomas tocados (textos, contando cada tienda aparte; capturas).
  final int locales;

  /// Campos de texto cambiados.
  final int fields;

  /// Idiomas que se añadirían a la ficha.
  final int newLocales;

  /// Ranuras de capturas cambiadas.
  final int slots;

  /// Imágenes distintas en el borrador de capturas.
  final int images;

  /// Logros, leaderboards y grupos cambiados (o su orden), o páginas.
  final int items;

  /// Versión: la que se prepara, o la que se crearía desde Textos.
  final String? version;

  @override
  bool operator ==(Object other) =>
      other is PendingDraft &&
      other.appId == appId &&
      other.kind == kind &&
      other.stores.length == stores.length &&
      other.stores.containsAll(stores) &&
      other.locales == locales &&
      other.fields == fields &&
      other.newLocales == newLocales &&
      other.slots == slots &&
      other.images == images &&
      other.items == items &&
      other.version == version;

  @override
  int get hashCode => Object.hash(appId, kind, Object.hashAllUnordered(stores),
      locales, fields, newLocales, slots, images, items, version);

  @override
  String toString() => 'PendingDraft($appId, ${kind.name}, $stores, '
      'locales: $locales, fields: $fields, new: $newLocales, '
      'slots: $slots, images: $images, items: $items, version: $version)';
}

/// Lo pendiente de cada app de [data], en el orden de las apps y, en cada
/// una, textos, capturas y versión. Con [appId], solo esa app. Los borradores
/// de apps que ya no están en la lista no cuentan.
List<PendingDraft> pendingDrafts(LocalData data, {String? appId}) => [
      for (final app in data.apps)
        if (appId == null || app.id == appId) ..._ofApp(data, app.id),
    ];

Iterable<PendingDraft> _ofApp(LocalData data, String id) sync* {
  final texts = data.listingDrafts[id];
  if (texts != null && !texts.isEmpty) {
    final version = texts.pendingVersion?.versionString;
    yield PendingDraft(
      appId: id,
      kind: PendingDraftKind.texts,
      stores: {
        for (final k in texts.edits.keys) k.store,
        for (final k in texts.newLocales.keys) k.$1,
        if (version != null) Store.apple,
      },
      locales: {
        for (final k in texts.edits.keys) (k.store, k.locale),
        ...texts.newLocales.keys,
      }.length,
      fields: texts.edits.length,
      newLocales: texts.newLocales.length,
      version: version,
    );
  }
  final shots = data.screenshots[id];
  if (shots != null) {
    final summary = shotPendingSummary(shots);
    if (!summary.isEmpty) {
      yield PendingDraft(
        appId: id,
        kind: PendingDraftKind.screenshots,
        stores: {for (final s in shots.draft.keys) s.store},
        locales: summary.locales,
        slots: summary.slots,
        images: summary.images,
      );
    }
  }
  final release = data.releaseDrafts[id];
  if (release != null) {
    yield PendingDraft(
      appId: id,
      kind: PendingDraftKind.release,
      stores: {
        if (release.apple) Store.apple,
        if (release.google) Store.google,
      },
      version: release.versionString,
    );
  }
  final games = data.gameDrafts[id];
  if (games != null && games.hasChanges) {
    yield PendingDraft(
      appId: id,
      kind: PendingDraftKind.games,
      stores: games.stores,
      items: games.items.length + games.order.length + games.members.length,
    );
  }
  final pages = data.pageDrafts[id];
  if (pages != null && !pages.isEmpty) {
    yield PendingDraft(
      appId: id,
      kind: PendingDraftKind.pages,
      stores: const {Store.apple},
      items: pages.pages.length,
    );
  }
}
