import 'dart:convert';

import '../core/game_services.dart';
import '../core/listing_text.dart' show DraftValue;
import '../core/models.dart';
import '../core/screenshots.dart';
import 'game_copy.dart';
import 'game_rules.dart';

// Importar logros de App Store desde un archivo (spec juegos): un CSV con una
// fila por logro e idioma, y sus iconos. Crea los que faltan y completa los que
// ya existen. Solo prepara el borrador: no lee ni escribe en las tiendas.

/// Las columnas, en el orden de la plantilla.
const kGameFileColumns = [
  'id',
  'reference_name',
  'points',
  'hidden',
  'repeatable',
  'locale',
  'name',
  'before_earned',
  'earned',
  'icon',
];

/// Lo que impide leer el archivo entero.
enum GameFileError { notUtf8, empty, missingColumns, badQuotes }

class GameFileException implements Exception {
  const GameFileException(this.error, [this.detail = '']);
  final GameFileError error;
  final String detail;

  @override
  String toString() => 'GameFileException(${error.name}: $detail)';
}

/// Lo que va mal en una fila.
enum GameFileIssue {
  // Dejan fuera el logro
  noAchievement,
  badLocale,
  duplicateLocale,
  badYesNo,
  conflict,
  repeated,
  // Ya existe y el archivo no cambia nada
  unchanged,
  pending,
  // Entra, pero sin ese dato
  locked,
  // Entra, pero sin su icono
  iconNotFound,
}

class GameFileNote {
  const GameFileNote(this.line, this.issue, [this.detail = '']);

  /// Línea del archivo, contando la cabecera como la 1.
  final int line;
  final GameFileIssue issue;
  final String detail;
}

/// Un logro del archivo.
class GameFileItem {
  GameFileItem(this.line);
  final int line;

  /// El logro que ya existe y se completa. Null: es nuevo. En uno que existe,
  /// [data], [texts] e [icons] llevan solo lo que cambia.
  GameView? existing;
  final Map<GameField, String> data = {};
  final Map<String, Map<GameField, String>> texts = {};

  /// Idioma → nombre del archivo del icono.
  final Map<String, String> icons = {};

  String get title => data[GameField.referenceName] ?? existing?.title ?? '';
  bool get _isEmpty => data.isEmpty && texts.isEmpty && icons.isEmpty;
}

/// Lo que se va a importar y lo que no.
class GameFilePlan {
  const GameFilePlan(this.items, this.notes);
  final List<GameFileItem> items;
  final List<GameFileNote> notes;

  /// Los iconos que hacen falta, en minúsculas.
  Set<String> get iconNames => {
        for (final i in items)
          for (final f in i.icons.values) _fileKey(f)
      };
}

String _fileKey(String name) =>
    name.split(RegExp(r'[/\\]')).last.trim().toLowerCase();

const _dataColumns = {
  'id': GameField.vendorId,
  'reference_name': GameField.referenceName,
  'points': GameField.points,
  'hidden': GameField.hidden,
  'repeatable': GameField.repeatable,
};

const _textColumns = {
  'name': GameField.name,
  'before_earned': GameField.description,
  'earned': GameField.earned,
};

const _yes = {'true', 'yes', 'y', 'sí', 'si', 's', '1', 'x', 'verdadero'};
const _no = {'false', 'no', 'n', '0', 'falso'};

/// Lee [bytes] y reparte los logros entre los que entran y los que no. De los
/// de [existing] (los de la tienda y los del borrador) entra lo que cambia: una
/// celda vacía no borra nada. [images]: las imágenes que vienen con el CSV, por
/// nombre de archivo.
GameFilePlan planGameFile(LinkedApp app, List<int> bytes,
    {required List<GameView> existing,
    required Map<String, LibraryImage> images}) {
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw const GameFileException(GameFileError.notUtf8);
  }
  final rows = parseCsvRows(text);
  if (rows.isEmpty) throw const GameFileException(GameFileError.empty);
  final header = [for (final c in rows.first.$2) c.trim().toLowerCase()];
  final missing = [
    for (final c in const ['locale', 'name'])
      if (!header.contains(c)) c
  ];
  if (missing.isNotEmpty) {
    throw GameFileException(GameFileError.missingColumns, missing.join(', '));
  }

  final notes = <GameFileNote>[];
  final items = <String, GameFileItem>{};
  final bad = <GameFileItem>{};
  final have = {for (final e in images.entries) _fileKey(e.key): e.value};
  GameFileItem? current;
  for (final (line, cells) in rows.skip(1)) {
    String cell(String column) {
      final i = header.indexOf(column);
      return i < 0 || i >= cells.length ? '' : cells[i].trim();
    }

    // Sin id ni nombre interno, la fila es otro idioma del logro de arriba.
    final key = cell('id').isNotEmpty ? cell('id') : cell('reference_name');
    final item = key.isEmpty
        ? current
        : items.putIfAbsent(key, () => GameFileItem(line));
    if (item == null) {
      notes.add(GameFileNote(line, GameFileIssue.noAchievement));
      continue;
    }
    current = item;
    void reject(GameFileIssue issue, String detail) {
      notes.add(GameFileNote(line, issue, detail));
      bad.add(item);
    }

    for (final MapEntry(key: column, value: field) in _dataColumns.entries) {
      var value = cell(column);
      if (value.isEmpty) continue;
      if (field == GameField.hidden || field == GameField.repeatable) {
        final v = value.toLowerCase();
        if (!_yes.contains(v) && !_no.contains(v)) {
          reject(GameFileIssue.badYesNo, '$column: $value');
          continue;
        }
        value = '${_yes.contains(v)}';
      }
      final before = item.data[field];
      if (before != null && before != value) {
        reject(GameFileIssue.conflict, '$column: $before / $value');
      }
      item.data[field] = before ?? value;
    }

    final written = cell('locale');
    final locale = _appleLocale(written);
    if (locale == null) {
      reject(GameFileIssue.badLocale, written);
      continue;
    }
    if (item.texts.containsKey(locale)) {
      reject(GameFileIssue.duplicateLocale, locale);
      continue;
    }
    item.texts[locale] = {
      for (final e in _textColumns.entries) e.value: cell(e.key),
    };
    final icon = cell('icon');
    if (icon.isEmpty) continue;
    if (have.containsKey(_fileKey(icon))) {
      item.icons[locale] = icon;
    } else {
      notes.add(GameFileNote(line, GameFileIssue.iconNotFound, icon));
    }
  }

  final ids = {for (final v in existing) v.value(GameField.vendorId)};
  final ready = <GameFileItem>[];
  final seen = <GameItemKey>{};
  for (final item in items.values) {
    if (bad.contains(item)) continue;
    final reference = item.data[GameField.referenceName] ??
        item.texts.values
            .map((t) => t[GameField.name]!)
            .where((n) => n.isNotEmpty)
            .firstOrNull ??
        '';
    final id = item.data[GameField.vendorId];
    // Sin id en el archivo, el nombre interno dice si ya está. Manda el de la
    // tienda sobre uno nuevo del borrador.
    final same = existing
        .where((v) => id != null
            ? v.value(GameField.vendorId) == id
            : v.value(GameField.referenceName).trim() == reference)
        .toList()
      ..sort((a, b) => (a.isNew ? 1 : 0) - (b.isNew ? 1 : 0));
    // Un solo icono en el archivo vale para todos sus idiomas. En un logro que
    // existe, solo para los que no tienen.
    final view = same.firstOrNull;
    final icon = item.icons.values.firstOrNull;
    if (icon != null) {
      for (final l in item.texts.keys) {
        if (view == null || !_hasIcon(view, l)) item.icons[l] ??= icon;
      }
    }
    if (view != null) {
      if (!seen.add(view.key)) {
        notes.add(
            GameFileNote(item.line, GameFileIssue.repeated, id ?? reference));
        continue;
      }
      _keepChanges(item, view, have, notes);
      if (item._isEmpty) {
        notes.add(GameFileNote(
            item.line,
            view.changed ? GameFileIssue.pending : GameFileIssue.unchanged,
            view.title));
      } else {
        ready.add(item);
      }
      continue;
    }
    item.data[GameField.referenceName] = reference;
    item.data[GameField.vendorId] = id ??
        suggestGameId(app, reference, [
          ...ids,
          // También los que trae el archivo más abajo.
          for (final i in items.values) i.data[GameField.vendorId] ?? '',
        ]);
    ids.add(item.data[GameField.vendorId]!);
    ready.add(item);
  }
  notes.sort((a, b) => a.line.compareTo(b.line));
  return GameFilePlan(ready, notes);
}

bool _hasIcon(GameView v, String locale) =>
    v.draft?.icons[locale] != null ||
    v.item?.locales[locale]?.imageFile != null;

/// Deja en [item] solo lo que cambia en [view], que ya existe.
void _keepChanges(GameFileItem item, GameView view,
    Map<String, LibraryImage> images, List<GameFileNote> notes) {
  item.existing = view;
  item.data.removeWhere((f, v) => v == view.value(f));
  for (final f in lockedGameFields(view)) {
    if (item.data.remove(f) != null) {
      notes.add(GameFileNote(item.line, GameFileIssue.locked, view.title));
    }
  }
  for (final e in item.texts.entries) {
    e.value.removeWhere((f, v) => v.isEmpty || v == view.text(e.key, f));
  }
  item.texts.removeWhere((_, texts) => texts.isEmpty);
  item.icons.removeWhere((locale, name) {
    final img = images[_fileKey(name)]!;
    final draft = view.draft?.icons[locale];
    if (draft != null) return draft == img.id;
    // De la tienda no se bajan los iconos: se compara nombre y tamaño.
    return view.item?.locales[locale]?.imageFile ==
        (name: img.fileName, size: img.fileSize);
  });
}

/// `en_us`, `EN-US` o `de` → el código de App Store. Null si no está claro.
String? _appleLocale(String written) {
  if (written.isEmpty) return null;
  final clean = written.replaceAll('_', '-').toLowerCase();
  for (final l in gameStoreLocales(Store.apple)) {
    if (l.toLowerCase() == clean) return l;
  }
  return gameLocaleFor(Store.apple, clean);
}

/// Los logros de [plan] en el borrador: los nuevos como elementos nuevos y, en
/// los que ya existen, solo lo que cambia. [images]: los iconos leídos, por
/// nombre de archivo.
GameDraft importGameFile(
    GameDraft draft, GameFilePlan plan, Map<String, LibraryImage> images) {
  final byName = {
    for (final e in images.entries) _fileKey(e.key): e.value,
  };
  var out = draft;
  for (final i in plan.items) {
    final view = i.existing;
    final key = view?.key ??
        GameItemKey(Store.apple, GameItemKind.achievement, out.nextNewId());
    var item = out.items[key] ?? GameItemDraft();
    final data = {
      if (view == null) ...{
        ...gameDefaults(Store.apple, GameItemKind.achievement),
        // Los puntos no se inventan: si faltan, la ficha lo avisa.
        GameField.points: '',
      },
      ...i.data,
    };
    for (final e in data.entries) {
      item = item.withData(e.key, view?.stored(e.key) ?? '', e.value);
    }
    for (final MapEntry(key: locale, value: texts) in i.texts.entries) {
      if (view?.item?.locales[locale] == null) {
        // Un idioma nuevo existe por sus campos, también los vacíos.
        item = item.copyWith(texts: {
          ...item.texts,
          for (final t in texts.entries)
            (locale, t.key): DraftValue(base: '', value: t.value),
        });
        continue;
      }
      for (final t in texts.entries) {
        item = item.withText(
            locale, t.key, view!.storedText(locale, t.key), t.value);
      }
    }
    for (final e in i.icons.entries) {
      final img = byName[_fileKey(e.value)];
      if (img == null) continue;
      out = out.withImage(img);
      item = item.withIcon(e.key, img.id);
    }
    out = out.withItem(key, (_) => item);
  }
  return out;
}

/// Un CSV de ejemplo, con dos logros en dos idiomas.
String gameFileTemplate(LinkedApp app) {
  final prefix = app.bundleId ?? 'com.example.app';
  return '\uFEFF${[
    kGameFileColumns,
    [
      '$prefix.first_win', 'First win', '10', 'no', 'no', //
      'en-US', 'First win', 'Win your first game.',
      'You won your first game.', 'first_win.png',
    ],
    [
      '$prefix.first_win', '', '', '', '', //
      'es-ES', 'Primera victoria', 'Gana tu primera partida.',
      'Has ganado tu primera partida.', '',
    ],
    [
      '$prefix.night_owl', 'Night owl', '50', 'yes', 'no', //
      'en-US', 'Night owl', 'Play after midnight.',
      'You played after midnight.', 'night_owl.png',
    ],
    [
      '$prefix.night_owl', '', '', '', '', //
      'es-ES', 'Ave nocturna', 'Juega después de medianoche.',
      'Has jugado después de medianoche.', '',
    ],
  ].map((r) => r.map(_quoted).join(',')).join('\r\n')}\r\n';
}

String _quoted(String v) =>
    RegExp('[,;"\r\n]').hasMatch(v) ? '"${v.replaceAll('"', '""')}"' : v;

/// Las filas de un CSV (RFC 4180) con la línea en la que empieza cada una.
/// El separador es el que más sale en la cabecera: `,`, `;` (Excel y Numbers
/// en español) o tabulador. Las filas vacías se saltan.
List<(int, List<String>)> parseCsvRows(String source) {
  final text = source.startsWith('\uFEFF') ? source.substring(1) : source;
  final head = text.split(RegExp('[\r\n]')).first;
  int count(String s) => s.allMatches(head).length;
  final separator =
      [',', ';', '\t'].reduce((a, b) => count(b) > count(a) ? b : a);
  final rows = <(int, List<String>)>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  var line = 1, start = 1;
  void endCell() {
    row.add('$cell');
    cell.clear();
  }

  void endRow() {
    endCell();
    if (row.any((c) => c.trim().isNotEmpty)) rows.add((start, row));
    row = [];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    final newline = c == '\n' || (c == '\r' && !text.startsWith('\n', i + 1));
    if (newline) line++;
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (text.startsWith('"', i + 1)) {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"' && cell.isEmpty) {
      quoted = true;
    } else if (c == separator) {
      endCell();
    } else if (newline) {
      endRow();
      start = line;
    } else if (c != '\r') {
      cell.write(c);
    }
  }
  if (quoted) throw GameFileException(GameFileError.badQuotes, '$start');
  endRow();
  return rows;
}
