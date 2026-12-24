import 'dart:typed_data';

import '../core/api_exception.dart';
import '../core/game_services.dart';
import '../core/listing_text.dart';
import '../core/local_data.dart';
import '../core/models.dart';
import '../core/screenshots.dart';
import '../core/write_progress.dart';
import '../ports/game_writing.dart';
import 'game_rules.dart';

// Simular y aplicar los cambios de logros y leaderboards (spec juegos). Las
// dos cosas ejecutan el mismo envío: Simular lo hace con un emisor que solo
// apunta las peticiones. Nada de esto envía a revisión ni publica.

/// Lo que se lee de las dos tiendas para planificar.
typedef GameSnapshots = ({GameSnapshot? apple, GameSnapshot? google});

/// Un cambio de un elemento, para enseñarlo y para el historial.
class GameChange {
  const GameChange(this.field, this.before, this.after, {this.locale});

  /// Null: el icono del idioma.
  final GameField? field;
  final String? locale;
  final String before;
  final String after;
}

enum GameStepKind { item, order, members }

/// Un paso del envío: un elemento, un orden o los leaderboards de un grupo.
class GameStep {
  const GameStep({
    required this.kind,
    required this.store,
    required this.itemKind,
    required this.id,
    required this.title,
    this.isNew = false,
    this.changes = const [],
    this.blocked = const [],
    this.warnings = const [],
    this.requests = const [],
  });

  final GameStepKind kind;
  final Store store;
  final GameItemKind itemKind;

  /// Id del elemento, o del grupo. Vacío en un orden.
  final String id;
  final String title;
  final bool isNew;
  final List<GameChange> changes;

  /// Por qué no se envía. Vacío: se envía.
  final List<GameProblem> blocked;
  final List<GameProblem> warnings;

  /// Las peticiones que se harían, con ids de muestra donde la tienda aún
  /// tiene que darlos.
  final List<WriteRequest> requests;

  bool get ready => blocked.isEmpty;
  GameItemKey get key => GameItemKey(store, itemKind, id);

  /// Todo lo que la persona confirma.
  String toText() => [
        '${kind.name} ${key.toKeyString()} $title',
        for (final c in changes)
          '${c.locale ?? ''} ${c.field?.name}: ${c.before} → ${c.after}',
        for (final b in blocked) 'blocked: $b',
        for (final w in warnings) 'warning: $w',
        for (final r in requests) r.toText(),
      ].join('\n');
}

/// El plan de un envío.
class GamePlan {
  const GamePlan(this.steps, this.snapshots);
  final List<GameStep> steps;

  /// La lectura de la que sale.
  final GameSnapshots snapshots;

  bool get canApply => steps.any((s) => s.ready);
  String toText() => steps.map((s) => s.toText()).join('\n\n');

  /// Se envía exactamente lo confirmado.
  bool sameAs(GamePlan other) => toText() == other.toText();
}

/// Cómo se habla con las tiendas al aplicar. Los tests lo sustituyen.
class GameOps {
  const GameOps({
    required this.apple,
    required this.google,
    required this.upload,
    required this.readLocales,
    required this.readVersion,
  });

  final Future<Map<String, dynamic>> Function(WriteRequest) apple;
  final Future<Map<String, dynamic>> Function(WriteRequest) google;
  final Future<void> Function(List<UploadOperation> ops, List<int> bytes)
      upload;

  /// Los idiomas de una versión de Apple, leídos ahora.
  final Future<Map<String, GameLocale>> Function(
      GameItemKind kind, String versionId) readLocales;

  /// La última versión de un elemento de Apple, leída ahora.
  final Future<String?> Function(GameItemKind kind, String itemId) readVersion;
}

/// Cómo acabó un paso.
class GameStepResult {
  const GameStepResult(this.step,
      {this.error,
      this.unknown = false,
      this.createdId,
      this.dataDone = false,
      this.localesDone = const {},
      this.iconsDone = const {},
      this.iconsLost = const {},
      this.pendingLocales = const {}});
  final GameStep step;
  final ApiException? error;

  /// La tienda no contestó y puede que el cambio sí se hiciera.
  final bool unknown;

  /// Id que dio la tienda a un elemento nuevo.
  final String? createdId;
  final bool dataDone;
  final Set<String> localesDone;
  final Set<String> iconsDone;

  /// Idiomas cuyo icono no pasó a la versión nueva: hay que volver a ponerlo.
  final Set<String> iconsLost;

  /// Idiomas de la versión anterior que faltan en la nueva porque el envío
  /// se cortó: vuelven al borrador para no perderlos.
  final Map<String, Map<GameField, String>> pendingLocales;

  bool get ok => error == null;
}

class GameApplyResult {
  const GameApplyResult(this.results);
  final List<GameStepResult> results;
  bool get ok => results.every((r) => r.ok);
}

/// Calcula qué se enviaría de [draft] a las tiendas leídas en [snapshots].
Future<GamePlan> planGames(
    LinkedApp app, GameDraft draft, GameSnapshots snapshots,
    {required GameRequests requests}) async {
  final steps = <GameStep>[];
  final ready = <String>{};
  for (final store in const [Store.apple, Store.google]) {
    final snap = store == Store.apple ? snapshots.apple : snapshots.google;
    if (!draft.stores.contains(store) || snap == null) continue;
    final hasSets = gameViews(store, GameItemKind.set, snap, draft).isNotEmpty;
    for (final kind in GameItemKind.values) {
      final all = gameViews(store, kind, snap, draft);
      final totals = gameTotals(store, kind, all, hasSets: hasSets);
      for (final e in draft.items.entries) {
        if (e.key.store != store || e.key.kind != kind) continue;
        final step = _planItem(e.key, e.value, all, snap, draft, totals);
        if (step == null) continue;
        // Solo Apple tiene grupos. Un elemento nuevo en las dos tiendas lleva
        // el mismo id en el borrador: el de Google no cuenta aquí.
        if (step.ready && store == Store.apple) ready.add(step.id);
        steps.add(step);
      }
    }
  }
  final apple = snapshots.apple;
  if (apple != null) {
    for (final e in draft.members.entries) {
      final step = _planMembers(e.key, e.value, apple, draft, ready);
      if (step != null) steps.add(step);
    }
    for (final e in draft.order.entries) {
      final step = _planOrder(e.key, e.value, apple);
      if (step != null) steps.add(step);
    }
  }
  // Las peticiones salen de hacer el envío con un emisor de mentira.
  final recorder = _Recorder(snapshots);
  final run = _GameRun(draft, snapshots, requests, recorder.ops,
      bytesOf: (img) async => Uint8List(img.fileSize), simulated: true);
  return GamePlan([
    for (final s in steps)
      if (!s.ready)
        s
      else
        _withRequests(s, await recorder.record(() => run.step(s))),
  ], snapshots);
}

GameStep _withRequests(GameStep s, List<WriteRequest> requests) => GameStep(
      kind: s.kind,
      store: s.store,
      itemKind: s.itemKind,
      id: s.id,
      title: s.title,
      isNew: s.isNew,
      changes: s.changes,
      warnings: s.warnings,
      requests: requests,
    );

GameStep? _planItem(GameItemKey key, GameItemDraft d, List<GameView> all,
    GameSnapshot snap, GameDraft draft, List<GameProblem> totals) {
  final item = snap.find(key);
  final view = GameView(key, item, d);
  final apple = key.store == Store.apple;
  final changes = <GameChange>[
    for (final f in gameFields(key.store, key.kind))
      if (!f.localized)
        if (d.data[f] case final v? when v.value != view.stored(f))
          GameChange(f, view.stored(f), v.value),
    for (final e in d.texts.entries)
      if (e.value.value != view.storedText(e.key.$1, e.key.$2))
        GameChange(e.key.$2, view.storedText(e.key.$1, e.key.$2), e.value.value,
            locale: e.key.$1),
    if (apple)
      for (final e in d.icons.entries)
        GameChange(null, item?.locales[e.key]?.imageId == null ? '' : '•',
            draft.image(e.value)?.fileName ?? '',
            locale: e.key),
  ];
  GameStep step({List<GameProblem> blocked = const []}) => GameStep(
        kind: GameStepKind.item,
        store: key.store,
        itemKind: key.kind,
        id: key.id,
        title: view.title,
        isNew: key.isNew,
        changes: changes,
        blocked: blocked,
        warnings: blocked.isEmpty ? gameWarnings(view, draft) : const [],
      );
  if (!snap.enabled) {
    return step(blocked: const [GameProblem(GameIssue.notEnabled)]);
  }
  if (item == null && !key.isNew) {
    return step(blocked: const [GameProblem(GameIssue.gone)]);
  }
  if (changes.isEmpty && !key.isNew) return null;
  final conflicts = [
    if (!key.isNew) ...[
      for (final e in d.data.entries)
        if (_moved(view.stored(e.key), e.value))
          GameProblem(GameIssue.storeChanged, field: e.key),
      for (final e in d.texts.entries)
        // Un idioma que ya no está no tiene nada que pisar: pasa cuando una
        // versión nueva se quedó a medias, y hay que volver a escribirlo.
        if (item!.locales.containsKey(e.key.$1) &&
            _moved(view.storedText(e.key.$1, e.key.$2), e.value))
          GameProblem(GameIssue.storeChanged,
              field: e.key.$2, locale: e.key.$1),
    ],
  ];
  final locales = changes.any((c) => c.locale != null);
  return step(blocked: [
    ...gameProblems(view, all, draft),
    ...conflicts,
    if (apple &&
        item != null &&
        locales &&
        !item.versionEditable &&
        !item.needsNewVersion &&
        item.versionId != null)
      const GameProblem(GameIssue.inReview),
    // Los límites totales solo frenan lo que los empeora: los nuevos y los
    // que cambian de puntos.
    for (final t in totals)
      if (key.isNew ||
          t.issue == GameIssue.totalPoints &&
              d.data.containsKey(GameField.points))
        t,
  ]);
}

/// La tienda cambió desde que se escribió el borrador, y no a lo mismo.
bool _moved(String stored, DraftValue v) =>
    stored != v.base && stored != v.value;

GameStep? _planMembers(String setId, GameListDraft d, GameSnapshot snap,
    GameDraft draft, Set<String> ready) {
  final stored = snap.members[setId] ?? const <String>[];
  if (sameIds(stored, d.value)) return null;
  final key = GameItemKey(Store.apple, GameItemKind.set, setId);
  final view = GameView(key, snap.find(key), draft.items[key]);
  bool exists(GameItemKind kind, String id) => isNewGameId(id)
      ? ready.contains(id)
      : snap.find(GameItemKey(Store.apple, kind, id)) != null;
  final names = {
    for (final v
        in gameViews(Store.apple, GameItemKind.leaderboard, snap, draft))
      v.key.id: v.title
  };
  String list(List<String> ids) => ids.map((i) => names[i] ?? i).join(', ');
  // Con grupos, Apple pide que todos los leaderboards estén en alguno.
  final inSets = {
    for (final e in {
      ...snap.members,
      for (final m in draft.members.entries) m.key: m.value.value,
    }.values)
      ...e
  };
  return GameStep(
    kind: GameStepKind.members,
    store: Store.apple,
    itemKind: GameItemKind.set,
    id: setId,
    title: view.title,
    changes: [GameChange(null, list(stored), list(d.value))],
    blocked: [
      if (!isNewGameId(setId) && !sameIds(stored, d.base))
        const GameProblem(GameIssue.storeChanged),
      if (!exists(GameItemKind.set, setId)) const GameProblem(GameIssue.gone),
      if (!d.value.every((i) => exists(GameItemKind.leaderboard, i)))
        const GameProblem(GameIssue.memberMissing),
    ],
    warnings: [
      if (view.item?.published ?? false)
        const GameProblem(GameIssue.appliesWithoutReview),
      if (view.item?.shared ?? false) const GameProblem(GameIssue.sharedItem),
      if (names.keys.any((id) => !inSets.contains(id)))
        const GameProblem(GameIssue.leaderboardWithoutSet),
    ],
  );
}

GameStep? _planOrder(GameItemKind kind, GameListDraft d, GameSnapshot snap) {
  final stored = snap.orderOf(kind);
  if (sameIds(stored, d.value)) return null;
  String list(List<String> ids) => [
        for (final id in ids)
          snap
                  .find(GameItemKey(Store.apple, kind, id))
                  ?.data[GameField.referenceName] ??
              id
      ].join(', ');
  return GameStep(
    kind: GameStepKind.order,
    store: Store.apple,
    itemKind: kind,
    id: '',
    title: '',
    changes: [GameChange(null, list(stored), list(d.value))],
    blocked: [
      if (!sameIds(stored, d.base)) const GameProblem(GameIssue.storeChanged),
    ],
    warnings: [
      if (snap.of(kind).any((i) => i.published))
        const GameProblem(GameIssue.appliesWithoutReview),
      if (snap.ownerType == 'gameCenterGroups')
        const GameProblem(GameIssue.sharedItem),
    ],
  );
}

/// Envía el plan. Un fallo en un paso no frena los demás: lo hecho queda
/// anotado y lo que falta sigue en el borrador.
Future<GameApplyResult> applyGames(
  GamePlan plan,
  GameDraft draft, {
  required GameRequests requests,
  required GameOps ops,
  required Future<Uint8List> Function(LibraryImage) bytesOf,
  WriteProgressFn? onProgress,
}) async {
  final ready = plan.steps.where((s) => s.ready).toList();
  final meter = WriteProgressMeter(
      ready.fold(0, (n, s) => n + s.requests.length), onProgress);
  final run = _GameRun(draft, plan.snapshots, requests, ops, bytesOf: bytesOf);
  final results = <GameStepResult>[];
  var base = 0;
  for (final s in ready) {
    meter.at(store: s.store, target: s.title);
    results
        .add(await run.step(s, onRequest: () => meter.advanceTo(run.sent - 1)));
    base += s.requests.length;
    meter.advanceTo(base);
    run.sent = base;
  }
  meter.finish();
  return GameApplyResult(results);
}

/// El envío, igual para Simular y para Aplicar.
class _GameRun {
  _GameRun(this.draft, this.snapshots, this.requests, this.ops,
      {required this.bytesOf, this.simulated = false});
  final GameDraft draft;
  final GameSnapshots snapshots;
  final GameRequests requests;
  final GameOps ops;
  final Future<Uint8List> Function(LibraryImage) bytesOf;
  final bool simulated;

  /// Peticiones hechas, para el avance.
  int sent = 0;
  void Function()? _onRequest;

  /// Id nuevo → id que dio App Store. Los de Google no se necesitan, y
  /// pueden llevar el mismo id nuevo.
  final Map<String, String> created = {};
  final Map<GameItemKind, List<String>> _added = {};

  Future<Map<String, dynamic>> _apple(WriteRequest w) {
    sent++;
    _onRequest?.call();
    return ops.apple(w);
  }

  Future<Map<String, dynamic>> _google(WriteRequest w) {
    sent++;
    _onRequest?.call();
    return ops.google(w);
  }

  Future<GameStepResult> step(GameStep s, {void Function()? onRequest}) async {
    _onRequest = onRequest;
    if (s.kind != GameStepKind.item) {
      try {
        await (s.kind == GameStepKind.order ? _order(s) : _members(s));
        return GameStepResult(s);
      } catch (e) {
        final err = _api(e);
        return GameStepResult(s, error: err, unknown: _unknown(err));
      }
    }
    final p = _Progress();
    try {
      await (s.store == Store.apple ? _appleItem(s, p) : _googleItem(s, p));
      return p.result(s);
    } catch (e) {
      return p.result(s, _api(e));
    }
  }

  /// Un corte de red nombra la dirección entera, y la de subida lleva una
  /// firma: al historial va sin sus parámetros.
  static ApiException _api(Object e) => e is ApiException
      ? e
      : ApiException(
          0,
          '$e'.replaceAllMapped(
              RegExp(r'(https?://[^\s?]+)\?[^\s,)]*'), (m) => m[1]!));

  /// Sin respuesta o con un fallo de la tienda no se sabe si lo hizo.
  static bool _unknown(ApiException e) => e.status == 0 || e.status >= 500;

  static String _idOf(Map<String, dynamic> response) {
    final data = response['data'];
    final id = data is Map ? data['id'] : response['id'];
    if (id is! String || id.isEmpty) {
      throw ApiException(0, 'La tienda no devolvió el id de lo creado.');
    }
    return id;
  }

  GameView _view(GameStep s, GameSnapshot snap) =>
      GameView(s.key, snap.find(s.key), draft.items[s.key]);

  Future<void> _googleItem(GameStep s, _Progress p) async {
    final snap = snapshots.google!;
    final view = _view(s, snap);
    if (view.isNew) {
      final r = await _google(
          requests.google.createItem(s.itemKind, snap.ownerId!, view));
      p.createdId = _idOf(r);
    } else {
      await _google(requests.google.updateItem(s.itemKind, view));
    }
    p.dataDone = true;
    p.locales.addAll(view.draft!.locales);
  }

  Future<void> _appleItem(GameStep s, _Progress p) async {
    final snap = snapshots.apple!;
    final view = _view(s, snap);
    final d = view.draft!;
    final kind = s.itemKind;
    final item = view.item;
    final to = requests.apple;

    // 1. Los datos (o crear el elemento, que ya trae su primera versión).
    var itemId = s.id;
    String? versionId = item?.versionId;
    var stored = item?.locales ?? const <String, GameLocale>{};
    if (item == null) {
      final r = await _apple(to.createItem(kind, snap.ownerType!, snap.ownerId!,
          {for (final e in d.data.entries) e.key: e.value.value}));
      itemId = _idOf(r);
      created[s.id] = p.createdId = itemId;
      (_added[kind] ??= []).add(itemId);
      versionId = _versionOf(r);
    } else {
      final data = {
        for (final e in d.data.entries)
          if (e.value.value != view.stored(e.key)) e.key: e.value.value
      };
      if (data.isNotEmpty) await _apple(to.patchItem(kind, itemId, data));
    }
    p.dataDone = true;
    if (d.locales.isEmpty) return;
    if (item == null && versionId == null) {
      // Al crear, Apple suele contestar solo con el enlace a la versión.
      versionId = await ops.readVersion(kind, itemId);
      if (versionId == null) {
        throw ApiException(
            0, 'Apple no devolvió la versión de lo creado: vuelve a aplicar.');
      }
    }

    // 2. Una versión en la que se puedan tocar los textos.
    var fresh = false;
    final before = item?.locales ?? const <String, GameLocale>{};
    if (versionId == null || (item?.needsNewVersion ?? false)) {
      // Desde que la versión existe (o puede existir), sus idiomas e iconos
      // están en el aire: se apuntan todos y se tachan al confirmarlos.
      void owe() {
        for (final l in item == null ? const <String>[] : view.locales) {
          p.pending[l] = {
            for (final f in gameFields(Store.apple, kind))
              if (f.localized && view.text(l, f).isNotEmpty) f: view.text(l, f)
          };
          if (before[l]?.imageId != null && !d.icons.containsKey(l)) {
            p.iconsLost.add(l);
          }
        }
      }

      try {
        versionId = _idOf(await _apple(to.createVersion(kind, itemId)));
      } catch (e) {
        if (_unknown(_api(e))) owe();
        rethrow;
      }
      fresh = item != null;
      if (fresh) {
        owe();
        // Apple no dice si la versión nueva copia los textos: se mira.
        stored = await ops.readLocales(kind, versionId);
        p.pending.removeWhere((l, _) => stored.containsKey(l));
        p.iconsLost.removeWhere((l) => stored[l]?.imageId != null);
      }
    }

    // 3. Los textos. En una versión nueva, también los que no se copiaron.
    final wanted = fresh ? view.locales : (d.locales.toList()..sort());
    final ids = <String, String>{};
    for (final l in wanted) {
      final now = stored[l];
      final texts = {
        for (final f in gameFields(Store.apple, kind))
          if (f.localized) f: view.text(l, f)
      };
      if (now == null) {
        ids[l] =
            _idOf(await _apple(to.createLocale(kind, versionId, l, texts)));
      } else {
        final changed = {
          for (final e in texts.entries)
            if (e.value != (now.texts[e.key] ?? '')) e.key: e.value
        };
        if (changed.isNotEmpty) {
          await _apple(to.patchLocale(kind, now.id!, changed));
        }
        ids[l] = now.id!;
      }
      p.pending.remove(l);
      if (d.locales.contains(l)) p.locales.add(l);
    }

    // 4. Los iconos.
    for (final e in d.icons.entries) {
      final img = draft.image(e.value)!;
      final bytes = await bytesOf(img);
      if (bytes.length != img.fileSize) {
        throw ApiException(0, 'La copia de ${img.fileName} ha cambiado.');
      }
      final old = stored[e.key]?.imageId;
      if (old != null) await _apple(to.deleteImage(kind, old));
      final reserved = await _apple(
          to.reserveImage(kind, ids[e.key]!, img.fileName, img.fileSize));
      final parts = to.uploadOperationsOf(reserved);
      if (parts.isEmpty && !simulated) {
        throw ApiException(0, 'Apple no dijo dónde subir la imagen.');
      }
      await ops.upload(parts, bytes);
      await _apple(to.commitImage(kind, _idOf(reserved)));
      p.icons.add(e.key);
    }
  }

  /// La versión que Apple crea con el elemento, si la respuesta la trae.
  static String? _versionOf(Map<String, dynamic> r) {
    final rel = ((r['data'] as Map?)?['relationships'] as Map?)?['versions'];
    final data = rel is Map ? rel['data'] : null;
    if (data is List && data.isNotEmpty) {
      return (data.first as Map)['id'] as String?;
    }
    for (final i in (r['included'] as List?) ?? const []) {
      if (i is Map && '${i['type']}'.endsWith('Versions')) {
        return i['id'] as String?;
      }
    }
    return null;
  }

  String _real(String id) {
    if (!isNewGameId(id)) return id;
    final real = created[id];
    if (real == null) {
      throw ApiException(409, 'Falta crear antes uno de sus elementos.');
    }
    return real;
  }

  Future<void> _members(GameStep s) async {
    final ids = [for (final i in draft.members[s.id]!.value) _real(i)];
    await _apple(requests.apple.setMembers(_real(s.id), ids));
  }

  Future<void> _order(GameStep s) async {
    final snap = snapshots.apple!;
    // Los recién creados van al final: la lista tiene que llevarlos todos.
    await _apple(
        requests.apple.setOrder(s.itemKind, snap.ownerType!, snap.ownerId!, [
      ...draft.order[s.itemKind]!.value,
      ...?_added[s.itemKind],
    ]));
  }
}

class _Progress {
  bool dataDone = false;
  String? createdId;
  final Set<String> locales = {};
  final Set<String> icons = {};
  final Set<String> iconsLost = {};
  final Map<String, Map<GameField, String>> pending = {};

  GameStepResult result(GameStep s, [ApiException? error]) => GameStepResult(
        s,
        error: error,
        unknown: error != null && _GameRun._unknown(error),
        createdId: createdId,
        dataDone: dataDone,
        localesDone: locales,
        iconsDone: icons,
        iconsLost: iconsLost,
        pendingLocales: pending,
      );
}

/// Apunta las peticiones y contesta con ids de muestra.
class _Recorder {
  _Recorder(this._snapshots);
  final GameSnapshots _snapshots;
  var _log = <WriteRequest>[];
  var _n = 0;

  Future<List<WriteRequest>> record(
      Future<GameStepResult> Function() work) async {
    _log = [];
    final r = await work();
    if (r.error != null) throw r.error!;
    return _log;
  }

  GameOps get ops => GameOps(
        apple: (w) async {
          _log.add(w);
          final id = '<id ${++_n}>';
          return {
            'data': {
              'id': id,
              'relationships': {
                'versions': {
                  'data': [
                    {'id': '<versión $id>'}
                  ]
                },
              },
            }
          };
        },
        google: (w) async {
          _log.add(w);
          return {'id': '<id ${++_n}>'};
        },
        upload: (_, __) async {},
        // Aquí la respuesta de crear siempre trae la versión.
        readVersion: (_, __) async => null,
        // Se supone que la versión nueva copia los textos y no los iconos.
        // Al aplicar se lee de verdad y se completa lo que falte.
        readLocales: (kind, versionId) async {
          final itemId = _itemOfLastVersion();
          final item = _snapshots.apple
              ?.of(kind)
              .where((i) => i.id == itemId)
              .firstOrNull;
          return {
            for (final e
                in (item?.locales ?? const <String, GameLocale>{}).entries)
              e.key: GameLocale(id: '<idioma ${e.key}>', texts: e.value.texts),
          };
        },
      );

  String? _itemOfLastVersion() {
    final rel = ((_log.last.body['data'] as Map)['relationships'] as Map)
        .values
        .first as Map;
    return (rel['data'] as Map)['id'] as String?;
  }
}

/// El borrador tras aplicar: fuera lo hecho y lo que ya coincidía; lo creado
/// pasa a llevar el id de la tienda.
GameDraft gamesAfterApply(GameDraft now, GamePlan plan, GameApplyResult r) {
  var next = now;
  // Lo que ya estaba igual en la tienda no aparece en el plan.
  for (final e in now.items.entries) {
    if (e.key.isNew || plan.steps.any((s) => _isItem(s, e.key))) continue;
    final snap = e.key.store == Store.apple
        ? plan.snapshots.apple
        : plan.snapshots.google;
    if (snap?.find(e.key) != null) next = next.withoutItem(e.key);
  }
  final apple = plan.snapshots.apple;
  if (apple != null) {
    next = next.copyWith(order: {
      for (final e in next.order.entries)
        if (!sameIds(apple.orderOf(e.key), e.value.value)) e.key: e.value
    }, members: {
      for (final e in next.members.entries)
        if (!sameIds(apple.members[e.key] ?? const [], e.value.value))
          e.key: e.value
    });
  }
  for (final x in r.results) {
    final s = x.step;
    switch (s.kind) {
      case GameStepKind.order:
        if (x.ok) {
          next = next.copyWith(order: Map.of(next.order)..remove(s.itemKind));
        }
      case GameStepKind.members:
        if (x.ok) {
          // Un grupo recién creado ya puede llevar aquí el id de la tienda.
          final created = r.results
              .where((c) => _isItem(c.step, s.key) && c.createdId != null)
              .firstOrNull
              ?.createdId;
          next = next.copyWith(
              members: Map.of(next.members)
                ..remove(s.id)
                ..remove(created));
        }
      case GameStepKind.item:
        final d = next.items[s.key];
        if (d == null) continue;
        final left = GameItemDraft(
          data: x.dataDone ? const {} : d.data,
          texts: {
            for (final e in d.texts.entries)
              if (!x.localesDone.contains(e.key.$1) &&
                  !x.pendingLocales.containsKey(e.key.$1))
                e.key: e.value,
            for (final l in x.pendingLocales.entries)
              for (final t in l.value.entries)
                (l.key, t.key): DraftValue(
                    // La base es lo que había: si la versión no llegó a
                    // crearse, lo que no cambia deja de contar como cambio.
                    base:
                        apple?.find(s.key)?.locales[l.key]?.texts[t.key] ?? '',
                    value: t.value),
          },
          icons: {
            for (final e in d.icons.entries)
              if (!x.iconsDone.contains(e.key)) e.key: e.value
          },
        );
        // El icono de Google no se envía: hecho lo demás, ya no hace falta.
        final done = left.isEmpty || s.store == Store.google && x.ok;
        var key = s.key;
        final id = x.createdId;
        if (id != null) {
          next = next.withCreated(key, id);
          key = GameItemKey(key.store, key.kind, id);
        }
        next = done
            ? next.withoutItem(key)
            : next.copyWith(items: {...next.items, key: left});
    }
  }
  return next;
}

bool _isItem(GameStep s, GameItemKey key) =>
    s.kind == GameStepKind.item && s.key == key;

/// Guarda (o quita, si queda vacío) lo de Juegos de [appId].
LocalData withGameDraft(LocalData d, String appId, GameDraft? g) => d.copyWith(
    gameDrafts: g == null || g.isEmpty
        ? (Map.of(d.gameDrafts)..remove(appId))
        : {...d.gameDrafts, appId: g});

/// Una entrada de historial `games` por tienda.
List<HistoryEntry> gameHistoryEntries(
  LinkedApp app,
  GameApplyResult r,
  DateTime now, {
  required String productName,
}) =>
    [
      for (final store in Store.values)
        if (r.results.where((x) => x.step.store == store).toList()
            case final all when all.isNotEmpty)
          HistoryEntry(
            date: now,
            appId: app.id,
            productKey: 'games',
            productName: productName,
            store: store,
            changed: all.where((x) => x.ok).length,
            failed: all.where((x) => !x.ok && !x.unknown).length,
            kind: 'games',
            details: [
              for (final x in all)
                {
                  'store': store.name,
                  'step': x.step.kind.name,
                  'itemKind': x.step.itemKind.name,
                  'title': x.step.title,
                  'isNew': x.step.isNew,
                  'changes': x.step.changes.length,
                  'ok': x.unknown ? null : x.ok,
                  if (x.unknown) 'outcome': 'unknown',
                  'message': x.error?.message ?? '',
                },
            ],
          ),
    ];
