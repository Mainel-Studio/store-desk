import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/data/local/shot_library.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/versions/screenshots_page.dart';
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
  _Harness({this.app = _app});
  final LinkedApp app;
  final apple = <String>[];
  final google = <String>[];
  final library = _MemoryLibrary();
  late _MemoryStore store;
  var placed = const [
    AppleShotPlacement(id: 'pl-old', group: 'IPHONE_TEST', imageId: 'as-old'),
  ];
  List<AppleShotGroup> groups = const [_group];
  Map<String, String> localeIds = const {'es-ES': 'vl-es'};
  Map<String, List<AppleShotPlacement>>? placements;
  GoogleShotsSnapshot? googleSnap;

  /// Lo que hay guardado al abrir (biblioteca y borrador).
  AppScreenshots? saved;
  final png1 = testPng(1080, 1920);
  final png2 = testPng(1080, 1920, pad: 10);

  AppleShotsState appleState() => AppleShotsState(
        versionId: 'v230',
        versionString: '2.3.0',
        platform: 'IOS',
        editable: true,
        localeIds: localeIds,
        groups: groups,
        placements: placements ?? {'vl-es': placed},
      );

  GoogleShotsSnapshot googleState() =>
      googleSnap ??
      GoogleShotsSnapshot({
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
          return w.url.endsWith('/edits')
              ? {
                  'id': 'e1',
                  'expiryTimeSeconds':
                      '${DateTime.now().millisecondsSinceEpoch ~/ 1000 + 600}',
                }
              : {};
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

  Future<void> open(WidgetTester tester,
      {Size size = const Size(1400, 3200)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = LocalData(apps: [app]);
    store = _MemoryStore(
        saved == null ? data : withScreenshots(data, app.id, saved!));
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
        // Simular lee solo las ranuras con borrador de los idiomas de la ficha.
        googleListingProvider.overrideWith((ref, _) async => ListingSnapshots(
            google: GoogleListingSnapshot(
                defaultLanguage: 'es-ES', locales: const {'es-ES': {}}))),
        appleListingProvider
            .overrideWith((ref, _) async => const ListingSnapshots()),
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
        home: Scaffold(body: ScreenshotsPage(app: app)),
      ),
    ));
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

/// Un grupo (tienda, idioma, ranura) de la vista de un idioma.
Finder _groupOf(Store store, String locale, String slot) =>
    find.byKey(ValueKey('shots-group-${store.name}-$locale-$slot'));

/// [f] dentro del grupo de esa ranura.
Finder _inGroup(Store store, String locale, String slot, Finder f) =>
    find.descendant(of: _groupOf(store, locale, slot), matching: f);

/// Abre (o cierra) un grupo tocando su título.
Future<void> _toggleGroup(WidgetTester tester, Store store, String locale,
        String slot, String title) =>
    _tap(tester, _inGroup(store, locale, slot, find.text(title)).first);

/// Abre el editor de una casilla de la matriz.
Future<void> _openCell(
        WidgetTester tester, Store store, String locale, String slot) =>
    _tap(
        tester, find.byKey(ValueKey('shots-cell-${store.name}-$locale-$slot')));

void main() {
  testWidgets(
      'una petición con idioma abre la vista de ese idioma, sin «Volver» a '
      'otra pantalla', (tester) async {
    final h = _Harness();
    await h.open(tester);
    // Sección entera: la matriz no tiene a dónde volver.
    expect(find.byKey(const ValueKey('shots-back')), findsNothing);
    expect(find.byKey(const ValueKey('shots-to-matrix')), findsNothing);
    final container = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('screenshots-panel'))));
    container.read(openScreenshotsRequestProvider.notifier).state =
        const ScreenshotsRequest(1, locale: 'es-ES', store: Store.apple);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shots-to-matrix')), findsOneWidget,
        reason: 'se abre la vista de un idioma, no la matriz');
  });

  testWidgets(
      'biblioteca, borrador en las dos tiendas, simular y aplicar con '
      'confirmación', (tester) async {
    final h = _Harness();
    await h.open(tester);
    expect(find.byKey(const ValueKey('screenshots-panel')), findsOneWidget);
    expect(
        find.textContaining('Versión 2.3.0: se puede cambiar'), findsOneWidget);

    // De la matriz al editor de la casilla.
    await _openCell(tester, Store.apple, 'es-ES', 'IPHONE_TEST');

    // Biblioteca: se copian las dos imágenes; el .txt se rechaza y se avisa.
    await _tap(tester, find.byKey(const ValueKey('shots-add-images')));
    expect(h.shots.library.map((i) => i.fileName), ['uno.png', 'dos.png']);
    expect(find.textContaining('nota.txt'), findsOneWidget);
    final [a, b] = h.shots.library.map((i) => i.id).toList();

    // App Store: empezar la ranura y añadir las dos en orden.
    await _tap(
        tester,
        _inGroup(Store.apple, 'es-ES', 'IPHONE_TEST',
            find.byKey(const ValueKey('shots-start'))));
    expect(find.textContaining('se quitan las 1'), findsOneWidget);
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$b')));
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$a')));
    const aSlot = ShotSlot(Store.apple, 'es-ES', 'IPHONE_TEST');
    expect(h.shots.draft[aSlot], [b, a]);

    // Reordenar: la segunda pasa delante.
    await _tap(tester, find.byTooltip('Antes').at(1));
    expect(h.shots.draft[aSlot], [a, b]);

    // Google Play: aviso de ficha entera y «Usar las de App Store», que se
    // trae desde el grupo del teléfono.
    await _tap(tester, find.byKey(const ValueKey('shots-store-google')));
    expect(find.textContaining('son de toda la ficha'), findsOneWidget);
    await _toggleGroup(
        tester, Store.google, 'es-ES', 'phoneScreenshots', 'Teléfono');
    await _tap(
        tester,
        _inGroup(Store.google, 'es-ES', 'phoneScreenshots',
            find.byKey(const ValueKey('shots-bring'))));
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
    expect(find.byKey(const ValueKey('shots-google-review-dialog')),
        findsOneWidget);
    expect(h.google.where((c) => c.contains(':commit')), isEmpty);
    expect(h.google.last, contains(':validate'));
    await _tap(tester, find.byKey(const ValueKey('shots-google-send-review')));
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
    // En la matriz la casilla sale como problema; en el editor, el motivo.
    expect(
        find.descendant(
            of: find
                .byKey(const ValueKey('shots-cell-apple-es-ES-IPHONE_TEST')),
            matching: find.text('Problema')),
        findsOneWidget);
    await _openCell(tester, Store.apple, 'es-ES', 'IPHONE_TEST');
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

    // Matriz: columnas de los principales, la obligatoria primero; los
    // antiguos solo sin «Solo dispositivos principales».
    final dim = tester
        .getTopLeft(find.byKey(const ValueKey('shots-col-apple-DIM_PROFILE')));
    final dil = tester
        .getTopLeft(find.byKey(const ValueKey('shots-col-apple-DIL_PROFILE')));
    expect(dim.dx, lessThan(dil.dx));
    expect(find.byKey(const ValueKey('shots-col-apple-OLD_PROFILE')),
        findsNothing);
    await _tap(tester, find.byKey(const ValueKey('shots-main-only')));
    expect(find.byKey(const ValueKey('shots-col-apple-OLD_PROFILE')),
        findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('shots-main-only')));

    // Un grupo por dispositivo: la obligatoria primero, con su nombre y sus
    // medidas (verticales); los antiguos, juntos y plegados.
    await _tap(tester, find.byKey(const ValueKey('shots-open-es-ES')));
    double top(String slot) =>
        tester.getTopLeft(_groupOf(Store.apple, 'es-ES', slot)).dy;
    expect(top('DIM_PROFILE'), lessThan(top('DIL_PROFILE')));
    expect(top('DIL_PROFILE'), lessThan(top('DUO_OUTER_PROFILE')));
    expect(
        _inGroup(Store.apple, 'es-ES', 'DIM_PROFILE',
            find.text('iPhone 6,3" · Dynamic Island mediano')),
        findsOneWidget);
    expect(
        _inGroup(Store.apple, 'es-ES', 'DIM_PROFILE',
            find.text('obligatoria · 1206×2622')),
        findsOneWidget);
    expect(
        _inGroup(
            Store.apple, 'es-ES', 'DUO_OUTER_PROFILE', find.text('1398×2034')),
        findsOneWidget);
    expect(find.textContaining('iPhone 5,5"'), findsNothing);
    expect(find.byKey(const ValueKey('shots-all-devices')), findsNothing);

    // «Tamaños antiguos» enseña los demás.
    await _tap(
        tester,
        find.descendant(
            of: find.byKey(const ValueKey('shots-old-sizes')),
            matching: find.text('Tamaños antiguos')));
    expect(_groupOf(Store.apple, 'es-ES', 'OLD_PROFILE'), findsOneWidget);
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
    await _openCell(tester, Store.apple, 'es-ES', 'IPHONE_TEST');
    await _tap(tester, find.byKey(const ValueKey('shots-add-images')));
    final [hd, ft] = h.shots.library.map((i) => i.id).toList();

    // App Store: la cabecera es un grupo más, después de las capturas.
    const headerSlot = 'HEADER:IPHONE_TEST';
    expect(
        tester.getTopLeft(_groupOf(Store.apple, 'es-ES', 'IPHONE_TEST')).dy,
        lessThan(
            tester.getTopLeft(_groupOf(Store.apple, 'es-ES', headerSlot)).dy));
    await _toggleGroup(
        tester, Store.apple, 'es-ES', headerSlot, 'Cabecera · iphone test');
    expect(find.textContaining('iOS y iPadOS 27'), findsOneWidget);
    await _tap(
        tester,
        _inGroup(Store.apple, 'es-ES', headerSlot,
            find.byKey(const ValueKey('shots-start'))));
    // Solo se ven las que sirven para la cabecera.
    expect(find.byKey(ValueKey('shots-lib-$ft')), findsNothing);
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$hd')));
    const hSlot = ShotSlot(Store.apple, 'es-ES', headerSlot);
    expect(h.shots.draft[hSlot], [hd]);
    expect(find.text('Borrador: 1 de 1'), findsOneWidget);

    // Google: el gráfico destacado es otro grupo, después de las capturas.
    await _tap(tester, find.byKey(const ValueKey('shots-store-google')));
    await _toggleGroup(
        tester, Store.google, 'es-ES', 'featureGraphic', 'Gráfico destacado');
    expect(find.textContaining('1024×500 px'), findsOneWidget);
    await _tap(
        tester,
        _inGroup(Store.google, 'es-ES', 'featureGraphic',
            find.byKey(const ValueKey('shots-start'))));
    // La cabecera no mide 1024×500: sin el filtro se puede añadir y se marca.
    expect(find.byKey(ValueKey('shots-lib-$hd')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('shots-lib-fits')));
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$hd')));
    expect(find.textContaining('tiene que medir 1024×500'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('shots-draft-remove-0')));
    await _tap(tester, find.byKey(ValueKey('shots-lib-add-$ft')));
    const fSlot = ShotSlot(Store.google, 'es-ES', 'featureGraphic');
    expect(h.shots.draft[fSlot], [ft]);

    await _tap(tester, find.byKey(const ValueKey('shots-apply')));
    await _tap(tester, find.byKey(const ValueKey('shots-confirm-apply')));
    expect(find.byKey(const ValueKey('shots-google-review-dialog')),
        findsOneWidget);
    expect(h.google.where((c) => c.contains(':commit')), isEmpty);
    expect(h.google.last, contains(':validate'));
    await _tap(tester, find.byKey(const ValueKey('shots-google-send-review')));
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

  group('matriz de todos los idiomas', () {
    const dim = 'DIM_PROFILE';
    const dimGroup = AppleShotGroup(
      id: dim,
      platform: 'IPHONE_APP_STORE',
      displayClass: 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY',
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
    final good = ShotLibrary.describe(
        'buena.png', testPng(1080, 1920), DateTime.utc(2026, 12, 10));
    final bad = ShotLibrary.describe(
        'mala.png', testPng(100, 100), DateTime.utc(2026, 12, 10));

    /// es-ES con 2 en App Store, ja vacío y fr-FR vacío; Google solo en
    /// es-ES. Borrador: ja con una buena y el teléfono de es-ES con una mala.
    _Harness harness({LinkedApp app = _app}) => _Harness(app: app)
      ..groups = const [dimGroup]
      ..localeIds = const {'es-ES': 'vl-es', 'ja': 'vl-ja', 'fr-FR': 'vl-fr'}
      ..placements = const {
        'vl-es': [
          AppleShotPlacement(id: 'p1', group: dim, imageId: 'as-1'),
          AppleShotPlacement(id: 'p2', group: dim, imageId: 'as-2'),
        ],
      }
      ..googleSnap = GoogleShotsSnapshot({
        for (final t in kGoogleImageTypes)
          ('es-ES', t): t == 'phoneScreenshots'
              ? const [GoogleShot(id: 'g1', sha256: 'x')]
              : const <GoogleShot>[],
      })
      ..saved = AppScreenshots(library: [
        good,
        bad
      ], draft: {
        ShotSlot(Store.apple, 'ja', dim): [good.id],
        ShotSlot(Store.google, 'es-ES', 'phoneScreenshots'): [bad.id],
      });

    String cellText(
            WidgetTester tester, Store store, String locale, String slot) =>
        tester
            .widgetList<Text>(find.descendant(
                of: find
                    .byKey(ValueKey('shots-cell-${store.name}-$locale-$slot')),
                matching: find.byType(Text)))
            .map((t) => t.data)
            .join();

    testWidgets('un idioma por fila y el estado de cada casilla',
        (tester) async {
      final h = harness();
      await h.open(tester);

      // Una fila por idioma de las dos tiendas, en orden.
      double y(String loc) =>
          tester.getTopLeft(find.byKey(ValueKey('shots-row-$loc'))).dy;
      expect(y('es-ES'), lessThan(y('fr-FR')));
      expect(y('fr-FR'), lessThan(y('ja')));

      // Una tabla, una tienda: se abre en App Store, con su alcance, y el
      // selector dice lo pendiente de cada una.
      expect(find.text('App Store · 1 pendiente'), findsOneWidget);
      expect(find.text('Google Play · 1 pendiente'), findsOneWidget);
      expect(find.text('Versión 2.3.0'), findsOneWidget);
      expect(find.text('Toda la ficha'), findsNothing);
      expect(find.byKey(const ValueKey('shots-col-google-phoneScreenshots')),
          findsNothing);

      expect(cellText(tester, Store.apple, 'es-ES', dim), '2');
      expect(cellText(tester, Store.apple, 'ja', dim), '0 → 1');
      expect(cellText(tester, Store.apple, 'fr-FR', dim), 'Falta');

      // Google Play: sus columnas y solo los idiomas que tiene.
      await _tap(
          tester, find.byKey(const ValueKey('shots-matrix-store-google')));
      expect(find.text('Toda la ficha'), findsOneWidget);
      expect(find.text('Versión 2.3.0'), findsNothing);
      expect(find.byKey(const ValueKey('shots-col-apple-$dim')), findsNothing);
      expect(cellText(tester, Store.google, 'es-ES', 'phoneScreenshots'),
          'Problema');
      expect(
          cellText(tester, Store.google, 'es-ES', 'sevenInchScreenshots'), '0');
      expect(find.byKey(const ValueKey('shots-row-ja')), findsNothing);
      // TV y Wear no son principales.
      expect(find.byKey(const ValueKey('shots-col-google-tvScreenshots')),
          findsNothing);

      // Lo pendiente, abajo.
      String bar(Store store) => tester
          .widget<Text>(find.byKey(ValueKey('pending-bar-store-${store.name}')))
          .textSpan!
          .toPlainText();
      expect(bar(Store.apple), contains('App Store: 1 idioma, 1 ranura'));
      expect(bar(Store.google), contains('Google Play: 1 idioma, 1 ranura'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('filtros con su número y búsqueda de idioma', (tester) async {
      final h = harness();
      await h.open(tester);
      // Los números son de la tienda que se ve.
      expect(find.text('Todos · 3'), findsOneWidget);
      expect(find.text('Con cambios · 1'), findsOneWidget);
      expect(find.text('Incompletos · 1'), findsOneWidget);
      expect(find.text('Con problemas · 0'), findsOneWidget);
      expect(find.textContaining('Se ven 3 de 3 idiomas'), findsOneWidget);

      // El problema está en Google Play.
      await _tap(
          tester, find.byKey(const ValueKey('shots-matrix-store-google')));
      expect(find.text('Todos · 1'), findsOneWidget);
      await _tap(tester, find.text('Con problemas · 1'));
      expect(find.byKey(const ValueKey('shots-row-es-ES')), findsOneWidget);
      expect(find.textContaining('Se ven 1 de 1 idiomas'), findsOneWidget);
      await _tap(
          tester, find.byKey(const ValueKey('shots-matrix-store-apple')));

      await _tap(tester, find.text('Incompletos · 1'));
      expect(find.byKey(const ValueKey('shots-row-fr-FR')), findsOneWidget);
      expect(find.byKey(const ValueKey('shots-row-es-ES')), findsNothing);

      await _tap(tester, find.text('Todos · 3'));
      await tester.enterText(find.byKey(const ValueKey('shots-search')), 'JA');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shots-row-ja')), findsOneWidget);
      expect(find.byKey(const ValueKey('shots-row-es-ES')), findsNothing);

      await tester.enterText(find.byKey(const ValueKey('shots-search')), 'zz');
      await tester.pumpAndSettle();
      expect(find.textContaining('Ningún idioma coincide'), findsOneWidget);
    });

    testWidgets('una casilla abre su editor y «Todos los idiomas» vuelve',
        (tester) async {
      final h = harness();
      await h.open(tester);
      await _openCell(tester, Store.apple, 'ja', dim);
      expect(find.text('Borrador: 1 de 10'), findsOneWidget);
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('shots-locale-title')))
              .data,
          'ja');
      // La barra de pendientes sigue a la vista en el detalle.
      expect(find.byKey(const ValueKey('shots-apply')), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('shots-to-matrix')));
      expect(find.byKey(const ValueKey('shots-row-ja')), findsOneWidget);
      expect(find.byKey(const ValueKey('shots-add-images')), findsNothing);

      // Descartar desde la matriz vacía el borrador.
      await _tap(tester, find.byKey(const ValueKey('shots-discard')));
      expect(h.shots.draft, isEmpty);
      expect(cellText(tester, Store.apple, 'ja', dim), 'Falta');
    });

    testWidgets('el tipo cambia las columnas: gráfico destacado solo Google',
        (tester) async {
      final h = harness();
      await h.open(tester);
      // Los tipos son los de la tienda elegida: en App Store no está.
      expect(find.byKey(const ValueKey('shots-kind-featureGraphic')),
          findsNothing);
      await _tap(
          tester, find.byKey(const ValueKey('shots-matrix-store-google')));
      // Ya se sabe de qué tienda es: el nombre no la repite.
      expect(find.text('Gráfico destacado'), findsOneWidget);
      await _tap(
          tester, find.byKey(const ValueKey('shots-kind-featureGraphic')));
      expect(find.byKey(const ValueKey('shots-col-google-featureGraphic')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('shots-col-apple-$dim')), findsNothing);
      expect(find.text('Versión 2.3.0'), findsNothing);
      expect(cellText(tester, Store.google, 'es-ES', 'featureGraphic'), '0');
    });

    testWidgets('app solo en App Store: solo sus columnas', (tester) async {
      final h = harness(
          app: const LinkedApp(id: 'a1', name: 'Orbit', appleAppId: '111'));
      await h.open(tester);
      expect(find.text('Versión 2.3.0'), findsOneWidget);
      expect(find.text('Toda la ficha'), findsNothing);
      expect(find.byKey(const ValueKey('shots-col-google-phoneScreenshots')),
          findsNothing);
      // El borrador de Google no cuenta como fila de esta app.
      expect(find.text('Todos · 3'), findsOneWidget);
    });

    testWidgets('ancho de iPhone: sin desbordes y la tabla se desplaza',
        (tester) async {
      final h = harness();
      await h.open(tester, size: const Size(390, 2400));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('shots-row-ja')), findsOneWidget);
      final scroll = tester.widget<SingleChildScrollView>(
          find.byKey(const ValueKey('shots-matrix-scroll')));
      expect(scroll.scrollDirection, Axis.horizontal);
      await _openCell(tester, Store.apple, 'es-ES', dim);
      expect(tester.takeException(), isNull);
    });
  });

  group('un idioma', () {
    const dim = 'DIM_PROFILE';
    const dimGroup = AppleShotGroup(
      id: dim,
      platform: 'IPHONE_APP_STORE',
      displayClass: 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY',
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
    final good = ShotLibrary.describe(
        'buena.png', testPng(1080, 1920), DateTime.utc(2026, 12, 10));
    final bad = ShotLibrary.describe(
        'mala.png', testPng(100, 100), DateTime.utc(2026, 12, 10));

    /// Lo mismo que la matriz: es-ES con 2 en App Store, ja y fr-FR vacíos;
    /// Google solo en es-ES. Borrador: ja con una buena y el teléfono de
    /// es-ES con una mala.
    _Harness harness() => _Harness()
      ..groups = const [dimGroup]
      ..localeIds = const {'es-ES': 'vl-es', 'ja': 'vl-ja', 'fr-FR': 'vl-fr'}
      ..placements = const {
        'vl-es': [
          AppleShotPlacement(id: 'p1', group: dim, imageId: 'as-1'),
          AppleShotPlacement(id: 'p2', group: dim, imageId: 'as-2'),
        ],
      }
      ..googleSnap = GoogleShotsSnapshot({
        for (final t in kGoogleImageTypes)
          ('es-ES', t): t == 'phoneScreenshots'
              ? const [GoogleShot(id: 'g1', sha256: 'x')]
              : const <GoogleShot>[],
      })
      ..saved = AppScreenshots(library: [
        good,
        bad
      ], draft: {
        ShotSlot(Store.apple, 'ja', dim): [good.id],
        ShotSlot(Store.google, 'es-ES', 'phoneScreenshots'): [bad.id],
      });

    String title(WidgetTester tester) => tester
        .widget<Text>(find.byKey(const ValueKey('shots-locale-title')))
        .data!;

    String rowText(WidgetTester tester, String loc) => tester
        .widgetList<Text>(find.descendant(
            of: find.byKey(ValueKey('shots-locale-$loc')),
            matching: find.byType(Text)))
        .map((t) => t.data)
        .join(' ');

    testWidgets('cabecera, anterior y siguiente, y la lista de idiomas',
        (tester) async {
      final h = harness();
      await h.open(tester);
      await _openCell(tester, Store.apple, 'ja', dim);
      expect(title(tester), 'ja');

      // Cada idioma con una nota corta de su estado.
      expect(rowText(tester, 'es-ES'), 'Español (España) es-ES 1 problema');
      expect(rowText(tester, 'fr-FR'), 'Francés (Francia) fr-FR falta 1');
      expect(rowText(tester, 'ja'), 'Japonés ja 1 cambio');

      // En el orden de la matriz: ja es el último.
      expect(
          tester
              .widget<OutlinedButton>(find.byKey(const ValueKey('shots-next')))
              .onPressed,
          isNull);
      await _tap(tester, find.byKey(const ValueKey('shots-prev')));
      expect(title(tester), 'fr-FR');
      await _tap(tester, find.byKey(const ValueKey('shots-locale-es-ES')));
      expect(title(tester), 'es-ES');
      expect(
          tester
              .widget<OutlinedButton>(find.byKey(const ValueKey('shots-prev')))
              .onPressed,
          isNull);

      // Buscar en la lista.
      await tester.enterText(
          find.byKey(const ValueKey('shots-locales-search')), 'fr');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shots-locale-fr-FR')), findsOneWidget);
      expect(find.byKey(const ValueKey('shots-locale-ja')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tiendas con su pendiente y grupos abiertos según su estado',
        (tester) async {
      final h = harness();
      await h.open(tester);
      await _openCell(tester, Store.apple, 'es-ES', dim);

      expect(find.text('App Store · al día'), findsOneWidget);
      expect(find.text('Google Play · 1 pendiente'), findsOneWidget);
      expect(find.text('Versión 2.3.0'), findsOneWidget);
      // es-ES igual que en la tienda: el grupo se abrió desde la matriz.
      expect(
          _inGroup(Store.apple, 'es-ES', dim, find.text('2')), findsOneWidget);
      expect(
          _inGroup(
              Store.apple, 'es-ES', dim, find.text('En la tienda ahora (2)')),
          findsOneWidget);

      // Google: el teléfono tiene un problema y se abre; el resto, plegado.
      await _tap(tester, find.byKey(const ValueKey('shots-store-google')));
      expect(find.text('Toda la ficha'), findsOneWidget);
      expect(
          _inGroup(Store.google, 'es-ES', 'phoneScreenshots',
              find.text('Borrador: 1 de 8')),
          findsOneWidget);
      expect(
          _inGroup(Store.google, 'es-ES', 'phoneScreenshots',
              find.text('cada lado entre 320 y 3840 px')),
          findsOneWidget);
      expect(
          _inGroup(Store.google, 'es-ES', 'sevenInchScreenshots',
              find.byKey(const ValueKey('shots-start'))),
          findsNothing);

      // fr-FR: solo App Store (Google no tiene ese idioma) y la obligatoria
      // vacía se abre con «Usar las de ja».
      await _tap(tester, find.byKey(const ValueKey('shots-locale-fr-FR')));
      expect(find.byKey(const ValueKey('shots-store-google')), findsNothing);
      expect(
          _inGroup(Store.apple, 'fr-FR', dim,
              find.text('No hay capturas en la tienda ni en el borrador.')),
          findsOneWidget);
      await _tap(
          tester,
          _inGroup(Store.apple, 'fr-FR', dim,
              find.byKey(const ValueKey('shots-use-ja'))));
      expect(
          h.shots.draft[const ShotSlot(Store.apple, 'fr-FR', dim)], [good.id]);
    });

    testWidgets('biblioteca: solo las que sirven y se añade al grupo activo',
        (tester) async {
      final h = harness();
      await h.open(tester);
      await _openCell(tester, Store.apple, 'ja', dim);

      // Grupo activo: el abierto desde la matriz.
      expect(find.text('Se añaden a: iPhone 6,3" · Dynamic Island mediano'),
          findsOneWidget);
      expect(find.byKey(ValueKey('shots-lib-${good.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('shots-lib-${bad.id}')), findsNothing);
      expect(find.text('Se ven 1 de 2'), findsOneWidget);
      // La buena ya está en el borrador.
      expect(
          find.descendant(
              of: find.byKey(ValueKey('shots-lib-${good.id}')),
              matching: find.text('Ya en el borrador')),
          findsOneWidget);
      expect(
          tester
              .widget<IconButton>(
                  find.byKey(ValueKey('shots-lib-add-${good.id}')))
              .onPressed,
          isNull);
      await _tap(tester, find.byKey(const ValueKey('shots-lib-fits')));
      expect(find.byKey(ValueKey('shots-lib-${bad.id}')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('shots-lib-fits')));

      // Al abrir otro grupo, pasa a ser el activo.
      await _tap(tester, find.byKey(const ValueKey('shots-locale-es-ES')));
      await _tap(tester, find.byKey(const ValueKey('shots-store-google')));
      await _toggleGroup(tester, Store.google, 'es-ES', 'sevenInchScreenshots',
          'Tablet de 7"');
      expect(find.text('Se añaden a: Tablet de 7"'), findsOneWidget);
      await _tap(tester, find.byKey(ValueKey('shots-lib-add-${good.id}')));
      expect(
          h.shots.draft[
              const ShotSlot(Store.google, 'es-ES', 'sevenInchScreenshots')],
          [good.id]);
    });

    testWidgets(
        'acciones del grupo: traer de otro idioma, dejar como está y '
        'quitar de la biblioteca', (tester) async {
      final h = harness();
      await h.open(tester);
      await _openCell(tester, Store.apple, 'es-ES', dim);
      const es = ShotSlot(Store.apple, 'es-ES', dim);
      const ja = ShotSlot(Store.apple, 'ja', dim);

      await _tap(
          tester,
          _inGroup(Store.apple, 'es-ES', dim,
              find.byKey(const ValueKey('shots-bring'))));
      await _tap(tester, find.text('Copiar de ja'));
      expect(h.shots.draft[es], [good.id]);
      expect(_inGroup(Store.apple, 'es-ES', dim, find.text('2 → 1')),
          findsOneWidget);

      await _tap(
          tester,
          _inGroup(Store.apple, 'es-ES', dim,
              find.byKey(const ValueKey('shots-leave'))));
      expect(h.shots.draft.containsKey(es), isFalse);

      // Quitar de la biblioteca pide confirmación si está en el borrador.
      await _tap(tester, find.byKey(ValueKey('shots-lib-remove-${good.id}')));
      await _tap(tester, find.byKey(const ValueKey('shots-remove-confirm')));
      expect(h.shots.library.map((i) => i.id), [bad.id]);
      expect(h.shots.draft[ja], isEmpty);
    });

    testWidgets('ancho de iPhone: una sola columna, sin desbordes',
        (tester) async {
      final h = harness();
      await h.open(tester, size: const Size(390, 3200));
      await _openCell(tester, Store.apple, 'ja', dim);
      expect(tester.takeException(), isNull);
      // Idiomas plegados arriba, el grupo y la biblioteca debajo.
      final groupTop = tester.getTopLeft(_groupOf(Store.apple, 'ja', dim)).dy;
      final libTop =
          tester.getTopLeft(find.byKey(const ValueKey('shots-library'))).dy;
      expect(groupTop, lessThan(libTop));
      expect(find.byKey(const ValueKey('shots-locale-es-ES')), findsNothing);
      await _tap(tester, find.text('Idiomas'));
      expect(find.byKey(const ValueKey('shots-locale-es-ES')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('shots-locale-es-ES')));
      expect(title(tester), 'es-ES');
      expect(tester.takeException(), isNull);
    });
  });

  group('copiar a otros idiomas y selección', () {
    const dim = 'DIM_PROFILE';
    const dil = 'DIL_PROFILE';
    AppleShotGroup g(String id, String dc) => AppleShotGroup(
          id: id,
          platform: 'IPHONE_APP_STORE',
          displayClass: dc,
          maxCount: 10,
          specs: const [
            AppleImageSpec(
                specId: 's',
                minWidth: 1080,
                maxWidth: 1080,
                minHeight: 1920,
                maxHeight: 1920),
          ],
        );
    final good = ShotLibrary.describe(
        'buena.png', testPng(1080, 1920), DateTime.utc(2026, 12, 10));

    /// App Store: es-ES con 2, ja, fr-FR y de-DE vacíos; borrador de ja con
    /// una. Google: es-ES con borrador del teléfono y del gráfico destacado.
    _Harness harness() => _Harness()
      ..groups = [
        g(dim, 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY'),
        g(dil, 'IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY'),
      ]
      ..localeIds = const {
        'es-ES': 'vl-es',
        'ja': 'vl-ja',
        'fr-FR': 'vl-fr',
        'de-DE': 'vl-de',
      }
      ..placements = const {
        'vl-es': [
          AppleShotPlacement(id: 'p1', group: dim, imageId: 'as-1'),
          AppleShotPlacement(id: 'p2', group: dim, imageId: 'as-2'),
        ],
      }
      ..googleSnap = GoogleShotsSnapshot({
        for (final t in kGoogleImageTypes) ('es-ES', t): const <GoogleShot>[],
      })
      ..saved = AppScreenshots(library: [
        good
      ], draft: {
        ShotSlot(Store.apple, 'ja', dim): [good.id],
        ShotSlot(Store.google, 'es-ES', 'phoneScreenshots'): [good.id, good.id],
        ShotSlot(Store.google, 'es-ES', 'featureGraphic'): [good.id],
      });

    Finder inDialog(Finder f) => find.descendant(
        of: find.byKey(const ValueKey('shots-copy-dialog')), matching: f);

    bool checked(WidgetTester tester, String key) =>
        tester
            .widget<Checkbox>(find.descendant(
                of: find.byKey(ValueKey(key)), matching: find.byType(Checkbox)))
            .value ==
        true;

    testWidgets('desde un grupo: rellenar los vacíos y después sustituir',
        (tester) async {
      final h = harness();
      await h.open(tester);
      await _openCell(tester, Store.apple, 'ja', dim);
      await _tap(
          tester,
          _inGroup(Store.apple, 'ja', dim,
              find.byKey(const ValueKey('shots-copy'))));
      expect(inDialog(find.text('Copiar las capturas de ja a otros idiomas')),
          findsOneWidget);

      // Qué se copia: la del grupo; la que no tiene borrador, desactivada.
      expect(checked(tester, 'shots-copy-slot-$dim'), isTrue);
      expect(inDialog(find.textContaining('vacío, no hay nada que copiar')),
          findsOneWidget);
      expect(
          tester
              .widget<Checkbox>(find.descendant(
                  of: find.byKey(const ValueKey('shots-copy-slot-$dil')),
                  matching: find.byType(Checkbox)))
              .onChanged,
          isNull);

      // A qué idiomas: atajos con su número; por defecto, los vacíos.
      expect(inDialog(find.text('Todos · 3')), findsOneWidget);
      expect(inDialog(find.text('Solo los vacíos · 2')), findsOneWidget);
      expect(inDialog(find.text('Los que no tienen borrador · 3')),
          findsOneWidget);
      expect(checked(tester, 'shots-copy-to-fr-FR'), isTrue);
      expect(checked(tester, 'shots-copy-to-de-DE'), isTrue);
      expect(checked(tester, 'shots-copy-to-es-ES'), isFalse);
      expect(inDialog(find.text('es-ES · 2')), findsOneWidget);
      expect(
          inDialog(find.text(
              'Cambiará 2 idiomas · 2 imágenes al borrador · ninguna se sustituye')),
          findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('shots-copy-confirm')));
      expect(find.byKey(const ValueKey('shots-copy-dialog')), findsNothing);
      expect(
          h.shots.draft[const ShotSlot(Store.apple, 'fr-FR', dim)], [good.id]);
      expect(
          h.shots.draft[const ShotSlot(Store.apple, 'de-DE', dim)], [good.id]);
      expect(
          h.shots.draft.containsKey(const ShotSlot(Store.apple, 'es-ES', dim)),
          isFalse);

      // Todos y sustituir: solo cambia es-ES, que tenía 2 en la tienda.
      await _tap(
          tester,
          _inGroup(Store.apple, 'ja', dim,
              find.byKey(const ValueKey('shots-copy'))));
      await _tap(tester, find.byKey(const ValueKey('shots-copy-pick-all')));
      expect(inDialog(find.text('Con esta selección no cambia nada.')),
          findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('shots-copy-replace')));
      expect(
          inDialog(find.text(
              'Cambiará 1 idioma · 1 imagen al borrador · se sustituye 1 ranura')),
          findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('shots-copy-confirm')));
      expect(
          h.shots.draft[const ShotSlot(Store.apple, 'es-ES', dim)], [good.id]);

      // Ninguno: no se puede copiar.
      await _tap(
          tester,
          _inGroup(Store.apple, 'ja', dim,
              find.byKey(const ValueKey('shots-copy'))));
      await _tap(tester, find.byKey(const ValueKey('shots-copy-pick-none')));
      expect(
          tester
              .widget<FilledButton>(
                  find.byKey(const ValueKey('shots-copy-confirm')))
              .onPressed,
          isNull);
      await _tap(tester, find.text('Cancelar'));
      expect(h.apple, isEmpty);
    });

    testWidgets('matriz: seleccionar filas y copiar desde otro idioma',
        (tester) async {
      final h = harness();
      await h.open(tester);
      expect(find.byKey(const ValueKey('shots-selection-bar')), findsNothing);

      // Seleccionar todos los que se ven y quitarlos.
      await _tap(tester, find.byKey(const ValueKey('shots-select-all')));
      expect(find.text('4 seleccionados'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('shots-select-all')));
      expect(find.byKey(const ValueKey('shots-selection-bar')), findsNothing);

      await _tap(tester, find.byKey(const ValueKey('shots-select-fr-FR')));
      await _tap(tester, find.byKey(const ValueKey('shots-select-de-DE')));
      expect(find.text('2 seleccionados'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('shots-sel-copy')));

      // Origen: el primer idioma con borrador en App Store; destino: los
      // seleccionados.
      expect(inDialog(find.text('Copiar las capturas de ja a otros idiomas')),
          findsOneWidget);
      expect(checked(tester, 'shots-copy-to-fr-FR'), isTrue);
      expect(checked(tester, 'shots-copy-to-de-DE'), isTrue);
      expect(checked(tester, 'shots-copy-to-es-ES'), isFalse);
      await _tap(tester, find.byKey(const ValueKey('shots-copy-confirm')));
      expect(
          h.shots.draft[const ShotSlot(Store.apple, 'fr-FR', dim)], [good.id]);
      expect(
          h.shots.draft[const ShotSlot(Store.apple, 'de-DE', dim)], [good.id]);
      // La selección se vacía.
      expect(find.byKey(const ValueKey('shots-selection-bar')), findsNothing);

      // Google Play: desde es-ES, que es el único con borrador.
      await _tap(tester, find.byKey(const ValueKey('shots-select-ja')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-copy')));
      await _tap(
          tester,
          find.descendant(
              of: find.byKey(const ValueKey('shots-copy-store')),
              matching: find.text('Google Play')));
      expect(
          inDialog(find.text('Copiar las capturas de es-ES a otros idiomas')),
          findsOneWidget);
      // ja no está en Google: no hay a qué idiomas copiar.
      expect(find.byKey(const ValueKey('shots-copy-to-ja')), findsNothing);
      await _tap(tester, find.text('Cancelar'));
    });

    testWidgets('matriz: dejar como en la tienda lo de las columnas que se ven',
        (tester) async {
      final h = harness();
      await h.open(tester);
      // En App Store: solo se ven sus columnas, así que solo cuenta la
      // ranura de ja.
      await _tap(tester, find.byKey(const ValueKey('shots-select-ja')));
      await _tap(tester, find.byKey(const ValueKey('shots-select-es-ES')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-leave')));
      expect(find.textContaining('Se quita del borrador 1 ranura'),
          findsOneWidget);
      await _tap(tester, find.text('Cancelar'));
      expect(h.shots.draft, hasLength(3));

      await _tap(tester, find.byKey(const ValueKey('shots-sel-leave')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-leave-confirm')));
      // Lo de Google Play no se ve: no se toca.
      expect(h.shots.draft.keys.toSet(), {
        const ShotSlot(Store.google, 'es-ES', 'phoneScreenshots'),
        const ShotSlot(Store.google, 'es-ES', 'featureGraphic'),
      });
      expect(find.byKey(const ValueKey('shots-selection-bar')), findsNothing);

      // En Google Play, lo mismo con sus capturas. Cambiar de tienda
      // empieza sin filas marcadas.
      await _tap(tester, find.byKey(const ValueKey('shots-select-es-ES')));
      await _tap(
          tester, find.byKey(const ValueKey('shots-matrix-store-google')));
      expect(find.byKey(const ValueKey('shots-selection-bar')), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('shots-select-es-ES')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-leave')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-leave-confirm')));
      // El gráfico destacado no se ve con «Capturas»: no se toca.
      expect(h.shots.draft.keys, [
        const ShotSlot(Store.google, 'es-ES', 'featureGraphic'),
      ]);
      expect(find.byKey(const ValueKey('shots-selection-bar')), findsNothing);
    });

    testWidgets('matriz: vaciar una ranura en los idiomas marcados',
        (tester) async {
      final h = harness();
      await h.open(tester);
      final before = Map.of(h.shots.draft);
      for (final loc in ['es-ES', 'ja', 'fr-FR']) {
        await _tap(tester, find.byKey(ValueKey('shots-select-$loc')));
      }
      await _tap(tester, find.byKey(const ValueKey('shots-sel-empty')));
      expect(
          find.textContaining('3 idiomas (es-ES, fr-FR, ja)'), findsOneWidget);
      await _tap(tester, find.text('Cancelar'));
      expect(h.shots.draft, before);

      // Columna 0: la de App Store. es-ES tiene 2 en la tienda: se vacía.
      // ja no tiene ninguna: solo se quita su borrador. fr-FR: nada.
      await _tap(tester, find.byKey(const ValueKey('shots-sel-empty')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-empty-0')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-empty-confirm')));
      expect(h.shots.draft[const ShotSlot(Store.apple, 'es-ES', dim)], isEmpty);
      expect(h.shots.draft.containsKey(const ShotSlot(Store.apple, 'ja', dim)),
          isFalse);
      expect(
          h.shots.draft.containsKey(const ShotSlot(Store.apple, 'fr-FR', dim)),
          isFalse);
      expect(
          h.shots
              .draft[const ShotSlot(Store.google, 'es-ES', 'phoneScreenshots')],
          before[const ShotSlot(Store.google, 'es-ES', 'phoneScreenshots')]);
      expect(find.byKey(const ValueKey('shots-selection-bar')), findsNothing);

      // Ya vacía en la tienda: no se cambia nada y se avisa.
      final now = Map.of(h.shots.draft);
      await _tap(tester, find.byKey(const ValueKey('shots-select-fr-FR')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-empty')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-empty-0')));
      await _tap(tester, find.byKey(const ValueKey('shots-sel-empty-confirm')));
      expect(h.shots.draft, now);
      expect(find.textContaining('ya está vacía en la tienda'), findsOneWidget);
    });

    testWidgets('ancho de iPhone: barra y diálogo sin desbordes',
        (tester) async {
      final h = harness();
      await h.open(tester, size: const Size(390, 2400));
      await _tap(tester, find.byKey(const ValueKey('shots-select-fr-FR')));
      expect(find.byKey(const ValueKey('shots-selection-bar')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('shots-sel-copy')));
      expect(find.byKey(const ValueKey('shots-copy-dialog')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tap(tester, find.text('Cancelar'));
      expect(tester.takeException(), isNull);
    });
  });
}
