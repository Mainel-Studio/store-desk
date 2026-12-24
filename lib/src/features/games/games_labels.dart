import 'package:store_desk_core/store_desk_core.dart';

import '../../l10n.dart';

// Textos de Juegos: qué es cada campo, cada aviso y cada estado, en el
// idioma de la pantalla.

String gameKindLabel(AppLocalizations l, GameItemKind k) => switch (k) {
      GameItemKind.achievement => l.gamesAchievements,
      GameItemKind.leaderboard => l.gamesLeaderboards,
      GameItemKind.set => l.gamesSets,
    };

/// El nombre de un campo. La descripción de un logro de Apple es la de antes
/// de conseguirlo.
String gameFieldLabel(AppLocalizations l, GameField f,
        {Store? store, GameItemKind? kind}) =>
    l.gamesField(f == GameField.description &&
            store == Store.apple &&
            kind == GameItemKind.achievement
        ? 'beforeEarned'
        : f.name);

String gameStateLabel(AppLocalizations l, GameView v) => v.isNew
    ? l.gamesStateNew
    : v.item!.data[GameField.archived] == 'true'
        ? l.gamesArchived
        : l.gamesState(v.item!.state.name);

/// Un problema o aviso: «Puntos (en-US): como mucho 100».
String gameProblemText(AppLocalizations l, GameProblem p,
    {Store? store, GameItemKind? kind}) {
  final where = [
    if (p.field != null) gameFieldLabel(l, p.field!, store: store, kind: kind),
    if (p.locale != null) p.locale!,
  ].join(' · ');
  final text = l.gamesIssue(p.issue.name, '${p.limit ?? ''}');
  return where.isEmpty ? text : '$where: $text';
}

/// Un valor tal como se lee en la lista de cambios.
String gameValueText(AppLocalizations l, GameField? f, String v) {
  if (v.isEmpty) return l.listingNoValue;
  return switch (f) {
    GameField.hidden ||
    GameField.repeatable ||
    GameField.archived ||
    GameField.incremental ||
    GameField.visible =>
      v == 'true' ? l.gamesYes : l.gamesNo,
    GameField.formatter ||
    GameField.numberFormat ||
    GameField.submission ||
    GameField.sort =>
      l.gamesOption(v),
    _ => v,
  };
}

String gameStepTitle(AppLocalizations l, GameStep s) {
  final what = switch (s.kind) {
    GameStepKind.order => l.gamesOrderOf(gameKindLabel(l, s.itemKind)),
    GameStepKind.members => l.gamesMembersOf(s.title),
    GameStepKind.item => s.isNew ? l.gamesCreate(s.title) : s.title,
  };
  return '${s.store.label} · $what';
}

String gameChangeText(AppLocalizations l, GameStep s, GameChange c) {
  if (s.kind != GameStepKind.item) {
    return '${gameValueText(l, null, c.before)} → '
        '${gameValueText(l, null, c.after)}';
  }
  final field = c.field == null
      ? l.gamesIcon
      : gameFieldLabel(l, c.field!, store: s.store, kind: s.itemKind);
  final name = c.locale == null ? field : '${c.locale} · $field';
  // Del icono de la tienda solo se sabe si hay uno.
  final before = c.field == null
      ? (c.before.isEmpty ? l.listingNoValue : l.gamesIconInStore)
      : gameValueText(l, c.field, c.before);
  return '$name: $before → ${gameValueText(l, c.field, c.after)}';
}

/// Una línea del historial.
String gameHistoryLine(AppLocalizations l, Map<String, dynamic> d) {
  final kind =
      GameItemKind.values.where((k) => k.name == d['itemKind']).firstOrNull ??
          GameItemKind.achievement;
  final title = '${d['title'] ?? ''}';
  return switch (d['step']) {
    'order' => l.gamesOrderOf(gameKindLabel(l, kind)),
    'members' => l.gamesMembersOf(title),
    'review' => title.isEmpty
        ? l.gamesReviewNewDraft
        : l.gamesReviewAdded('${gameKindLabel(l, kind)} · $title'),
    _ => '${gameKindLabel(l, kind)} · '
        '${d['isNew'] == true ? l.gamesCreate(title) : title}',
  };
}

/// Los datos en una línea: «50 puntos · Oculto hasta conseguirlo · Una sola
/// vez». Solo lo que cambia cómo se juega.
String gameDataSummary(AppLocalizations l, GameView v) {
  String option(GameField f) =>
      v.value(f).isEmpty ? '' : l.gamesOption(v.value(f));
  final apple = v.store == Store.apple;
  return [
    ...switch (v.kind) {
      GameItemKind.achievement => [
          if (v.value(GameField.points).isNotEmpty)
            l.gamesPoints(v.value(GameField.points)),
          v.flag(GameField.hidden)
              ? l.gamesField(GameField.hidden.name)
              : l.gamesSummaryShown,
          if (apple)
            v.flag(GameField.repeatable)
                ? l.gamesSummaryRepeats
                : l.gamesSummaryOnce,
          if (v.flag(GameField.incremental))
            l.gamesSummarySteps(v.value(GameField.steps)),
        ],
      GameItemKind.leaderboard => [
          option(GameField.formatter),
          option(GameField.numberFormat),
          option(GameField.sort),
          if (v.value(GameField.recurrenceRule).isNotEmpty) l.gamesRecurring,
        ],
      GameItemKind.set => [
          v.value(GameField.referenceName),
          v.value(GameField.vendorId)
        ],
    },
    if (v.flag(GameField.archived)) l.gamesArchived,
  ].where((x) => x.isNotEmpty).join(' · ');
}

/// «Falta el icono en de-DE».
String gameMissingIconText(AppLocalizations l, GameProblem p) =>
    l.gamesNoIconIn(p.locale ?? '');
