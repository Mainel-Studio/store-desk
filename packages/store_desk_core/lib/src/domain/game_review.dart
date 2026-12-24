import '../core/api_exception.dart';
import '../core/game_services.dart';
import '../core/models.dart';
import '../core/write_progress.dart';
import '../ports/game_writing.dart';
import 'game_rules.dart';

// Añadir logros, leaderboards y grupos a un borrador de envío de App Store
// Connect (spec juegos). El borrador no se envía a revisión: eso lo hace la
// persona en App Store Connect, y aquí no hay ninguna petición para hacerlo.

/// Lo más que cabe en un envío de Apple.
const kAppleMaxReviewItems = 200;

/// El borrador elegido. Sin [draft], se crea uno para [platform].
class GameReviewTarget {
  const GameReviewTarget.existing(GameReviewDraft this.draft) : _platform = '';
  const GameReviewTarget.create(this._platform) : draft = null;
  final GameReviewDraft? draft;
  final String _platform;

  String get platform => draft?.platform ?? _platform;
  String get id => draft?.id ?? 'new-$_platform';
  int get room => kAppleMaxReviewItems - (draft?.itemCount ?? 0);
}

/// Por qué un elemento no se puede añadir todavía.
enum GameReviewBlock {
  /// Tiene cambios en Store Desk sin aplicar: después ya no se podrían enviar.
  pending,

  /// No tiene ningún idioma.
  noLocales,

  /// Falta algún texto que Apple exige.
  noText,

  /// Falta un icono.
  noIcon,
}

class GameReviewCandidate {
  const GameReviewCandidate(this.view, [this.block]);
  final GameView view;
  final GameReviewBlock? block;
  GameItemKey get key => view.key;
}

/// Lo leído de App Store para elegir qué se añade y dónde.
class GameReviewPlan {
  GameReviewPlan(this.snapshot, this.targets, GameDraft draft)
      : candidates = [
          for (final kind in GameItemKind.values)
            for (final v in gameViews(Store.apple, kind, snapshot, draft))
              if (v.item case final i?
                  when i.versionEditable &&
                      i.versionId != null &&
                      i.data[GameField.archived] != 'true')
                GameReviewCandidate(v, _blockOf(v)),
        ];
  final GameSnapshot snapshot;
  final GameReviewTargets targets;

  /// Lo que tiene una versión preparada y no está en ningún envío.
  final List<GameReviewCandidate> candidates;

  /// Los borradores que hay (primero los que llevan una versión de la app) y
  /// uno nuevo para cada plataforma que no tiene. Un borrador sin enviar no se
  /// puede borrar con la API: no se crean de más.
  List<GameReviewTarget> get options => [
        for (final withVersion in const [true, false])
          for (final d in targets.drafts)
            if ((d.appVersion != null) == withVersion)
              GameReviewTarget.existing(d),
        for (final p in targets.platforms)
          if (!targets.drafts.any((d) => d.platform == p))
            GameReviewTarget.create(p),
      ];

  /// Lo elegido, tal como está ahora. Null: algo ha cambiado.
  List<GameReviewCandidate>? find(GameReviewChoice c) {
    if (!options.any((o) => o.id == c.target.id)) return null;
    final out = <GameReviewCandidate>[];
    for (final x in c.items) {
      final now = candidates.where((n) => n.key == x.key).firstOrNull;
      if (now == null ||
          now.block != null ||
          now.view.item!.versionId != x.view.item!.versionId) {
        return null;
      }
      out.add(now);
    }
    return out;
  }

  /// Apple pide que los primeros de cada tipo vayan con una versión de la app.
  bool needsAppVersion(GameReviewChoice c) =>
      c.target.draft?.appVersion == null &&
      c.items
          .any((x) => !snapshot.of(x.key.kind).any((other) => other.published));
}

GameReviewBlock? _blockOf(GameView v) {
  final locales = v.item!.locales;
  if (v.changed) return GameReviewBlock.pending;
  if (locales.isEmpty) return GameReviewBlock.noLocales;
  final needed = requiredGameTexts(Store.apple, v.kind);
  if (locales.values
      .any((l) => needed.any((f) => (l.texts[f] ?? '').trim().isEmpty))) {
    return GameReviewBlock.noText;
  }
  if (v.kind == GameItemKind.achievement &&
      locales.values.any((l) => l.imageId == null)) {
    return GameReviewBlock.noIcon;
  }
  return null;
}

/// Lo que la persona eligió.
class GameReviewChoice {
  const GameReviewChoice(this.target, this.items);
  final GameReviewTarget target;
  final List<GameReviewCandidate> items;
}

/// Las peticiones de [choice], con un id de muestra si el borrador es nuevo.
List<WriteRequest> gameReviewRequests(String appleAppId,
        GameReviewChoice choice, AppleGameRequests requests) =>
    [
      if (choice.target.draft == null)
        requests.createReviewDraft(appleAppId, choice.target.platform),
      for (final x in choice.items)
        requests.addToReviewDraft(x.key.kind, choice.target.draft?.id ?? '<id>',
            x.view.item!.versionId!),
    ];

/// Cómo acabó un elemento. [item] null: no se pudo crear el borrador.
class GameReviewStep {
  const GameReviewStep(this.item, [this.error]);
  final GameReviewCandidate? item;
  final ApiException? error;
  bool get ok => error == null;

  /// Sin respuesta o con un fallo de la tienda no se sabe si lo hizo.
  bool get unknown =>
      error != null && (error!.status == 0 || error!.status >= 500);
}

/// Añade lo elegido al borrador. Un fallo en uno no frena los demás.
Future<List<GameReviewStep>> applyGameReview(
  String appleAppId,
  GameReviewChoice choice, {
  required AppleGameRequests requests,
  required Future<Map<String, dynamic>> Function(WriteRequest) send,
  WriteProgressFn? onProgress,
}) async {
  ApiException api(Object e) => e is ApiException ? e : ApiException(0, '$e');
  final create = choice.target.draft == null;
  final meter =
      WriteProgressMeter(choice.items.length + (create ? 1 : 0), onProgress)
        ..at(store: Store.apple);
  var done = 0;
  var draftId = choice.target.draft?.id;
  if (draftId == null) {
    try {
      final r = await send(
          requests.createReviewDraft(appleAppId, choice.target.platform));
      draftId = (r['data'] as Map?)?['id'] as String?;
      if (draftId == null) {
        throw ApiException(0, 'La tienda no devolvió el id de lo creado.');
      }
    } catch (e) {
      meter.finish();
      return [GameReviewStep(null, api(e))];
    }
    meter.advanceTo(++done);
  }
  final out = <GameReviewStep>[];
  for (final x in choice.items) {
    meter.at(store: Store.apple, target: x.view.title);
    try {
      await send(requests.addToReviewDraft(
          x.key.kind, draftId, x.view.item!.versionId!));
      out.add(GameReviewStep(x));
    } catch (e) {
      out.add(GameReviewStep(x, api(e)));
    }
    meter.advanceTo(++done);
  }
  meter.finish();
  return out;
}

/// La entrada del historial.
HistoryEntry gameReviewHistory(
        LinkedApp app, List<GameReviewStep> steps, DateTime now,
        {required String productName}) =>
    HistoryEntry(
      date: now,
      appId: app.id,
      productKey: 'games',
      productName: productName,
      store: Store.apple,
      changed: steps.where((s) => s.ok).length,
      failed: steps.where((s) => !s.ok && !s.unknown).length,
      kind: 'games',
      details: [
        for (final s in steps)
          {
            'store': Store.apple.name,
            'step': 'review',
            if (s.item != null) 'itemKind': s.item!.key.kind.name,
            'title': s.item?.view.title ?? '',
            'ok': s.unknown ? null : s.ok,
            if (s.unknown) 'outcome': 'unknown',
            'message': s.error?.message ?? '',
          },
      ],
    );
