import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/shot_library.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'screenshots_labels.dart';

/// Un envío de Capturas en marcha: el flujo y lo que la página necesita de
/// él para enseñar el avance y el resultado.
class ShotApplyRun {
  ShotApplyRun._();

  late final ApplyFlow<(ShotPlan, AppleShotsState?), ShotApplyResult> flow;

  /// El borrador con el que se envió.
  AppScreenshots? used;

  /// La lectura de App Store del momento del envío.
  AppleShotsState? freshApple;
}

/// Lo que Capturas hace con la biblioteca, el borrador y las tiendas, sin
/// interfaz: la página pregunta, enseña diálogos y avisos.
class ScreenshotsController {
  ScreenshotsController(this._ref, this.app, {required this.onSaveError});

  final WidgetRef _ref;
  final LinkedApp app;

  /// No se pudo guardar: ya se ha vuelto a lo de antes y la página avisa.
  final void Function(Object error) onSaveError;

  bool get hasApple => app.appleAppId != null;
  bool get hasGoogle => app.googlePackage?.isNotEmpty ?? false;

  /// Lo guardado ahora.
  AppScreenshots shots() =>
      _ref.read(localDataProvider).valueOrNull?.screenshots[app.id] ??
      AppScreenshots();

  /// Cambia lo guardado ahora; si no se puede guardar, vuelve a lo de antes.
  Future<void> update(AppScreenshots Function(AppScreenshots) change) async {
    try {
      await _ref.read(localDataProvider.notifier).mutateOrRevert((d) =>
          withScreenshots(
              d, app.id, change(d.screenshots[app.id] ?? AppScreenshots())));
    } catch (e) {
      onSaveError(e);
    }
  }

  /// Pide ficheros y los copia a la biblioteca de la app. Devuelve los que
  /// no se pudieron añadir, ya descritos.
  Future<List<String>> addImages(AppLocalizations l) async {
    final library = _ref.read(shotLibraryProvider);
    final files = await _ref.read(shotFilePickerProvider)();
    if (files.isEmpty) return const [];
    final added = <LibraryImage>[];
    final bad = <String>[];
    for (final f in files) {
      try {
        added.add(await library.add(
            app.id, f.name, await f.readAsBytes(), DateTime.now()));
      } on NotAnImage {
        bad.add(f.name);
      } catch (e) {
        bad.add('${f.name} (${errorText(l, e)})');
      }
    }
    if (added.isNotEmpty) {
      await update((s) => added.fold(s, (a, img) => a.withImage(img)));
    }
    return bad;
  }

  /// Relee las tiendas con borrador y calcula el plan.
  Future<(ShotPlan, AppleShotsState?)> computeFresh(String? platform) async {
    final now = shots();
    final stores = {for (final s in now.draft.keys) s.store};
    AppleShotsState? apple;
    GoogleShotsSnapshot? google;
    if (stores.contains(Store.apple) && hasApple) {
      apple = await _ref.refresh(appleShotsProvider((app.id, platform)).future);
    }
    if (stores.contains(Store.google) && hasGoogle) {
      // Solo las ranuras con borrador: el plan no mira otras, y cada ranura
      // es una consulta a la cuota diaria de Google.
      final listing = await _ref.read(googleListingProvider(app.id).future);
      final err = listing.googleError;
      if (err != null) throw err;
      final langs = listing.google?.locales.keys.toList() ?? const <String>[];
      google = await _ref
          .read(screenshotOpsProvider)
          .readGoogle(app.googlePackage!, googleDraftSlots(now, langs));
    }
    return (
      planScreenshots(app, now, apple: apple, google: google),
      apple,
    );
  }

  /// El envío de Capturas. Lo que hace falta después se toma ya: si la
  /// página se cierra, el historial y el borrador se guardan igual.
  /// [confirmGoogle] es la segunda confirmación, antes del commit de Google.
  ShotApplyRun applyRun(
    AppLocalizations l, {
    required Future<(ShotPlan, AppleShotsState?)> Function() read,
    required Future<bool> Function(ShotPlan plan, AppScreenshots staged)
        confirmGoogle,
  }) {
    final ops = _ref.read(screenshotOpsProvider);
    final library = _ref.read(shotLibraryProvider);
    final store = _ref.read(localDataProvider.notifier);
    final appRef = app;
    final run = ShotApplyRun._();
    run.flow = ApplyFlow<(ShotPlan, AppleShotsState?), ShotApplyResult>(
      read: read,
      canApply: (r) => r.$1.canApply,
      // Lo que se envía tiene que ser exactamente lo confirmado.
      covers: (confirmed, fresh) => fresh.$1 == confirmed.$1,
      send: (r, report) {
        final (plan, apple) = r;
        run.freshApple = apple;
        final now = run.used = shots();
        return applyScreenshots(
          appRef,
          now,
          plan,
          requests: kShotRequests,
          apple: apple,
          bytesOf: (img) => library.bytes(appRef.id, img),
          appleOps: hasApple ? ops.apple(appRef.appleAppId!) : null,
          googleOps: hasGoogle ? ops.google(appRef.googlePackage!) : null,
          confirmGoogle: (_) => confirmGoogle(plan, now),
          onProgress: report,
        );
      },
      history: (_, res) => screenshotHistoryEntries(appRef, res, DateTime.now(),
          productName: l.shotsHistoryName(appRef.name),
          describe: (r) => shotIssueText(l, r, run.used!)),
      saveHistory: store.addHistory,
      saveDraft: (r, res) => store.mutateOrRevert((d) => withScreenshots(
          d,
          appRef.id,
          screenshotsAfterApply(
              d.screenshots[appRef.id] ?? AppScreenshots(), r.$1, res))),
    );
    return run;
  }

  /// Tras enviar, lo que se ve vuelve a leerse de las tiendas.
  void rereadAfter(String? platform) {
    _ref.invalidate(appleShotsProvider((app.id, platform)));
    _ref.invalidate(googleShotsProvider(app.id));
  }
}
