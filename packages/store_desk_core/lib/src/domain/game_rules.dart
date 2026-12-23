import '../core/game_services.dart';
import '../core/listing_text.dart';
import '../core/models.dart';
import '../core/screenshots.dart';

// Reglas de logros y leaderboards (spec juegos): lo que la tienda rechazaría
// se dice antes de enviar. Límites verificados el 2026-12-23 en la ayuda de
// App Store Connect y de Play Console (enlaces en la spec).

const kAppleMaxPoints = 100;
const kAppleMaxTotalPoints = 1000;
const kAppleMaxAchievements = 100;
const kAppleMaxLeaderboards = 100;
const kAppleMaxLeaderboardsWithSets = 500;
const kAppleMaxSets = 100;
const kGoogleMaxPoints = 200;
const kGoogleMaxTotalPoints = 2000;
const kGoogleMaxAchievements = 400;
const kGoogleMaxLeaderboards = 70;
const kGameIdMax = 100;
const kGoogleGameNameMax = 100;
const kGoogleGameDescriptionMax = 500;
const kAppleGameImageSize = 1024;
const kGoogleGameIconSize = 512;

/// Lo que va mal, o conviene saber, de un elemento.
enum GameIssue {
  // Impiden enviarlo
  required,
  badNumber,
  pointsRange,
  pointsStep,
  tooLong,
  badId,
  duplicateId,
  duplicateName,
  noLocales,
  stepsRange,
  scoreRangeOne,
  scoreRangeOrder,
  recurrencePartial,
  recurrenceInvalid,
  recurrenceOverlap,
  lockedField,
  imageMissing,
  imageFormat,
  imageSize,
  inReview,
  storeChanged,
  gone,
  notEnabled,
  tooMany,
  totalPoints,
  memberMissing,

  // Avisos
  appliesWithoutReview,
  scoreRangeDeletes,
  noImage,
  sharedItem,
  newVersion,
  leaderboardWithoutSet,
}

/// Un aviso o problema, con el campo y el idioma si los hay.
class GameProblem {
  const GameProblem(this.issue, {this.field, this.locale, this.limit});
  final GameIssue issue;
  final GameField? field;
  final String? locale;

  /// El límite que se pasa, para el texto.
  final int? limit;

  @override
  bool operator ==(Object other) =>
      other is GameProblem &&
      other.issue == issue &&
      other.field == field &&
      other.locale == locale &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(issue, field, locale, limit);

  @override
  String toString() =>
      '${issue.name}(${[field?.name, locale, limit].nonNulls.join(', ')})';
}

/// Los datos que ya no cambian una vez publicado el elemento.
Set<GameField> lockedGameFields(GameView view) {
  if (view.isNew) return const {};
  final published = view.item!.published;
  return switch (view.store) {
    // El id de Apple no cambia nunca, ni antes de publicar.
    Store.apple => {
        GameField.vendorId,
        if (published) GameField.points,
      },
    Store.google => published
        ? const {GameField.hidden, GameField.incremental, GameField.sort}
        : const {},
    Store.microsoft => const {},
  };
}

/// Lo que impide enviar [view]. [all] son todos los de su tienda y tipo.
List<GameProblem> gameProblems(
    GameView view, List<GameView> all, GameDraft draft) {
  final out = <GameProblem>[];
  void add(GameIssue i, {GameField? f, String? l, int? limit}) =>
      out.add(GameProblem(i, field: f, locale: l, limit: limit));
  final apple = view.store == Store.apple;
  final kind = view.kind;

  bool need(GameField f) {
    if (view.value(f).trim().isNotEmpty) return true;
    add(GameIssue.required, f: f);
    return false;
  }

  int? number(GameField f) {
    final n = int.tryParse(view.value(f).trim());
    if (n == null) add(GameIssue.badNumber, f: f);
    return n;
  }

  // Datos
  if (apple) {
    need(GameField.referenceName);
    if (need(GameField.vendorId)) {
      final id = view.value(GameField.vendorId).trim();
      if (id.length > kGameIdMax) {
        add(GameIssue.tooLong, f: GameField.vendorId, limit: kGameIdMax);
      }
      if (!RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(id)) {
        add(GameIssue.badId, f: GameField.vendorId);
      }
      if (all.any((o) =>
          o.key != view.key && o.value(GameField.vendorId).trim() == id)) {
        add(GameIssue.duplicateId, f: GameField.vendorId);
      }
    }
  }
  if (kind == GameItemKind.achievement && need(GameField.points)) {
    final p = number(GameField.points);
    final max = apple ? kAppleMaxPoints : kGoogleMaxPoints;
    if (p != null) {
      // Solo se mira lo que se cambia: lo que ya está lo aceptó la tienda.
      final touched = view.isNew || view.draft?.data[GameField.points] != null;
      if (touched && (p < 1 || p > max)) {
        add(GameIssue.pointsRange, f: GameField.points, limit: max);
      } else if (touched && !apple && p % 5 != 0) {
        add(GameIssue.pointsStep, f: GameField.points);
      }
    }
    if (!apple && view.flag(GameField.incremental)) {
      final steps = need(GameField.steps) ? number(GameField.steps) : null;
      if (steps != null && steps < 2) {
        add(GameIssue.stepsRange, f: GameField.steps);
      }
    }
  }
  if (kind == GameItemKind.leaderboard) {
    _scoreRange(view, add);
    if (apple) {
      _recurrence(view, add);
    } else if (view.value(GameField.numberFormat) == 'CURRENCY') {
      need(GameField.currency);
    }
  }
  for (final f in lockedGameFields(view)) {
    if (view.draft?.data[f] != null) add(GameIssue.lockedField, f: f);
  }

  // Textos
  if (view.isNew && view.locales.isEmpty) add(GameIssue.noLocales);
  final touched = view.draft?.locales ?? const <String>{};
  for (final l in view.locales) {
    if (!view.isNew && !touched.contains(l)) continue;
    for (final f in requiredGameTexts(view.store, kind)) {
      if (view.text(l, f).trim().isEmpty) {
        add(GameIssue.required, f: f, l: l);
      }
    }
    if (!apple) {
      void max(GameField f, int limit) {
        if (listingLength(view.text(l, f)) > limit) {
          add(GameIssue.tooLong, f: f, l: l, limit: limit);
        }
      }

      max(GameField.name, kGoogleGameNameMax);
      if (kind == GameItemKind.achievement) {
        max(GameField.description, kGoogleGameDescriptionMax);
      }
    }
  }
  // Google no tiene un id propio que elegir: repetir el nombre casi siempre
  // es crear dos veces lo mismo (p. ej. tras importar el ZIP).
  if (!apple && view.isNew) {
    final names = view.names;
    if (all.any(
        (o) => o.key != view.key && o.names.intersection(names).isNotEmpty)) {
      add(GameIssue.duplicateName, f: GameField.name);
    }
  }

  // Iconos
  if (apple) {
    for (final e in (view.draft?.icons ?? const <String, String>{}).entries) {
      out.addAll(
          gameImageProblems(draft.image(e.value), Store.apple, locale: e.key));
    }
  }
  return out;
}

/// Los textos que la tienda exige en cada idioma.
List<GameField> requiredGameTexts(Store store, GameItemKind kind) => [
      GameField.name,
      if (kind == GameItemKind.achievement) ...[
        GameField.description,
        if (store == Store.apple) GameField.earned,
      ],
    ];

typedef _Add = void Function(GameIssue i,
    {GameField? f, String? l, int? limit});

void _scoreRange(GameView v, _Add add) {
  final min = v.value(GameField.scoreMin).trim();
  final max = v.value(GameField.scoreMax).trim();
  final a = BigInt.tryParse(min), b = BigInt.tryParse(max);
  if (min.isNotEmpty && a == null) {
    add(GameIssue.badNumber, f: GameField.scoreMin);
  }
  if (max.isNotEmpty && b == null) {
    add(GameIssue.badNumber, f: GameField.scoreMax);
  }
  if (v.store == Store.apple && min.isEmpty != max.isEmpty) {
    add(GameIssue.scoreRangeOne,
        f: min.isEmpty ? GameField.scoreMin : GameField.scoreMax);
  }
  if (a != null && b != null && a >= b) {
    add(GameIssue.scoreRangeOrder, f: GameField.scoreMax);
  }
}

void _recurrence(GameView v, _Add add) {
  const fields = [
    GameField.recurrenceStart,
    GameField.recurrenceDuration,
    GameField.recurrenceRule,
  ];
  // Lo que ya está en la tienda puede llevar una regla que no conocemos.
  if (!v.isNew && !fields.any((f) => v.draft?.data[f] != null)) return;
  final empty = [
    for (final f in fields)
      if (v.value(f).trim().isEmpty) f
  ];
  if (empty.length == fields.length) return;
  if (empty.isNotEmpty) {
    add(GameIssue.recurrencePartial, f: empty.first);
    return;
  }
  if (DateTime.tryParse(v.value(GameField.recurrenceStart)) == null) {
    add(GameIssue.recurrenceInvalid, f: GameField.recurrenceStart);
  }
  final duration = parseIsoDuration(v.value(GameField.recurrenceDuration));
  if (duration == null ||
      duration < const Duration(minutes: 5) ||
      duration > const Duration(days: 30)) {
    add(GameIssue.recurrenceInvalid, f: GameField.recurrenceDuration);
  }
  final rule = GameRecurrence.parse(v.value(GameField.recurrenceRule));
  if (rule == null) {
    add(GameIssue.recurrenceInvalid, f: GameField.recurrenceRule);
  } else if (duration != null && duration > rule.period) {
    add(GameIssue.recurrenceOverlap, f: GameField.recurrenceDuration);
  }
}

/// Lo que va mal en una imagen para [store]. Null: ya no está en la
/// biblioteca.
List<GameProblem> gameImageProblems(LibraryImage? img, Store store,
    {String? locale}) {
  if (img == null) return [GameProblem(GameIssue.imageMissing, locale: locale)];
  final size = store == Store.apple ? kAppleGameImageSize : kGoogleGameIconSize;
  return [
    if (img.format != 'png' && img.format != 'jpeg')
      GameProblem(GameIssue.imageFormat, locale: locale),
    if (img.width != size || img.height != size)
      GameProblem(GameIssue.imageSize, locale: locale, limit: size),
  ];
}

/// Los límites de una tienda que pasan todos los elementos juntos.
List<GameProblem> gameTotals(Store store, GameItemKind kind, List<GameView> all,
    {bool hasSets = false}) {
  final apple = store == Store.apple;
  final max = switch (kind) {
    GameItemKind.achievement =>
      apple ? kAppleMaxAchievements : kGoogleMaxAchievements,
    GameItemKind.leaderboard => apple
        ? (hasSets ? kAppleMaxLeaderboardsWithSets : kAppleMaxLeaderboards)
        : kGoogleMaxLeaderboards,
    GameItemKind.set => kAppleMaxSets,
  };
  // Un archivado de Apple ya no cuenta para los jugadores, pero la ayuda no
  // dice que deje sitio: se cuenta todo y se avisa por exceso.
  final points = gamePoints(all);
  final maxPoints = apple ? kAppleMaxTotalPoints : kGoogleMaxTotalPoints;
  return [
    if (all.length > max) GameProblem(GameIssue.tooMany, limit: max),
    if (kind == GameItemKind.achievement && points > maxPoints)
      GameProblem(GameIssue.totalPoints, limit: maxPoints),
  ];
}

/// Los puntos de todos los logros, sin los archivados.
int gamePoints(List<GameView> all) => all
    .where((v) => !v.flag(GameField.archived))
    .fold(0, (t, v) => t + (int.tryParse(v.value(GameField.points)) ?? 0));

/// Lo que conviene saber antes de enviar [view].
List<GameProblem> gameWarnings(GameView view, GameDraft draft) {
  final item = view.item;
  final d = view.draft;
  final apple = view.store == Store.apple;
  final data = d?.data.keys.toSet() ?? const <GameField>{};
  return [
    if (apple && item != null && item.published && data.isNotEmpty)
      const GameProblem(GameIssue.appliesWithoutReview),
    if (apple &&
        item != null &&
        (data.contains(GameField.scoreMin) ||
            data.contains(GameField.scoreMax)) &&
        view.value(GameField.scoreMin).trim().isNotEmpty)
      const GameProblem(GameIssue.scoreRangeDeletes),
    if (item != null && item.shared) const GameProblem(GameIssue.sharedItem),
    if (apple &&
        item != null &&
        item.needsNewVersion &&
        (d?.locales.isNotEmpty ?? false))
      const GameProblem(GameIssue.newVersion),
    if (apple && view.kind == GameItemKind.achievement)
      for (final l in d?.locales ?? const <String>{})
        if (item?.locales[l]?.imageId == null && d!.icons[l] == null)
          GameProblem(GameIssue.noImage, locale: l),
  ];
}
