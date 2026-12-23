import '../../core/api_exception.dart';
import '../../core/game_services.dart';
import '../../core/models.dart';
import '../../ports/store_readers.dart';
import 'play_client.dart';

/// Play Games Services Publishing API (`games/v1configuration`). Solo
/// transporte. Todo lo que se escribe va al borrador: publicarlo se hace en
/// Play Console, la API no lo permite.
class PlayGamesClient implements GoogleGamesReader {
  PlayGamesClient(this._play);
  final PlayClient _play;

  static String _path(GameItemKind k) => switch (k) {
        GameItemKind.achievement => 'achievements',
        GameItemKind.leaderboard => 'leaderboards',
        GameItemKind.set =>
          throw ArgumentError.value(k, 'tipo', 'no existe en Play Games'),
      };

  @override
  Future<GameSnapshot> readGames(String projectId) async => GameSnapshot(
        store: Store.google,
        ownerId: projectId,
        items: {
          for (final k in const [
            GameItemKind.achievement,
            GameItemKind.leaderboard
          ])
            k: await _list(projectId, k),
        },
      );

  Future<List<GameItem>> _list(String projectId, GameItemKind kind) async {
    final out = <GameItem>[];
    final seen = <String>{};
    String? page;
    do {
      final query = {
        'maxResults': '200',
        if (page != null) 'pageToken': page,
      };
      final j = await _play.gamesCall(
          'GET',
          '${PlayClient.gamesBase}/applications/'
              '${Uri.encodeComponent(projectId)}/${_path(kind)}'
              '?${Uri(queryParameters: query).query}',
          null);
      for (final x in ((j['items'] as List?) ?? const []).whereType<Map>()) {
        out.add(itemOf(kind, x.cast<String, dynamic>()));
      }
      final next = j['nextPageToken'];
      page = next is String && next.isNotEmpty ? next : null;
      if (page != null && !seen.add(page)) {
        throw ApiException(0, 'Play Games repitió una página.');
      }
    } while (page != null);
    return out;
  }

  static Map<String, dynamic> _map(Object? v) =>
      v is Map ? v.cast<String, dynamic>() : const {};

  /// Lo editable: el borrador o, si no lo hay, lo publicado.
  static Map<String, dynamic> _detail(Map<String, dynamic> raw) =>
      _map(raw['draft'] ?? raw['published']);

  static Map<String, String> _bundle(Object? v) => {
        for (final t in ((_map(v)['translations'] as List?) ?? const [])
            .whereType<Map>())
          '${t['locale']}': '${t['value'] ?? ''}',
      };

  static const _suffixes = {
    GameField.suffixSingular: 'one',
    GameField.suffix: 'other',
  };

  static GameItem itemOf(GameItemKind kind, Map<String, dynamic> raw) {
    final d = _detail(raw);
    final format = _map(d['scoreFormat']);
    final data = <GameField, String>{};
    void put(GameField f, Object? v) {
      if (v != null) data[f] = '$v';
    }

    if (kind == GameItemKind.achievement) {
      put(GameField.points, d['pointValue']);
      put(GameField.hidden, raw['initialState'] == 'HIDDEN');
      put(GameField.incremental, raw['achievementType'] == 'INCREMENTAL');
      put(GameField.steps, raw['stepsToUnlock']);
    } else {
      put(GameField.sort,
          raw['scoreOrder'] == 'SMALLER_IS_BETTER' ? 'asc' : 'desc');
      put(GameField.scoreMin, raw['scoreMin']);
      put(GameField.scoreMax, raw['scoreMax']);
      put(GameField.numberFormat, format['numberFormatType']);
      put(GameField.decimals, format['numDecimalPlaces']);
      put(GameField.currency, format['currencyCode']);
    }
    final texts = <String, Map<GameField, String>>{};
    void words(GameField f, Object? bundle) {
      for (final e in _bundle(bundle).entries) {
        (texts[e.key] ??= {})[f] = e.value;
      }
    }

    words(GameField.name, d['name']);
    if (kind == GameItemKind.achievement) {
      words(GameField.description, d['description']);
    } else {
      final suffix = _map(format['suffix']);
      for (final e in _suffixes.entries) {
        words(e.key, suffix[e.value]);
      }
    }
    final published = raw['published'] is Map;
    return GameItem(
      store: Store.google,
      kind: kind,
      id: '${raw['id']}',
      published: published,
      state: !published
          ? GameItemState.draft
          : raw['draft'] == null || _same(raw['draft'], raw['published'])
              ? GameItemState.live
              : GameItemState.liveChanged,
      data: data,
      locales: {
        for (final e in texts.entries) e.key: GameLocale(texts: e.value),
      },
      iconUrl: d['iconUrl'] as String?,
      raw: raw,
    );
  }

  /// Igualdad de JSON, sin contar `kind` (el tipo de recurso).
  static bool _same(Object? a, Object? b) {
    if (a is Map && b is Map) {
      final keys = {...a.keys, ...b.keys}..remove('kind');
      return keys.every((k) => _same(a[k], b[k]));
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_same(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  // ----------------------------------------------------------- Peticiones

  static WriteRequest createItemRequest(
          GameItemKind kind, String projectId, GameView view) =>
      WriteRequest(
          'POST',
          '${PlayClient.gamesBase}/applications/'
              '${Uri.encodeComponent(projectId)}/${_path(kind)}',
          _body(kind, view));

  static WriteRequest updateItemRequest(GameItemKind kind, GameView view) =>
      WriteRequest(
          'PUT',
          '${PlayClient.gamesBase}/${_path(kind)}/'
              '${Uri.encodeComponent(view.key.id)}',
          _body(kind, view));

  /// El recurso entero: lo leído con los cambios encima. `published` es de
  /// solo lectura y no se manda.
  static Map<String, dynamic> _body(GameItemKind kind, GameView view) {
    final raw = view.item?.raw ?? const <String, dynamic>{};
    final old = _detail(raw);
    final edited = view.draft?.data.keys.toSet() ?? const <GameField>{};
    bool sets(GameField f) => view.isNew || edited.contains(f);
    String v(GameField f) => view.value(f).trim();

    Object? bundle(GameField f, Object? before) {
      final kept = [
        for (final t in ((_map(before)['translations'] as List?) ?? const [])
            .whereType<Map>())
          if (view.draft?.texts.containsKey(('${t['locale']}', f)) != true)
            t.cast<String, dynamic>()
          else if (view.text('${t['locale']}', f).isNotEmpty)
            {
              ...t.cast<String, dynamic>(),
              'value': view.text('${t['locale']}', f)
            }
      ];
      final has = {for (final t in kept) '${t['locale']}'};
      final all = [
        ...kept,
        for (final l in view.locales)
          if (!has.contains(l) && view.text(l, f).isNotEmpty)
            {'locale': l, 'value': view.text(l, f)}
      ];
      return all.isEmpty ? null : {..._map(before), 'translations': all};
    }

    final body = {...raw}..remove('published');
    final draft = {...old};
    void put(Map<String, dynamic> to, String name, Object? value) =>
        value == null ? to.remove(name) : to[name] = value;

    put(draft, 'name', bundle(GameField.name, old['name']));
    if (kind == GameItemKind.achievement) {
      put(draft, 'description',
          bundle(GameField.description, old['description']));
      if (sets(GameField.points)) {
        draft['pointValue'] = int.parse(v(GameField.points));
      }
      if (sets(GameField.hidden)) {
        body['initialState'] =
            view.flag(GameField.hidden) ? 'HIDDEN' : 'REVEALED';
      }
      if (sets(GameField.incremental)) {
        body['achievementType'] =
            view.flag(GameField.incremental) ? 'INCREMENTAL' : 'STANDARD';
      }
      if (!view.flag(GameField.incremental)) {
        body.remove('stepsToUnlock');
      } else if (sets(GameField.steps)) {
        body['stepsToUnlock'] = int.parse(v(GameField.steps));
      }
    } else {
      if (sets(GameField.sort)) {
        body['scoreOrder'] = v(GameField.sort) == 'asc'
            ? 'SMALLER_IS_BETTER'
            : 'LARGER_IS_BETTER';
      }
      void bound(GameField f, String name) {
        if (sets(f)) put(body, name, v(f).isEmpty ? null : v(f));
      }

      bound(GameField.scoreMin, 'scoreMin');
      bound(GameField.scoreMax, 'scoreMax');
      final format = {..._map(old['scoreFormat'])};
      if (sets(GameField.numberFormat)) {
        format['numberFormatType'] = v(GameField.numberFormat);
      }
      if (sets(GameField.decimals)) {
        put(format, 'numDecimalPlaces', int.tryParse(v(GameField.decimals)));
      }
      if (sets(GameField.currency)) {
        put(format, 'currencyCode',
            v(GameField.currency).isEmpty ? null : v(GameField.currency));
      }
      final suffix = {..._map(format['suffix'])};
      for (final e in _suffixes.entries) {
        put(suffix, e.value, bundle(e.key, suffix[e.value]));
      }
      put(format, 'suffix', suffix.isEmpty ? null : suffix);
      draft['scoreFormat'] = format;
    }
    body['draft'] = draft;
    return body;
  }
}
