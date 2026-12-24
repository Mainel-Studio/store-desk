import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/games_support.dart';

// Añadir a un borrador de envío de App Store (spec juegos). Sin red. Peticiones
// verificadas el 2026-12-24 en el OpenAPI 4.6.1 de App Store Connect.

const _ios = GameReviewDraft(id: 'd1', platform: 'IOS');
const _iosVersion =
    GameReviewDraft(id: 'd2', platform: 'IOS', appVersion: '1.2', itemCount: 5);

GameReviewPlan _plan(GameSnapshot snap,
        {List<GameReviewDraft> drafts = const [],
        List<String> platforms = const ['IOS'],
        GameDraft? draft}) =>
    GameReviewPlan(
        snap, (drafts: drafts, platforms: platforms), draft ?? GameDraft());

GameReviewChoice _all(GameReviewPlan p) => GameReviewChoice(p.options.first, [
      for (final c in p.candidates)
        if (c.block == null) c
    ]);

Future<List<GameReviewStep>> _apply(GameReviewPlan p, FakeGameStores s) =>
    applyGameReview('111', _all(p),
        requests: kGameRequests.apple, send: s.ops.apple);

void main() {
  test('entra lo preparado; lo incompleto o sin aplicar dice por qué', () {
    final p = _plan(
      appleGames(achievements: [
        appleAchievement('ok', 'Ok'),
        appleAchievement('live', 'Live', state: 'LIVE'),
        appleAchievement('sent', 'Sent', state: 'IN_REVIEW'),
        appleAchievement('added', 'Added', state: 'READY_FOR_REVIEW'),
        appleAchievement('bare', 'Bare', locales: []),
        appleAchievement('icon', 'Icon', imageId: null),
        appleAchievement('edited', 'Edited'),
      ], leaderboards: [
        appleLeaderboard('b1', 'Board'),
      ]),
      draft: GameDraft().withItem(
          const GameItemKey(Store.apple, GameItemKind.achievement, 'edited'),
          (i) => i.withText('en-US', GameField.name, 'Edited', 'New')),
    );
    expect({
      for (final c in p.candidates) c.key.id: c.block
    }, {
      'ok': null,
      'bare': GameReviewBlock.noLocales,
      'icon': GameReviewBlock.noIcon,
      'edited': GameReviewBlock.pending,
      // Un leaderboard no necesita icono.
      'b1': null,
    });
  });

  test('primero el borrador con versión; uno nuevo solo donde no hay', () {
    final p = _plan(appleGames(),
        drafts: [_ios, _iosVersion], platforms: ['IOS', 'MAC_OS']);
    expect([for (final o in p.options) o.id], ['d2', 'd1', 'new-MAC_OS']);
    expect(p.options.first.room, 195);
  });

  test('los primeros de cada tipo piden una versión de la app', () {
    final first = appleGames(achievements: [appleAchievement('a', 'A')]);
    final later = appleGames(achievements: [
      appleAchievement('a', 'A'),
      appleAchievement('b', 'B', state: 'LIVE'),
    ]);
    bool needs(GameReviewPlan p) => p.needsAppVersion(_all(p));
    expect(needs(_plan(first)), isTrue);
    expect(needs(_plan(first, drafts: [_iosVersion])), isFalse);
    expect(needs(_plan(later)), isFalse);
  });

  test('crea el borrador y añade cada versión, sin enviar nada a revisión',
      () async {
    final p = _plan(appleGames(
        achievements: [appleAchievement('a', 'A')],
        leaderboards: [appleLeaderboard('b', 'B')],
        sets: const []));
    final s = FakeGameStores();
    final r = await _apply(p, s);
    expect(r.every((x) => x.ok), isTrue);
    expect(s.log, [
      'POST /v1/reviewSubmissions',
      'POST /v1/reviewSubmissionItems',
      'POST /v1/reviewSubmissionItems',
    ]);
    expect(s.sent.first.body, {
      'data': {
        'type': 'reviewSubmissions',
        'attributes': {'platform': 'IOS'},
        'relationships': {
          'app': {
            'data': {'type': 'apps', 'id': '111'}
          }
        },
      }
    });
    expect((s.sent[1].body['data'] as Map)['relationships'], {
      'reviewSubmission': {
        'data': {'type': 'reviewSubmissions', 'id': 'r1'}
      },
      'gameCenterAchievementVersion': {
        'data': {'type': 'gameCenterAchievementVersions', 'id': 'v-a'}
      },
    });
    expect(jsonEncode(s.sent[2].body),
        contains('"gameCenterLeaderboardVersion":{"data"'));
    expect(jsonEncode([for (final w in s.sent) w.body]),
        isNot(contains('submitted')));
    // Lo que se enseña antes son las mismas peticiones.
    expect([
      for (final w in gameReviewRequests('111', _all(p), kGameRequests.apple))
        w.url
    ], [
      for (final w in s.sent) w.url
    ]);
  });

  test('un fallo no frena los demás; sin borrador no se añade nada', () async {
    final p = _plan(
        appleGames(achievements: [
          appleAchievement('a', 'A'),
          appleAchievement('b', 'B'),
        ]),
        drafts: [_ios]);
    final one = await _apply(
        p,
        FakeGameStores(
            fail: (w) => jsonEncode(w.body).contains('v-a')
                ? ApiException(409, 'no')
                : null));
    expect([for (final x in one) x.ok], [false, true]);
    final h = gameReviewHistory(gamesApp, one, DateTime.utc(2026, 12, 24),
        productName: 'x');
    expect((h.changed, h.failed), (1, 1));

    final s = FakeGameStores(fail: (_) => ApiException(409, 'límite'));
    final none = await _apply(
        _plan(appleGames(achievements: [appleAchievement('a', 'A')])), s);
    expect(none.single.item, isNull);
    expect(s.sent, hasLength(1));
  });

  test('si algo cambia entre medias, lo elegido ya no vale', () {
    final before = appleGames(achievements: [appleAchievement('a', 'A')]);
    final choice = _all(_plan(before, drafts: [_ios]));
    expect(_plan(before, drafts: [_ios]).find(choice), hasLength(1));
    expect(_plan(before).find(choice), isNull,
        reason: 'el borrador ya no está');
    final sent = appleGames(
        achievements: [appleAchievement('a', 'A', state: 'READY_FOR_REVIEW')]);
    expect(_plan(sent, drafts: [_ios]).find(choice), isNull);
  });

  test('el error de Apple lleva el motivo que cuelga de él', () {
    final e = ApiException.fromApple(
        409,
        jsonEncode({
          'errors': [
            {
              'detail': 'This resource cannot be reviewed.',
              'meta': {
                'associatedErrors': {
                  '/v2/x': [
                    {'detail': 'Add an app version.'},
                    {'detail': 'Add an app version.'},
                  ]
                }
              },
            }
          ]
        }));
    expect(e.message, 'This resource cannot be reviewed. Add an app version.');
  });
}
