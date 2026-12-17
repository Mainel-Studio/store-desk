import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/features/about/about_dialog.dart';
import 'package:store_desk/src/l10n.dart';

void main() {
  test('la versión del menú se lee con o sin compilación', () {
    expect(DeskVersion.fromArguments({'version': '1.0.2', 'build': '1'}).label,
        '1.0.2 (1)');
    expect(DeskVersion.fromArguments({'version': '1.0.2'}).label, '1.0.2');
    expect(DeskVersion.fromArguments(null).label, '');
  });

  testWidgets('el enlace a mainelstudio.com abre la web en el navegador',
      (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: DeskAboutDialog(
          version: const DeskVersion(version: '1.0.2', build: '1'),
          openUrl: (uri) async {
            opened.add(uri);
            return true;
          },
        ),
      ),
    ));
    await tester.tap(find.text('mainelstudio.com'));
    expect(opened, [Uri.parse('https://mainelstudio.com')]);
  });
}
