import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/features/about/about_page.dart';
import 'package:store_desk/src/l10n.dart';

Future<List<Uri>> _pump(WidgetTester tester, {String locale = 'es'}) async {
  final opened = <Uri>[];
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: Locale(locale),
    localizationsDelegates: deskLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: AboutPage(
        version: const DeskVersion(version: '1.0.2', build: '1'),
        openUrl: (uri) async {
          opened.add(uri);
          return true;
        },
      ),
    ),
  ));
  return opened;
}

void main() {
  test('la versión del menú se lee con o sin compilación', () {
    expect(DeskVersion.fromArguments({'version': '1.0.2', 'build': '1'}).label,
        '1.0.2 (1)');
    expect(DeskVersion.fromArguments({'version': '1.0.2'}).label, '1.0.2');
    expect(DeskVersion.fromArguments(null).label, '');
  });

  test('la versión incorporada es la de pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    final value = line.substring('version:'.length).trim();
    expect('${deskAppVersion.version}+${deskAppVersion.build}', value);
  });

  testWidgets(
      'Acerca de enseña el estudio, el código, la comunidad y cómo '
      'contribuir, y cada enlace abre su página', (tester) async {
    final opened = await _pump(tester);
    expect(find.text('Versión 1.0.2 (1)'), findsOneWidget);
    for (final title in [
      'Mainel Studio',
      'Código abierto',
      'Errores y comunidad',
      'Cómo contribuir',
      'Gracias por usar Store Desk',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }

    const repo = 'https://github.com/Mainel-Studio/store-desk';
    final expected = {
      'site': 'https://mainelstudio.com',
      'repo': repo,
      'license': '$repo/blob/main/LICENSE',
      'new-issue': '$repo/issues/new',
      'issues': '$repo/issues',
      'discussions': '$repo/discussions',
      'security': '$repo/security/advisories/new',
      'contributing': '$repo/blob/main/CONTRIBUTING.md',
      'games': 'https://mainelstudio.com/es/games',
      'apps': 'https://mainelstudio.com/es/apps',
    };
    for (final key in expected.keys) {
      await tester.tap(find.byKey(ValueKey('about-$key')));
    }
    expect(opened.map((u) => u.toString()), expected.values);
  });

  testWidgets('en inglés los juegos y apps llevan a las páginas en inglés',
      (tester) async {
    final opened = await _pump(tester, locale: 'en');
    expect(find.text('Thanks for using Store Desk'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('about-games')));
    await tester.tap(find.byKey(const ValueKey('about-apps')));
    expect(opened.map((u) => u.toString()), [
      'https://mainelstudio.com/en/games',
      'https://mainelstudio.com/en/apps',
    ]);
  });
}
