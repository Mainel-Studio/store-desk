import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Lectura de logros y leaderboards (spec juegos). Rutas y campos verificados
// el 2026-12-23 en el OpenAPI 4.6.1 de App Store Connect y en el
// descubrimiento de gamesconfiguration v1configuration.

String _f(String name) => fixture('games/$name');

Route _list(String kind, String file,
        {String owner = 'gameCenterDetails/gc1'}) =>
    Route('GET', '/v1/$owner/$kind', _f(file), query: const {
      'include': 'versions',
      'limit': '200',
      'limit[versions]': '50',
    });

Route _locs(String versions, String id, String file) =>
    Route('GET', '/v2/$versions/$id/localizations', _f(file),
        query: const {'include': 'image', 'limit': '200'});

List<Route> _apple() => [
      Route('GET', '/v1/apps/111/gameCenterDetail', _f('apple_detail.json'),
          query: const {'include': 'gameCenterGroup'}),
      _list('gameCenterAchievementsV2', 'apple_achievements.json'),
      _list('gameCenterLeaderboardsV2', 'apple_leaderboards.json'),
      _list('gameCenterLeaderboardSetsV2', 'apple_sets.json'),
      _locs('gameCenterAchievementVersions', 'av2', 'apple_ach_locs_av2.json'),
      _locs('gameCenterAchievementVersions', 'av3', 'apple_ach_locs_av3.json'),
      _locs('gameCenterLeaderboardVersions', 'bv1', 'apple_lb_locs.json'),
      _locs('gameCenterLeaderboardSetVersions', 'sv1', 'apple_set_locs.json'),
      Route(
          'GET',
          '/v2/gameCenterLeaderboardSets/s1/relationships/'
              'gameCenterLeaderboards',
          _f('apple_set_members.json'),
          query: const {'limit': '200'}),
    ];

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  GameCenterClient apple(FakeStore s) => GameCenterClient(AscClient(
      AppleCredentials('issuer-1', 'KEY123', keys.ecPem),
      httpClient: s.client));
  PlayGamesClient google(FakeStore s) => PlayGamesClient(PlayClient(
      GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
      httpClient: s.client,
      retryDelay: (_) async {}));

  group('Game Center', () {
    test('elementos, última versión, textos, icono y miembros', () async {
      final snap = await apple(FakeStore(_apple())).readGames('111');

      expect(snap.ownerType, 'gameCenterDetails');
      expect(snap.ownerId, 'gc1');
      final first = snap.of(GameItemKind.achievement).first;
      expect(first.versionId, 'av2', reason: 'la versión más nueva');
      expect(first.state, GameItemState.liveChanged);
      expect(first.published, isTrue);
      expect(first.data[GameField.points], '10');
      expect(first.data[GameField.hidden], 'false');
      expect(first.locales.keys, ['en-US', 'es-ES']);
      expect(first.locales['es-ES']!.texts[GameField.description],
          'Gana una partida');
      expect(first.locales['es-ES']!.texts[GameField.earned],
          'Ganaste una partida');
      expect(first.locales['en-US']!.imageId, 'i1');
      expect(first.locales['en-US']!.imageUrl, contains('256x256'));
      expect(first.locales['es-ES']!.imageId, isNull);
      expect(snap.of(GameItemKind.achievement)[1].state, GameItemState.live);

      final board = snap.of(GameItemKind.leaderboard).single;
      expect(board.state, GameItemState.inReview);
      expect(board.published, isFalse);
      expect(board.data[GameField.sort], 'desc');
      expect(board.data[GameField.recurrenceRule], 'FREQ=WEEKLY;INTERVAL=1');
      expect(board.locales['en-US']!.texts[GameField.suffix], 'points');
      expect(snap.members, {
        's1': ['b1']
      });
    });

    test('la última versión de un elemento recién creado', () async {
      String body(List<Object> data) => jsonEncode({'data': data});
      Object version(String id, int n) => {
            'type': 'gameCenterAchievementVersions',
            'id': id,
            'attributes': {'version': n},
          };
      Future<String?> read(List<Object> data) => apple(FakeStore([
            Route('GET', '/v2/gameCenterAchievements/a9/versions', body(data),
                query: const {'limit': '50'})
          ])).readGameVersion(GameItemKind.achievement, 'a9');
      expect(await read([version('v1', 1), version('v2', 2)]), 'v2');
      expect(await read([]), isNull);
    });

    test('borradores de envío: sin enviar, con su versión y sus elementos',
        () async {
      final s = FakeStore([
        Route(
            'GET',
            '/v1/reviewSubmissions',
            jsonEncode({
              'data': [
                {
                  'type': 'reviewSubmissions',
                  'id': 'd1',
                  'attributes': {'platform': 'IOS'},
                  'relationships': {
                    'appStoreVersionForReview': {
                      'data': {'type': 'appStoreVersions', 'id': 'v1'}
                    }
                  },
                },
                {'type': 'reviewSubmissions', 'id': 'd2'},
              ],
              'included': [
                {
                  'type': 'appStoreVersions',
                  'id': 'v1',
                  'attributes': {'versionString': '1.2'},
                }
              ],
            }),
            query: const {
              'filter[app]': '111',
              'filter[state]': 'READY_FOR_REVIEW',
              'include': 'appStoreVersionForReview',
              'limit': '200',
            }),
        Route(
            'GET',
            '/v1/apps/111/appStoreVersions',
            jsonEncode({
              'data': [
                for (final p in ['IOS', 'MAC_OS', 'IOS'])
                  {
                    'type': 'appStoreVersions',
                    'id': 'x',
                    'attributes': {'platform': p},
                  }
              ]
            }),
            query: const {
              'fields[appStoreVersions]': 'platform',
              'limit': '200'
            }),
        Route(
            'GET',
            '/v1/reviewSubmissions/d1/items',
            jsonEncode({
              'data': [
                for (final state in ['READY_FOR_REVIEW', 'REMOVED'])
                  {
                    'type': 'reviewSubmissionItems',
                    'id': state,
                    'attributes': {'state': state},
                  }
              ]
            }),
            query: const {'limit': '200'}),
        Route('GET', '/v1/reviewSubmissions/d2/items', '{"data": []}',
            query: const {'limit': '200'}),
      ]);
      final t = await apple(s).readReviewTargets('111');
      expect([
        for (final d in t.drafts) (d.id, d.platform, d.appVersion, d.itemCount)
      ], [
        ('d1', 'IOS', '1.2', 1),
        ('d2', '', null, 0),
      ]);
      expect(t.platforms, ['IOS', 'MAC_OS']);
    });

    test('del icono se sabe el archivo, salvo si no llegó entero', () async {
      Future<GameLocale> read(String state) async {
        final r = await apple(FakeStore([
          Route(
              'GET',
              '/v2/gameCenterAchievementVersions/v1/localizations',
              jsonEncode({
                'data': [
                  {
                    'type': 'gameCenterAchievementLocalizations',
                    'id': 'l1',
                    'attributes': {'locale': 'en-US', 'name': 'Win'},
                    'relationships': {
                      'image': {
                        'data': {
                          'type': 'gameCenterAchievementImages',
                          'id': 'i1'
                        }
                      }
                    },
                  }
                ],
                'included': [
                  {
                    'type': 'gameCenterAchievementImages',
                    'id': 'i1',
                    'attributes': {
                      'fileName': 'w.png',
                      'fileSize': 4,
                      'assetDeliveryState': {'state': state},
                    },
                  }
                ],
              }),
              query: const {'include': 'image', 'limit': '200'})
        ])).readGameLocales(GameItemKind.achievement, 'v1');
        return r['en-US']!;
      }

      expect((await read('COMPLETE')).imageFile, (name: 'w.png', size: 4));
      final cut = await read('AWAITING_UPLOAD');
      expect(cut.imageFile, isNull);
      expect(cut.imageId, 'i1');
    });

    test('sin Game Center (404) no hay nada configurado', () async {
      final s = FakeStore([
        Route('GET', '/v1/apps/111/gameCenterDetail',
            '{"errors":[{"detail":"not found"}]}',
            status: 404),
      ]);
      expect((await apple(s).readGames('111')).enabled, isFalse);
    });

    test('un 403 no se calla', () async {
      final s = FakeStore([
        Route('GET', '/v1/apps/111/gameCenterDetail',
            '{"errors":[{"detail":"forbidden"}]}',
            status: 403),
      ]);
      expect(
          apple(s).readGames('111'),
          throwsA(isA<ApiException>()
              .having((e) => e.message, 'mensaje', 'forbidden')));
    });

    test('en un grupo, los elementos compartidos cuelgan de él', () async {
      const empty = '{"data":[],"links":{}}';
      final s = FakeStore([
        Route(
            'GET',
            '/v1/apps/111/gameCenterDetail',
            '{"data":{"type":"gameCenterDetails","id":"gc1","relationships":'
                '{"gameCenterGroup":{"data":{"type":"gameCenterGroups",'
                '"id":"gr1"}}}}}'),
        for (final k in ['Achievements', 'Leaderboards', 'LeaderboardSets'])
          Route('GET', '/v1/gameCenterDetails/gc1/gameCenter${k}V2', empty),
        _list('gameCenterAchievementsV2', 'apple_achievements.json',
            owner: 'gameCenterGroups/gr1'),
        for (final k in ['Leaderboards', 'LeaderboardSets'])
          Route('GET', '/v1/gameCenterGroups/gr1/gameCenter${k}V2', empty),
        _locs(
            'gameCenterAchievementVersions', 'av2', 'apple_ach_locs_av2.json'),
        _locs(
            'gameCenterAchievementVersions', 'av3', 'apple_ach_locs_av3.json'),
      ]);
      final snap = await apple(s).readGames('111');
      expect(snap.ownerType, 'gameCenterGroups');
      expect(snap.of(GameItemKind.achievement).every((i) => i.shared), isTrue);
      expect(snap.orderOf(GameItemKind.achievement), ['a1', 'a2']);
    });
  });

  group('Play Games', () {
    const base = '/games/v1configuration/applications/123';
    List<Route> routes() => [
          Route('POST', '/token', googleToken()),
          Route('GET', '$base/achievements', _f('google_achievements_1.json'),
              query: const {'maxResults': '200'}),
          Route('GET', '$base/leaderboards', _f('google_leaderboards.json'),
              query: const {'maxResults': '200'}),
        ];

    test('un logro y un leaderboard con todos sus datos', () async {
      Map<String, dynamic> first(String file, int i) =>
          ((jsonDecode(_f(file))['items'] as List)[i] as Map)
              .cast<String, dynamic>();
      final a = PlayGamesClient.itemOf(
          GameItemKind.achievement, first('google_achievements_1.json', 0));
      expect(a.state, GameItemState.liveChanged,
          reason: 'el borrador tiene un idioma más que lo publicado');
      expect(a.locales['es-ES']!.texts[GameField.name], 'Primera victoria');
      final b = PlayGamesClient.itemOf(
          GameItemKind.achievement, first('google_achievements_2.json', 0));
      expect(b.state, GameItemState.draft);
      expect(b.data[GameField.incremental], 'true');
      expect(b.data[GameField.steps], '100');
      expect(b.data[GameField.hidden], 'true');
      final l = PlayGamesClient.itemOf(
          GameItemKind.leaderboard, first('google_leaderboards.json', 0));
      expect(l.data[GameField.sort], 'asc');
      expect(l.locales['en-US']!.texts[GameField.suffixSingular], 'second');
    });

    test('una página repetida se corta con un error', () async {
      final s = FakeStore(routes());
      expect(google(s).readGames('123'), throwsA(isA<ApiException>()));
    });

    test('recorre las páginas', () async {
      final s = FakeStore([
        Route('GET', '$base/achievements', _f('google_achievements_2.json'),
            query: const {'maxResults': '200', 'pageToken': 'p2'}),
        ...routes(),
      ]);
      final snap = await google(s).readGames('123');
      expect([for (final i in snap.of(GameItemKind.achievement)) i.id],
          ['G1', 'G2']);
      expect(snap.of(GameItemKind.leaderboard).single.id, 'L1');
    });

    test('el token no viaja a otra dirección', () async {
      final play = PlayClient(GoogleCredentials(
          'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'));
      for (final url in [
        'https://gamesconfiguration.googleapis.com.evil.test/x',
        'https://androidpublisher.googleapis.com/x',
        'https://gamesconfiguration.googleapis.com/games/v1/x',
      ]) {
        expect(() => play.gamesCall('GET', url, null),
            throwsA(isA<ArgumentError>()));
      }
    });
  });
}
