import 'listing_text.dart';
import 'models.dart';
import 'screenshots.dart';

// Logros y leaderboards de Game Center y Play Games (spec juegos). Las dos
// tiendas se leen a la misma forma: datos por campo y textos por idioma. Los
// valores son siempre texto; cada adaptador los pasa a los tipos de su API.

/// Qué es un elemento. Los grupos de leaderboards solo existen en Apple.
enum GameItemKind { achievement, leaderboard, set }

/// Un campo de un elemento. Los que tienen idioma son [localized].
enum GameField {
  // Datos
  vendorId,
  referenceName,
  points,

  /// 'true' si el logro no se ve hasta conseguirlo.
  hidden,
  repeatable,
  archived,

  /// Logro por pasos (Google).
  incremental,
  steps,
  formatter,

  /// `BEST_SCORE` o `MOST_RECENT_SCORE`.
  submission,

  /// 'desc': gana la puntuación más alta. 'asc': la más baja.
  sort,
  scoreMin,
  scoreMax,

  /// 'true' si el leaderboard se ve en el juego.
  visible,
  recurrenceStart,
  recurrenceDuration,
  recurrenceRule,

  /// `NUMERIC`, `TIME_DURATION` o `CURRENCY` (Google).
  numberFormat,
  decimals,
  currency,

  // Textos
  name(localized: true),

  /// Google: la descripción. Apple: en un logro, la de antes de conseguirlo.
  description(localized: true),

  /// Apple: la descripción de un logro ya conseguido.
  earned(localized: true),
  suffixSingular(localized: true),
  suffix(localized: true),

  /// Formato propio de un idioma (Apple). Se conserva; no se edita.
  formatterOverride(localized: true);

  const GameField({this.localized = false});
  final bool localized;
}

/// Los campos que tiene un elemento en cada tienda, en el orden en que se
/// enseñan. Vacío: esa tienda no tiene ese tipo de elemento.
List<GameField> gameFields(Store store, GameItemKind kind) =>
    switch ((store, kind)) {
      (Store.apple, GameItemKind.achievement) => const [
          GameField.referenceName,
          GameField.vendorId,
          GameField.points,
          GameField.hidden,
          GameField.repeatable,
          GameField.archived,
          GameField.name,
          GameField.description,
          GameField.earned,
        ],
      (Store.apple, GameItemKind.leaderboard) => const [
          GameField.referenceName,
          GameField.vendorId,
          GameField.formatter,
          GameField.submission,
          GameField.sort,
          GameField.scoreMin,
          GameField.scoreMax,
          GameField.visible,
          GameField.recurrenceStart,
          GameField.recurrenceDuration,
          GameField.recurrenceRule,
          GameField.archived,
          GameField.name,
          GameField.description,
          GameField.suffixSingular,
          GameField.suffix,
          GameField.formatterOverride,
        ],
      (Store.apple, GameItemKind.set) => const [
          GameField.referenceName,
          GameField.vendorId,
          GameField.name,
        ],
      (Store.google, GameItemKind.achievement) => const [
          GameField.points,
          GameField.hidden,
          GameField.incremental,
          GameField.steps,
          GameField.name,
          GameField.description,
        ],
      (Store.google, GameItemKind.leaderboard) => const [
          GameField.sort,
          GameField.scoreMin,
          GameField.scoreMax,
          GameField.numberFormat,
          GameField.decimals,
          GameField.currency,
          GameField.name,
          GameField.suffixSingular,
          GameField.suffix,
        ],
      _ => const [],
    };

/// Lo que ya lleva un elemento nuevo, para no preguntar lo evidente.
Map<GameField, String> gameDefaults(Store store, GameItemKind kind) => {
      if (kind == GameItemKind.achievement) ...{
        GameField.points: '10',
        GameField.hidden: 'false',
        if (store == Store.apple) GameField.repeatable: 'false',
        if (store == Store.google) GameField.incremental: 'false',
      },
      if (kind == GameItemKind.leaderboard) ...{
        GameField.sort: 'desc',
        if (store == Store.apple) ...{
          GameField.formatter: 'INTEGER',
          GameField.submission: 'BEST_SCORE',
          GameField.visible: 'true',
        },
        if (store == Store.google) GameField.numberFormat: 'NUMERIC',
      },
    };

/// Formatos de puntuación de Game Center (OpenAPI 4.6.1).
const kAppleGameFormatters = [
  'INTEGER',
  'DECIMAL_POINT_1_PLACE',
  'DECIMAL_POINT_2_PLACE',
  'DECIMAL_POINT_3_PLACE',
  'ELAPSED_TIME_MINUTE',
  'ELAPSED_TIME_SECOND',
  'ELAPSED_TIME_CENTISECOND',
  'MONEY_EURO',
  'MONEY_EURO_DECIMAL',
  'MONEY_DOLLAR',
  'MONEY_DOLLAR_DECIMAL',
  'MONEY_POUND',
  'MONEY_POUND_DECIMAL',
  'MONEY_FRANC',
  'MONEY_FRANC_DECIMAL',
  'MONEY_KRONER',
  'MONEY_KRONER_DECIMAL',
  'MONEY_YEN',
];

/// Formatos de puntuación de Play Games.
const kGoogleGameFormats = ['NUMERIC', 'TIME_DURATION', 'CURRENCY'];

/// Cómo está un elemento en su tienda.
enum GameItemState {
  /// Nunca publicado: solo está preparado.
  draft,

  /// Publicado, sin nada pendiente.
  live,

  /// Publicado, con cambios preparados y sin publicar.
  liveChanged,

  /// Añadido a un borrador de envío, sin enviar: los textos no se pueden
  /// tocar mientras esté en él.
  readyForReview,

  /// Enviado, en revisión o aprobado sin salir: los textos no se
  /// pueden tocar.
  inReview,

  /// Apple lo rechazó: se puede corregir.
  rejected,
}

/// Estados de una versión de Game Center en los que se editan sus textos.
const kEditableGameVersionStates = {
  'PREPARE_FOR_SUBMISSION',
  'DEVELOPER_REJECTED',
  'REJECTED',
};

/// Estados en los que hay que crear otra versión para cambiar los textos.
const kPublishedGameVersionStates = {'LIVE', 'REPLACED_WITH_NEW_VERSION'};

/// Un borrador de envío que ya existe, sin enviar.
class GameReviewDraft {
  const GameReviewDraft({
    required this.id,
    this.platform = '',
    this.appVersion,
    this.itemCount = 0,
  });
  final String id;

  /// Vacío: Apple no dice de qué plataforma es.
  final String platform;

  /// La versión de la app que lleva, o null.
  final String? appVersion;
  final int itemCount;
}

/// Dónde se puede añadir: los borradores que hay y las plataformas de la app.
typedef GameReviewTargets = ({
  List<GameReviewDraft> drafts,
  List<String> platforms,
});

/// Un idioma de un elemento, tal como está en la tienda.
class GameLocale {
  GameLocale({
    this.id,
    Map<GameField, String> texts = const {},
    this.imageId,
    this.imageUrl,
    this.imageFile,
  }) : texts = Map.unmodifiable(texts);

  /// Id del recurso de idioma (Apple).
  final String? id;
  final Map<GameField, String> texts;
  final String? imageId;
  final String? imageUrl;

  /// El archivo que se subió como icono. Null: no se sabe, o no llegó entero.
  final ({String name, int size})? imageFile;
}

/// Un logro, leaderboard o grupo tal como está en la tienda.
class GameItem {
  GameItem({
    required this.store,
    required this.kind,
    required this.id,
    required this.state,
    Map<GameField, String> data = const {},
    Map<String, GameLocale> locales = const {},
    this.versionId,
    this.versionState,
    this.published = false,
    this.shared = false,
    this.iconUrl,
    this.raw = const {},
  })  : data = Map.unmodifiable(data),
        locales = Map.unmodifiable(locales);

  final Store store;
  final GameItemKind kind;
  final String id;
  final GameItemState state;

  /// Ha llegado a los jugadores alguna vez: hay datos que ya no cambian.
  final bool published;
  final Map<GameField, String> data;
  final Map<String, GameLocale> locales;

  /// La versión más nueva (Apple) y su estado.
  final String? versionId;
  final String? versionState;

  /// De un grupo de Game Center: lo comparten varias apps.
  final bool shared;

  /// El icono único de Google.
  final String? iconUrl;

  /// El recurso de Google entero: `update` lo sustituye, así que lo que
  /// Store Desk no conoce se devuelve tal cual.
  final Map<String, dynamic> raw;

  GameItemKey get key => GameItemKey(store, kind, id);

  bool get versionEditable => kEditableGameVersionStates.contains(versionState);
  bool get needsNewVersion =>
      kPublishedGameVersionStates.contains(versionState);
}

/// Lo leído de una tienda.
class GameSnapshot {
  GameSnapshot({
    required this.store,
    this.ownerType,
    this.ownerId,
    Map<GameItemKind, List<GameItem>> items = const {},
    Map<String, List<String>> members = const {},
  })  : items = Map.unmodifiable({
          for (final e in items.entries)
            e.key: List<GameItem>.unmodifiable(e.value)
        }),
        members = Map.unmodifiable(members);

  final Store store;

  /// De quién cuelgan los elementos: `gameCenterDetails` o, si la app
  /// comparte Game Center con otras, `gameCenterGroups`. En Google, null.
  final String? ownerType;

  /// Su id. Null: el juego no está configurado en esa tienda.
  final String? ownerId;
  final Map<GameItemKind, List<GameItem>> items;

  /// Leaderboards de cada grupo, en su orden (Apple).
  final Map<String, List<String>> members;

  bool get enabled => ownerId != null;
  List<GameItem> of(GameItemKind kind) => items[kind] ?? const [];

  /// Los ids que se ordenan en Apple: los del grupo de Game Center si la app
  /// está en uno; si no, los de la app.
  List<String> orderOf(GameItemKind kind) => [
        for (final i in of(kind))
          if (i.shared == (ownerType == 'gameCenterGroups')) i.id
      ];

  GameItem? find(GameItemKey key) => key.store != store
      ? null
      : of(key.kind).where((i) => i.id == key.id).firstOrNull;
}

/// Qué elemento es: tienda, tipo e id. Los que aún no existen en la tienda
/// llevan un id propio que empieza por `new-`.
class GameItemKey {
  const GameItemKey(this.store, this.kind, this.id);
  final Store store;
  final GameItemKind kind;
  final String id;

  bool get isNew => isNewGameId(id);

  String toKeyString() => '${store.name}|${kind.name}|$id';

  factory GameItemKey.parse(String s) {
    final p = s.split('|');
    if (p.length != 3) throw FormatException('GameItemKey: $s');
    return GameItemKey(
        Store.values.byName(p[0]), GameItemKind.values.byName(p[1]), p[2]);
  }

  @override
  bool operator ==(Object other) =>
      other is GameItemKey &&
      other.store == store &&
      other.kind == kind &&
      other.id == id;

  @override
  int get hashCode => Object.hash(store, kind, id);

  @override
  String toString() => toKeyString();
}

bool isNewGameId(String id) => id.startsWith('new-');

/// Cambios sin aplicar de un elemento.
class GameItemDraft {
  GameItemDraft({
    Map<GameField, DraftValue> data = const {},
    Map<(String locale, GameField field), DraftValue> texts = const {},
    Map<String, String> icons = const {},
  })  : data = Map.unmodifiable(data),
        texts = Map.unmodifiable(texts),
        icons = Map.unmodifiable(icons);

  final Map<GameField, DraftValue> data;
  final Map<(String, GameField), DraftValue> texts;

  /// Idioma → id de imagen de la biblioteca. En Google hay un solo icono y
  /// va con el idioma vacío; solo sirve para el ZIP de Play Console.
  final Map<String, String> icons;

  bool get isEmpty => data.isEmpty && texts.isEmpty && icons.isEmpty;

  /// Los idiomas con algún cambio.
  Set<String> get locales =>
      {for (final k in texts.keys) k.$1, ...icons.keys.where((l) => l != '')};

  GameItemDraft copyWith({
    Map<GameField, DraftValue>? data,
    Map<(String, GameField), DraftValue>? texts,
    Map<String, String>? icons,
  }) =>
      GameItemDraft(
        data: data ?? this.data,
        texts: texts ?? this.texts,
        icons: icons ?? this.icons,
      );

  /// Pone [value]; igual que en la tienda ([base]), quita el cambio.
  GameItemDraft withData(GameField field, String base, String value) =>
      copyWith(
          data: value == base
              ? (Map.of(data)..remove(field))
              : {...data, field: DraftValue(base: base, value: value)});

  GameItemDraft withText(
      String locale, GameField field, String base, String value) {
    final key = (locale, field);
    return copyWith(
        texts: value == base
            ? (Map.of(texts)..remove(key))
            : {...texts, key: DraftValue(base: base, value: value)});
  }

  /// Pone el icono de [locale]; null quita el cambio.
  GameItemDraft withIcon(String locale, String? imageId) => copyWith(
      icons: imageId == null
          ? (Map.of(icons)..remove(locale))
          : {...icons, locale: imageId});

  /// Quita todo lo de un idioma.
  GameItemDraft withoutLocale(String locale) => GameItemDraft(
        data: data,
        texts: {
          for (final e in texts.entries)
            if (e.key.$1 != locale) e.key: e.value
        },
        icons: Map.of(icons)..remove(locale),
      );

  Map<String, Object?> toJson() => {
        if (data.isNotEmpty)
          'data': {
            for (final e in data.entries) e.key.name: _draftJson(e.value),
          },
        if (texts.isNotEmpty)
          'texts': {
            for (final e in texts.entries)
              '${e.key.$1}|${e.key.$2.name}': _draftJson(e.value),
          },
        if (icons.isNotEmpty) 'icons': icons,
      };

  factory GameItemDraft.fromJson(Map<String, Object?> j) {
    final texts = <(String, GameField), DraftValue>{};
    for (final e in ((j['texts'] as Map?) ?? const {}).entries) {
      final p = '${e.key}'.split('|');
      texts[(p[0], GameField.values.byName(p[1]))] = _draftOf(e.value);
    }
    return GameItemDraft(
      data: {
        for (final e in ((j['data'] as Map?) ?? const {}).entries)
          GameField.values.byName('${e.key}'): _draftOf(e.value),
      },
      texts: texts,
      icons: {
        for (final e in ((j['icons'] as Map?) ?? const {}).entries)
          '${e.key}': '${e.value}',
      },
    );
  }
}

Map<String, Object?> _draftJson(DraftValue v) =>
    {'base': v.base, 'value': v.value};

DraftValue _draftOf(Object? raw) {
  final m = raw as Map;
  return DraftValue(base: m['base'] as String, value: m['value'] as String);
}

/// Una lista de ids cambiada: el orden, o los leaderboards de un grupo.
class GameListDraft {
  GameListDraft({required List<String> base, required List<String> value})
      : base = List.unmodifiable(base),
        value = List.unmodifiable(value);
  final List<String> base;
  final List<String> value;

  bool get changed => !sameIds(base, value);

  Map<String, Object?> toJson() => {'base': base, 'value': value};

  factory GameListDraft.fromJson(Map<String, Object?> j) => GameListDraft(
        base: [for (final x in j['base'] as List) '$x'],
        value: [for (final x in j['value'] as List) '$x'],
      );
}

/// Si las dos listas llevan los mismos ids en el mismo orden.
bool sameIds(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Lo de Juegos guardado de una app: cambios sin aplicar, parejas elegidas a
/// mano e iconos.
class GameDraft {
  GameDraft({
    Map<GameItemKey, GameItemDraft> items = const {},
    Map<GameItemKind, GameListDraft> order = const {},
    Map<String, GameListDraft> members = const {},
    Map<String, String> pairs = const {},
    List<LibraryImage> library = const [],
  })  : items = Map.unmodifiable(items),
        order = Map.unmodifiable(order),
        members = Map.unmodifiable(members),
        pairs = Map.unmodifiable(pairs),
        library = List.unmodifiable(library);

  final Map<GameItemKey, GameItemDraft> items;

  /// Orden en Apple de cada tipo.
  final Map<GameItemKind, GameListDraft> order;

  /// Leaderboards de cada grupo, por id de grupo.
  final Map<String, GameListDraft> members;

  /// Parejas elegidas a mano: `tipo|id de Apple` → id de Google. Vacío: no
  /// tiene pareja aunque se llamen igual.
  final Map<String, String> pairs;
  final List<LibraryImage> library;

  /// Nada que guardar.
  bool get isEmpty =>
      !hasChanges && pairs.isEmpty && (library.isEmpty || !_usesIcons);
  bool get _usesIcons => items.values.any((d) => d.icons.isNotEmpty);

  /// Hay algo sin aplicar.
  bool get hasChanges =>
      items.isNotEmpty || order.isNotEmpty || members.isNotEmpty;

  LibraryImage? image(String id) =>
      library.where((i) => i.id == id).firstOrNull;

  /// Tiendas con cambios. El icono de Google no cuenta: no se envía.
  Set<Store> get stores => {
        for (final e in items.entries) e.key.store,
        if (order.isNotEmpty || members.isNotEmpty) Store.apple,
      };

  GameDraft copyWith({
    Map<GameItemKey, GameItemDraft>? items,
    Map<GameItemKind, GameListDraft>? order,
    Map<String, GameListDraft>? members,
    Map<String, String>? pairs,
    List<LibraryImage>? library,
  }) =>
      GameDraft(
        items: items ?? this.items,
        order: order ?? this.order,
        members: members ?? this.members,
        pairs: pairs ?? this.pairs,
        library: library ?? this.library,
      );

  /// Cambia el borrador de [key]. Vacío se quita, salvo que sea nuevo: un
  /// elemento nuevo existe solo en el borrador.
  GameDraft withItem(
      GameItemKey key, GameItemDraft Function(GameItemDraft) change) {
    final next = change(items[key] ?? GameItemDraft());
    return copyWith(
        items: next.isEmpty && !key.isNew
            ? (Map.of(items)..remove(key))
            : {...items, key: next});
  }

  /// Quita el borrador de [key] y, si era nuevo, todo lo que lo nombra.
  GameDraft withoutItem(GameItemKey key) {
    final next = copyWith(items: Map.of(items)..remove(key));
    return key.isNew ? next._withoutId(key) : next;
  }

  GameDraft _withoutId(GameItemKey key) => copyWith(
        members: key.kind == GameItemKind.set
            ? (Map.of(members)..remove(key.id))
            : key.kind == GameItemKind.leaderboard && key.store == Store.apple
                ? {
                    for (final e in members.entries)
                      e.key: GameListDraft(base: e.value.base, value: [
                        for (final x in e.value.value)
                          if (x != key.id) x
                      ])
                  }
                : null,
        pairs: {
          for (final e in pairs.entries)
            if (!(key.store == Store.apple &&
                    e.key == '${key.kind.name}|${key.id}') &&
                !(key.store == Store.google &&
                    e.key.startsWith('${key.kind.name}|') &&
                    e.value == key.id))
              e.key: e.value
        },
      );

  /// El elemento nuevo [key] ya existe en la tienda con el id [id].
  GameDraft withCreated(GameItemKey key, String id) {
    final now = GameItemKey(key.store, key.kind, id);
    final pairKey = '${key.kind.name}|${key.id}';
    return copyWith(
      items: {
        for (final e in items.entries) e.key == key ? now : e.key: e.value,
      },
      members: key.store != Store.apple
          ? null
          : {
              for (final e in members.entries)
                key.kind == GameItemKind.set && e.key == key.id ? id : e.key:
                    key.kind == GameItemKind.leaderboard
                        ? GameListDraft(base: e.value.base, value: [
                            for (final x in e.value.value) x == key.id ? id : x
                          ])
                        : e.value,
            },
      pairs: {
        for (final e in pairs.entries)
          key.store == Store.apple && e.key == pairKey
              ? '${key.kind.name}|$id'
              : e.key: key.store == Store.google &&
                  e.key.startsWith('${key.kind.name}|') &&
                  e.value == key.id
              ? id
              : e.value,
      },
    );
  }

  /// Un id para un elemento nuevo que no usa nadie.
  String nextNewId() {
    var n = 1;
    while (items.keys.any((k) => k.id == 'new-$n')) {
      n++;
    }
    return 'new-$n';
  }

  GameDraft withOrder(GameItemKind kind, List<String> base, List<String> to) =>
      copyWith(
          order: sameIds(base, to)
              ? (Map.of(order)..remove(kind))
              : {...order, kind: GameListDraft(base: base, value: to)});

  GameDraft withMembers(String setId, List<String> base, List<String> to) =>
      copyWith(
          members: sameIds(base, to)
              ? (Map.of(members)..remove(setId))
              : {...members, setId: GameListDraft(base: base, value: to)});

  GameDraft withImage(LibraryImage img) =>
      image(img.id) != null ? this : copyWith(library: [...library, img]);

  /// Descarta los cambios; las parejas elegidas se quedan.
  GameDraft discarded() {
    var next = this;
    for (final k in items.keys) {
      next = next.withoutItem(k);
    }
    return next.copyWith(order: const {}, members: const {}, library: const []);
  }

  /// Solo lo de [store], para una app que se separa.
  GameDraft onlyStore(Store store) => GameDraft(
        items: {
          for (final e in items.entries)
            if (e.key.store == store) e.key: e.value
        },
        order: store == Store.apple ? order : const {},
        members: store == Store.apple ? members : const {},
        library: library,
      );

  GameDraft withoutStore(Store store) => switch (store) {
        Store.apple => onlyStore(Store.google),
        Store.google => onlyStore(Store.apple),
        Store.microsoft => this,
      };

  /// Al unir dos apps: lo de esta gana. Los nuevos de la otra que usen un id
  /// ya ocupado aquí reciben otro.
  GameDraft fillFrom(GameDraft other) {
    var add = other;
    for (final k in other.items.keys.where((k) => k.isNew)) {
      if (!items.keys.any((x) => x.id == k.id)) continue;
      var n = 1;
      while ([...items.keys, ...add.items.keys].any((x) => x.id == 'new-$n')) {
        n++;
      }
      add = add.withCreated(k, 'new-$n');
    }
    return GameDraft(
      items: {...add.items, ...items},
      order: {...add.order, ...order},
      members: {...add.members, ...members},
      pairs: {...add.pairs, ...pairs},
      library: [
        ...library,
        for (final i in add.library)
          if (image(i.id) == null) i
      ],
    );
  }

  Map<String, Object?> toJson() {
    final used = {for (final d in items.values) ...d.icons.values};
    return {
      if (items.isNotEmpty)
        'items': {
          for (final e in items.entries) e.key.toKeyString(): e.value.toJson(),
        },
      if (order.isNotEmpty)
        'order': {
          for (final e in order.entries) e.key.name: e.value.toJson(),
        },
      if (members.isNotEmpty)
        'members': {
          for (final e in members.entries) e.key: e.value.toJson(),
        },
      if (pairs.isNotEmpty) 'pairs': pairs,
      if (used.isNotEmpty)
        'library': [
          for (final i in library)
            if (used.contains(i.id)) i.toJson()
        ],
    };
  }

  factory GameDraft.fromJson(Map<String, Object?> j) => GameDraft(
        items: {
          for (final e in ((j['items'] as Map?) ?? const {}).entries)
            GameItemKey.parse('${e.key}'): GameItemDraft.fromJson(
                (e.value as Map).cast<String, Object?>()),
        },
        order: {
          for (final e in ((j['order'] as Map?) ?? const {}).entries)
            GameItemKind.values.byName('${e.key}'): GameListDraft.fromJson(
                (e.value as Map).cast<String, Object?>()),
        },
        members: {
          for (final e in ((j['members'] as Map?) ?? const {}).entries)
            '${e.key}': GameListDraft.fromJson(
                (e.value as Map).cast<String, Object?>()),
        },
        pairs: {
          for (final e in ((j['pairs'] as Map?) ?? const {}).entries)
            '${e.key}': '${e.value}',
        },
        library: [
          for (final i
              in ((j['library'] as List?) ?? const []).whereType<Map>())
            LibraryImage.fromJson(i.cast<String, Object?>()),
        ],
      );
}

/// Un elemento con su borrador encima: lo que se ve y se edita.
class GameView {
  const GameView(this.key, this.item, this.draft);
  final GameItemKey key;

  /// Null: es nuevo.
  final GameItem? item;
  final GameItemDraft? draft;

  Store get store => key.store;
  GameItemKind get kind => key.kind;
  bool get isNew => item == null;
  bool get changed => draft != null && (isNew || !draft!.isEmpty);

  /// El valor de la tienda, sin el borrador.
  String stored(GameField f) => item?.data[f] ?? '';
  String storedText(String locale, GameField f) =>
      item?.locales[locale]?.texts[f] ?? '';

  String value(GameField f) => draft?.data[f]?.value ?? stored(f);
  String text(String locale, GameField f) =>
      draft?.texts[(locale, f)]?.value ?? storedText(locale, f);

  bool flag(GameField f) => value(f) == 'true';

  /// Los idiomas que tiene o tendrá, en orden.
  List<String> get locales =>
      ({...?item?.locales.keys, ...?draft?.locales}.toList())..sort();

  /// Cómo se llama en las listas.
  String get title {
    final reference = value(GameField.referenceName).trim();
    if (reference.isNotEmpty) return reference;
    // El orden de la tienda: Google da primero su idioma principal.
    for (final l in [...?item?.locales.keys, ...locales]) {
      final name = text(l, GameField.name).trim();
      if (name.isNotEmpty) return name;
    }
    return value(GameField.vendorId);
  }

  /// Todos los nombres, para emparejar.
  Set<String> get names => {
        value(GameField.referenceName),
        for (final l in locales) text(l, GameField.name),
      }.map((s) => s.trim().toLowerCase()).where((s) => s.isNotEmpty).toSet();
}

/// Los elementos de [kind] de una tienda con su borrador: primero los que ya
/// existen (en el orden del borrador, si lo hay) y después los nuevos.
List<GameView> gameViews(
    Store store, GameItemKind kind, GameSnapshot? snapshot, GameDraft draft) {
  final items = snapshot?.of(kind) ?? const <GameItem>[];
  final byId = {for (final i in items) i.id: i};
  final wanted = store == Store.apple ? draft.order[kind]?.value : null;
  final ids = [
    for (final id in wanted ?? const <String>[])
      if (byId.containsKey(id)) id,
    for (final i in items)
      if (wanted == null || !wanted.contains(i.id)) i.id,
  ];
  return [
    for (final id in ids)
      GameView(byId[id]!.key, byId[id], draft.items[byId[id]!.key]),
    for (final e in draft.items.entries)
      if (e.key.store == store && e.key.kind == kind && e.key.isNew)
        GameView(e.key, null, e.value),
  ];
}

/// Una fila de la lista: el mismo logro o leaderboard en las dos tiendas.
class GameRow {
  const GameRow({this.apple, this.google});
  final GameView? apple;
  final GameView? google;

  GameView? of(Store store) => switch (store) {
        Store.apple => apple,
        Store.google => google,
        Store.microsoft => null,
      };
  List<GameView> get views => [
        if (apple != null) apple!,
        if (google != null) google!,
      ];
  String get title => views.first.title;

  /// Identifica la fila mientras no cambie la pareja.
  String get id => views.first.key.toKeyString();
}

/// Empareja lo de las dos tiendas: primero las parejas elegidas a mano y
/// después por nombre, si solo hay un candidato.
List<GameRow> gameRows(GameItemKind kind,
    {GameSnapshot? apple, GameSnapshot? google, required GameDraft draft}) {
  final a = gameViews(Store.apple, kind, apple, draft);
  final g = {
    for (final v in gameViews(Store.google, kind, google, draft)) v.key.id: v
  };
  final pairOf = <String, GameView>{};
  final taken = <String>{};
  for (final v in a) {
    final chosen = draft.pairs['${kind.name}|${v.key.id}'];
    final other = chosen == null ? null : g[chosen];
    if (other != null && taken.add(other.key.id)) pairOf[v.key.id] = other;
  }
  for (final v in a) {
    if (pairOf.containsKey(v.key.id)) continue;
    if (draft.pairs['${kind.name}|${v.key.id}'] == '') continue;
    final names = v.names;
    final same = [
      for (final o in g.values)
        if (!taken.contains(o.key.id) && o.names.intersection(names).isNotEmpty)
          o
    ];
    if (same.length == 1) {
      pairOf[v.key.id] = same.single;
      taken.add(same.single.key.id);
    }
  }
  return [
    for (final v in a) GameRow(apple: v, google: pairOf[v.key.id]),
    for (final v in g.values)
      if (!taken.contains(v.key.id)) GameRow(google: v),
  ];
}

/// Los datos que no coinciden entre las dos tiendas de una fila.
Set<GameField> gameDifferences(GameRow row) {
  final a = row.apple, g = row.google;
  if (a == null || g == null) return const {};
  final fields = a.kind == GameItemKind.achievement
      ? const [GameField.points, GameField.hidden]
      : const [GameField.sort];
  return {
    for (final f in fields)
      if (a.value(f) != g.value(f)) f
  };
}

/// Los idiomas que tienen otros elementos de la misma tienda y a [view] le
/// faltan.
List<String> missingGameLocales(GameView view, Iterable<GameView> all) {
  final used = <String>{for (final v in all) ...v.locales};
  return used.difference(view.locales.toSet()).toList()..sort();
}

/// Cada cuánto empieza un leaderboard periódico.
enum GameRecurrenceUnit { hourly, daily, weekly, monthly }

/// `FREQ=DAILY;INTERVAL=1` (RFC 5545), la forma que admite Game Center.
class GameRecurrence {
  const GameRecurrence(this.unit, this.interval);
  final GameRecurrenceUnit unit;
  final int interval;

  String get rule => 'FREQ=${unit.name.toUpperCase()};INTERVAL=$interval';

  /// El tiempo mínimo entre dos comienzos.
  Duration get period => switch (unit) {
        GameRecurrenceUnit.hourly => Duration(hours: interval),
        GameRecurrenceUnit.daily => Duration(days: interval),
        GameRecurrenceUnit.weekly => Duration(days: 7 * interval),
        GameRecurrenceUnit.monthly => Duration(days: 28 * interval),
      };

  /// Null si la regla lleva algo que Store Desk no conoce.
  static GameRecurrence? parse(String rule) {
    GameRecurrenceUnit? unit;
    var interval = 1;
    for (final part in rule.replaceFirst('RRULE:', '').split(';')) {
      final p = part.split('=');
      if (p.length != 2) return null;
      switch (p[0]) {
        case 'FREQ':
          unit = GameRecurrenceUnit.values
              .where((u) => u.name.toUpperCase() == p[1])
              .firstOrNull;
          if (unit == null) return null;
        case 'INTERVAL':
          final n = int.tryParse(p[1]);
          if (n == null || n < 1) return null;
          interval = n;
        default:
          return null;
      }
    }
    return unit == null ? null : GameRecurrence(unit, interval);
  }
}

/// Lee una duración ISO 8601 de días, horas, minutos y segundos (`P7D`,
/// `PT30M`). Null si no lo es.
Duration? parseIsoDuration(String s) {
  final m = RegExp(r'^P(?:(\d+)W)?(?:(\d+)D)?'
          r'(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$')
      .firstMatch(s);
  if (m == null || s == 'P' || s.endsWith('T')) return null;
  int n(int i) => int.parse(m.group(i) ?? '0');
  return Duration(
      days: n(1) * 7 + n(2), hours: n(3), minutes: n(4), seconds: n(5));
}

/// La duración en ISO 8601, en la unidad entera más grande.
String isoDuration(Duration d) {
  if (d.inMinutes % (24 * 60) == 0) return 'P${d.inDays}D';
  if (d.inMinutes % 60 == 0) return 'PT${d.inHours}H';
  return 'PT${d.inMinutes}M';
}
