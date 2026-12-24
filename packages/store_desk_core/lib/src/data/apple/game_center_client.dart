import 'dart:math' show min;

import '../../core/api_exception.dart';
import '../../core/game_services.dart';
import '../../core/listing_text.dart';
import '../../core/models.dart';
import '../../ports/store_readers.dart';
import 'asc_client.dart';

/// Game Center en la App Store Connect API: recursos `v2` (los `v1` están
/// obsoletos). Solo transporte: las reglas viven en el dominio.
class GameCenterClient implements AppleGamesReader {
  GameCenterClient(this._asc);
  final AscClient _asc;
  static const _host = 'https://api.appstoreconnect.apple.com';

  /// Lecturas de idiomas a la vez: una por elemento.
  static const _parallel = 6;

  static String _items(GameItemKind k) => switch (k) {
        GameItemKind.achievement => 'gameCenterAchievements',
        GameItemKind.leaderboard => 'gameCenterLeaderboards',
        GameItemKind.set => 'gameCenterLeaderboardSets',
      };

  /// `gameCenterAchievement`: de aquí salen `…Versions`, `…Localizations` e
  /// `…Images`.
  static String _one(GameItemKind k) {
    final t = _items(k);
    return t.substring(0, t.length - 1);
  }

  /// El nombre de la relación con la versión.
  static String _own(GameItemKind k) => switch (k) {
        GameItemKind.achievement => 'achievement',
        GameItemKind.leaderboard => 'leaderboard',
        GameItemKind.set => 'leaderboardSet',
      };

  static String _seg(String s) => encodeListingSegment(s);

  static Map<String, dynamic> _attrs(Map<String, dynamic> i) =>
      (i['attributes'] as Map?)?.cast<String, dynamic>() ?? const {};

  static Object? _rel(Map<String, dynamic> i, String name) =>
      ((i['relationships'] as Map?)?[name] as Map?)?['data'];

  // -------------------------------------------------------------- Lectura

  @override
  Future<GameSnapshot> readGames(String appId) async {
    final Map<String, dynamic> j;
    try {
      j = await _asc.readOne(
          '/v1/apps/${_seg(appId)}/gameCenterDetail?include=gameCenterGroup');
    } on ApiException catch (e) {
      // Sin Game Center la app no tiene este recurso.
      if (e.status == 404) return GameSnapshot(store: Store.apple);
      rethrow;
    }
    final detail = (j['data'] as Map?)?.cast<String, dynamic>();
    if (detail == null) return GameSnapshot(store: Store.apple);
    final detailId = detail['id'] as String;
    final groupId = (_rel(detail, 'gameCenterGroup') as Map?)?['id'] as String?;

    final items = <GameItemKind, List<GameItem>>{};
    for (final kind in GameItemKind.values) {
      final own = await _readItems(
          kind, '/v1/gameCenterDetails/${_seg(detailId)}', false);
      final shared = groupId == null
          ? const <GameItem>[]
          : await _readItems(
              kind, '/v1/gameCenterGroups/${_seg(groupId)}', true);
      final ids = {for (final i in shared) i.id};
      items[kind] = [
        ...shared,
        for (final i in own)
          if (!ids.contains(i.id)) i
      ];
    }
    final sets = items[GameItemKind.set]!;
    final members = <String, List<String>>{};
    await _each(sets, (s) async {
      final r = await _asc.readAll('/v2/gameCenterLeaderboardSets/'
          '${_seg(s.id)}/relationships/gameCenterLeaderboards?limit=200');
      members[s.id] = [for (final x in r.data) x['id'] as String];
    });
    return GameSnapshot(
      store: Store.apple,
      ownerType: groupId == null ? 'gameCenterDetails' : 'gameCenterGroups',
      ownerId: groupId ?? detailId,
      items: items,
      members: members,
    );
  }

  /// Los elementos que cuelgan de [owner], cada uno con su última versión.
  Future<List<GameItem>> _readItems(
      GameItemKind kind, String owner, bool shared) async {
    final r = await _asc.readAll('$owner/${_items(kind)}V2'
        '?include=versions&limit=200&limit%5Bversions%5D=50');
    final versions = {
      for (final v in r.included)
        if (v['type'] == '${_one(kind)}Versions') v['id'] as String: _attrs(v)
    };
    final out = List<GameItem?>.filled(r.data.length, null);
    await _each([for (var i = 0; i < r.data.length; i++) i], (i) async {
      final x = r.data[i];
      final ids = [
        for (final v in (_rel(x, 'versions') as List?) ?? const [])
          (v as Map)['id'] as String
      ];
      num number(String id) => (versions[id]?['version'] as num?) ?? 0;
      ids.sort((a, b) => number(b).compareTo(number(a)));
      final latest = ids.firstOrNull;
      final state = latest == null ? null : versions[latest]?['state'];
      final live = ids.any(
          (v) => kPublishedGameVersionStates.contains(versions[v]?['state']));
      out[i] = GameItem(
        store: Store.apple,
        kind: kind,
        id: x['id'] as String,
        state: _state('${state ?? ''}', live),
        published: live,
        data: _dataOf(kind, _attrs(x)),
        locales:
            latest == null ? const {} : await readGameLocales(kind, latest),
        versionId: latest,
        versionState: state as String?,
        shared: shared,
      );
    });
    return [for (final i in out) i!];
  }

  static GameItemState _state(String state, bool live) => switch (state) {
        'LIVE' || 'REPLACED_WITH_NEW_VERSION' => GameItemState.live,
        'PREPARE_FOR_SUBMISSION' ||
        'DEVELOPER_REJECTED' ||
        '' =>
          live ? GameItemState.liveChanged : GameItemState.draft,
        'REJECTED' => GameItemState.rejected,
        'READY_FOR_REVIEW' => GameItemState.readyForReview,
        _ => GameItemState.inReview,
      };

  static Map<GameField, String> _dataOf(
      GameItemKind kind, Map<String, dynamic> a) {
    final out = <GameField, String>{};
    void put(GameField f, Object? v) {
      if (v != null && gameFields(Store.apple, kind).contains(f)) out[f] = '$v';
    }

    put(GameField.referenceName, a['referenceName']);
    put(GameField.vendorId, a['vendorIdentifier']);
    put(GameField.points, a['points']);
    final before = a['showBeforeEarned'];
    put(GameField.hidden, before is bool ? !before : null);
    put(GameField.repeatable, a['repeatable']);
    put(GameField.archived, a['archived'] ?? false);
    put(GameField.formatter, a['defaultFormatter']);
    put(GameField.submission, a['submissionType']);
    final sort = a['scoreSortType'];
    put(GameField.sort, sort is String ? sort.toLowerCase() : null);
    put(GameField.scoreMin, a['scoreRangeStart']);
    put(GameField.scoreMax, a['scoreRangeEnd']);
    final visibility = a['visibility'];
    put(GameField.visible,
        visibility == null ? null : visibility == 'SHOW_FOR_ALL');
    put(GameField.recurrenceStart, a['recurrenceStartDate']);
    put(GameField.recurrenceDuration, a['recurrenceDuration']);
    put(GameField.recurrenceRule, a['recurrenceRule']);
    return out;
  }

  static const _textAttrs = {
    GameField.name: 'name',
    GameField.earned: 'afterEarnedDescription',
    GameField.suffix: 'formatterSuffix',
    GameField.suffixSingular: 'formatterSuffixSingular',
    GameField.formatterOverride: 'formatterOverride',
  };

  static String _textAttr(GameItemKind kind, GameField f) =>
      f == GameField.description
          ? (kind == GameItemKind.achievement
              ? 'beforeEarnedDescription'
              : 'description')
          : _textAttrs[f]!;

  @override
  Future<String?> readGameVersion(GameItemKind kind, String itemId) async {
    final r = await _asc
        .readAll('/v2/${_items(kind)}/${_seg(itemId)}/versions?limit=50');
    num number(Map<String, dynamic> v) => (_attrs(v)['version'] as num?) ?? 0;
    final all = [...r.data]..sort((a, b) => number(b).compareTo(number(a)));
    return all.firstOrNull?['id'] as String?;
  }

  /// El archivo de un icono, si Apple lo recibió entero.
  static ({String name, int size})? _imageFile(Map<String, dynamic>? image) {
    final state = (image?['assetDeliveryState'] as Map?)?['state'];
    if (state == 'AWAITING_UPLOAD' || state == 'FAILED') return null;
    return switch ((image?['fileName'], image?['fileSize'])) {
      (final String name, final int size) => (name: name, size: size),
      _ => null,
    };
  }

  @override
  Future<Map<String, GameLocale>> readGameLocales(
      GameItemKind kind, String versionId) async {
    final r = await _asc.readAll('/v2/${_one(kind)}Versions/${_seg(versionId)}'
        '/localizations?include=image&limit=200');
    final images = {for (final i in r.included) i['id']: _attrs(i)};
    return {
      for (final l in r.data)
        _attrs(l)['locale'] as String: GameLocale(
          id: l['id'] as String,
          texts: {
            for (final f in gameFields(Store.apple, kind))
              if (f.localized && _attrs(l)[_textAttr(kind, f)] != null)
                f: '${_attrs(l)[_textAttr(kind, f)]}',
          },
          imageId: (_rel(l, 'image') as Map?)?['id'] as String?,
          imageUrl: switch (images[(_rel(l, 'image') as Map?)?['id']]
              ?['imageAsset']) {
            final Map asset => AscClient.imageAssetUrl(asset, 256),
            _ => null,
          },
          imageFile: _imageFile(images[(_rel(l, 'image') as Map?)?['id']]),
        ),
    };
  }

  @override
  Future<GameReviewTargets> readReviewTargets(String appId) async {
    final id = _seg(appId);
    final drafts = await _asc.readAll('/v1/reviewSubmissions'
        '?filter%5Bapp%5D=$id&filter%5Bstate%5D=READY_FOR_REVIEW'
        '&include=appStoreVersionForReview&limit=200');
    final versions = await _asc.readAll('/v1/apps/$id/appStoreVersions'
        '?fields%5BappStoreVersions%5D=platform&limit=200');
    final names = {
      for (final v in drafts.included)
        if (v['type'] == 'appStoreVersions') v['id']: _attrs(v)['versionString']
    };
    final out = List<GameReviewDraft?>.filled(drafts.data.length, null);
    await _each([for (var i = 0; i < out.length; i++) i], (i) async {
      final d = drafts.data[i];
      final draftId = d['id'] as String;
      final items = await _asc
          .readAll('/v1/reviewSubmissions/${_seg(draftId)}/items?limit=200');
      final version = (_rel(d, 'appStoreVersionForReview') as Map?)?['id'];
      out[i] = GameReviewDraft(
        id: draftId,
        platform: _attrs(d)['platform'] as String? ?? '',
        appVersion: version == null ? null : '${names[version] ?? ''}',
        itemCount:
            items.data.where((x) => _attrs(x)['state'] != 'REMOVED').length,
      );
    });
    final platforms = <String>{
      for (final v in versions.data)
        if (_attrs(v)['platform'] case final String p) p
    };
    return (
      drafts: [for (final d in out) d!],
      platforms: [...platforms],
    );
  }

  static Future<void> _each<T>(
      List<T> all, Future<void> Function(T) work) async {
    for (var i = 0; i < all.length; i += _parallel) {
      await Future.wait(
          all.sublist(i, min(i + _parallel, all.length)).map(work));
    }
  }

  // ----------------------------------------------------------- Peticiones

  static Map<String, Object?> _writeData(Map<GameField, String> data) {
    final out = <String, Object?>{};
    for (final e in data.entries) {
      final v = e.value;
      // Vacío: se borra el dato (rango y repetición son opcionales).
      final text = v.trim().isEmpty ? null : v.trim();
      switch (e.key) {
        case GameField.referenceName:
          out['referenceName'] = v.trim();
        case GameField.vendorId:
          out['vendorIdentifier'] = v.trim();
        case GameField.points:
          out['points'] = int.parse(v);
        case GameField.hidden:
          out['showBeforeEarned'] = v != 'true';
        case GameField.repeatable:
          out['repeatable'] = v == 'true';
        case GameField.archived:
          out['archived'] = v == 'true';
        case GameField.formatter:
          out['defaultFormatter'] = v;
        case GameField.submission:
          out['submissionType'] = v;
        case GameField.sort:
          out['scoreSortType'] = v.toUpperCase();
        case GameField.scoreMin:
          out['scoreRangeStart'] = text;
        case GameField.scoreMax:
          out['scoreRangeEnd'] = text;
        case GameField.visible:
          out['visibility'] = v == 'true' ? 'SHOW_FOR_ALL' : 'HIDE_FOR_ALL';
        case GameField.recurrenceStart:
          out['recurrenceStartDate'] = text;
        case GameField.recurrenceDuration:
          out['recurrenceDuration'] = text;
        case GameField.recurrenceRule:
          out['recurrenceRule'] = text;
        default:
          throw ArgumentError.value(e.key, 'campo', 'no es de Game Center');
      }
    }
    return out;
  }

  static WriteRequest createItemRequest(GameItemKind kind, String ownerType,
      String ownerId, Map<GameField, String> data) {
    // La versión se crea a la vez: Apple exige una.
    const local = r'${version}';
    final versions = '${_one(kind)}Versions';
    return WriteRequest('POST', '$_host/v2/${_items(kind)}', {
      'data': {
        'type': _items(kind),
        'attributes': _writeData({
          for (final e in data.entries)
            // Recién creado no se archiva, y un dato opcional vacío no va.
            if (e.key != GameField.archived && e.value.trim().isNotEmpty)
              e.key: e.value
        }),
        'relationships': {
          ownerType == 'gameCenterGroups'
              ? 'gameCenterGroup'
              : 'gameCenterDetail': {
            'data': {'type': ownerType, 'id': ownerId}
          },
          'versions': {
            'data': [
              {'type': versions, 'id': local}
            ]
          },
        },
      },
      'included': [
        {'type': versions, 'id': local}
      ],
    });
  }

  static WriteRequest patchItemRequest(
          GameItemKind kind, String id, Map<GameField, String> data) =>
      WriteRequest('PATCH', '$_host/v2/${_items(kind)}/${_seg(id)}', {
        'data': {
          'type': _items(kind),
          'id': id,
          'attributes': _writeData(data),
        }
      });

  static WriteRequest createVersionRequest(GameItemKind kind, String itemId) =>
      WriteRequest('POST', '$_host/v2/${_one(kind)}Versions', {
        'data': {
          'type': '${_one(kind)}Versions',
          'relationships': {
            _own(kind): {
              'data': {'type': _items(kind), 'id': itemId}
            },
          },
        }
      });

  static Map<String, Object?> _writeTexts(
          GameItemKind kind, Map<GameField, String> texts,
          {required bool create}) =>
      {
        for (final e in texts.entries)
          if (!create || e.value.isNotEmpty)
            _textAttr(kind, e.key): e.value.isEmpty ? null : e.value,
      };

  static WriteRequest createLocaleRequest(GameItemKind kind, String versionId,
          String locale, Map<GameField, String> texts) =>
      WriteRequest('POST', '$_host/v2/${_one(kind)}Localizations', {
        'data': {
          'type': '${_one(kind)}Localizations',
          'attributes': {
            'locale': locale,
            ..._writeTexts(kind, texts, create: true),
          },
          'relationships': {
            'version': {
              'data': {'type': '${_one(kind)}Versions', 'id': versionId}
            },
          },
        }
      });

  static WriteRequest patchLocaleRequest(
          GameItemKind kind, String localeId, Map<GameField, String> texts) =>
      WriteRequest(
          'PATCH', '$_host/v2/${_one(kind)}Localizations/${_seg(localeId)}', {
        'data': {
          'type': '${_one(kind)}Localizations',
          'id': localeId,
          'attributes': _writeTexts(kind, texts, create: false),
        }
      });

  static WriteRequest reserveImageRequest(
          GameItemKind kind, String localeId, String fileName, int fileSize) =>
      WriteRequest('POST', '$_host/v2/${_one(kind)}Images', {
        'data': {
          'type': '${_one(kind)}Images',
          'attributes': {'fileName': fileName, 'fileSize': fileSize},
          'relationships': {
            'localization': {
              'data': {'type': '${_one(kind)}Localizations', 'id': localeId}
            },
          },
        }
      });

  static WriteRequest commitImageRequest(GameItemKind kind, String imageId) =>
      WriteRequest('PATCH', '$_host/v2/${_one(kind)}Images/${_seg(imageId)}', {
        'data': {
          'type': '${_one(kind)}Images',
          'id': imageId,
          'attributes': {'uploaded': true},
        }
      });

  static WriteRequest deleteImageRequest(GameItemKind kind, String imageId) =>
      WriteRequest(
          'DELETE', '$_host/v2/${_one(kind)}Images/${_seg(imageId)}', const {});

  /// Crea un borrador de envío. No lo envía: para eso haría falta cambiarle
  /// `submitted`, y Store Desk no lo hace.
  static WriteRequest createReviewDraftRequest(String appId, String platform) =>
      WriteRequest('POST', '$_host/v1/reviewSubmissions', {
        'data': {
          'type': 'reviewSubmissions',
          'attributes': {'platform': platform},
          'relationships': {
            'app': {
              'data': {'type': 'apps', 'id': appId}
            },
          },
        }
      });

  static WriteRequest addToReviewDraftRequest(
          GameItemKind kind, String draftId, String versionId) =>
      WriteRequest('POST', '$_host/v1/reviewSubmissionItems', {
        'data': {
          'type': 'reviewSubmissionItems',
          'relationships': {
            'reviewSubmission': {
              'data': {'type': 'reviewSubmissions', 'id': draftId}
            },
            '${_one(kind)}Version': {
              'data': {'type': '${_one(kind)}Versions', 'id': versionId}
            },
          },
        }
      });

  static WriteRequest setOrderRequest(GameItemKind kind, String ownerType,
          String ownerId, List<String> ids) =>
      WriteRequest(
          'PATCH',
          '$_host/v1/$ownerType/${_seg(ownerId)}/relationships/'
              '${_items(kind)}V2',
          _linkages(_items(kind), ids));

  static WriteRequest setMembersRequest(String setId, List<String> ids) =>
      WriteRequest(
          'PATCH',
          '$_host/v2/gameCenterLeaderboardSets/${_seg(setId)}/relationships/'
              'gameCenterLeaderboards',
          _linkages('gameCenterLeaderboards', ids));

  static Map<String, dynamic> _linkages(String type, List<String> ids) => {
        'data': [
          for (final id in ids) {'type': type, 'id': id}
        ]
      };
}
