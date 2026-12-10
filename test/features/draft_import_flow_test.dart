import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/data/local/shot_library.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/listing/listing_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/test_images.dart';

// «Importar borrador…» en Textos (02-DOCS/wiki/ftd/importar-borrador.md).
// Carpeta real en un directorio temporal; tiendas y biblioteca falsas.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _Connected extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials(
      apple: AppleCredentials('i', 'k', 'pem'),
      google: GoogleCredentials('svc@x', 'pem', 'https://oauth2.test/token'));
}

class _MemoryLibrary extends ShotLibrary {
  final added = <String>[];
  @override
  Future<LibraryImage> add(
      String appId, String fileName, Uint8List bytes, DateTime now) async {
    added.add(fileName);
    return ShotLibrary.describe(fileName, bytes, now);
  }
}

const _app = LinkedApp(
    id: 'a1',
    name: 'Orbit Notes',
    appleAppId: '111',
    googlePackage: 'com.example.orbit');

final _apple = AppleListingSnapshot(
  editableInfo: const AppleInfoRef(id: 'i', state: 'PREPARE_FOR_SUBMISSION'),
  editableVersion: const AppleVersionRef(
      id: 'v',
      platform: 'IOS',
      versionString: '1.2.0',
      state: 'PREPARE_FOR_SUBMISSION'),
  platforms: const ['IOS'],
  platform: 'IOS',
  locales: {
    'es-ES': AppleLocaleTexts(values: {ListingField.appleSubtitle: 'Viejo'}),
  },
);

final _google = GoogleListingSnapshot(defaultLanguage: 'es-ES', locales: {
  'es-ES': {ListingField.googleTitle: 'Viejo'},
});

const _group = AppleShotGroup(
  id: 'IPHONE_LARGE',
  platform: 'IPHONE_APP_STORE',
  displayClass: 'IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY',
  maxCount: 10,
  specs: [
    AppleImageSpec(
        specId: 's',
        minWidth: 1260,
        maxWidth: 1260,
        minHeight: 2736,
        maxHeight: 2736),
  ],
);

Future<Directory> _folder() async {
  final root = await Directory.systemTemp.createTemp('draft_import');
  await File('${root.path}/fichas.json').writeAsString(jsonEncode({
    'es': {
      'ios_locale': 'es-ES',
      'play_locale': 'es-ES',
      'ios': {'subtitle': 'Nuevo'},
      'play': {'title': 'Nuevo'},
    },
    'ja': {
      'ios_locale': 'ja',
      'play_locale': 'ja-JP',
      'ios': {'name': 'スドクリー'},
    },
  }));
  final iphone = Directory('${root.path}/todas/es/app-store/iphone')
    ..createSync(recursive: true);
  File('${iphone.path}/02.png').writeAsBytesSync(testPng(1260, 2736, pad: 1));
  File('${iphone.path}/01.png').writeAsBytesSync(testPng(1260, 2736));
  final gp = Directory('${root.path}/todas/es/google-play')
    ..createSync(recursive: true);
  File('${gp.path}/01.png').writeAsBytesSync(testPng(1080, 1920));
  File('${gp.path}/notas.txt').writeAsStringSync('no es imagen');
  return root;
}

void main() {
  testWidgets('importa textos y capturas al borrador tras confirmar',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = (await tester.runAsync(_folder))!;
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = _MemoryStore(const LocalData(apps: [_app]));
    final library = _MemoryLibrary();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_Connected.new),
        appleListingProvider
            .overrideWith((ref, key) async => ListingSnapshots(apple: _apple)),
        googleListingProvider.overrideWith((ref, id) async => ListingSnapshots(
            google: _google, googleReadAt: DateTime.utc(2026))),
        appleShotsProvider.overrideWith((ref, k) async => AppleShotsState(
            versionId: 'v',
            versionString: '1.2.0',
            platform: 'IOS',
            editable: true,
            localeIds: const {'es-ES': 'l1'},
            groups: const [_group],
            placements: const {})),
        shotLibraryProvider.overrideWithValue(library),
        importFolderPickerProvider.overrideWithValue(() async => dir.path),
      ],
      child: MaterialApp(
        theme: storeTheme(Brightness.light),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: const Scaffold(body: ListingPage(app: _app)),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('listing-import')));
    for (var i = 0;
        i < 200 &&
            find
                .byKey(const ValueKey('draft-import-confirm'))
                .evaluate()
                .isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('fichas.json'), findsOneWidget);
    expect(find.textContaining('App Store: ja'), findsOneWidget);
    // Nada se guarda antes de confirmar.
    expect(store.data.listingDrafts, isEmpty);

    await tester.tap(find.byKey(const ValueKey('draft-import-confirm')));
    for (var i = 0; i < 200 && store.data.screenshots['a1'] == null; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }

    final draft = store.data.listingDrafts['a1']!;
    expect(
        draft
            .edits[const DraftKey(
                store: Store.apple,
                platform: 'IOS',
                locale: 'es-ES',
                field: ListingField.appleSubtitle)]!
            .value,
        'Nuevo');
    expect(draft.newLocales.keys, contains((Store.apple, 'ja')));
    final shots = store.data.screenshots['a1']!;
    final iphone =
        shots.draft[const ShotSlot(Store.apple, 'es-ES', 'IPHONE_LARGE')]!;
    expect(iphone.map((id) => shots.image(id)!.fileName), ['01.png', '02.png']);
    expect(
        shots.draft[const ShotSlot(Store.google, 'es-ES', 'phoneScreenshots')],
        hasLength(1));
    expect(library.added, hasLength(3));
  });

  testWidgets('carpeta sin JSON de fichas: aviso y nada guardado',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('draft_import_empty')))!;
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = _MemoryStore(const LocalData(apps: [_app]));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_Connected.new),
        appleListingProvider
            .overrideWith((ref, key) async => ListingSnapshots(apple: _apple)),
        googleListingProvider.overrideWith((ref, id) async => ListingSnapshots(
            google: _google, googleReadAt: DateTime.utc(2026))),
        importFolderPickerProvider.overrideWithValue(() async => dir.path),
      ],
      child: MaterialApp(
        theme: storeTheme(Brightness.light),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: const Scaffold(body: ListingPage(app: _app)),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('listing-import')));
    for (var i = 0; i < 200 && find.byType(SnackBar).evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text('La carpeta no tiene un JSON de fichas válido.'),
        findsOneWidget);
    expect(store.data.listingDrafts, isEmpty);
  });
}
