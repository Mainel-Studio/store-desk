import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../l10n.dart';
import '../../providers.dart';
import 'listing_flow.dart';

/// Lo que Textos hace con el borrador y con las tiendas, sin interfaz: la
/// página pregunta, enseña diálogos y avisos; aquí se cambia el borrador, se
/// relee y se monta el envío.
class ListingController {
  ListingController(this._ref, this.app, {required this.onSaveError});

  final WidgetRef _ref;
  final LinkedApp app;

  /// El borrador no se pudo guardar: ya se ha vuelto a lo de antes
  /// (principio 9) y la página avisa.
  final void Function(Object error) onSaveError;

  /// El borrador guardado ahora.
  ListingDraft get draft =>
      _ref.read(localDataProvider).valueOrNull?.listingDrafts[app.id] ??
      ListingDraft();

  /// Cambia el borrador de la app sobre lo guardado en este momento. Si no se
  /// puede guardar, vuelve a lo de antes y se avisa.
  Future<void> update(ListingDraft Function(ListingDraft) change) async {
    try {
      await _ref.read(localDataProvider.notifier).mutateOrRevert((d) {
        final next = change(d.listingDrafts[app.id] ?? ListingDraft());
        return d.withListingDraft(app.id, next);
      });
    } catch (e) {
      onSaveError(e);
    }
  }

  Future<void> discardAll() => update((_) => ListingDraft());

  /// Descarta un idioma. En App Store con varias plataformas, solo la que se
  /// ve.
  Future<void> discardLocale(Store store, String? platform, String locale) =>
      update((d) => store == Store.google
          ? d.discardLocale(store, locale)
          : d.copyWith(
              edits: Map.of(d.edits)
                ..removeWhere((k, _) =>
                    k.store == store &&
                    k.locale == locale &&
                    k.platform == platform),
              newLocales: Map.of(d.newLocales)..remove((store, locale))));

  /// Relee las dos tiendas y calcula el plan con el borrador de ahora. Lo que
  /// ya coincide con la tienda sale del borrador guardado (T011 nota e).
  Future<ListingComputed> computeFresh(ListingKey key) async {
    final (a, g) = await (
      _ref.refresh(appleListingProvider(key).future),
      _ref.refresh(googleListingProvider(app.id).future),
    ).wait;
    final now = draft;
    final computed = computeListingPlan(app,
        draft: now,
        apple: a.apple,
        google: g.google,
        appleError: a.appleError,
        googleError: g.googleError);
    if (!identical(computed.draft, now)) {
      await update((d) => pruneUnchanged(d, apple: a.apple, google: g.google));
    }
    return computed;
  }

  /// El envío de Textos. Todo lo que hace falta después de escribir en las
  /// tiendas se toma ya: si la página se cierra mientras tanto, el historial
  /// se guarda igual.
  ApplyFlow<ListingComputed, ListingApplyResult> applyFlow(
      ListingKey key, AppLocalizations l) {
    final senders = _ref.read(listingSendersProvider);
    final store = _ref.read(localDataProvider.notifier);
    final appRef = app;
    Future<AppleListingSnapshot> reread() async {
      final s = await _ref.refresh(appleListingProvider(key).future);
      final e = s.appleError;
      if (e != null) throw e;
      return s.apple ?? (throw StateError('App Store no devolvió la ficha.'));
    }

    return ApplyFlow<ListingComputed, ListingApplyResult>(
      read: () => computeFresh(key),
      canApply: (c) => c.hasSteps,
      covers: (confirmed, fresh) => planCovers(confirmed.plan, fresh.plan),
      send: (c, report) => applyListingChanges(
          requests: kListingRequests,
          c.plan,
          appleSend: senders.apple,
          googleSend: senders.google,
          appleReread: reread,
          onProgress: report),
      history: (_, res) => textsHistory(l, appRef, res, DateTime.now()),
      saveHistory: store.addHistory,
      saveDraft: (_, res) => store.mutateOrRevert((d) {
        final next =
            draftAfterApply(d.listingDrafts[appRef.id] ?? ListingDraft(), res);
        return d.withListingDraft(appRef.id, next);
      }),
    );
  }

  /// Tras enviar, lo que se ve vuelve a leerse de la tienda; Google solo si
  /// se tocó.
  void rereadAfter(ListingPlan plan, ListingKey key) {
    if (plan.steps.any((s) => s.store == Store.apple)) {
      _ref.invalidate(appleListingProvider(key));
    }
    if (plan.steps.any((s) => s.store == Store.google)) {
      _ref.invalidate(googleListingProvider(app.id));
    }
  }

  /// Idiomas que hay en la tienda (de donde se puede copiar) y los que aún
  /// se pueden añadir.
  ({List<String> inStore, List<String> options}) localeChoices(
      Store store, ListingKey key) {
    final a = _ref.read(appleListingProvider(key)).valueOrNull?.apple;
    final g = _ref.read(googleListingProvider(app.id)).valueOrNull?.google;
    final inStore = [
      ...store == Store.apple
          ? (a?.locales.keys ?? const <String>[])
          : (g?.locales.keys ?? const <String>[])
    ];
    final taken = {
      ...inStore,
      for (final k in draft.newLocales.keys)
        if (k.$1 == store) k.$2,
    };
    return (
      inStore: inStore,
      options: [
        for (final loc in store == Store.apple
            ? kAppleListingLocales
            : kGoogleListingLocales)
          if (!taken.contains(loc)) loc,
      ],
    );
  }

  /// Añade [locale] al borrador. Con [copyFrom], sus valores pasan al
  /// borrador como ediciones (decisions.md, T002): se ven y se pueden cambiar
  /// antes de aplicar.
  Future<void> addLocale(Store store, ListingKey key, String locale,
      {String? copyFrom}) {
    final a = _ref.read(appleListingProvider(key)).valueOrNull?.apple;
    final g = _ref.read(googleListingProvider(app.id)).valueOrNull?.google;
    final platform = store == Store.apple
        ? (draft.pendingVersion?.platform ?? a?.platform)
        : null;
    return update((d) {
      var next = d.withNewLocale(store, locale, copyFrom);
      final from = copyFrom;
      if (from == null) return next;
      final source =
          store == Store.apple ? a?.locales[from]?.values : g?.locales[from];
      for (final f in ListingField.forStore(store)) {
        final srcKey =
            DraftKey(store: store, platform: platform, locale: from, field: f);
        final v = d.edits[srcKey]?.value ?? source?[f] ?? '';
        if (v.isEmpty) continue;
        next = next.withEdit(
            DraftKey(
                store: store, platform: platform, locale: locale, field: f),
            '',
            v);
      }
      return next;
    });
  }

  /// La versión que se propone al preparar una nueva.
  String suggestedVersion(AppleListingSnapshot apple) =>
      draft.pendingVersion?.versionString ??
      nextVersionString(apple.liveVersion?.versionString ?? '');

  /// Deja en el borrador la versión nueva de App Store.
  Future<void> prepareVersion(AppleListingSnapshot apple, String version) {
    final platform = draft.pendingVersion?.platform ??
        apple.platform ??
        (apple.platforms.isEmpty ? 'IOS' : apple.platforms.first);
    return update((d) => d.withPendingVersion(
        PendingVersion(platform: platform, versionString: version.trim())));
  }
}
