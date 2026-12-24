import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/data/local/shot_library.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/games/games_labels.dart';
import 'package:store_desk/src/features/games/games_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/games_support.dart';
import '../support/test_images.dart';

// «Juegos» (spec juegos). Nada llega a una tienda: las peticiones se apuntan.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _MemoryLibrary extends ShotLibrary {
  final bytesById = <String, Uint8List>{};
  @override
  Future<LibraryImage> add(
      String appId, String fileName, Uint8List bytes, DateTime now) async {
    final img = ShotLibrary.describe(fileName, bytes, now);
    bytesById[img.id] = bytes;
    return img;
  }

  @override
  Future<Uint8List> bytes(String appId, LibraryImage img) async =>
      bytesById[img.id]!;

  @override
  Future<File> file(String appId, LibraryImage img) =>
      Future.error(StateError('sin archivos en la prueba'));
}

class _Harness {
  _Harness({this.app = gamesApp, GameDraft? draft, this.demo = false})
      : store = _MemoryStore(LocalData(
            apps: [app], gameDrafts: draft == null ? {} : {app.id: draft}));
  final LinkedApp app;
  final bool demo;
  final _MemoryStore store;
  final library = _MemoryLibrary();
  FakeGameStores stores = FakeGameStores();
  GameSnapshot apple = appleGames();
  GameSnapshot google = googleGames();
  Object? appleError;
  Object? googleError;
  int appleReads = 0;
  GameReviewTargets reviewTargets =
      (drafts: const <GameReviewDraft>[], platforms: const ['IOS']);
  List<XFile> files = const [];
  (String, Uint8List)? zip;

  GameDraft get draft => store.data.gameDrafts[app.id] ?? GameDraft();

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      retry: noRetry,
      overrides: [
        localStoreProvider.overrideWithValue(store),
        demoModeProvider.overrideWithValue(demo),
        shotLibraryProvider.overrideWithValue(library),
        shotFilePickerProvider.overrideWithValue(() async => files),
        gameFilePickerProvider.overrideWithValue(() async => files),
        gameZipSaverProvider.overrideWithValue((name, bytes) async {
          zip = (name, bytes);
          return '/tmp/$name';
        }),
        gameServiceOpsProvider.overrideWithValue((
          readApple: (_) async {
            appleReads++;
            if (appleError != null) throw appleError!;
            return apple;
          },
          readGoogle: (_) async =>
              googleError == null ? google : throw googleError!,
          usesGameCenter: (_) async => false,
          readReviewTargets: (_) async => reviewTargets,
          ops: GameOps(
            apple: (w) => stores.ops.apple(w),
            google: (w) => stores.ops.google(w),
            upload: (o, b) => stores.ops.upload(o, b),
            readLocales: (k, id) => stores.ops.readLocales(k, id),
            readVersion: (k, id) => stores.ops.readVersion(k, id),
          ),
        )),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: storeTheme(Brightness.light),
        home: Scaffold(
          body: Consumer(builder: (_, ref, __) {
            final app = ref.watch(localDataProvider).value?.apps.first;
            return app == null ? const SizedBox() : GamesPage(app: app);
          }),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }
}

Finder _key(String k) => find.byKey(ValueKey(k));

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Abre un menú y pulsa una de sus opciones.
Future<void> _menu(WidgetTester tester, String menu, String item) async {
  await _tap(tester, _key(menu));
  await _tap(tester, _key(item));
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  final f = find.descendant(of: _key(key), matching: find.byType(TextField));
  await tester.ensureVisible(f);
  await tester.enterText(f, text);
  await tester.pumpAndSettle();
}

const _winKey = GameItemKey(Store.apple, GameItemKind.achievement, 'a1');

void main() {
  testWidgets('empareja, avisa de lo que falta y filtra', (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [
        appleAchievement('a1', 'Win', locales: ['en-US', 'es-ES']),
        appleAchievement('a2', 'Lose', points: 20),
      ])
      ..google = googleGames(achievements: [
        googleAchievement('g1', 'Win', points: 15),
      ]);
    await h.pump(tester);

    final win = _key('game-row-$_winKey');
    expect(win, findsOneWidget);
    expect(find.descendant(of: win, matching: find.text('10 / 15 puntos')),
        findsOneWidget);
    expect(
        find.textContaining('Distinto en cada tienda: puntos'), findsOneWidget);
    expect(find.text('App Store: falta es-ES'), findsOneWidget);
    expect(find.textContaining('2 logros, 30 de 1000 puntos'), findsOneWidget);

    await _menu(tester, 'games-more', 'games-filter-changed');
    expect(find.text('Ninguno con este filtro.'), findsOneWidget);
    await _tap(tester, _key('games-kind-leaderboard'));
    expect(find.text('Aún no hay ninguno.'), findsOneWidget);
  });

  testWidgets('sin ID de Play Games lo pide y lo guarda en la app',
      (tester) async {
    final h = _Harness(
        app: const LinkedApp(id: 'g1', name: 'X', googlePackage: 'com.x'));
    await h.pump(tester);
    expect(_key('games-no-play-id'), findsOneWidget);
    // Sin nada elegido, el dato que falta se pide al lado de la lista.
    expect(tester.widget<ButtonStyleButton>(_key('games-setup-save')).onPressed,
        isNull);
    await tester.enterText(_key('games-setup-id'), '98a7');
    await tester.pumpAndSettle();
    await _tap(tester, _key('games-setup-save'));
    expect(h.store.data.apps.single.playGamesId, '987');
    expect(h.store.data.apps.single.isGame, isTrue);
    expect(_key('games-no-play-id'), findsNothing);
  });

  testWidgets('un error de lectura se ve y se puede reintentar',
      (tester) async {
    final h = _Harness()..appleError = ApiException(403, 'FORBIDDEN');
    await h.pump(tester);
    expect(_key('games-error-apple'), findsOneWidget);
    expect(find.textContaining('FORBIDDEN'), findsOneWidget);
    h.appleError = null;
    await _tap(tester, find.text('Reintentar'));
    expect(_key('games-error-apple'), findsNothing);
  });

  testWidgets('editar, simular y aplicar en App Store', (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Win')]);
    await h.pump(tester);
    await _tap(tester, _key('game-row-$_winKey'));
    await _type(tester, 'game-$_winKey-en-US-name', 'Winner');
    expect(h.draft.items[_winKey]!.texts[('en-US', GameField.name)]!.value,
        'Winner');
    expect(find.byTooltip('Descartar este cambio'), findsWidgets);

    await _tap(tester, _key('games-simulate'));
    expect(_key('games-plan-dialog'), findsOneWidget);
    expect(find.textContaining('PATCH https://'), findsOneWidget);
    expect(h.stores.sent, isEmpty);
    await _tap(tester, find.text('Cerrar'));

    // Cancelar no envía nada.
    await _tap(tester, _key('games-apply'));
    await _tap(tester, find.text('Cancelar'));
    expect(h.stores.sent, isEmpty);

    await _tap(tester, _key('games-apply'));
    expect(find.textContaining('sin enviarlos'), findsOneWidget);
    expect(find.text('en-US · Nombre: Win → Winner'), findsOneWidget);
    await _tap(tester, _key('games-confirm-apply'));
    expect(h.stores.log, hasLength(1));
    expect(h.stores.log.single, startsWith('PATCH '));
    expect(_key('games-result-dialog'), findsOneWidget);
    expect(
        find.textContaining('añadirlo a revisión y enviarlo'), findsOneWidget);
    expect(h.draft.hasChanges, isFalse);
    expect(h.store.data.history.single.kind, 'games');
  });

  testWidgets('si la tienda cambia mientras se confirma, no se envía',
      (tester) async {
    final h = _Harness(
        draft: GameDraft(items: {
      _winKey:
          GameItemDraft().withText('en-US', GameField.name, 'Win', 'Winner')
    }))
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Win')]);
    await h.pump(tester);
    await _tap(tester, _key('games-apply'));
    h.apple = appleGames(achievements: [appleAchievement('a1', 'Other')]);
    await _tap(tester, _key('games-confirm-apply'));
    expect(find.textContaining('No se ha enviado nada'), findsOneWidget);
    expect(h.stores.sent, isEmpty);
    expect(h.draft.hasChanges, isTrue);
  });

  testWidgets('un fallo se cuenta con el mensaje y deja el borrador',
      (tester) async {
    final h = _Harness(
        draft: GameDraft(items: {
      _winKey:
          GameItemDraft().withText('en-US', GameField.name, 'Win', 'Winner')
    }))
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Win')])
      ..stores = FakeGameStores(fail: (_) => ApiException(409, 'NAME_TAKEN'));
    await h.pump(tester);
    await _tap(tester, _key('games-apply'));
    await _tap(tester, _key('games-confirm-apply'));
    expect(find.textContaining('NAME_TAKEN'), findsOneWidget);
    expect(find.textContaining('sigue en el borrador'), findsOneWidget);
    expect(h.draft.hasChanges, isTrue);
  });

  testWidgets('crear en las dos tiendas: un problema por campo, y descartar',
      (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await _tap(tester, _key('games-new'));
    await _tap(tester, _key('games-in-apple-google'));
    expect(h.draft.items.keys.map((k) => k.store), {Store.apple, Store.google});
    expect(_key('game-editor'), findsOneWidget);
    expect(_key('game-store-google'), findsOneWidget);
    expect(find.text('añade al menos un idioma'), findsOneWidget);
    await _tap(tester, _key('game-add-locale'));
    await _tap(tester, _key('add-locale-confirm'));
    expect(find.textContaining('obligatorio'), findsWidgets);
    const a = GameItemKey(Store.apple, GameItemKind.achievement, 'new-1');
    await _type(tester, 'game-$a-referenceName', 'First');
    expect(find.text('First'), findsWidgets);
    // Vaciar un texto no hace desaparecer el idioma.
    await _type(tester, 'game-$a-en-US-name', 'x');
    await _type(tester, 'game-$a-en-US-name', '');
    expect(_key('game-$a-en-US-name'), findsOneWidget);

    await _tap(tester, _key('games-discard'));
    await _tap(tester, _key('games-discard-confirm'));
    expect(h.draft.hasChanges, isFalse);
    expect(_key('games-list'), findsOneWidget);
  });

  testWidgets('los idiomas van de uno en uno', (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [
        appleAchievement('a1', 'Win', locales: ['en-US', 'es-ES'])
      ]);
    await h.pump(tester);
    await _tap(tester, _key('game-row-$_winKey'));
    expect(_key('game-$_winKey-en-US-name'), findsOneWidget);
    expect(_key('game-$_winKey-es-ES-name'), findsNothing);
    await _menu(tester, 'game-locale-menu', 'game-locale-es-ES');
    expect(_key('game-$_winKey-es-ES-name'), findsOneWidget);
    await _type(tester, 'game-$_winKey-es-ES-name', 'Gana');
    await _tap(tester, _key('game-locale-menu'));
    expect(find.text('1 cambio'), findsOneWidget);
    await _tap(tester, _key('game-locale-en-US'));
    expect(_key('game-$_winKey-en-US-name'), findsOneWidget);
    // Un idioma nuevo puede partir de otro.
    await _menu(tester, 'game-locale-menu', 'game-add-locale');
    await _tap(tester, _key('add-locale-copy'));
    await _tap(tester, find.text('es-ES').last);
    await _tap(tester, _key('add-locale-confirm'));
    final added = h.draft.items[_winKey]!.locales.difference({'es-ES'}).single;
    expect(
        h.draft.items[_winKey]!.texts[(added, GameField.name)]!.value, 'Gana');
    await _menu(tester, 'game-locale-menu', 'game-remove-$added');
    expect(h.draft.items[_winKey]!.locales, {'es-ES'});
  });

  testWidgets('en ancho la ficha va al lado; en estrecho, detrás de la lista',
      (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [
        appleAchievement('a1', 'Win'),
        appleAchievement('a2', 'Lose'),
      ]);
    await h.pump(tester);
    // El primero sale ya abierto; elegir otro no quita la lista.
    expect(_key('game-$_winKey-en-US-name'), findsOneWidget);
    const lose = GameItemKey(Store.apple, GameItemKind.achievement, 'a2');
    await _tap(tester, _key('game-row-$lose'));
    expect(_key('game-$lose-en-US-name'), findsOneWidget);
    expect(_key('games-list'), findsOneWidget);
    expect(_key('game-back'), findsNothing);

    tester.view.physicalSize = const Size(390, 1600);
    await tester.pumpAndSettle();
    expect(_key('games-list'), findsNothing);
    await _tap(tester, _key('game-back'));
    expect(_key('games-list'), findsOneWidget);
    expect(_key('game-editor'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('archivar y descartar están en el menú de la ficha',
      (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Win')]);
    await h.pump(tester);
    await _menu(tester, 'game-more', 'game-archived');
    expect(h.draft.items[_winKey]!.data[GameField.archived]!.value, 'true');
    await _menu(tester, 'games-more', 'games-filter-archived');
    await _menu(tester, 'game-more', 'game-discard');
    expect(h.draft.hasChanges, isFalse);
  });

  testWidgets('un ID de Play Games equivocado se corrige ahí mismo',
      (tester) async {
    final h = _Harness()..googleError = ApiException(404, 'NOT_FOUND');
    await h.pump(tester);
    await _tap(tester, find.text('Cambiar ID'));
    h.googleError = null;
    await tester.enterText(_key('games-setup-id'), '456');
    await tester.pumpAndSettle();
    await _tap(tester, _key('games-setup-save'));
    expect(h.store.data.apps.single.playGamesId, '456');
    expect(_key('games-setup'), findsNothing);
    expect(_key('games-error-google'), findsNothing);
  });

  testWidgets('importar logros de un archivo: elegir, ver y añadir',
      (tester) async {
    XFile file(String name, List<int> bytes) =>
        XFile.fromData(Uint8List.fromList(bytes), name: name, path: name);
    final h = _Harness()
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Win')]);
    await h.pump(tester);
    await _menu(tester, 'games-more', 'games-file');
    await _tap(tester, _key('games-file-template'));
    expect(h.zip!.$1, endsWith('.csv'));
    final template = h.zip!.$2;

    // Sin el CSV no se puede; el diálogo lo dice y deja elegir otra vez.
    h.files = [file('first_win.png', testPng(1024, 1024))];
    await _tap(tester, _key('games-file-pick'));
    expect(_key('games-file-error'), findsOneWidget);

    h.files = [
      file(
          'logros.zip',
          storedZip({
            'carpeta/logros.csv': template,
            'carpeta/first_win.png': testPng(1024, 1024),
            '__MACOSX/carpeta/._logros.csv': const [1, 2],
          }))
    ];
    await _tap(tester, _key('games-file-pick'));
    expect(_key('games-file-error'), findsNothing);
    expect(find.text('2 logros · 2 idiomas · 1 icono'), findsOneWidget);
    expect(find.textContaining('night_owl.png'), findsOneWidget);
    expect(h.draft.items, isEmpty);

    await _tap(tester, _key('games-file-import'));
    expect(h.draft.items, hasLength(2));
    expect(h.draft.items.values.first.icons.keys, ['en-US', 'es-ES']);
    expect(h.library.bytesById, hasLength(1));
    expect(find.text('2 logros importados al borrador.'), findsOneWidget);
    expect(h.stores.sent, isEmpty);

    // Otra vez el mismo archivo: ya está todo en el borrador.
    await _menu(tester, 'games-more', 'games-file');
    await _tap(tester, _key('games-file-pick'));
    expect(
        tester.widget<ButtonStyleButton>(_key('games-file-import')).onPressed,
        isNull);
    expect(find.textContaining('falta aplicarlos'), findsNWidgets(2));
  });

  testWidgets('importar completa un logro que ya existe sin textos',
      (tester) async {
    final h = _Harness()
      ..apple =
          appleGames(achievements: [appleAchievement('a1', 'Win', locales: [])])
      ..files = [
        XFile.fromData(
            Uint8List.fromList('id,locale,name,before_earned,earned\n'
                    'com.x.a1,en-US,Win,Do,Did'
                .codeUnits),
            name: 'logros.csv',
            path: 'logros.csv')
      ];
    await h.pump(tester);
    await _menu(tester, 'games-more', 'games-file');
    await _tap(tester, _key('games-file-pick'));
    expect(find.textContaining('ya existe, se actualiza'), findsOneWidget);
    await _tap(tester, _key('games-file-import'));
    expect(h.draft.items.keys.single.id, 'a1');
    expect(find.text('1 logro importado al borrador.'), findsOneWidget);
  });

  testWidgets('añadir a un borrador de revisión: elegir, añadir y resultado',
      (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [
        appleAchievement('a1', 'Win'),
        appleAchievement('a2', 'Lose'),
        appleAchievement('a3', 'Sin icono', imageId: null),
        appleAchievement('a4', 'Publicado', state: 'LIVE'),
      ]);
    await h.pump(tester);
    await _menu(tester, 'games-more', 'games-review');
    expect(find.text('iOS: uno nuevo'), findsOneWidget);
    expect(find.text('Le falta algún icono'), findsOneWidget);
    expect(_key('games-review-apple|achievement|a4'), findsNothing);
    // Ya hay un logro publicado: no hace falta una versión de la app.
    expect(_key('games-review-first'), findsNothing);
    expect(find.text('Añadir 2'), findsOneWidget);

    await _tap(tester, _key('games-review-apple|achievement|a2'));
    await _tap(tester, _key('games-review-requests'));
    expect(find.textContaining('/v1/reviewSubmissionItems'), findsOneWidget);
    expect(h.stores.sent, isEmpty);
    await _tap(tester, _key('games-review-add'));
    expect(h.stores.log,
        ['POST /v1/reviewSubmissions', 'POST /v1/reviewSubmissionItems']);
    expect(find.text('1 elemento añadido al borrador.'), findsOneWidget);
    expect(find.textContaining('Falta enviarlo'), findsOneWidget);
    expect(h.store.data.history.single.changed, 1);
  });

  testWidgets('los primeros logros avisan de que van con una versión de la app',
      (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Win')])
      ..reviewTargets = (
        drafts: const [
          GameReviewDraft(id: 'd1', platform: 'IOS', itemCount: 3)
        ],
        platforms: const ['IOS'],
      );
    await h.pump(tester);
    await _menu(tester, 'games-more', 'games-review');
    expect(find.text('iOS: el que ya hay · 3 elementos'), findsOneWidget);
    expect(_key('games-review-first'), findsOneWidget);
    // Lo que se eligió ya no está igual: no se envía nada.
    h.apple = appleGames();
    await _tap(tester, _key('games-review-add'));
    expect(h.stores.sent, isEmpty);
  });

  testWidgets('Recargar vuelve a leer la tienda', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    final before = h.appleReads;
    await _menu(tester, 'games-more', 'games-reload');
    expect(h.appleReads, before + 1);
  });

  testWidgets('copiar a la otra tienda deja la pareja hecha', (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Win')]);
    await h.pump(tester);
    await _tap(tester, _key('game-row-$_winKey'));
    await _tap(tester, _key('game-copy'));
    const g = GameItemKey(Store.google, GameItemKind.achievement, 'new-1');
    expect(h.draft.items[g], isNotNull);
    expect(h.draft.pairs, {'achievement|a1': 'new-1'});
    expect(_key('game-$g-en-US-name'), findsOneWidget);
  });

  testWidgets('el icono se comprueba antes de guardarlo', (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Win')])
      ..files = [
        XFile.fromData(testPng(10, 10), name: 'small.png', path: 'small.png')
      ];
    await h.pump(tester);
    await _tap(tester, _key('game-row-$_winKey'));
    await _tap(tester, _key('game-icon-pick-en-US'));
    expect(find.textContaining('1024 × 1024 píxeles'), findsOneWidget);
    expect(h.draft.hasChanges, isFalse);
    h.files = [
      XFile.fromData(testPng(1024, 1024), name: 'ok.png', path: 'ok.png')
    ];
    await _tap(tester, _key('game-icon-pick-en-US'));
    expect(h.draft.items[_winKey]!.icons.keys, ['en-US']);
    await _tap(tester, _key('game-icon-clear-en-US'));
    expect(h.draft.hasChanges, isFalse);
  });

  testWidgets('lo publicado bloquea sus campos', (tester) async {
    final h = _Harness()
      ..apple = appleGames(
          achievements: [appleAchievement('a1', 'Win', state: 'LIVE')]);
    await h.pump(tester);
    await _tap(tester, _key('game-row-$_winKey'));
    expect(find.textContaining('10 puntos · Visible'), findsOneWidget);
    await _tap(tester, _key('game-data-toggle'));
    // Se lee: no parece un campo que se pueda rellenar.
    final points = _key('game-$_winKey-points');
    expect(
        find.descendant(of: points, matching: find.text('10')), findsOneWidget);
    expect(find.descendant(of: points, matching: find.byType(TextField)),
        findsNothing);
    expect(find.text('Ya no se puede cambiar'), findsWidgets);
  });

  testWidgets('reordenar y volver al orden de la tienda', (tester) async {
    final h = _Harness()
      ..apple = appleGames(achievements: [
        appleAchievement('a1', 'One'),
        appleAchievement('a2', 'Two'),
      ]);
    await h.pump(tester);
    await _tap(tester, _key('games-more'));
    await _tap(tester, _key('games-order'));
    await _tap(tester, _key('games-up-a2'));
    await _tap(tester, _key('games-list-save'));
    expect(h.draft.order[GameItemKind.achievement]!.value, ['a2', 'a1']);
    await _tap(tester, _key('games-more'));
    await _tap(tester, _key('games-order'));
    await _tap(tester, _key('games-up-a1'));
    await _tap(tester, _key('games-list-save'));
    expect(h.draft.hasChanges, isFalse);
  });

  testWidgets('un grupo nuevo con sus leaderboards', (tester) async {
    final h = _Harness()
      ..apple = appleGames(leaderboards: [
        appleLeaderboard('l1', 'Total'),
        appleLeaderboard('l2', 'Week'),
      ]);
    await h.pump(tester);
    await _tap(tester, _key('games-kind-set'));
    await _tap(tester, _key('games-new'));
    await _tap(tester, _key('game-members'));
    await _tap(
        tester,
        find.descendant(
            of: _key('games-list-l2'), matching: find.byType(Checkbox)));
    await _tap(tester, _key('games-list-save'));
    expect(h.draft.members['new-1']!.value, ['l2']);
  });

  testWidgets('un leaderboard periódico', (tester) async {
    const key = GameItemKey(Store.apple, GameItemKind.leaderboard, 'l1');
    final h = _Harness()
      ..apple = appleGames(leaderboards: [appleLeaderboard('l1', 'Total')]);
    await h.pump(tester);
    await _tap(tester, _key('games-kind-leaderboard'));
    await _tap(tester, _key('game-row-$key'));
    await _tap(tester, _key('game-data-toggle'));
    await _tap(tester, _key('game-recurring'));
    var data = h.draft.items[key]!.data;
    expect(data[GameField.recurrenceRule]!.value, 'FREQ=WEEKLY;INTERVAL=1');
    expect(data[GameField.recurrenceStart]!.value,
        matches(r'^\d{4}-\d\d-\d\dT00:00:00Z$'));
    await tester.enterText(
        find.descendant(
            of: _key('game-duration'), matching: find.byType(TextField)),
        '9');
    await tester.pumpAndSettle();
    data = h.draft.items[key]!.data;
    expect(data[GameField.recurrenceDuration]!.value, 'P9D');
    expect(find.textContaining('dura más que'), findsOneWidget);
    await _tap(tester, _key('game-recurring'));
    expect(h.draft.hasChanges, isFalse);
  });

  testWidgets('el ZIP lleva los logros nuevos y no toca el borrador',
      (tester) async {
    const key = GameItemKey(Store.google, GameItemKind.achievement, 'new-1');
    final h = _Harness(
        draft: GameDraft(items: {key: newAchievement(Store.google, 'Win')}));
    await h.pump(tester);
    await _tap(tester, _key('games-more'));
    await _tap(tester, _key('games-zip'));
    expect(find.text('1 logro listo'), findsOneWidget);
    await _tap(tester, _key('games-zip-save'));
    expect(h.zip!.$1, 'play-games-com.x.zip');
    expect(h.zip!.$2.take(2), 'PK'.codeUnits);
    expect(h.draft.items, contains(key));
    expect(h.stores.sent, isEmpty);
  });

  testWidgets('volver a editar un dato no tapa un cambio de la tienda',
      (tester) async {
    final h = _Harness(
        draft: GameDraft(items: {
      _winKey: GameItemDraft().withData(GameField.referenceName, 'Win', 'A')
    }))
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Other')]);
    await h.pump(tester);
    await _tap(tester, _key('game-row-$_winKey'));
    await _tap(tester, _key('game-data-toggle'));
    await _type(tester, 'game-$_winKey-referenceName', 'B');
    expect(h.draft.items[_winKey]!.data[GameField.referenceName]!.base, 'Win');
    await _tap(tester, _key('games-apply'));
    expect(_key('games-plan-dialog'), findsOneWidget);
    expect(find.textContaining('ha cambiado en la tienda'), findsOneWidget);
    expect(h.stores.sent, isEmpty);
  });

  testWidgets('elegir la pareja a mano y ver lo archivado', (tester) async {
    final old = appleAchievement('a2', 'Old');
    final h = _Harness()
      ..apple = appleGames(achievements: [
        appleAchievement('a1', 'Win'),
        GameItem(
            store: Store.apple,
            kind: GameItemKind.achievement,
            id: 'a2',
            state: GameItemState.live,
            data: {...old.data, GameField.archived: 'true'},
            locales: old.locales),
      ])
      ..google =
          googleGames(achievements: [googleAchievement('g1', 'Victory')]);
    await h.pump(tester);
    expect(find.text('Old'), findsNothing);
    await _menu(tester, 'games-more', 'games-filter-archived');
    expect(find.text('Old'), findsWidgets);
    await _menu(tester, 'games-more', 'games-filter-all');
    await _tap(tester, _key('game-row-$_winKey'));
    await _menu(tester, 'game-more', 'game-pair');
    await _tap(tester, _key('game-pair-g1'));
    expect(h.draft.pairs, {'achievement|a1': 'g1'});
    expect(_key('game-store-google'), findsOneWidget);
    expect(h.draft.hasChanges, isFalse);
  });

  test('la sección sale con la marca, el ID o Game Center en la ficha',
      () async {
    Future<bool> uses(LinkedApp app, {bool? center, bool fails = false}) async {
      final c = ProviderContainer(retry: noRetry, overrides: [
        localStoreProvider
            .overrideWithValue(_MemoryStore(LocalData(apps: [app]))),
        gameServiceOpsProvider.overrideWithValue((
          readApple: (_) async => appleGames(),
          readGoogle: (_) async => googleGames(),
          readReviewTargets: (_) async =>
              (drafts: const <GameReviewDraft>[], platforms: const <String>[]),
          usesGameCenter: (_) async =>
              fails ? throw ApiException(500, 'caída') : center,
          ops: FakeGameStores().ops,
        )),
      ]);
      addTearDown(c.dispose);
      await c.read(localDataProvider.future);
      c.listen(usesGamesProvider(app.id), (_, __) {});
      if (app.appleAppId != null) {
        await c.read(gameCenterLookupProvider(app.appleAppId!).future);
      }
      return c.read(usesGamesProvider(app.id));
    }

    const plain = LinkedApp(id: 'x', name: 'X', appleAppId: '1');
    expect(await uses(plain), isFalse);
    expect(await uses(plain, center: true), isTrue);
    expect(await uses(plain, fails: true), isFalse);
    expect(
        await uses(const LinkedApp(id: 'x', name: 'X', isGame: true)), isTrue);
    expect(await uses(const LinkedApp(id: 'x', name: 'X', playGamesId: '1')),
        isTrue);
  });

  testWidgets('en la demo no se puede aplicar', (tester) async {
    final h = _Harness(
        demo: true,
        draft: GameDraft(items: {
          _winKey:
              GameItemDraft().withText('en-US', GameField.name, 'Win', 'W2')
        }))
      ..apple = appleGames(achievements: [appleAchievement('a1', 'Win')]);
    await h.pump(tester);
    expect(tester.widget<ButtonStyleButton>(_key('games-apply')).onPressed,
        isNull);
    expect(tester.widget<ButtonStyleButton>(_key('games-simulate')).onPressed,
        isNotNull);
  });

  test('todos los valores tienen texto en los dos idiomas', () {
    for (final code in ['es', 'en']) {
      final l = lookupAppLocalizations(Locale(code));
      for (final f in GameField.values) {
        expect(l.gamesField(f.name), isNot('?'), reason: '$code ${f.name}');
      }
      for (final i in GameIssue.values) {
        expect(l.gamesIssue(i.name, '5'), isNot('?'), reason: '$code $i');
      }
      for (final s in GameItemState.values) {
        expect(l.gamesState(s.name), isNot('?'), reason: '$code $s');
      }
      for (final f in GameFilter.values) {
        expect(l.gamesFilter(f.name), isNot('?'), reason: '$code $f');
      }
      for (final i in GameFileIssue.values) {
        expect(l.gamesFileIssue(i.name, 'x'), isNot('x'), reason: '$code $i');
      }
      for (final e in [
        ...GameFileError.values.map((e) => e.name),
        ...['noCsv', 'manyCsv', 'badZip', 'tooBig'],
      ]) {
        expect(l.gamesFileRefused(e, 'x'), isNot('x'), reason: '$code $e');
      }
      for (final z in GameZipIssue.values) {
        expect(l.gamesZipIssue(z.name), isNot('?'), reason: '$code $z');
      }
      for (final o in [
        ...kAppleGameFormatters,
        ...kGoogleGameFormats,
        for (final u in GameRecurrenceUnit.values) u.name,
      ]) {
        expect(l.gamesOption(o), isNot(o), reason: '$code $o');
      }
      for (final k in GameItemKind.values) {
        expect(l.gamesNew(k.name), isNot('?'), reason: '$code $k');
      }
      expect(gameHistoryLine(l, const {'step': 'order'}), isNotEmpty);
    }
  });
}
