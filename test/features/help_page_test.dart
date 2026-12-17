import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/help/help_content.dart';
import 'package:store_desk/src/features/help/help_page.dart';
import 'package:store_desk/src/l10n.dart';

const _sample = '''
Texto suelto antes del primer tema: se ignora.

# Primeros pasos {#start}

Un párrafo
en dos líneas con **negrita** y `código`.

## Pasos

1. Uno
2. Dos

- Viñeta
  que sigue

> Una nota
> en dos líneas.

```
<carpeta>/
  fichas.json
```

# Versiones {#versions}

Preparar una versión.
''';

/// La guía leída del disco: el asset real tarda en cargar fuera del reloj
/// falso de los tests. Que esté empaquetado lo prueba «se cargan como asset».
final helpTopicsOverride = helpTopicsProvider.overrideWith(
    (ref, language) async =>
        parseHelp(File(helpAssetFor(language)).readAsStringSync()));

Future<void> _pumpHelp(WidgetTester tester,
    {String locale = 'es', Size size = const Size(1200, 800)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [helpTopicsOverride],
    child: MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: Locale(locale),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: HelpPage()),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('parseHelp', () {
    final topics = parseHelp(_sample);

    test('parte en temas con su id y título', () {
      expect(topics.map((t) => t.id), ['start', 'versions']);
      expect(topics.first.title, 'Primeros pasos');
    });

    test('reconoce párrafos, subtítulos, listas, notas y código', () {
      final blocks = topics.first.blocks;
      expect(blocks[0], isA<HelpParagraph>());
      expect((blocks[0] as HelpParagraph).text,
          'Un párrafo en dos líneas con **negrita** y `código`.');
      expect((blocks[1] as HelpHeading).text, 'Pasos');
      final steps = blocks[2] as HelpList;
      expect(steps.ordered, isTrue);
      expect(steps.items, ['Uno', 'Dos']);
      final bullets = blocks[3] as HelpList;
      expect(bullets.ordered, isFalse);
      expect(bullets.items, ['Viñeta que sigue']);
      expect((blocks[4] as HelpNote).text, 'Una nota en dos líneas.');
      expect((blocks[5] as HelpCode).text, '<carpeta>/\n  fichas.json');
      expect(blocks, hasLength(6));
    });

    test('separa negrita y código del texto normal', () {
      expect(parseInline('a **b** c `d`'), [
        (text: 'a ', kind: HelpSpanKind.plain),
        (text: 'b', kind: HelpSpanKind.bold),
        (text: ' c ', kind: HelpSpanKind.plain),
        (text: 'd', kind: HelpSpanKind.code),
      ]);
      expect(stripInline('**Aplicar** y `gs://`'), 'Aplicar y gs://');
    });

    test('busca sin mayúsculas ni acentos y con todas las palabras', () {
      final versions = topics[1];
      expect(versions.matches(''), isTrue);
      expect(versions.matches('VERSION'), isTrue);
      expect(versions.matches('preparar versión'), isTrue);
      expect(versions.matches('preparar capturas'), isFalse);
      // Busca también en el contenido, no solo en el título.
      expect(topics.first.matches('fichas.json'), isTrue);
    });

    test('un idioma sin guía propia usa la inglesa', () {
      expect(helpAssetFor('es'), 'assets/help/help_es.md');
      expect(helpAssetFor('en'), 'assets/help/help_en.md');
      expect(helpAssetFor('fr'), 'assets/help/help_en.md');
    });
  });

  group('las guías de los assets', () {
    final guides = {
      for (final language in kHelpLanguages)
        language:
            parseHelp(File('assets/help/help_$language.md').readAsStringSync()),
    };

    test('tienen los mismos temas, en el mismo orden, sin repetir', () {
      final ids = guides['es']!.map((t) => t.id).toList();
      expect(ids, isNotEmpty);
      expect(ids.toSet(), hasLength(ids.length));
      for (final topics in guides.values) {
        expect(topics.map((t) => t.id).toList(), ids);
      }
    });

    test('cubren las cuentas, las versiones y la importación de fichas', () {
      final ids = guides['es']!.map((t) => t.id);
      expect(ids, containsAll(['start', 'accounts', 'versions', 'import']));
    });

    test('ningún tema está vacío ni deja un bloque de código abierto', () {
      for (final MapEntry(key: language, value: topics) in guides.entries) {
        for (final t in topics) {
          expect(t.blocks, isNotEmpty, reason: '$language/${t.id}');
        }
        final fences = RegExp(r'^```', multiLine: true)
            .allMatches(
                File('assets/help/help_$language.md').readAsStringSync())
            .length;
        expect(fences.isEven, isTrue, reason: language);
      }
    });

    testWidgets('se cargan como asset', (tester) async {
      for (final language in kHelpLanguages) {
        final text = await tester
            .runAsync(() => rootBundle.loadString(helpAssetFor(language)));
        expect(parseHelp(text!).map((t) => t.id),
            guides[language]!.map((t) => t.id));
      }
    });

    test('están declaradas como assets', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final language in kHelpLanguages) {
        expect(pubspec, contains('- ${helpAssetFor(language)}'));
      }
    });
  });

  group('HelpPage', () {
    testWidgets('abre el primer tema y cambia al que se elige', (tester) async {
      await _pumpHelp(tester);
      expect(find.byKey(const ValueKey('help-topic-start')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('help-item-import')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('help-topic-import')), findsOneWidget);
      expect(find.textContaining('Importar borrador…'), findsWidgets);
    });

    testWidgets('«Siguiente» lleva al tema que sigue', (tester) async {
      await _pumpHelp(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('help-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('help-next')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('help-topic-accounts')), findsOneWidget);
    });

    testWidgets('la búsqueda filtra los temas', (tester) async {
      await _pumpHelp(tester);
      await tester.enterText(
          find.byKey(const ValueKey('help-search')), 'bucket');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('help-item-reports')), findsOneWidget);
      expect(find.byKey(const ValueKey('help-item-widgets')), findsNothing);

      await tester.enterText(
          find.byKey(const ValueKey('help-search')), 'zzzz nada');
      await tester.pumpAndSettle();
      expect(
          find.text('Ningún tema coincide con la búsqueda.'), findsOneWidget);
    });

    testWidgets('en inglés usa la guía inglesa', (tester) async {
      await _pumpHelp(tester, locale: 'en');
      expect(find.text('Getting started'), findsWidgets);
      expect(find.text('Set up your accounts'), findsOneWidget);
    });

    testWidgets('en una ventana estrecha, primero la lista y luego el tema',
        (tester) async {
      await _pumpHelp(tester, size: const Size(420, 800));
      expect(find.byKey(const ValueKey('help-search')), findsOneWidget);
      expect(find.byKey(const ValueKey('help-topic-start')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('help-item-versions')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('help-topic-versions')), findsOneWidget);
      expect(find.byKey(const ValueKey('help-search')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('help-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('help-search')), findsOneWidget);
    });
  });
}
