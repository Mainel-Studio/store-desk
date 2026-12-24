import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/games_support.dart';

// Reglas, plan, envío y ZIP de logros y leaderboards (spec juegos). Nada
// llega a una tienda.

const _ach = GameItemKind.achievement;
const _board = GameItemKind.leaderboard;
GameItemKey _a(String id, [GameItemKind k = _ach]) =>
    GameItemKey(Store.apple, k, id);
GameItemKey _g(String id, [GameItemKind k = _ach]) =>
    GameItemKey(Store.google, k, id);

Future<GamePlan> _plan(GameDraft d,
        {GameSnapshot? apple, GameSnapshot? google}) =>
    planGames(gamesApp, d, (apple: apple, google: google),
        requests: kGameRequests);

Future<GameApplyResult> _apply(GamePlan p, GameDraft d, FakeGameStores s) =>
    applyGames(p, d,
        requests: kGameRequests,
        ops: s.ops,
        bytesOf: (i) async => Uint8List(i.fileSize));

List<GameIssue> _issues(GameStep s) => [for (final b in s.blocked) b.issue];

GameItemDraft _edit(void Function(void Function(GameItemDraft)) f) {
  var d = GameItemDraft();
  f((x) => d = x);
  return d;
}

void main() {
  group('Plan', () {
    test('un texto de un logro sin publicar: un solo PATCH del idioma',
        () async {
      final d = GameDraft().withItem(
          _a('a1'),
          (i) =>
              i.withText('en-US', GameField.earned, 'Did First', 'You did it'));
      final p = await _plan(d,
          apple: appleGames(achievements: [appleAchievement('a1', 'First')]));
      final r = p.steps.single.requests.single;
      expect(r.method, 'PATCH');
      expect(
          r.url, endsWith('/v2/gameCenterAchievementLocalizations/a1-en-US'));
      expect((r.body['data'] as Map)['attributes'],
          {'afterEarnedDescription': 'You did it'});
    });

    test('ninguna petición envía a revisión ni publica', () async {
      var d = GameDraft(library: [gameImage('i')])
          .withItem(_a('new-1'), (_) => newAchievement(Store.apple, 'One'))
          .withItem(_a('new-1'), (i) => i.withIcon('en-US', 'i'))
          .withItem(_a('a1'),
              (i) => i.withText('en-US', GameField.name, 'First', 'Win'))
          .withItem(_g('new-1'), (_) => newAchievement(Store.google, 'One'));
      d = d.withOrder(_ach, ['a1', 'a2'], ['a2', 'a1']);
      final p = await _plan(d,
          apple: appleGames(achievements: [
            appleAchievement('a1', 'First', state: 'LIVE'),
            appleAchievement('a2', 'Second')
          ]),
          google: googleGames());
      final urls = [
        for (final s in p.steps)
          for (final r in s.requests) r.url
      ];
      expect(urls, isNotEmpty);
      expect(
          urls.where((u) =>
              RegExp('review|release|publish|appVersions', caseSensitive: false)
                  .hasMatch(u)),
          isEmpty);
    });

    test('la tienda cambió desde el borrador: no se envía', () async {
      final d = GameDraft().withItem(_a('a1'),
          (i) => i.withText('en-US', GameField.name, 'Old name', 'New'));
      final p = await _plan(d,
          apple: appleGames(achievements: [appleAchievement('a1', 'First')]));
      expect(_issues(p.steps.single), [GameIssue.storeChanged]);
      expect(p.canApply, isFalse);
    });

    test('lo que ya coincide con la tienda no aparece', () async {
      final d = GameDraft().withItem(
          _a('a1'), (i) => i.withText('en-US', GameField.name, 'Old', 'First'));
      final p = await _plan(d,
          apple: appleGames(achievements: [appleAchievement('a1', 'First')]));
      expect(p.steps, isEmpty);
      expect(
          gamesAfterApply(d, p, const GameApplyResult([])).hasChanges, isFalse);
    });

    test('en revisión no se tocan los textos, pero sí los datos', () async {
      final snap = appleGames(achievements: [
        appleAchievement('a1', 'First', state: 'IN_REVIEW', published: false)
      ]);
      final texts = await _plan(
          GameDraft().withItem(_a('a1'),
              (i) => i.withText('en-US', GameField.name, 'First', 'X')),
          apple: snap);
      expect(_issues(texts.steps.single), [GameIssue.inReview]);
      final data = await _plan(
          GameDraft().withItem(
              _a('a1'), (i) => i.withData(GameField.archived, 'false', 'true')),
          apple: snap);
      expect(data.canApply, isTrue);
    });

    test('puntos: bloqueados tras publicar, y el total cuenta', () async {
      final snap = appleGames(achievements: [
        appleAchievement('a1', 'First', state: 'LIVE'),
        for (var i = 0; i < 10; i++) appleAchievement('b$i', 'B$i', points: 99),
      ]);
      final live = await _plan(
          GameDraft().withItem(
              _a('a1'), (i) => i.withData(GameField.points, '10', '20')),
          apple: snap);
      expect(_issues(live.steps.single), contains(GameIssue.lockedField));
      final more = await _plan(
          GameDraft().withItem(
              _a('new-1'),
              (_) => newAchievement(Store.apple, 'Big',
                  data: {GameField.points: '50'})),
          apple: snap);
      expect(_issues(more.steps.single), [GameIssue.totalPoints]);
    });

    test('Google: múltiplos de 5, nombre repetido y límite de longitud',
        () async {
      final snap = googleGames(achievements: [googleAchievement('G1', 'One')]);
      Future<List<GameIssue>> of(GameItemDraft d) async =>
          _issues((await _plan(GameDraft().withItem(_g('new-1'), (_) => d),
                  google: snap))
              .steps
              .single);
      expect(
          await of(newAchievement(Store.google, 'Two',
              data: {GameField.points: '7'})),
          [GameIssue.pointsStep]);
      expect(
          await of(newAchievement(Store.google, 'x')
              .withText('en-US', GameField.name, '', 'one')),
          [GameIssue.duplicateName]);
      expect(
          await of(newAchievement(Store.google, 'x')
              .withText('en-US', GameField.name, '', 'a' * 101)),
          [GameIssue.tooLong]);
    });

    test('leaderboard periódico: completo, dentro de límites y sin solape',
        () async {
      Future<List<GameIssue>> of(
          String start, String duration, String rule) async {
        final d = _edit((set) => set(GameItemDraft()
            .withData(GameField.recurrenceStart, '', start)
            .withData(GameField.recurrenceDuration, '', duration)
            .withData(GameField.recurrenceRule, '', rule)));
        final p = await _plan(GameDraft().withItem(_a('b1', _board), (_) => d),
            apple: appleGames(leaderboards: [appleLeaderboard('b1', 'Best')]));
        return p.steps.isEmpty ? [] : _issues(p.steps.single);
      }

      const start = '2027-01-01T00:00:00Z';
      expect(await of(start, 'P1D', 'FREQ=DAILY;INTERVAL=1'), isEmpty);
      expect(await of(start, '', 'FREQ=DAILY;INTERVAL=1'),
          [GameIssue.recurrencePartial]);
      expect(await of(start, 'PT4M', 'FREQ=DAILY;INTERVAL=1'),
          [GameIssue.recurrenceInvalid]);
      expect(await of(start, 'P2D', 'FREQ=DAILY;INTERVAL=1'),
          [GameIssue.recurrenceOverlap]);
      expect(
          await of(start, 'P1D', 'FREQ=YEARLY'), [GameIssue.recurrenceInvalid]);
    });

    test('rango de puntuaciones: los dos o ninguno, y avisa de que borra',
        () async {
      final snap = appleGames(leaderboards: [appleLeaderboard('b1', 'Best')]);
      Future<GameStep> of(String min, String max) async => (await _plan(
              GameDraft().withItem(
                  _a('b1', _board),
                  (i) => i
                      .withData(GameField.scoreMin, '', min)
                      .withData(GameField.scoreMax, '', max)),
              apple: snap))
          .steps
          .single;
      expect(_issues(await of('0', '')), [GameIssue.scoreRangeOne]);
      expect(_issues(await of('5', '5')), [GameIssue.scoreRangeOrder]);
      final good = await of('0', '9223372036854775807');
      expect(good.ready, isTrue);
      expect([for (final w in good.warnings) w.issue],
          contains(GameIssue.scoreRangeDeletes));
    });
  });

  group('Envío', () {
    test('Simular enseña lo que Aplicar manda', () async {
      final d = GameDraft(library: [gameImage('i')])
          .withItem(
              _a('new-1'),
              (_) => newAchievement(Store.apple, 'One',
                  locales: ['en-US', 'es-ES']).withIcon('en-US', 'i'))
          .withItem(
              _a('a1'), (i) => i.withData(GameField.archived, 'false', 'true'))
          .withItem(
              _g('G1'), (i) => i.withText('es-ES', GameField.name, '', 'Uno'));
      // Google exige también la descripción del idioma nuevo.
      final full = d.withItem(
          _g('G1'), (i) => i.withText('es-ES', GameField.description, '', 'x'));
      final p = await _plan(full,
          apple: appleGames(achievements: [appleAchievement('a1', 'First')]),
          google: googleGames(achievements: [googleAchievement('G1', 'Two')]));
      final s = FakeGameStores();
      final r = await _apply(p, full, s);
      expect(r.ok, isTrue);
      String shape(WriteRequest w) => '${w.method} '
          '${Uri.parse(w.url).pathSegments.take(2).join('/')}';
      expect([
        for (final x in s.sent) shape(x)
      ], [
        for (final x in p.steps)
          for (final w in x.requests) shape(w)
      ]);
      expect(s.uploads, [4]);
      expect(gamesAfterApply(full, p, r).hasChanges, isFalse);
    });

    test('crear en Apple: con su versión, los idiomas y el icono', () async {
      final d = GameDraft(library: [gameImage('i')]).withItem(_a('new-1'),
          (_) => newAchievement(Store.apple, 'One').withIcon('en-US', 'i'));
      final p = await _plan(d, apple: appleGames());
      final s = FakeGameStores();
      await _apply(p, d, s);
      expect(s.log, [
        'POST /v2/gameCenterAchievements',
        'POST /v2/gameCenterAchievementLocalizations',
        'POST /v2/gameCenterAchievementImages',
        'PATCH /v2/gameCenterAchievementImages/r3',
      ]);
      final create = s.sent.first.body;
      expect((create['data'] as Map)['attributes'], {
        'points': 10,
        'showBeforeEarned': true,
        'repeatable': false,
        'referenceName': 'One',
        'vendorIdentifier': 'one',
      });
      expect(create['included'], [
        {'type': 'gameCenterAchievementVersions', 'id': r'${version}'}
      ]);
      final loc = jsonEncode(s.sent[1].body);
      expect(loc, contains('"id":"ver-r1"'));
      expect(jsonEncode(s.sent[3].body), contains('"uploaded":true'));
    });

    test('al crear, la versión se lee si Apple solo da el enlace', () async {
      final d = GameDraft()
          .withItem(_a('new-1'), (_) => newAchievement(Store.apple, 'One'));
      final p = await _plan(d, apple: appleGames());
      final s = FakeGameStores();
      final r = await _apply(p, d, s);
      expect(r.ok, isTrue);
      expect(s.versionReads, ['r1']);
      expect(jsonEncode(s.sent[1].body), contains('"id":"ver-r1"'));
      expect(gamesAfterApply(d, p, r).items, isEmpty);

      final inline = FakeGameStores(inlineVersion: true);
      expect((await _apply(p, d, inline)).ok, isTrue);
      expect(inline.versionReads, isEmpty);
    });

    test('sin versión, los textos y el icono siguen en el borrador', () async {
      final d = GameDraft(library: [gameImage('i')]).withItem(_a('new-1'),
          (_) => newAchievement(Store.apple, 'One').withIcon('en-US', 'i'));
      final p = await _plan(d, apple: appleGames());
      final r = await _apply(p, d, FakeGameStores(noVersion: true));
      expect(r.ok, isFalse);
      final left = gamesAfterApply(d, p, r).items[_a('r1')]!;
      expect(left.data, isEmpty);
      expect(left.locales, {'en-US'});
      expect(left.icons, {'en-US': 'i'});
    });

    test('publicado: versión nueva; lo que Apple no copió se vuelve a crear',
        () async {
      final item = appleAchievement('a1', 'First',
          state: 'LIVE', locales: ['en-US', 'es-ES']);
      final d = GameDraft().withItem(_a('a1'),
          (i) => i.withText('en-US', GameField.name, 'First', 'Winner'));
      final p = await _plan(d, apple: appleGames(achievements: [item]));
      expect(p.steps.single.requests, hasLength(2),
          reason: 'versión y un idioma, si Apple copia los textos');
      final s = FakeGameStores();
      final r = await _apply(p, d, s);
      expect(s.log, [
        'POST /v2/gameCenterAchievementVersions',
        'POST /v2/gameCenterAchievementLocalizations',
        'POST /v2/gameCenterAchievementLocalizations',
      ]);
      expect(jsonEncode(s.sent[2].body), contains('Did First'),
          reason: 'el idioma sin cambios lleva sus textos de siempre');
      expect(r.results.single.iconsLost, {'en-US', 'es-ES'});
    });

    test('publicado y con los textos copiados: solo el cambio', () async {
      final item = appleAchievement('a1', 'First', state: 'LIVE');
      final d = GameDraft().withItem(_a('a1'),
          (i) => i.withText('en-US', GameField.name, 'First', 'Winner'));
      final p = await _plan(d, apple: appleGames(achievements: [item]));
      final s = FakeGameStores(copied: {
        'en-US': GameLocale(
            id: 'copy', imageId: 'img2', texts: item.locales['en-US']!.texts),
      });
      final r = await _apply(p, d, s);
      expect(s.log.last, 'PATCH /v2/gameCenterAchievementLocalizations/copy');
      expect(r.results.single.iconsLost, isEmpty);
    });

    test('si se corta al rehacer una versión, los idiomas no se pierden',
        () async {
      final item = appleAchievement('a1', 'First',
          state: 'LIVE', locales: ['en-US', 'es-ES']);
      final d = GameDraft().withItem(_a('a1'),
          (i) => i.withText('en-US', GameField.name, 'First', 'Winner'));
      final p = await _plan(d, apple: appleGames(achievements: [item]));
      final s = FakeGameStores(
          fail: (w) => jsonEncode(w.body).contains('es-ES')
              ? ApiException(409, 'no')
              : null);
      final r = await _apply(p, d, s);
      final left = gamesAfterApply(d, p, r).items[_a('a1')]!;
      expect(left.locales, {'es-ES'});
      expect(left.texts[('es-ES', GameField.name)]!.value, 'First');
      expect(r.results.single.iconsLost, {'en-US', 'es-ES'});
      // Lo siguiente que se lee es la versión a medias: se completa.
      final half = GameItem(
          store: Store.apple,
          kind: _ach,
          id: 'a1',
          state: GameItemState.liveChanged,
          published: true,
          versionId: 'v2',
          versionState: 'PREPARE_FOR_SUBMISSION',
          data: item.data,
          locales: {'en-US': item.locales['en-US']!});
      final again = await _plan(gamesAfterApply(d, p, r),
          apple: appleGames(achievements: [half]));
      expect(again.steps.single.blocked, isEmpty);
      expect(jsonEncode(again.steps.single.requests.single.body),
          allOf(contains('es-ES'), contains('Did First')));
    });

    test('creada la versión, si no se puede leer vuelven todos los idiomas',
        () async {
      final item = appleAchievement('a1', 'First',
          state: 'LIVE', locales: ['en-US', 'es-ES']);
      final d = GameDraft().withItem(_a('a1'),
          (i) => i.withText('en-US', GameField.name, 'First', 'Winner'));
      final snap = appleGames(achievements: [item]);
      final p = await _plan(d, apple: snap);
      final ops = FakeGameStores().ops;
      final r = await applyGames(p, d,
          requests: kGameRequests,
          ops: GameOps(
              apple: ops.apple,
              google: ops.google,
              upload: ops.upload,
              readVersion: ops.readVersion,
              readLocales: (_, __) => throw ApiException(500, 'caída')),
          bytesOf: (i) async => Uint8List(0));
      final next = gamesAfterApply(d, p, r);
      expect(next.items[_a('a1')]!.locales, {'en-US', 'es-ES'});
      expect(r.results.single.iconsLost, {'en-US', 'es-ES'});
      // Si Apple sí copió los textos, no hay conflicto ni cambios de más.
      final same = await _plan(next, apple: snap);
      expect(same.steps.single.blocked, isEmpty);
      expect(same.steps.single.changes, hasLength(1));
    });

    test('sin respuesta (estado 0) es desconocido y la dirección va sin firma',
        () async {
      final d = GameDraft()
          .withItem(_g('new-1'), (_) => newAchievement(Store.google, 'One'));
      final p = await _plan(d, google: googleGames());
      final ops = FakeGameStores().ops;
      final r = await applyGames(p, d,
          requests: kGameRequests,
          ops: GameOps(
              apple: ops.apple,
              google: (_) => throw const HttpException(
                  'cortado, uri=https://x.test/u?sig=SECRET'),
              upload: ops.upload,
              readVersion: ops.readVersion,
              readLocales: ops.readLocales),
          bytesOf: (i) async => Uint8List(0));
      expect(r.results.single.unknown, isTrue);
      expect(r.results.single.error!.message, contains('https://x.test/u'));
      expect(r.results.single.error!.message, isNot(contains('SECRET')));
    });

    test('un icono nuevo quita antes el que había', () async {
      final d = GameDraft(library: [gameImage('i')])
          .withItem(_a('a1'), (i) => i.withIcon('en-US', 'i'));
      final p = await _plan(d,
          apple: appleGames(achievements: [appleAchievement('a1', 'First')]));
      final s = FakeGameStores();
      await _apply(p, d, s);
      expect([for (final w in s.sent) w.method], ['DELETE', 'POST', 'PATCH']);
      expect(s.sent.first.url, endsWith('/img-en-US'));
    });

    test('los valores que se mandan son los que se eligen', () async {
      Future<Map<String, dynamic>> body(
          GameItemKey key, Map<GameField, String> data) async {
        var d = key.kind == _ach
            ? newAchievement(key.store, 'One', data: data)
            : GameItemDraft().withText('en-US', GameField.name, '', 'One');
        if (key.kind != _ach) {
          for (final e in {
            ...gameDefaults(key.store, key.kind),
            if (key.store == Store.apple) ...{
              GameField.referenceName: 'One',
              GameField.vendorId: 'one',
            },
            ...data,
          }.entries) {
            d = d.withData(e.key, '', e.value);
          }
        }
        final p = await _plan(GameDraft(items: {key: d}),
            apple: appleGames(), google: googleGames());
        expect(p.steps.single.blocked, isEmpty);
        return p.steps.single.requests.first.body;
      }

      for (final (sort, order) in [
        ('asc', 'SMALLER_IS_BETTER'),
        ('desc', 'LARGER_IS_BETTER')
      ]) {
        expect(
            (await body(
                _g('new-1', _board), {GameField.sort: sort}))['scoreOrder'],
            order);
        expect(
            jsonEncode(await body(_a('new-1', _board), {GameField.sort: sort})),
            contains('"scoreSortType":"${sort.toUpperCase()}"'));
      }
      for (final (hidden, state) in [
        ('true', 'HIDDEN'),
        ('false', 'REVEALED')
      ]) {
        expect(
            (await body(
                _g('new-1'), {GameField.hidden: hidden}))['initialState'],
            state);
        // Apple pregunta lo contrario: si se ve antes de conseguirlo.
        expect(jsonEncode(await body(_a('new-1'), {GameField.hidden: hidden})),
            contains('"showBeforeEarned":${hidden != 'true'}'));
      }
      for (final (visible, v) in [
        ('true', 'SHOW_FOR_ALL'),
        ('false', 'HIDE_FOR_ALL')
      ]) {
        expect(
            jsonEncode(
                await body(_a('new-1', _board), {GameField.visible: visible})),
            contains(v));
      }
    });

    test('archivar lo publicado avisa de que no pasa por revisión', () async {
      final d = GameDraft().withItem(
          _a('a1'), (i) => i.withData(GameField.archived, 'false', 'true'));
      final p = await _plan(d,
          apple: appleGames(
              achievements: [appleAchievement('a1', 'First', state: 'LIVE')]));
      expect([for (final w in p.steps.single.warnings) w.issue],
          [GameIssue.appliesWithoutReview]);
      expect(jsonEncode(p.steps.single.requests.single.body),
          contains('"archived":true'));
    });

    test('orden: avisa si hay algo publicado y no pisa uno que cambió',
        () async {
      GameSnapshot snap(List<String> ids) => appleGames(achievements: [
            for (final i in ids) appleAchievement(i, i, state: 'LIVE')
          ]);
      final d = GameDraft().withOrder(_ach, ['a1', 'a2'], ['a2', 'a1']);
      final ok = await _plan(d, apple: snap(['a1', 'a2']));
      expect([for (final w in ok.steps.single.warnings) w.issue],
          [GameIssue.appliesWithoutReview]);
      final moved = await _plan(d, apple: snap(['a1', 'a3', 'a2']));
      expect(_issues(moved.steps.single), [GameIssue.storeChanged]);
      // Si ya está así, no hay paso y deja de estar pendiente.
      final same = await _plan(d, apple: snap(['a2', 'a1']));
      expect(same.steps, isEmpty);
      expect(gamesAfterApply(d, same, const GameApplyResult([])).hasChanges,
          isFalse);
    });

    test('límites: puntos totales al editar y número de elementos', () async {
      final full = appleGames(achievements: [
        for (var i = 0; i < 10; i++) appleAchievement('b$i', 'B$i', points: 100)
      ]);
      final edit = await _plan(
          GameDraft().withItem(
              _a('x'), (i) => i.withData(GameField.points, '10', '20')),
          apple: appleGames(achievements: [
            ...full.of(_ach),
            appleAchievement('x', 'X'),
          ]));
      expect(_issues(edit.steps.single), [GameIssue.totalPoints]);
      final many = await _plan(
          GameDraft()
              .withItem(_a('new-1'), (_) => newAchievement(Store.apple, 'One')),
          apple: appleGames(achievements: [
            for (var i = 0; i < 100; i++)
              appleAchievement('b$i', 'B$i', points: 1)
          ]));
      expect(_issues(many.steps.single), [GameIssue.tooMany]);
    });

    test('ZIP: un icono de más de 1 MB no entra', () {
      final d = GameDraft(
              library: [gameImage('big', size: 512, bytes: 2 * 1024 * 1024)])
          .withItem(_g('new-1'),
              (_) => newAchievement(Store.google, 'One').withIcon('', 'big'));
      expect(
          planGameZip(d, googleGames(), defaultLocale: 'en-US')
              .skipped
              .single
              .$2,
          GameZipIssue.iconTooBig);
    });

    test('un fallo a mitad: lo creado conserva su id y lo demás sigue',
        () async {
      final d = GameDraft(pairs: const {'achievement|new-1': 'new-1'})
          .withItem(
              _a('new-1'),
              (_) => newAchievement(Store.apple, 'One',
                  locales: ['en-US', 'es-ES']))
          .withItem(_g('new-1'), (_) => newAchievement(Store.google, 'One'));
      final p = await _plan(d, apple: appleGames(), google: googleGames());
      final s = FakeGameStores(
          fail: (w) => jsonEncode(w.body).contains('es-ES')
              ? ApiException(422, 'mal')
              : null);
      final r = await _apply(p, d, s);
      expect([for (final x in r.results) x.ok], [false, true],
          reason: 'el fallo de Apple no frena a Google');
      final next = gamesAfterApply(d, p, r);
      expect(next.items.keys, [_a('r1')]);
      expect(next.items[_a('r1')]!.data, isEmpty);
      expect(next.items[_a('r1')]!.locales, {'es-ES'});
      expect(next.pairs, {'achievement|r1': 'G3'});
      final h = gameHistoryEntries(gamesApp, r, DateTime.utc(2026, 12, 23),
          productName: 'x');
      expect([for (final e in h) (e.store, e.changed, e.failed)],
          [(Store.apple, 0, 1), (Store.google, 1, 0)]);
    });

    test('sin respuesta de la tienda, el resultado es desconocido', () async {
      final d = GameDraft()
          .withItem(_g('new-1'), (_) => newAchievement(Store.google, 'One'));
      final p = await _plan(d, google: googleGames());
      final r = await _apply(
          p, d, FakeGameStores(fail: (_) => ApiException(503, 'caída')));
      expect(r.results.single.unknown, isTrue);
      expect(gamesAfterApply(d, p, r).toJson(), d.toJson());
    });

    test('Google: el PUT lleva lo que Store Desk no conoce', () async {
      final d = GameDraft().withItem(
          _g('G1'), (i) => i.withText('en-US', GameField.name, 'Two', 'Deux'));
      final p = await _plan(d,
          google: googleGames(
              achievements: [googleAchievement('G1', 'Two', published: true)]));
      final w = p.steps.single.requests.single;
      expect(w.method, 'PUT');
      expect(w.url, endsWith('/games/v1configuration/achievements/G1'));
      expect(w.body['token'], 'token-G1');
      expect(w.body.containsKey('published'), isFalse);
      final draft = w.body['draft'] as Map;
      expect(draft['iconUrl'], isNotNull);
      expect(((draft['name'] as Map)['translations'] as List).single,
          {'locale': 'en-US', 'value': 'Deux'});
    });

    test('orden y grupo con un leaderboard recién creado', () async {
      final set = GameItem(
          store: Store.apple,
          kind: GameItemKind.set,
          id: 's1',
          state: GameItemState.draft,
          data: const {
            GameField.referenceName: 'Main',
            GameField.vendorId: 'main'
          });
      var board = GameItemDraft();
      for (final e in {
        ...gameDefaults(Store.apple, _board),
        GameField.referenceName: 'New',
        GameField.vendorId: 'new',
      }.entries) {
        board = board.withData(e.key, '', e.value);
      }
      board = board.withText('en-US', GameField.name, '', 'New');
      final d = GameDraft()
          .withItem(_a('new-1', _board), (_) => board)
          .withMembers('s1', ['b1'], ['new-1', 'b1']).withOrder(
              _board, ['b1', 'b2'], ['b2', 'b1']);
      final p = await _plan(d,
          apple: appleGames(leaderboards: [
            appleLeaderboard('b1', 'One'),
            appleLeaderboard('b2', 'Two')
          ], sets: [
            set
          ], members: {
            's1': ['b1']
          }));
      expect([for (final s in p.steps) s.kind],
          [GameStepKind.item, GameStepKind.members, GameStepKind.order]);
      expect([for (final w in p.steps[1].warnings) w.issue],
          [GameIssue.leaderboardWithoutSet]);
      final s = FakeGameStores();
      final r = await _apply(p, d, s);
      List<String> ids(WriteRequest w) =>
          [for (final x in w.body['data'] as List) '${(x as Map)['id']}'];
      expect(ids(s.sent[2]), ['r1', 'b1']);
      expect(
          s.log[3],
          'PATCH /v1/gameCenterDetails/gc1/relationships/'
          'gameCenterLeaderboardsV2');
      expect(ids(s.sent[3]), ['b2', 'b1', 'r1']);
      expect(gamesAfterApply(d, p, r).isEmpty, isTrue);
    });

    test('un leaderboard nuevo en las dos tiendas: el grupo lleva el de Apple',
        () async {
      GameItemDraft board(Store s) {
        var d = GameItemDraft();
        for (final e in {
          ...gameDefaults(s, _board),
          if (s == Store.apple) ...{
            GameField.referenceName: 'Week',
            GameField.vendorId: 'week',
          },
        }.entries) {
          d = d.withData(e.key, '', e.value);
        }
        return d.withText('en-US', GameField.name, '', 'Week');
      }

      // El editor crea los dos con el mismo id nuevo.
      final d = GameDraft(items: {
        _a('new-1', _board): board(Store.apple),
        _g('new-1', _board): board(Store.google),
      }, members: {
        's1': GameListDraft(base: const [], value: const ['new-1']),
      });
      final set = GameItem(
          store: Store.apple,
          kind: GameItemKind.set,
          id: 's1',
          state: GameItemState.draft,
          versionId: 'v-s1',
          versionState: 'PREPARE_FOR_SUBMISSION',
          data: const {GameField.referenceName: 'Set'});
      final p =
          await _plan(d, apple: appleGames(sets: [set]), google: googleGames());
      expect(p.steps.every((x) => x.ready), isTrue, reason: '$p');
      final s = FakeGameStores();
      final r = await _apply(p, d, s);
      expect(r.ok, isTrue);
      final appleId = r.results
          .firstWhere(
              (x) => x.step.store == Store.apple && x.step.itemKind == _board)
          .createdId;
      expect(jsonEncode(s.sent.last.body), contains('"$appleId"'));
      expect(jsonEncode(s.sent.last.body), isNot(contains('"G')));
    });

    test('un grupo cuyo leaderboard no se creó no se envía', () async {
      final d = GameDraft()
          .withItem(_a('new-1', _board), (_) => GameItemDraft())
          .withMembers('s1', const [], ['new-1']);
      final p = await _plan(d, apple: appleGames());
      expect(p.canApply, isFalse);
      expect(_issues(p.steps.last), contains(GameIssue.memberMissing));
    });
  });

  group('Parejas', () {
    test('por nombre, y la elegida a mano gana', () {
      final apple = appleGames(achievements: [
        appleAchievement('a1', 'First'),
        appleAchievement('a2', 'Second')
      ]);
      final google = googleGames(achievements: [
        googleAchievement('G1', 'FIRST ', points: 5),
        googleAchievement('G2', 'Other')
      ]);
      List<(String?, String?)> rows(GameDraft d) => [
            for (final r
                in gameRows(_ach, apple: apple, google: google, draft: d))
              (r.apple?.key.id, r.google?.key.id)
          ];
      expect(rows(GameDraft()), [('a1', 'G1'), ('a2', null), (null, 'G2')]);
      expect(rows(GameDraft(pairs: const {'achievement|a2': 'G2'})),
          [('a1', 'G1'), ('a2', 'G2')]);
      expect(rows(GameDraft(pairs: const {'achievement|a1': ''})),
          [('a1', null), ('a2', null), (null, 'G1'), (null, 'G2')]);
      expect(
          gameDifferences(
              gameRows(_ach, apple: apple, google: google, draft: GameDraft())
                  .first),
          {GameField.points});
    });
  });

  group('ZIP de Play Console', () {
    test('formato, iconos y lo que no puede ir', () async {
      final d = GameDraft(library: [gameImage('i', size: 512, bytes: 8)])
          .withItem(
              _g('new-1'),
              (_) => newAchievement(Store.google, 'Steps', locales: [
                    'en-US',
                    'es-ES'
                  ], data: {
                    GameField.incremental: 'true',
                    GameField.steps: '100',
                    GameField.hidden: 'true'
                  }).withIcon('', 'i'))
          .withItem(
              _g('new-2'),
              (_) => newAchievement(Store.google, 'Comma')
                  .withText('en-US', GameField.description, '', 'One, two'))
          .withItem(_g('new-3'),
              (_) => newAchievement(Store.google, 'Fr', locales: ['fr-FR']));
      final plan = planGameZip(d, googleGames(), defaultLocale: 'en-US');
      expect([for (final v in plan.ready) v.key.id], ['new-1']);
      expect([
        for (final (v, i) in plan.skipped) (v.key.id, i)
      ], [
        ('new-2', GameZipIssue.comma),
        ('new-3', GameZipIssue.noDefaultLocale)
      ]);
      final zip = await buildGameZip(plan, d,
          bytesOf: (i) async => Uint8List(i.fileSize));
      final dir = await Directory.systemTemp.createTemp('games_zip');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/a.zip');
      await f.writeAsBytes(zip);
      Future<String> cat(String name) async =>
          (await Process.run('unzip', ['-p', f.path, name])).stdout as String;
      expect((await Process.run('unzip', ['-t', f.path])).exitCode, 0);
      expect(await cat('AchievementsMetadata.csv'),
          'Steps en-US,Do it,True,100,Hidden,10,1\n');
      expect(await cat('AchievementsLocalizations.csv'),
          'Steps en-US,Steps es-ES,Do it,es-ES\n');
      expect(await cat('AchievementsIconMappings.csv'),
          'Steps en-US,icon-1.png\n');
    });
  });

  group('Datos locales', () {
    final draft = GameDraft(
            library: [gameImage('i')], pairs: const {'achievement|a1': 'G1'})
        .withItem(_a('new-1'),
            (_) => newAchievement(Store.apple, 'One').withIcon('en-US', 'i'))
        .withItem(_g('new-1'), (_) => newAchievement(Store.google, 'One'))
        .withOrder(_ach, ['a', 'b'], ['b', 'a']).withMembers(
            's1', const [], ['b1']);

    test('se guarda y se lee igual', () {
      final json = jsonDecode(jsonEncode(
          LocalData(apps: const [gamesApp], gameDrafts: {'g1': draft})
              .toJson())) as Map<String, dynamic>;
      final back = LocalData.fromJson(json);
      expect(jsonEncode(back.gameDrafts['g1']!.toJson()),
          jsonEncode(draft.toJson()));
      expect(back.apps.single.playGamesId, '123');
    });

    test('separar Google se lleva lo suyo y el ID de Play Games', () {
      final data = LocalData(gameDrafts: {'g1': draft})
          .splitListingData('g1', 'g2', store: Store.google);
      expect(data.gameDrafts['g1']!.stores, {Store.apple});
      expect(data.gameDrafts['g2']!.stores, {Store.google});
      final (rest, gone) = splitApp(gamesApp, 'g2', store: Store.google);
      expect(rest.playGamesId, isNull);
      expect(gone.playGamesId, '123');
      expect(mergeApps(rest, gone).playGamesId, '123');
      final merged = data.mergeListingData('g1', 'g2');
      expect(merged.gameDrafts.keys, ['g1']);
      expect(merged.gameDrafts['g1']!.stores, {Store.apple, Store.google});
    });

    test('lo pendiente cuenta para el Resumen; las parejas, no', () {
      final p = pendingDrafts(
          LocalData(apps: const [gamesApp], gameDrafts: {'g1': draft})).single;
      expect(p.kind, PendingDraftKind.games);
      expect(p.items, 4);
      expect(
          pendingDrafts(LocalData(apps: const [
            gamesApp
          ], gameDrafts: {
            'g1': GameDraft(pairs: const {'achievement|a1': 'G1'})
          })),
          isEmpty);
    });
  });
}
