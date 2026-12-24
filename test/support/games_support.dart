import 'package:store_desk_core/store_desk_core.dart';

// Elementos de Game Center y Play Games para los tests de Juegos.

const gamesApp = LinkedApp(
    id: 'g1',
    name: 'Orbit Tiles',
    appleAppId: '111',
    googlePackage: 'com.x',
    playGamesId: '123');

GameItem appleAchievement(String id, String name,
        {String state = 'PREPARE_FOR_SUBMISSION',
        bool? published,
        int points = 10,
        List<String> locales = const ['en-US'],
        String? imageId = 'img'}) =>
    GameItem(
      store: Store.apple,
      kind: GameItemKind.achievement,
      id: id,
      state: switch (state) {
        'LIVE' => GameItemState.live,
        'IN_REVIEW' => GameItemState.inReview,
        _ => GameItemState.draft,
      },
      published: published ?? state == 'LIVE',
      versionId: 'v-$id',
      versionState: state,
      data: {
        GameField.referenceName: name,
        GameField.vendorId: 'com.x.$id',
        GameField.points: '$points',
        GameField.hidden: 'false',
        GameField.repeatable: 'false',
        GameField.archived: 'false',
      },
      locales: {
        for (final l in locales)
          l: GameLocale(
              id: '$id-$l',
              imageId: imageId == null ? null : '$imageId-$l',
              texts: {
                GameField.name: name,
                GameField.description: 'Do $name',
                GameField.earned: 'Did $name',
              }),
      },
    );

GameItem appleLeaderboard(String id, String name,
        {String state = 'PREPARE_FOR_SUBMISSION'}) =>
    GameItem(
      store: Store.apple,
      kind: GameItemKind.leaderboard,
      id: id,
      state: state == 'LIVE' ? GameItemState.live : GameItemState.draft,
      published: state == 'LIVE',
      versionId: 'v-$id',
      versionState: state,
      data: {
        GameField.referenceName: name,
        GameField.vendorId: 'com.x.$id',
        GameField.formatter: 'INTEGER',
        GameField.submission: 'BEST_SCORE',
        GameField.sort: 'desc',
        GameField.visible: 'true',
        GameField.archived: 'false',
      },
      locales: {
        'en-US': GameLocale(id: '$id-en-US', texts: {GameField.name: name}),
      },
    );

GameItem googleAchievement(String id, String name,
        {bool published = false, int points = 10}) =>
    PlayGamesClient.itemOf(GameItemKind.achievement, {
      'kind': 'gamesConfiguration#achievementConfiguration',
      'id': id,
      'token': 'token-$id',
      'achievementType': 'STANDARD',
      'initialState': 'REVEALED',
      for (final part in ['draft', if (published) 'published'])
        part: {
          'name': {
            'translations': [
              {'locale': 'en-US', 'value': name}
            ]
          },
          'description': {
            'translations': [
              {'locale': 'en-US', 'value': 'Do $name'}
            ]
          },
          'pointValue': points,
          'iconUrl': 'https://lh3.googleusercontent.com/x',
        },
    });

GameSnapshot appleGames(
        {List<GameItem> achievements = const [],
        List<GameItem> leaderboards = const [],
        List<GameItem> sets = const [],
        Map<String, List<String>> members = const {}}) =>
    GameSnapshot(
      store: Store.apple,
      ownerType: 'gameCenterDetails',
      ownerId: 'gc1',
      items: {
        GameItemKind.achievement: achievements,
        GameItemKind.leaderboard: leaderboards,
        GameItemKind.set: sets,
      },
      members: members,
    );

GameSnapshot googleGames(
        {List<GameItem> achievements = const [],
        List<GameItem> leaderboards = const []}) =>
    GameSnapshot(store: Store.google, ownerId: '123', items: {
      GameItemKind.achievement: achievements,
      GameItemKind.leaderboard: leaderboards,
    });

LibraryImage gameImage(String id, {int size = 1024, int bytes = 4}) =>
    LibraryImage(
      id: id,
      fileName: '$id.png',
      format: 'png',
      width: size,
      height: size,
      fileSize: bytes,
      hasAlpha: false,
      addedAt: DateTime.utc(2026, 12, 23),
    );

/// Un logro nuevo con sus textos en [locales].
GameItemDraft newAchievement(Store store, String name,
    {List<String> locales = const ['en-US'], Map<GameField, String>? data}) {
  var d = GameItemDraft();
  final all = {
    ...gameDefaults(store, GameItemKind.achievement),
    if (store == Store.apple) ...{
      GameField.referenceName: name,
      GameField.vendorId: name.toLowerCase().replaceAll(' ', '_'),
    },
    ...?data,
  };
  for (final e in all.entries) {
    d = d.withData(e.key, '', e.value);
  }
  for (final l in locales) {
    d = d
        .withText(l, GameField.name, '', '$name $l')
        .withText(l, GameField.description, '', 'Do it')
        .withText(l, GameField.earned, '', store == Store.apple ? 'Done' : '');
  }
  return d;
}

/// Tiendas de mentira: apuntan lo que se manda y contestan como las de
/// verdad. [fail] decide qué petición falla.
class FakeGameStores {
  FakeGameStores(
      {this.fail,
      this.copied = const {},
      this.inlineVersion = false,
      this.noVersion = false});
  final ApiException? Function(WriteRequest w)? fail;

  /// Lo que trae una versión nueva de Apple.
  final Map<String, GameLocale> copied;
  final List<WriteRequest> sent = [];
  final List<int> uploads = [];

  /// La respuesta de crear trae el id de la versión.
  final bool inlineVersion;

  /// Apple no enseña ninguna versión de lo creado.
  final bool noVersion;
  final List<String> versionReads = [];
  var _n = 0;

  List<String> get log =>
      [for (final w in sent) '${w.method} ${Uri.parse(w.url).path}'];

  GameOps get ops => GameOps(
        apple: (w) async {
          final e = fail?.call(w);
          sent.add(w);
          if (e != null) throw e;
          final id = 'r${++_n}';
          return {
            'data': {
              'id': id,
              'attributes': {
                if (w.url.endsWith('Images'))
                  'uploadOperations': [
                    {
                      'method': 'PUT',
                      'url': 'https://upload.apple.com/$id',
                      'offset': 0,
                      'length': 4,
                      'requestHeaders': const <Object>[],
                    }
                  ],
              },
              'relationships': {
                // Como Apple: el enlace, sin el id de la versión.
                'versions': {
                  'links': {'related': 'https://x.test/$id/versions'},
                  if (inlineVersion)
                    'data': [
                      {'id': 'ver-$id'}
                    ]
                }
              },
            }
          };
        },
        google: (w) async {
          final e = fail?.call(w);
          sent.add(w);
          if (e != null) throw e;
          return {'id': 'G${++_n}'};
        },
        upload: (ops, bytes) async => uploads.add(bytes.length),
        readVersion: (kind, itemId) async {
          versionReads.add(itemId);
          return noVersion ? null : 'ver-$itemId';
        },
        readLocales: (kind, versionId) async => copied,
      );
}
