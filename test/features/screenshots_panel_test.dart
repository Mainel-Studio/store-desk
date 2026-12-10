import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/data/local/shot_library.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/versions/versions_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/test_images.dart';

// «Capturas» (gestion-de-versiones, fase 5, T17). Nada llega a una tienda:
// las peticiones se apuntan en listas.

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

/// Biblioteca en memoria: sin archivos.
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

  @override
  Future<void> remove(String appId, LibraryImage img) async =>
      bytesById.remove(img.id);
}

const _app = LinkedApp(
    id: 'a1',
    name: 'Orbit Notes',
    appleAppId: '111',
    googlePackage: 'com.example.orbit');

const _group = AppleShotGroup(
  id: 'IPHONE_TEST',
  platform: 'IPHONE_APP_STORE',
  maxCount: 10,
  specs: [
    AppleImageSpec(
        specId: 's',
        minWidth: 1080,
        maxWidth: 1080,
        minHeight: 1920,
        maxHeight: 1920),
  ],
);

class _Harness {
  final apple = <String>[];
  final google = <String>[];
  final library = _MemoryLibrary();
  late _MemoryStore store;
  var placed = const [
    AppleShotPlacement(id: 'pl-old', group: 'IPHONE_TEST', imageId: 'as-old'),
  ];
  List<AppleShotGroup> groups = const [_group];
  final png1 = testPng(1080, 1920);
  final png2 = testPng(1080, 1920, pad: 10);

  AppleShotsState appleState() => AppleShotsState(
        versionId: 'v230',
        versionString: '2.3.0',
        platform: 'IOS',
        editable: true,
        localeIds: const {'es-ES': 'vl-es'},
        groups: groups,
        placements: {'vl-es': placed},
      );

  GoogleShotsSnapshot googleState() => GoogleShotsSnapshot({
        ('es-ES', 'phoneScreenshots'): const [
          GoogleShot(id: 'g-old', sha256: 'old')
        ],
        ('es-ES', 'featureGraphic'): const [],
      });

  List<XFile>? files;

  var n = 0;
  late final ScreenshotOps ops = (
    readApple: (_, __) async => appleState(),
    readGoogle: (_, __) async => googleState(),
    apple: (appId) => AppleShotOps(
          libraryId: () async => 'lib-1',
          send: (w) async {
            apple.add('${w.method} ${w.url.split('/v1/').last}');
            if (w.url.endsWith('/v1/appAssetLibraryImages')) {
              final size = ((w.body['data'] as Map)['attributes']
                  as Map)['fileSize'] as int;
              return {
                'data': {
                  'id': 'as-${n++}',
                  'attributes': {
                    'uploadOperations': [
                      {
                        'method': 'PUT',
                        'url': 'https://x.apple.com/u',
                        'offset': 0,
                        'length': size,
                      }
                    ],
                  },
                },
              };
            }
            if (w.url.endsWith('/v1/appAssetLibraryPlacements')) {
              return {
                'data': {'id': 'pl-${n++}'}
              };
            }
            return {};
          },
          upload: (ops, bytes) async => apple.add('UPLOAD ${bytes.length}'),
          readAsset: (id) async =>
              AppleLibraryAsset(id: id, state: 'PREPARE_FOR_SUBMISSION'),
          readPlacements: (_) async => placed,
        ),
    google: (pkg) {
      // Lo subido en la edición: deleteall lo vacía y cada subida añade.
      List<GoogleShot>? inEdit;
      return GoogleShotOps(
        send: (w) async {
          google.add('${w.method} ${w.url.split('/edits').last}');
          if (w.url.endsWith('/edits')) inEdit = null;
          if (w.method == 'DELETE') inEdit = [];
          return w.url.endsWith('/edits') ? {'id': 'e1'} : {};
        },
        list: (edit, loc, type) async => inEdit ?? googleState().of(loc, type),
        upload: (edit, loc, type, bytes, mime) async {
          google.add('UPLOAD $type ${bytes.length}');
          const shot = GoogleShot(id: 'g-new');
          inEdit = [...?inEdit, shot];
          return shot;
        },
        deleteEdit: (id) async => google.add('DELETE-EDIT $id'),
      );
    },
  );

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store = _MemoryStore(LocalData(apps: const [_app]));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_Connected.new),
        appleVersionsProvider
            .overrideWith((ref, _) async => const ReleaseSnapshots(apple: [
                  AppleStoreVersion(
                      id: 'v230',
                      platform: 'IOS',
                      versionString: '2.3.0',
                      state: 'PREPARE_FOR_SUBMISSION'),
                ])),
        googleTracksProvider
            .overrideWith((ref, _) async => const ReleaseSnapshots()),
        googleShotsProvider.overrideWith((ref, _) async => googleState()),
        screenshotOpsProvider.overrideWithValue(ops),
        shotLibraryProvider.overrideWithValue(library),
        shotFilePickerProvider.overrideWithValue(() async =>
            files ??
            [
              XFile.fromData(png1, name: 'uno.png', path: 'uno.png'),
              XFile.fromData(png2, name: 'dos.png', path: 'dos.png'),
              XFile.fromData(Uint8List.fromList([1, 2, 3]),
                  name: 'nota.txt', path: 'nota.txt'),
            ]),
      ],
      child: MaterialApp(
        theme: storeTheme(Brightness.light),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: const Scaffold(body: VersionsPage(app: _app)),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('versions-screenshots')));
    await tester.pumpAndSettle();
  }

  AppScreenshots get shots => store.data.screenshots['a1']!;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'biblioteca, borrador en las dos tiendas, simular y aplicar con '
      'confirmación', (tester) async {
    final h = _Harness();
    await h.open(tester);
    expect(find.byKey(const ValueKey('screenshots-panel')), findsOneWidget);
    expect(
        find.textContaining('Versión 2.3.0: se puede cambiar'), findsOneWidget);

    // Biblioteca: se copian las dos imágenes; el .txt se rechaza y se avisa.
    await _tap(tester, find.byKey(const ValueKey('shots-add-images')));
    expect(h.shots.library.map((i) => i.fileName), ['uno.png', 'dos.png']);
    expect(find.textContaining('nota.txt'), findsOneWidget);
    final [a, b] = h.shots.library.map((i) => i.id).toList();

    // App Store: empezar la ranura y añadir las dos en orden.
    await _tap(tester, find.byKey(const ValueKey('shots-start')));
    expect(find.textContaining('se quitan las 1'), findsOneWidget);
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$b')));
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$a')));
    const aSlot = ShotSlot(Store.apple, 'es-ES', 'IPHONE_TEST');
    expect(h.shots.draft[aSlot], [b, a]);

    // Reordenar: la segunda pasa delante.
    await _tap(tester, find.byTooltip('Antes').at(1));
    expect(h.shots.draft[aSlot], [a, b]);

    // Google Play: aviso de ficha entera y «Usar las de App Store».
    await _tap(
        tester,
        find.descendant(
            of: find.byKey(const ValueKey('shots-store')),
            matching: find.text('Google Play')));
    expect(find.textContaining('son de toda la ficha'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('shots-start')));
    await _tap(tester, find.byKey(const ValueKey('shots-more')));
    await _tap(tester, find.textContaining('Usar las de App Store'));
    const gSlot = ShotSlot(Store.google, 'es-ES', 'phoneScreenshots');
    expect(h.shots.draft[gSlot], [a, b]);

    // Simular: no envía nada.
    await _tap(tester, find.byKey(const ValueKey('shots-simulate')));
    expect(find.byKey(const ValueKey('shots-plan-dialog')), findsOneWidget);
    expect(find.textContaining('Ranuras que cambian: 2'), findsOneWidget);
    expect(find.textContaining('Imágenes que se suben a App Store: 2'),
        findsOneWidget);
    await _tap(tester, find.text('Cerrar'));
    expect(h.apple, isEmpty);
    expect(h.google, isEmpty);

    // Aplicar: cancelar no envía nada.
    await _tap(tester, find.byKey(const ValueKey('shots-apply')));
    expect(find.byKey(const ValueKey('shots-confirm-dialog')), findsOneWidget);
    await _tap(tester, find.text('Cancelar'));
    expect(h.apple, isEmpty);

    // Aplicar de verdad (con las tiendas falsas).
    await _tap(tester, find.byKey(const ValueKey('shots-apply')));
    await _tap(tester, find.byKey(const ValueKey('shots-confirm-apply')));
    expect(find.byKey(const ValueKey('shots-result-dialog')), findsOneWidget);
    expect(h.apple, [
      'POST appAssetLibraryImages',
      'UPLOAD ${h.png1.length}',
      'PATCH appAssetLibraryImages/as-0',
      'POST appAssetLibraryImages',
      'UPLOAD ${h.png2.length}',
      'PATCH appAssetLibraryImages/as-1',
      'DELETE appAssetLibraryPlacements/pl-old',
      'POST appAssetLibraryPlacements',
      'POST appAssetLibraryPlacements',
      'POST appAssetLibraryPlacementOrderingRequests',
    ]);
    expect(h.google.where((c) => c.startsWith('UPLOAD')), [
      'UPLOAD phoneScreenshots ${h.png1.length}',
      'UPLOAD phoneScreenshots ${h.png2.length}',
    ]);
    expect(h.google.last, startsWith('POST /e1:commit'));
    expect(h.google, isNot(contains(startsWith('DELETE-EDIT'))));

    // Borrador vacío, assets recordados e historial por tienda.
    expect(h.shots.draft, isEmpty);
    expect(h.shots.appleAssets, {a: 'as-0', b: 'as-1'});
    final hist = h.store.data.history.where((e) => e.kind == 'screenshots');
    expect(hist.map((e) => (e.store, e.changed, e.failed)),
        unorderedEquals([(Store.apple, 1, 0), (Store.google, 1, 0)]));
  });

  testWidgets('una medida que no vale bloquea la ranura y se ve en el plan',
      (tester) async {
    final h = _Harness();
    await h.open(tester);
    final store = h.store;
    final bad = ShotLibrary.describe(
        'grande.png', testPng(2000, 2000), DateTime.utc(2026, 12, 10));
    h.library.bytesById[bad.id] = testPng(2000, 2000);
    store.data = withScreenshots(
        store.data,
        'a1',
        AppScreenshots(library: [
          bad
        ], draft: {
          const ShotSlot(Store.apple, 'es-ES', 'IPHONE_TEST'): [bad.id],
        }));
    // Releer lo guardado.
    final container = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('screenshots-panel'))));
    container.invalidate(localDataProvider);
    await tester.pumpAndSettle();
    expect(find.textContaining('medida no válida (admite 1080×1920)'),
        findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('shots-apply')));
    // No hay cambios que se puedan aplicar: se ve el plan, sin confirmar.
    expect(find.byKey(const ValueKey('shots-plan-dialog')), findsOneWidget);
    expect(find.text('No se envía:'), findsOneWidget);
    expect(h.apple, isEmpty);
  });

  testWidgets('dispositivos: la obligatoria primero y los antiguos aparte',
      (tester) async {
    AppleShotGroup g(String id, String dc, int w, int h) => AppleShotGroup(
          id: id,
          platform: 'IPHONE_APP_STORE',
          displayClass: dc,
          maxCount: 10,
          specs: [
            AppleImageSpec(
                specId: id,
                minWidth: w,
                maxWidth: w,
                minHeight: h,
                maxHeight: h),
            AppleImageSpec(
                specId: '$id-l',
                minWidth: h,
                maxWidth: h,
                minHeight: w,
                maxHeight: w),
          ],
        );
    final h = _Harness()
      ..placed = const []
      ..groups = [
        g('OLD_PROFILE', 'IPHONE_HOME_BUTTON_LARGE_DISPLAY', 1242, 2208),
        g('DUO_OUTER_PROFILE', 'IPHONE_DUO', 1398, 2034),
        g('DIL_PROFILE', 'IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY', 1320, 2868),
        g('DIM_PROFILE', 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY', 1206, 2622),
      ];
    await h.open(tester);

    // Se abre en la obligatoria, con su nombre y sus medidas (verticales).
    expect(
        find.text('iPhone 6,3" · Dynamic Island mediano · obligatoria · '
            '1206×2622'),
        findsWidgets);
    await _tap(tester, find.byKey(const ValueKey('shots-slot-Store.apple')));
    expect(
        find.text('iPhone Duo · pantalla exterior · 1398×2034'), findsWidgets);
    expect(find.textContaining('iPhone 5,5"'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // «Todos los tamaños» enseña también los antiguos.
    await _tap(tester, find.byKey(const ValueKey('shots-all-devices')));
    await _tap(tester, find.byKey(const ValueKey('shots-slot-Store.apple')));
    expect(find.textContaining('iPhone 5,5"'), findsWidgets);
  });

  testWidgets('cabecera de App Store y gráfico destacado de Google',
      (tester) async {
    final header = testPng(3840, 1646);
    final feature = testPng(1024, 500);
    final h = _Harness()
      ..placed = const []
      ..groups = const [
        _group,
        AppleShotGroup(
          id: 'IPHONE_TEST',
          placementType: kAppleHeader,
          platform: 'IPHONE_APP_STORE',
          maxCount: 1,
          specs: [
            AppleImageSpec(
                specId: 'h',
                minWidth: 3840,
                maxWidth: 3840,
                minHeight: 1646,
                maxHeight: 1646),
          ],
        ),
      ]
      ..files = [
        XFile.fromData(header, name: 'cabecera.png', path: 'cabecera.png'),
        XFile.fromData(feature, name: 'destacado.png', path: 'destacado.png'),
      ];
    await h.open(tester);
    await _tap(tester, find.byKey(const ValueKey('shots-add-images')));
    final [hd, ft] = h.shots.library.map((i) => i.id).toList();

    // App Store: tipo «Cabecera».
    await _tap(
        tester,
        find.descendant(
            of: find.byKey(const ValueKey('shots-kind-apple')),
            matching: find.text('Cabecera')));
    expect(find.textContaining('iOS y iPadOS 27'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('shots-start')));
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$hd')));
    const hSlot = ShotSlot(Store.apple, 'es-ES', 'HEADER:IPHONE_TEST');
    expect(h.shots.draft[hSlot], [hd]);
    expect(find.text('Borrador: 1 de 1'), findsOneWidget);

    // Google: tipo «Gráfico destacado», sin selector de dispositivo.
    await _tap(
        tester,
        find.descendant(
            of: find.byKey(const ValueKey('shots-store')),
            matching: find.text('Google Play')));
    await _tap(
        tester,
        find.descendant(
            of: find.byKey(const ValueKey('shots-kind-google')),
            matching: find.text('Gráfico destacado')));
    expect(find.byKey(const ValueKey('shots-slot-Store.google')), findsNothing);
    expect(find.textContaining('1024×500 px'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('shots-start')));
    // La cabecera no mide 1024×500: se marca.
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$hd')));
    expect(find.textContaining('tiene que medir 1024×500'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('shots-draft-remove-0')));
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$ft')));
    const fSlot = ShotSlot(Store.google, 'es-ES', 'featureGraphic');
    expect(h.shots.draft[fSlot], [ft]);

    await _tap(tester, find.byKey(const ValueKey('shots-apply')));
    await _tap(tester, find.byKey(const ValueKey('shots-confirm-apply')));
    expect(find.byKey(const ValueKey('shots-result-dialog')), findsOneWidget);
    expect(h.apple, [
      'POST appAssetLibraryImages',
      'UPLOAD ${header.length}',
      'PATCH appAssetLibraryImages/as-0',
      'POST appAssetLibraryPlacements',
    ]);
    expect(h.google.where((c) => c.startsWith('UPLOAD')),
        ['UPLOAD featureGraphic ${feature.length}']);
    expect(h.shots.appleAssets, {'creative:$hd': 'as-0'});
    expect(h.shots.draft, isEmpty);
  });
}
