import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../l10n.dart';
import '../../providers.dart';
import '../listing/listing_flow.dart';
import 'release_labels.dart';

/// Un envío de «Preparar versión» en marcha: el flujo y la ficha de App
/// Store que hay que releer después (la plataforma del plan confirmado).
class ReleaseApplyRun {
  ReleaseApplyRun._();

  late final ApplyFlow<ReleasePlan, ReleaseApplyResult> flow;
  ListingKey? listingKey;
}

/// Lo que «Preparar versión» hace con el borrador y con las tiendas, sin
/// interfaz: la página pregunta, enseña diálogos y avisos.
class ReleaseController {
  ReleaseController(this._ref, this.app,
      {required this.suggestedVersion, required this.onSaveError});

  final WidgetRef _ref;
  final LinkedApp app;
  final String suggestedVersion;

  /// No se pudo guardar: ya se ha vuelto a lo de antes y la página avisa.
  final void Function(Object error) onSaveError;

  bool get hasApple => app.appleAppId != null;
  bool get hasGoogle => app.googlePackage?.isNotEmpty ?? false;

  /// El borrador de partida cuando aún no hay ninguno guardado.
  ReleaseDraft initial(List<String> platforms) => ReleaseDraft(
        versionString: suggestedVersion,
        applePlatform:
            hasApple ? (platforms.isNotEmpty ? platforms.first : 'IOS') : null,
        google: hasGoogle,
      );

  /// El borrador guardado, o el de partida si aún no hay.
  ReleaseDraft current() {
    final saved =
        _ref.read(localDataProvider).valueOrNull?.releaseDrafts[app.id];
    final platforms =
        _ref.read(appleVersionsProvider(app.id)).valueOrNull?.applePlatforms ??
            const <String>[];
    return saved ?? initial(platforms);
  }

  /// Cambia el borrador sobre lo guardado ahora; si no se puede guardar,
  /// vuelve a lo de antes y se avisa.
  Future<void> update(ReleaseDraft Function(ReleaseDraft) change) async {
    final base = current();
    try {
      await _ref.read(localDataProvider.notifier).mutateOrRevert((d) =>
          withReleaseDraft(d, app.id, change(d.releaseDrafts[app.id] ?? base)));
    } catch (e) {
      onSaveError(e);
    }
  }

  /// Cambia el borrador de textos (las novedades viven ahí).
  Future<void> updateTexts(ListingDraft Function(ListingDraft) change) async {
    try {
      await _ref.read(localDataProvider.notifier).mutateOrRevert((d) =>
          d.withListingDraft(
              app.id, change(d.listingDrafts[app.id] ?? ListingDraft())));
    } catch (e) {
      onSaveError(e);
    }
  }

  /// Relee las tiendas y calcula el plan con el borrador de ahora.
  Future<ReleasePlan> computeFresh() async {
    final draft = current();
    final (v, t) = await (
      _ref.refresh(appleVersionsProvider(app.id).future),
      _ref.refresh(googleTracksProvider(app.id).future),
    ).wait;
    AppleListingSnapshot? listing;
    if (draft.apple) {
      if (v.appleError != null) throw v.appleError!;
      final s = await _ref
          .refresh(appleListingProvider((app.id, draft.applePlatform)).future);
      if (s.appleError != null) throw s.appleError!;
      listing = s.apple;
    }
    if (draft.google && t.googleError != null) throw t.googleError!;
    final texts =
        _ref.read(localDataProvider).valueOrNull?.listingDrafts[app.id] ??
            ListingDraft();
    return planRelease(
        requests: kReleaseRequests,
        app,
        draft: draft,
        texts: texts,
        appleListing: listing,
        appleVersions: draft.apple ? v.apple : null,
        googleTracks: draft.google ? t.google : null);
  }

  /// El envío. Todo lo que hace falta después de escribir se toma ya: si la
  /// página se cierra mientras tanto, el historial y el borrador se guardan
  /// igual. Nunca envía a revisión ni publica.
  ReleaseApplyRun applyRun(AppLocalizations l) {
    final senders = _ref.read(listingSendersProvider);
    final ops = _ref.read(releaseOpsProvider);
    final store = _ref.read(localDataProvider.notifier);
    final appRef = app;
    final pkg = app.googlePackage ?? '';
    final run = ReleaseApplyRun._();
    Future<AppleListingSnapshot> reread() async {
      final s =
          await _ref.refresh(appleListingProvider(run.listingKey!).future);
      final e = s.appleError;
      if (e != null) throw e;
      return s.apple ?? (throw StateError('App Store no devolvió la ficha.'));
    }

    run.flow = ApplyFlow<ReleasePlan, ReleaseApplyResult>(
      read: computeFresh,
      canApply: (p) => p.canApply,
      // Lo que se envía tiene que ser exactamente lo confirmado (nunca algo
      // de fuera de la lista).
      covers: (confirmed, fresh) => fresh == confirmed,
      send: (plan, report) => applyRelease(
        requests: kReleaseRequests,
        plan,
        appleSend: senders.apple,
        appleListingReread: reread,
        appleVersions: () => ops.appleVersions(appRef.appleAppId!),
        googleSend: senders.google,
        googleTrack: (editId) => ops.googleProduction(pkg, editId),
        googleDeleteEdit: (editId) => ops.googleDeleteEdit(pkg, editId),
        onProgress: report,
      ),
      history: (plan, res) {
        final now = DateTime.now();
        return [
          ...textsHistory(l, appRef, res.listing, now),
          ...releaseHistoryEntries(appRef, plan, res, now,
              productName: l.releaseHistoryName(appRef.name),
              describe: (r) => releaseReasonText(l, r)),
        ];
      },
      saveHistory: store.addHistory,
      saveDraft: (_, res) => store.mutateOrRevert((d) {
        final texts = draftAfterApply(
            d.listingDrafts[appRef.id] ?? ListingDraft(), res.listing);
        final release = d.releaseDrafts[appRef.id];
        return withReleaseDraft(d.withListingDraft(appRef.id, texts), appRef.id,
            release == null ? null : releaseDraftAfterApply(release, res));
      }),
    );
    return run;
  }

  /// Tras enviar, lo que se ve vuelve a leerse de las tiendas.
  void rereadAfter(ReleaseApplyRun run) {
    _ref.invalidate(appleVersionsProvider(app.id));
    _ref.invalidate(googleTracksProvider(app.id));
    _ref.invalidate(appleListingProvider(run.listingKey!));
  }
}
