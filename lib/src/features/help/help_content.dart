/// Contenido de la guía de ayuda: un Markdown reducido por idioma
/// (`assets/help/help_<idioma>.md`) partido en temas.
///
/// Sintaxis admitida, y nada más:
/// - `# Título {#id}` empieza un tema; el id lo usa la app para abrirlo.
/// - `## Subtítulo` dentro de un tema.
/// - Párrafos: líneas seguidas, separadas por una línea en blanco.
/// - `- ` viñetas y `1. ` pasos numerados.
/// - `> ` nota destacada.
/// - Bloques de código entre líneas de tres comillas invertidas.
/// - En línea: `**negrita**` y `` `código` ``.
library;

/// Idiomas con guía propia. Cualquier otro usa la inglesa.
const kHelpLanguages = {'es', 'en'};

/// Ruta del asset de la guía para un código de idioma.
String helpAssetFor(String languageCode) =>
    'assets/help/help_${kHelpLanguages.contains(languageCode) ? languageCode : 'en'}.md';

sealed class HelpBlock {
  const HelpBlock();
}

class HelpHeading extends HelpBlock {
  const HelpHeading(this.text);
  final String text;
}

class HelpParagraph extends HelpBlock {
  const HelpParagraph(this.text);
  final String text;
}

class HelpList extends HelpBlock {
  const HelpList(this.items, {required this.ordered});
  final List<String> items;
  final bool ordered;
}

class HelpNote extends HelpBlock {
  const HelpNote(this.text);
  final String text;
}

class HelpCode extends HelpBlock {
  const HelpCode(this.text);
  final String text;
}

class HelpTopic {
  const HelpTopic(
      {required this.id, required this.title, required this.blocks});
  final String id;
  final String title;
  final List<HelpBlock> blocks;

  /// Todo el texto del tema, para buscar.
  String get plainText => [
        title,
        for (final b in blocks)
          switch (b) {
            HelpHeading(:final text) ||
            HelpParagraph(:final text) ||
            HelpNote(:final text) ||
            HelpCode(:final text) =>
              text,
            HelpList(:final items) => items.join('\n'),
          },
      ].join('\n');

  /// Si el tema contiene todas las palabras de [query], sin distinguir
  /// mayúsculas ni acentos. Una consulta vacía coincide siempre.
  bool matches(String query) {
    final words =
        foldForSearch(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return true;
    final haystack = foldForSearch(stripInline(plainText));
    return words.every(haystack.contains);
  }
}

final _topicLine = RegExp(r'^# (.+?)\s*\{#([a-z0-9-]+)\}\s*$');
final _numbered = RegExp(r'^\d+\. ');

/// Parte el Markdown en temas. El texto antes del primer tema se ignora.
List<HelpTopic> parseHelp(String source) {
  final topics = <HelpTopic>[];
  String? id, title;
  var blocks = <HelpBlock>[];
  final paragraph = <String>[];
  final items = <String>[];
  var ordered = false;
  final note = <String>[];
  List<String>? code;

  void flushText() {
    if (paragraph.isNotEmpty) {
      blocks.add(HelpParagraph(paragraph.join(' ')));
      paragraph.clear();
    }
    if (items.isNotEmpty) {
      blocks.add(HelpList(List.of(items), ordered: ordered));
      items.clear();
    }
    if (note.isNotEmpty) {
      blocks.add(HelpNote(note.join(' ')));
      note.clear();
    }
  }

  void flushTopic() {
    flushText();
    if (id != null) {
      topics.add(HelpTopic(id: id, title: title!, blocks: blocks));
    }
    blocks = <HelpBlock>[];
  }

  for (final raw in source.replaceAll('\r\n', '\n').split('\n')) {
    if (code != null) {
      if (raw.trimRight() == '```') {
        blocks.add(HelpCode(code.join('\n')));
        code = null;
      } else {
        code.add(raw);
      }
      continue;
    }
    final line = raw.trimRight();
    final topic = _topicLine.firstMatch(line);
    if (topic != null) {
      flushTopic();
      title = topic.group(1)!.trim();
      id = topic.group(2)!;
      continue;
    }
    if (line.startsWith('```')) {
      flushText();
      code = [];
    } else if (line.startsWith('## ')) {
      flushText();
      blocks.add(HelpHeading(line.substring(3).trim()));
    } else if (line.startsWith('- ')) {
      if (items.isEmpty || ordered) {
        flushText();
        ordered = false;
      }
      items.add(line.substring(2).trim());
    } else if (_numbered.hasMatch(line)) {
      if (items.isEmpty || !ordered) {
        flushText();
        ordered = true;
      }
      items.add(line.replaceFirst(_numbered, '').trim());
    } else if (line.startsWith('>')) {
      if (note.isEmpty) flushText();
      note.add(line.substring(1).trim());
    } else if (line.trim().isEmpty) {
      flushText();
    } else if (items.isNotEmpty && raw.startsWith('  ')) {
      // Continuación de la viñeta anterior.
      items[items.length - 1] = '${items.last} ${line.trim()}';
    } else {
      if (items.isNotEmpty || note.isNotEmpty) flushText();
      paragraph.add(line.trim());
    }
  }
  if (code != null) blocks.add(HelpCode(code.join('\n')));
  flushTopic();
  return topics;
}

/// Un trozo de texto en línea: normal, en negrita o código.
enum HelpSpanKind { plain, bold, code }

typedef HelpSpan = ({String text, HelpSpanKind kind});

final _inline = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`');

/// Separa `**negrita**` y `` `código` `` del texto normal.
List<HelpSpan> parseInline(String text) {
  final spans = <HelpSpan>[];
  var at = 0;
  for (final m in _inline.allMatches(text)) {
    if (m.start > at) {
      spans.add((text: text.substring(at, m.start), kind: HelpSpanKind.plain));
    }
    spans.add(m.group(1) != null
        ? (text: m.group(1)!, kind: HelpSpanKind.bold)
        : (text: m.group(2)!, kind: HelpSpanKind.code));
    at = m.end;
  }
  if (at < text.length) {
    spans.add((text: text.substring(at), kind: HelpSpanKind.plain));
  }
  return spans;
}

/// El texto sin las marcas en línea.
String stripInline(String text) => parseInline(text).map((s) => s.text).join();

const _accents = {
  'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', //
  'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', //
  'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', //
  'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', //
  'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', //
  'ñ': 'n', 'ç': 'c',
};

/// Minúsculas y sin acentos, para buscar «version» y encontrar «versión».
String foldForSearch(String text) {
  final lower = text.toLowerCase();
  final out = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    out.write(_accents[ch] ?? ch);
  }
  return out.toString();
}
