import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/games_support.dart';

// Importar logros de un archivo (spec juegos). Sin red ni tiendas.

const _head = 'id,reference_name,points,hidden,repeatable,locale,name,'
    'before_earned,earned,icon';

GameFilePlan _plan(String csv,
        {List<GameView> existing = const [],
        Iterable<String> files = const []}) =>
    planGameFile(gamesApp, utf8.encode(csv), existing: existing, files: files);

List<(int, GameFileIssue)> _notes(GameFilePlan p) =>
    [for (final n in p.notes) (n.line, n.issue)];

void main() {
  test('la plantilla se importa entera y sin problemas', () {
    final plan = _plan(gameFileTemplate(gamesApp),
        files: ['first_win.png', 'night_owl.png']);
    expect(plan.notes, isEmpty);
    expect(plan.items.map((i) => i.title), ['First win', 'Night owl']);

    final draft = importGameFile(GameDraft(), plan, {
      'first_win.png': gameImage('a'),
      'night_owl.png': gameImage('b'),
    });
    final views =
        gameViews(Store.apple, GameItemKind.achievement, appleGames(), draft);
    expect(views, hasLength(2));
    for (final v in views) {
      expect(gameProblems(v, views, draft), isEmpty);
      expect(gameWarnings(v, draft), isEmpty);
    }
    final owl = views.singleWhere((v) => v.title == 'Night owl');
    expect(owl.value(GameField.points), '50');
    expect(owl.flag(GameField.hidden), isTrue);
    expect(owl.flag(GameField.repeatable), isFalse);
    expect(owl.text('es-ES', GameField.name), 'Ave nocturna');
    expect(owl.text('es-ES', GameField.description),
        'Juega después de medianoche.');
    // El icono de la primera fila vale para todos los idiomas.
    expect(owl.draft!.icons, {'en-US': 'b', 'es-ES': 'b'});
  });

  test('separadores, comillas, saltos de línea y códigos de idioma', () {
    const names = '"Uno; ""dos"""';
    final plan = _plan('ID;Locale;Name;Points\r\n'
        'x.1;en_us;$names;10\r\n'
        '\r\n'
        ';DE;"Zwei\nZeilen";\r\n');
    expect(plan.notes, isEmpty);
    final item = plan.items.single;
    expect(item.texts.keys, ['en-US', 'de-DE']);
    expect(item.texts['en-US']![GameField.name], 'Uno; "dos"');
    expect(item.texts['de-DE']![GameField.name], 'Zwei\nZeilen');
    expect(parseCsvRows('a,b\n"1\n2",3\n4,5').map((r) => r.$1), [1, 2, 4]);
    expect(_plan('locale\tname\ten-US').items, isEmpty);
  });

  test('un archivo que no se puede leer lo dice', () {
    GameFileError error(List<int> bytes) {
      try {
        planGameFile(gamesApp, bytes, existing: const [], files: const []);
      } on GameFileException catch (e) {
        return e.error;
      }
      fail('tenía que fallar');
    }

    expect(error(latin1.encode('id,locale,name\n1,es-ES,Año')),
        GameFileError.notUtf8);
    expect(error(const []), GameFileError.empty);
    expect(error(utf8.encode('id,name\n1,x')), GameFileError.missingColumns);
    expect(
        error(utf8.encode('locale,name\nen-US,"x')), GameFileError.badQuotes);
  });

  test('una fila mala deja fuera su logro, no los demás', () {
    final plan = _plan([
      _head,
      ',,,,,en-US,Sin logro,,,',
      'a,A,10,no,no,xx-YY,A,,,',
      'b,B,10,no,no,en-US,B,,,',
      'b,B,10,no,no,en-US,B,,,',
      'c,C,10,quizá,no,en-US,C,,,',
      'd,D,10,no,no,en-US,D,,,',
      'd,D,20,no,no,es-ES,D,,,',
      'e,E,10,no,no,en-US,E,Do,Did,nada.png',
    ].join('\n'));
    expect(plan.items.map((i) => i.title), ['E']);
    expect(plan.items.single.icons, isEmpty);
    expect(_notes(plan), [
      (2, GameFileIssue.noAchievement),
      (3, GameFileIssue.badLocale),
      (5, GameFileIssue.duplicateLocale),
      (6, GameFileIssue.badYesNo),
      (8, GameFileIssue.conflict),
      (9, GameFileIssue.iconNotFound),
    ]);
  });

  test('lo que ya existe no se toca, y el id que falta se propone', () {
    final existing = gameViews(Store.apple, GameItemKind.achievement,
        appleGames(achievements: [appleAchievement('a1', 'Win')]), GameDraft());
    final plan = _plan(
        [
          _head,
          'com.x.a1,Otro,10,no,no,en-US,Otro,,,',
          ',Win,10,no,no,en-US,Win,,,',
          ',First win,10,no,no,en-US,First win,,,',
          'first_win,Second,10,no,no,en-US,Second,,,',
        ].join('\n'),
        existing: existing);
    expect(
        _notes(plan), [(2, GameFileIssue.exists), (3, GameFileIssue.exists)]);
    expect(plan.items.map((i) => i.data[GameField.vendorId]),
        ['first_win_2', 'first_win']);
  });

  test('se añade al borrador que había; sin puntos, se avisa', () {
    final before = GameDraft(items: {
      const GameItemKey(Store.apple, GameItemKind.achievement, 'new-1'):
          newAchievement(Store.apple, 'Mine')
    });
    final plan = _plan('id,locale,name,before_earned,earned\n'
        'x,en-US,X,Do,Did');
    final after = importGameFile(before, plan, const {});
    expect(after.items.keys.map((k) => k.id), ['new-1', 'new-2']);
    final views = gameViews(Store.apple, GameItemKind.achievement, null, after);
    final x = views.singleWhere((v) => v.title == 'X');
    expect(gameProblems(x, views, after).map((p) => p.field),
        contains(GameField.points));
  });

  test('lee un ZIP comprimido y uno sin comprimir', () async {
    final dir = await Directory.systemTemp.createTemp('zip');
    addTearDown(() => dir.delete(recursive: true));
    final body = 'hola ' * 200;
    // Un ZIP con «deflate», como los del Finder.
    final deflated = ZLibEncoder(raw: true).convert(utf8.encode(body));
    final zip = _deflatedZip('carpeta/a.csv', deflated, body.length);
    expect(utf8.decode(readZip(zip, maxBytes: 5000)['carpeta/a.csv']!), body);
    expect(() => readZip(zip, maxBytes: 100), throwsFormatException);
    expect(() => readZip(Uint8List.sublistView(zip, 40), maxBytes: 5000),
        throwsFormatException);
    expect(() => readZip(Uint8List(5), maxBytes: 5), throwsFormatException);

    final stored = storedZip({
      'ñ.png': [1, 2, 3],
      'b/': const []
    });
    expect(readZip(stored, maxBytes: 10), {
      'ñ.png': [1, 2, 3]
    });
  });
}

Uint8List _deflatedZip(String name, List<int> data, int size) {
  List<int> u16(int v) => [v & 255, v >> 8];
  List<int> u32(int v) => [...u16(v & 0xffff), ...u16(v >> 16)];
  final n = utf8.encode(name);
  final sizes = [...u32(0), ...u32(data.length), ...u32(size)];
  final local = [
    ...u32(0x04034b50), ...u16(20), ...u16(0), ...u16(8), ...u32(0), //
    ...sizes, ...u16(n.length), ...u16(0), ...n, ...data,
  ];
  final central = [
    ...u32(0x02014b50), ...u16(20), ...u16(20), ...u16(0), ...u16(8), //
    ...u32(0), ...sizes, ...u16(n.length), ...u16(0), ...u16(0), ...u16(0),
    ...u16(0), ...u32(0), ...u32(0), ...n,
  ];
  return Uint8List.fromList([
    ...local,
    ...central,
    ...u32(0x06054b50), ...u16(0), ...u16(0), ...u16(1), ...u16(1), //
    ...u32(central.length), ...u32(local.length), ...u16(0),
  ]);
}
