import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/accounts/accounts_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

class _Store extends LocalStore {
  @override
  Future<LocalData> load() async => const LocalData();
}

Future<void> _openAccounts(
  WidgetTester tester,
  Future<XFile?> Function(XTypeGroup group) pick, {
  TargetPlatform platform = TargetPlatform.iOS,
  Locale locale = const Locale('en'),
}) async {
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  tester.view.physicalSize = platform == TargetPlatform.iOS
      ? const Size(390, 1600)
      : const Size(1280, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      credentialsProvider.overrideWith(_NoCredentials.new),
      localStoreProvider.overrideWithValue(_Store()),
      credentialFilePickerProvider.overrideWithValue(pick),
    ],
    child: MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: locale,
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: AccountsPage()),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Un fichero de iCloud sin descargar: la lectura no termina nunca.
class _NeverReads extends XFile {
  _NeverReads(super.path);
  @override
  Future<String> readAsString({Encoding encoding = utf8}) =>
      Completer<String>().future;
}

XFile _synthetic(String name, [String content = 'synthetic']) =>
    XFile.fromData(Uint8List.fromList(utf8.encode(content)), path: name);

void main() {
  testWidgets('both account buttons provide iOS and desktop filters',
      (tester) async {
    final seen = <XTypeGroup>[];
    await _openAccounts(tester, (group) async {
      seen.add(group);
      return null;
    });
    await _tap(tester, 'Choose .p8');
    await _tap(tester, 'Choose JSON and save');

    expect(seen.map((group) => group.extensions), [
      ['p8'],
      ['json'],
    ]);
    expect(seen.map((group) => group.uniformTypeIdentifiers), [
      ['public.data'],
      ['public.json'],
    ]);
    expect(find.byType(SelectableText), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final platform in [TargetPlatform.macOS, TargetPlatform.windows]) {
    testWidgets('keeps extension-only filters on $platform', (tester) async {
      final seen = <XTypeGroup>[];
      await _openAccounts(tester, (group) async {
        seen.add(group);
        return null;
      }, platform: platform);
      await _tap(tester, 'Choose .p8');
      await _tap(tester, 'Choose JSON and save');
      expect(seen.map((group) => group.extensions), [
        ['p8'],
        ['json'],
      ]);
      expect(seen.map((group) => group.uniformTypeIdentifiers), [null, null]);
    });
  }

  testWidgets('a synthetic .p8 populates the key ID without saving',
      (tester) async {
    await _openAccounts(tester, (_) async => _synthetic('AuthKey_TEST12.p8'));
    await _tap(tester, 'Choose .p8');
    expect(find.text('AuthKey_TEST12.p8'), findsOneWidget);
    expect(find.text('TEST12'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Apple rejects a different extension before reading the file',
      (tester) async {
    await _openAccounts(tester, (_) async => XFile('/not-readable/secret.txt'));
    await _tap(tester, 'Choose .p8');
    expect(find.text('Choose a .p8 file.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Google reports native picker errors without exposing details',
      (tester) async {
    await _openAccounts(
        tester, (_) async => throw StateError('sensitive-marker'));
    await _tap(tester, 'Choose JSON and save');
    expect(
        find.text(
            'Could not open or read the credential file. If it is in iCloud, download it first (Finder › Download Now).'),
        findsOneWidget);
    expect(find.textContaining('sensitive-marker'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Google rejects malformed JSON without exposing its contents',
      (tester) async {
    await _openAccounts(
        tester, (_) async => _synthetic('example.json', 'sensitive-marker'));
    await _tap(tester, 'Choose JSON and save');
    expect(find.text('Choose a valid Google Play service account JSON file.'),
        findsOneWidget);
    expect(find.textContaining('sensitive-marker'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Spanish reports an unreadable .p8 without exposing its path',
      (tester) async {
    await _openAccounts(
      tester,
      (_) async => XFile('/unreadable/sensitive-marker.p8'),
      locale: const Locale('es'),
    );
    final label = lookupAppLocalizations(const Locale('es')).chooseP8;
    await _tap(tester, label);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pumpAndSettle();
    expect(
        find.text(
            'No se pudo abrir o leer el archivo de credenciales. Si está en iCloud, descárgalo primero (Finder › Descargar ahora).'),
        findsOneWidget);
    expect(find.textContaining('sensitive-marker'), findsNothing);
  });

  testWidgets(
      'a file that never finishes reading (iCloud) frees the buttons '
      'and says what to do', (tester) async {
    await _openAccounts(tester, (_) async => _NeverReads('AuthKey_TEST12.p8'),
        platform: TargetPlatform.macOS);
    final choose = find.text('Choose .p8');
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pump();
    FilledButton save() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Test and save').first);
    expect(save().onPressed, isNull);
    await tester.pump(const Duration(seconds: 16));
    expect(save().onPressed, isNotNull);
    expect(find.textContaining('If it is in iCloud, download it first'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
