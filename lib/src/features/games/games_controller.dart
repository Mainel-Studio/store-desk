import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../data/local/shot_library.dart';
import '../../l10n.dart';
import '../../local_repositories.dart';
import '../../providers.dart';
import 'games_file_import.dart';

/// Lo que Juegos hace con el borrador y las tiendas, sin interfaz: la página
/// pregunta y enseña diálogos.
class GamesController {
  GamesController(this._ref, this.app, {required this.onSaveError});

  final WidgetRef _ref;
  final LinkedApp app;

  /// No se pudo guardar: ya se ha vuelto a lo de antes y la página avisa.
  final void Function(Object error) onSaveError;

  AppRecords<GameDraft> get _records => _ref.read(gameRecordsProvider);

  GameDraft draft() => _records.of(app.id) ?? GameDraft();

  Future<void> update(GameDraft Function(GameDraft) change) async {
    try {
      await _records.change(app.id, (d) => change(d ?? GameDraft()));
    } catch (e) {
      onSaveError(e);
    }
  }

  Future<void> setData(GameView v, GameField f, String value) =>
      update((d) => d.withItem(
          v.key,
          // La base es la de la primera edición: así se nota si la tienda
          // cambia después.
          (i) => i.withData(f, i.data[f]?.base ?? v.stored(f), value)));

  Future<void> setText(GameView v, String locale, GameField f, String value) =>
      update((d) => d.withItem(v.key, (i) {
            // Un idioma que aún no está en la tienda existe solo por sus
            // campos: vaciarlos no lo quita (para eso está su botón).
            if (v.item?.locales[locale] == null) {
              return i.copyWith(texts: {
                ...i.texts,
                (locale, f): DraftValue(base: '', value: value),
              });
            }
            return i.withText(locale, f,
                i.texts[(locale, f)]?.base ?? v.storedText(locale, f), value);
          }));

  /// Crea un elemento vacío en [stores], ya emparejado. Devuelve el primero.
  Future<GameItemKey> create(GameItemKind kind, List<Store> stores) async {
    final id = draft().nextNewId();
    await update((d) {
      var next = d;
      for (final s in stores) {
        var item = GameItemDraft();
        for (final e in gameDefaults(s, kind).entries) {
          item = item.withData(e.key, '', e.value);
        }
        next = next.withItem(GameItemKey(s, kind, id), (_) => item);
      }
      return stores.length < 2 ? next : _paired(next, kind, id, id);
    });
    return GameItemKey(stores.first, kind, id);
  }

  GameDraft _paired(GameDraft d, GameItemKind kind, String apple, String g) =>
      d.copyWith(pairs: {...d.pairs, '${kind.name}|$apple': g});

  /// Crea en [to] lo que [from] tiene en la otra tienda.
  Future<GameItemKey> copyTo(
      GameView from, Store to, Iterable<GameView> there) async {
    final id = draft().nextNewId();
    final key = GameItemKey(to, from.kind, id);
    final item = copyGameItem(from, to,
        vendorId: suggestGameId(
            app, from.title, there.map((v) => v.value(GameField.vendorId))));
    await update((d) => _paired(
        d.withItem(key, (_) => item),
        from.kind,
        to == Store.apple ? id : from.key.id,
        to == Store.google ? id : from.key.id));
    return key;
  }

  /// Elige la pareja de Google de un elemento de Apple; null, ninguna.
  Future<void> pair(GameView apple, String? googleId) =>
      update((d) => d.copyWith(pairs: {
            for (final e in d.pairs.entries)
              // Uno de Google solo puede tener una pareja.
              if (googleId == null ||
                  e.value != googleId ||
                  !e.key.startsWith('${apple.kind.name}|'))
                e.key: e.value,
            '${apple.kind.name}|${apple.key.id}': googleId ?? '',
          }));

  /// Pide una imagen y la pone de icono en [locales]. Devuelve lo que va mal
  /// en ella, o null si se puso o se canceló.
  Future<String?> pickIcon(
      AppLocalizations l, GameView v, List<String> locales) async {
    final library = _ref.read(shotLibraryProvider);
    final files = await _ref.read(shotFilePickerProvider)();
    if (files.isEmpty) return null;
    final f = files.first;
    final LibraryImage img;
    try {
      img = await library.add(
          app.id, f.name, await f.readAsBytes(), DateTime.now());
    } on NotAnImage {
      return l.shotsNotImages(f.name);
    } catch (e) {
      return '${f.name}: ${errorText(l, e)}';
    }
    final bad = gameImageProblems(img, v.store);
    if (bad.isNotEmpty) {
      return '${f.name}: ${l.gamesIssue(bad.first.issue.name, '${bad.first.limit ?? ''}')}';
    }
    await update((d) => d.withImage(img).withItem(
        v.key, (i) => locales.fold(i, (x, loc) => x.withIcon(loc, img.id))));
    return null;
  }

  /// Copia los iconos a la biblioteca y añade los logros al borrador.
  Future<void> importFile(GameFileRead file) async {
    final library = _ref.read(shotLibraryProvider);
    final images = <String, LibraryImage>{};
    for (final e in file.bytes.entries) {
      images[e.key] = await library.add(app.id, e.key, e.value, DateTime.now());
    }
    await update((d) => importGameFile(d, file.plan, images));
  }

  /// Relee las tiendas con cambios y calcula el plan.
  Future<(GamePlan, GameDraft)> computeFresh() async {
    final now = draft();
    final ops = _ref.read(gameServiceOpsProvider);
    final appleId = app.appleAppId, googleId = app.playGamesId;
    final apple = now.stores.contains(Store.apple) && appleId != null
        ? await ops.readApple(appleId)
        : null;
    final google = now.stores.contains(Store.google) && googleId != null
        ? await ops.readGoogle(googleId)
        : null;
    return (
      await planGames(app, now, (apple: apple, google: google),
          requests: kGameRequests),
      now,
    );
  }

  /// El envío. Lo que hace falta después se toma ya: si la página se cierra,
  /// el historial y el borrador se guardan igual.
  ApplyFlow<(GamePlan, GameDraft), GameApplyResult> applyFlow(
      AppLocalizations l) {
    final ops = _ref.read(gameServiceOpsProvider).ops;
    final library = _ref.read(shotLibraryProvider);
    final records = _records;
    final history = _ref.read(historyLogProvider);
    final appRef = app;
    return ApplyFlow(
      read: computeFresh,
      canApply: (p) => p.$1.canApply,
      covers: (confirmed, fresh) => fresh.$1.sameAs(confirmed.$1),
      send: (p, report) => applyGames(p.$1, p.$2,
          requests: kGameRequests,
          ops: ops,
          bytesOf: (img) => library.bytes(appRef.id, img),
          onProgress: report),
      history: (_, r) => gameHistoryEntries(appRef, r, DateTime.now(),
          productName: l.gamesHistoryName(appRef.name)),
      saveHistory: history.add,
      saveDraft: (p, r) => records.change(
          appRef.id, (d) => gamesAfterApply(d ?? GameDraft(), p.$1, r)),
    );
  }

  /// Añadir a un borrador de envío de App Store. [choice] es lo que se eligió
  /// al confirmar: solo se envía si sigue igual en la segunda lectura.
  ApplyFlow<GameReviewPlan, List<GameReviewStep>> reviewFlow(
      AppLocalizations l, GameReviewChoice? Function() choice) {
    final ops = _ref.read(gameServiceOpsProvider);
    final history = _ref.read(historyLogProvider);
    final appRef = app;
    final id = app.appleAppId!;
    final pending = draft();
    return ApplyFlow(
      read: () async {
        final games = await ops.readApple(id);
        return GameReviewPlan(games, await ops.readReviewTargets(id), pending);
      },
      canApply: (p) => p.candidates.isNotEmpty && p.options.isNotEmpty,
      covers: (_, fresh) => fresh.find(choice()!) != null,
      send: (_, report) => applyGameReview(id, choice()!,
          requests: kGameRequests.apple,
          send: ops.ops.apple,
          onProgress: report),
      history: (_, r) => [
        gameReviewHistory(appRef, r, DateTime.now(),
            productName: l.gamesHistoryName(appRef.name))
      ],
      saveHistory: history.add,
      // No cambia nada del borrador de Store Desk.
      saveDraft: (_, __) async {},
    );
  }

  /// Vuelve a leer las dos tiendas.
  void reread() {
    _ref.invalidate(appleGamesProvider(app.id));
    _ref.invalidate(googleGamesProvider(app.id));
  }
}
