// Juegos en el modo demo: Demo Focus premia la constancia con logros y un
// leaderboard semanal. Datos inventados y fijos.

import 'package:store_desk_core/store_desk_core.dart';

/// La app de la demo que enseña «Juegos».
const demoGamesAppId = 'demo-focus';
const demoPlayGamesId = '100000000222';

typedef _Achievement = ({
  String id,
  int points,
  bool hidden,
  Map<String, (String name, String todo, String done)> texts,
});

const _achievements = <_Achievement>[
  (
    id: 'first',
    points: 10,
    hidden: false,
    texts: {
      'en-US': (
        'First session',
        'Finish one focus session.',
        'You finished your first session.'
      ),
      'es-ES': (
        'Primera sesión',
        'Termina una sesión de concentración.',
        'Has terminado tu primera sesión.'
      ),
      'de-DE': (
        'Erste Sitzung',
        'Beende eine Fokus-Sitzung.',
        'Du hast deine erste Sitzung beendet.'
      ),
    },
  ),
  (
    id: 'week',
    points: 25,
    hidden: false,
    texts: {
      'en-US': (
        'Seven-day streak',
        'Focus seven days in a row.',
        'You focused seven days in a row.'
      ),
      'es-ES': (
        'Racha de siete días',
        'Concéntrate siete días seguidos.',
        'Te has concentrado siete días seguidos.'
      ),
      'de-DE': (
        'Sieben Tage am Stück',
        'Fokussiere dich sieben Tage in Folge.',
        'Sieben Tage in Folge geschafft.'
      ),
    },
  ),
  (
    id: 'night',
    points: 50,
    hidden: true,
    texts: {
      'en-US': (
        'Night owl',
        'Finish a session after midnight.',
        'You finished a session after midnight.'
      ),
      'es-ES': (
        'Ave nocturna',
        'Termina una sesión después de medianoche.',
        'Has terminado una sesión después de medianoche.'
      ),
    },
  ),
];

GameItem _appleAchievement(_Achievement a) => GameItem(
      store: Store.apple,
      kind: GameItemKind.achievement,
      id: 'gc-${a.id}',
      state: GameItemState.live,
      published: true,
      versionId: 'gc-${a.id}-v1',
      versionState: 'LIVE',
      data: {
        GameField.referenceName: a.texts['en-US']!.$1,
        GameField.vendorId: 'com.example.demofocus.${a.id}',
        GameField.points: '${a.points}',
        GameField.hidden: '${a.hidden}',
        GameField.repeatable: 'false',
        GameField.archived: 'false',
      },
      locales: {
        for (final e in a.texts.entries)
          e.key: GameLocale(
              id: 'gc-${a.id}-${e.key}',
              imageId: 'gc-${a.id}-${e.key}-icon',
              texts: {
                GameField.name: e.value.$1,
                GameField.description: e.value.$2,
                GameField.earned: e.value.$3,
              }),
      },
    );

GameItem _googleAchievement(_Achievement a) => GameItem(
      store: Store.google,
      kind: GameItemKind.achievement,
      id: 'pg-${a.id}',
      state: GameItemState.live,
      published: true,
      data: {
        // Uno distinto, para que se vea el aviso de diferencias.
        GameField.points: a.id == 'week' ? '30' : '${a.points}',
        GameField.hidden: '${a.hidden}',
        GameField.incremental: 'false',
      },
      locales: {
        for (final e in a.texts.entries)
          e.key: GameLocale(texts: {
            GameField.name: e.value.$1,
            GameField.description: e.value.$2,
          }),
      },
    );

GameItem _appleLeaderboard(String id, String name, String es,
        {String? rule, String? duration}) =>
    GameItem(
      store: Store.apple,
      kind: GameItemKind.leaderboard,
      id: 'gc-$id',
      state: GameItemState.live,
      published: true,
      versionId: 'gc-$id-v1',
      versionState: 'LIVE',
      data: {
        GameField.referenceName: name,
        GameField.vendorId: 'com.example.demofocus.$id',
        GameField.formatter: 'INTEGER',
        GameField.submission: 'BEST_SCORE',
        GameField.sort: 'desc',
        GameField.visible: 'true',
        GameField.archived: 'false',
        if (rule != null) ...{
          GameField.recurrenceStart: '2026-01-05T00:00:00Z',
          GameField.recurrenceDuration: duration!,
          GameField.recurrenceRule: rule,
        },
      },
      locales: {
        'en-US': GameLocale(id: 'gc-$id-en', texts: {
          GameField.name: name,
          GameField.suffixSingular: ' minute',
          GameField.suffix: ' minutes',
        }),
        'es-ES': GameLocale(id: 'gc-$id-es', texts: {
          GameField.name: es,
          GameField.suffixSingular: ' minuto',
          GameField.suffix: ' minutos',
        }),
      },
    );

GameSnapshot demoAppleGames() => GameSnapshot(
      store: Store.apple,
      ownerType: 'gameCenterDetails',
      ownerId: 'gc-demo',
      items: {
        GameItemKind.achievement: [
          for (final a in _achievements) _appleAchievement(a)
        ],
        GameItemKind.leaderboard: [
          _appleLeaderboard('total', 'Focus minutes', 'Minutos concentrado'),
          _appleLeaderboard('weekly', 'This week', 'Esta semana',
              rule: 'FREQ=WEEKLY;INTERVAL=1', duration: 'P7D'),
        ],
      },
    );

GameSnapshot demoGoogleGames() => GameSnapshot(
      store: Store.google,
      ownerId: demoPlayGamesId,
      items: {
        // El último aún no está en Google Play.
        GameItemKind.achievement: [
          for (final a in _achievements.take(2)) _googleAchievement(a)
        ],
        GameItemKind.leaderboard: [
          GameItem(
            store: Store.google,
            kind: GameItemKind.leaderboard,
            id: 'pg-total',
            state: GameItemState.live,
            published: true,
            data: {
              GameField.sort: 'desc',
              GameField.numberFormat: 'NUMERIC',
              GameField.decimals: '0',
            },
            locales: {
              'en-US': GameLocale(texts: {GameField.name: 'Focus minutes'}),
              'es-ES':
                  GameLocale(texts: {GameField.name: 'Minutos concentrado'}),
            },
          ),
        ],
      },
    );

/// Un cambio a medias: el alemán que le falta a un logro.
GameDraft demoGameDraft() => GameDraft(items: {
      const GameItemKey(Store.apple, GameItemKind.achievement, 'gc-night'):
          GameItemDraft()
              .withText('de-DE', GameField.name, '', 'Nachteule')
              .withText('de-DE', GameField.description, '',
                  'Beende eine Sitzung nach Mitternacht.')
              .withText('de-DE', GameField.earned, '',
                  'Du hast nach Mitternacht eine Sitzung beendet.'),
    });
