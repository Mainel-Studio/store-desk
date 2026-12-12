import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/listing/listing_page.dart';
import 'package:store_desk/src/features/versions/prepare_release.dart';
import 'package:store_desk/src/features/versions/screenshots_page.dart';
import 'package:store_desk/src/features/versions/versions_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/open_section.dart';

// Pantalla «Versiones» (gestion-de-versiones, fase 1: CA-1, CA-2, CA-6;
// rediseño de pantallas, fase 4: la versión como centro).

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

class _NoKeys extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

const _app = LinkedApp(
    id: 'a1',
    name: 'Orbit Notes',
    appleAppId: '111',
    googlePackage: 'com.example.orbit');

final _appleVersions = [
  const AppleStoreVersion(
    id: 'v230',
    platform: 'IOS',
    versionString: '2.3.0',
    state: 'PREPARE_FOR_SUBMISSION',
    releaseType: 'MANUAL',
  ),
  const AppleStoreVersion(
    id: 'v220',
    platform: 'IOS',
    versionString: '2.2.0',
    state: 'READY_FOR_DISTRIBUTION',
    build: AppleBuildRef(id: 'b', version: '41'),
    phasedRelease:
        ApplePhasedRelease(id: 'p', state: 'ACTIVE', currentDayNumber: 4),
  ),
  const AppleStoreVersion(
    id: 'm220',
    platform: 'MAC_OS',
    versionString: '2.2.0',
    state: 'READY_FOR_DISTRIBUTION',
  ),
];

const _iphone = 'IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE';

/// Capturas de App Store de la 2.3.0: es-ES con una, ja sin ninguna (falta
/// la obligatoria).
final _appleShots = AppleShotsState(
  versionId: 'v230',
  versionString: '2.3.0',
  platform: 'IOS',
  editable: true,
  localeIds: const {'es-ES': 'vl-es', 'ja': 'vl-ja'},
  groups: const [
    AppleShotGroup(
      id: _iphone,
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
    ),
  ],
  placements: const {
    'vl-es': [AppleShotPlacement(id: 'p1', group: _iphone, imageId: 'as-1')],
    'vl-ja': [],
  },
);

final _listing = AppleListingSnapshot(
  editableVersion: const AppleVersionRef(
      id: 'v230',
      platform: 'IOS',
      versionString: '2.3.0',
      state: 'PREPARE_FOR_SUBMISSION'),
  platforms: const ['IOS', 'MAC_OS'],
  platform: 'IOS',
  locales: {
    'es-ES': AppleLocaleTexts(
        values: const {ListingField.appleWhatsNew: 'Modo oscuro.'}),
    'ja': AppleLocaleTexts(values: const {}),
  },
);

/// Borrador de textos: una descripción de Google Play cambiada.
final _textsDraft = ListingDraft().withEdit(
    const DraftKey(
        store: Store.google,
        locale: 'es-ES',
        field: ListingField.googleFullDescription),
    'Antes',
    'Después');

ProviderScope _scope(
  Widget child, {
  Object? appleError,
  List<AppleStoreVersion>? apple,
  LocalStore? store,
}) =>
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store ??
            _MemoryStore(LocalData(
                apps: const [_app], listingDrafts: {'a1': _textsDraft}))),
        credentialsProvider.overrideWith(_Connected.new),
        appleVersionsProvider.overrideWith((ref, appId) async =>
            appleError == null
                ? ReleaseSnapshots(apple: apple ?? _appleVersions)
                : ReleaseSnapshots(appleError: appleError)),
        googleTracksProvider
            .overrideWith((ref, appId) async => ReleaseSnapshots(
                  google: GoogleTracksSnapshot([
                    GoogleTrackRelease(
                        track: 'production',
                        name: '41 (2.2.0)',
                        versionCodes: ['41'],
                        status: 'inProgress',
                        userFraction: 0.2,
                        releaseNotes: {'es-ES': 'Correcciones.'}),
                  ]),
                  googleReadAt: DateTime.utc(2026, 12, 10, 9),
                )),
        appleShotsProvider.overrideWith((ref, key) async => _appleShots),
        appleListingProvider.overrideWith(
            (ref, key) async => ListingSnapshots(apple: _listing)),
        googleShotsProvider
            .overrideWith((ref, _) async => GoogleShotsSnapshot(const {})),
      ],
      child: child,
    );

Future<void> _open(WidgetTester tester,
    {Object? appleError,
    List<AppleStoreVersion>? apple,
    Size size = const Size(1400, 1800)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_scope(
    MaterialApp(
      theme: storeTheme(Brightness.light),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('es'),
      home: const Scaffold(body: VersionsPage(app: _app)),
    ),
    appleError: appleError,
    apple: apple,
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder _in(String key, Finder f) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: f);

void main() {
  testWidgets(
      'lista de versiones con una línea por tienda; se elige la que se '
      'prepara', (tester) async {
    await _open(tester);
    expect(find.text('2.3.0'), findsOneWidget);
    expect(find.text('2.2.0'), findsOneWidget);
    expect(_in('versions-item-2.3.0', find.text('App Store: En preparación')),
        findsOneWidget);
    expect(
        _in('versions-item-2.2.0',
            find.text('App Store: iOS · Publicando, macOS · Publicada')),
        findsOneWidget);
    expect(_in('versions-item-2.2.0', find.text('Google Play: Publicando')),
        findsOneWidget);

    // La 2.3.0 está elegida: su tarjeta de App Store con su estado.
    expect(_in('versions-card-apple-IOS', find.text('App Store · iOS')),
        findsOneWidget);
    expect(_in('versions-card-apple-IOS', find.text('En preparación')),
        findsOneWidget);
    expect(_in('versions-card-apple-IOS', find.text('Publicación manual')),
        findsOneWidget);
    expect(
        _in('versions-card-google', find.text(kNotInStoreEs)), findsOneWidget,
        reason: 'Google Play no tiene la 2.3.0');
    expect(find.text(_subtitleEs), findsOneWidget);
  });

  testWidgets('tocar una versión enseña lo de cada tienda', (tester) async {
    await _open(tester);
    await _tap(tester, find.byKey(const ValueKey('versions-item-2.2.0')));
    expect(_in('versions-card-apple-IOS', find.text('Publicando')),
        findsOneWidget);
    expect(find.text('Build 41 · 10 % · día 4 de 7'), findsOneWidget);
    expect(_in('versions-card-apple-MAC_OS', find.text('Publicada')),
        findsOneWidget);
    expect(
        _in('versions-card-google-production',
            find.text('Google Play · Producción')),
        findsOneWidget);
    expect(find.text('Código 41 · 20 % · Notas en 1 idioma'), findsOneWidget);
    expect(find.byKey(const ValueKey('versions-edit-apple-IOS')), findsNothing,
        reason: 'una versión publicada no se prepara');
  });

  testWidgets('el filtro de plataforma deja solo las de esa plataforma',
      (tester) async {
    await _open(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'macOS'));
    await tester.pumpAndSettle();
    expect(find.text('2.3.0'), findsNothing,
        reason: 'la 2.3.0 solo es de iOS y Google no la tiene');
    expect(_in('versions-card-apple-MAC_OS', find.text('Publicada')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('versions-card-apple-IOS')), findsNothing);
    expect(find.byKey(const ValueKey('versions-card-google-production')),
        findsOneWidget,
        reason: 'Google no tiene plataformas de App Store');
  });

  testWidgets('un fallo de App Store se ve y Google sigue', (tester) async {
    await _open(tester, appleError: ApiException(403, 'Sin permiso'));
    expect(
        find.textContaining('No se pudieron leer las versiones de App Store'),
        findsOneWidget);
    expect(_in('versions-item-2.2.0', find.text('Google Play: Publicando')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('versions-card-google-production')),
        findsOneWidget);
  });

  testWidgets('muchas versiones: las más antiguas detrás de «Ver las N»',
      (tester) async {
    await _open(tester, apple: [
      for (var i = 9; i >= 1; i--)
        AppleStoreVersion(
            id: 'v$i',
            platform: 'IOS',
            versionString: '1.$i.0',
            state: 'READY_FOR_DISTRIBUTION'),
    ]);
    expect(find.byKey(const ValueKey('versions-item-1.9.0')), findsOneWidget);
    expect(find.byKey(const ValueKey('versions-item-1.1.0')), findsNothing);
    // 9 de App Store y la 2.2.0 de Google: se ven 5.
    expect(find.text('Ver las 5 anteriores'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('versions-show-older')));
    expect(find.byKey(const ValueKey('versions-item-1.1.0')), findsOneWidget);
  });

  group('contenido de la versión por idioma', () {
    testWidgets('alcance de cada tienda y resúmenes con lo ya leído',
        (tester) async {
      await _open(tester);
      expect(find.text('Contenido de la 2.3.0 por idioma'), findsOneWidget);
      expect(find.text('sale con esta versión'), findsOneWidget);
      expect(
          find.text('cambia para todos en cuanto se aprueba'), findsOneWidget);

      // Capturas: de la versión en App Store, de toda la ficha en Google.
      expect(_in('versions-content-shots-apple', find.text('Versión 2.3.0')),
          findsOneWidget);
      expect(_in('versions-content-shots-google', find.text('Toda la ficha')),
          findsOneWidget);
      expect(_in('versions-content-shots-apple', find.text('1 de 2 completos')),
          findsOneWidget);
      expect(
          _in('versions-content-shots-google',
              find.text('Sin cambios pendientes')),
          findsOneWidget,
          reason: 'Google no se lee aquí: solo se mira el borrador');

      // Novedades: de la versión en las dos tiendas.
      expect(_in('versions-content-whatsNew-apple', find.text('Versión 2.3.0')),
          findsOneWidget);
      expect(
          _in('versions-content-whatsNew-apple', find.text('1 de 2 con texto')),
          findsOneWidget);

      // Descripción: de la versión en App Store, de toda la ficha en Google.
      expect(_in('versions-content-texts-google', find.text('Toda la ficha')),
          findsOneWidget);
      expect(
          _in('versions-content-texts-google', find.text('1 cambio pendiente')),
          findsOneWidget);
      expect(
          _in('versions-content-texts-apple',
              find.text('Sin cambios pendientes')),
          findsOneWidget);
    });

    testWidgets('en una versión anterior no se inventan cifras',
        (tester) async {
      await _open(tester);
      await _tap(tester, find.byKey(const ValueKey('versions-item-2.2.0')));
      expect(find.text('Contenido de la 2.2.0 por idioma'), findsOneWidget);
      expect(find.text('1 de 2 completos'), findsNothing);
      expect(find.text('Sin cambios pendientes'), findsNothing);
      expect(find.byKey(const ValueKey('versions-attention')), findsNothing);
      // Las notas del lanzamiento de Google sí son de esta versión.
      expect(
          _in('versions-content-whatsNew-google',
              find.text('Notas en 1 idioma')),
          findsOneWidget);
    });

    testWidgets('«Abrir capturas» pide abrir Capturas e imágenes',
        (tester) async {
      await _open(tester);
      final container =
          ProviderScope.containerOf(tester.element(find.byType(VersionsPage)));
      expect(container.read(openScreenshotsRequestProvider).serial, 0);
      await _tap(tester, find.byKey(const ValueKey('versions-screenshots')));
      final request = container.read(openScreenshotsRequestProvider);
      expect(request.serial, 1);
      expect(request.kind, isNull);
      expect(request.locale, isNull);
      // Las capturas ya no se abren dentro de Versiones.
      expect(find.byKey(const ValueKey('screenshots-panel')), findsNothing);
      expect(find.byType(VersionsPage), findsOneWidget);
    });

    testWidgets('«Editar novedades» abre Preparar versión, sin salir a Textos',
        (tester) async {
      await _open(tester);
      final container =
          ProviderScope.containerOf(tester.element(find.byType(VersionsPage)));
      await _tap(tester, find.byKey(const ValueKey('versions-edit-whatsnew')));
      expect(find.byType(PrepareReleasePanel), findsOneWidget);
      expect(container.read(openTextsRequestProvider), 0);
    });

    testWidgets('«Ir a Textos» pide abrir Textos', (tester) async {
      await _open(tester);
      final container =
          ProviderScope.containerOf(tester.element(find.byType(VersionsPage)));
      expect(container.read(openTextsRequestProvider), 0);
      await _tap(tester, find.byKey(const ValueKey('versions-go-texts')));
      expect(container.read(openTextsRequestProvider), 1);
    });
  });

  testWidgets(
      'idiomas que piden atención: «Abrir» va a las capturas de ese '
      'idioma', (tester) async {
    await _open(tester);
    expect(_in('versions-attention', find.text('ja')), findsOneWidget);
    expect(
        _in('versions-attention', find.text('App Store: falta 1 obligatoria')),
        findsOneWidget);
    expect(_in('versions-attention', find.text('es-ES')), findsNothing);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(VersionsPage)));
    await _tap(tester, find.byKey(const ValueKey('versions-attention-ja')));
    final request = container.read(openScreenshotsRequestProvider);
    expect(request.serial, 1);
    expect(request.locale, 'ja',
        reason: 'se pide la vista de ese idioma, no la matriz');
    expect(request.store, Store.apple);
  });

  testWidgets(
      'en la app, «Abrir capturas» lleva a la sección Capturas e imágenes',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('es')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(ProviderScope(overrides: [
      localStoreProvider.overrideWithValue(
          _MemoryStore(const LocalData(apps: [_app], lastAppId: 'a1'))),
      credentialsProvider.overrideWith(_NoKeys.new),
    ], child: const StoreDeskApp()));
    await tester.pumpAndSettle();
    await openSection(tester, 'Versiones');
    await _tap(tester, find.byKey(const ValueKey('versions-screenshots')));
    expect(find.byType(ScreenshotsPage), findsOneWidget);
    expect(find.byType(VersionsPage), findsNothing);
    expect(find.byKey(const ValueKey('screenshots-panel')), findsOneWidget);
    // Es una sección entera: no hay «Volver».
    expect(find.byKey(const ValueKey('shots-back')), findsNothing);
  });

  testWidgets('ancho de iPhone: la lista arriba y todo en una columna',
      (tester) async {
    await _open(tester, size: const Size(390, 2600));
    expect(tester.takeException(), isNull);
    final list =
        tester.getTopLeft(find.byKey(const ValueKey('versions-item-2.3.0')));
    final card = tester
        .getTopLeft(find.byKey(const ValueKey('versions-card-apple-IOS')));
    expect(list.dy, lessThan(card.dy));
    expect(find.byKey(const ValueKey('versions-screenshots')), findsOneWidget);
  });

  testWidgets('en la app, «Ir a Textos» abre Textos', (tester) async {
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('es')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(ProviderScope(overrides: [
      localStoreProvider.overrideWithValue(
          _MemoryStore(const LocalData(apps: [_app], lastAppId: 'a1'))),
      credentialsProvider.overrideWith(_NoKeys.new),
    ], child: const StoreDeskApp()));
    await tester.pumpAndSettle();
    await openSection(tester, 'Versiones');
    expect(find.byType(VersionsPage), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('versions-go-texts')));
    expect(find.byType(ListingPage), findsOneWidget);
    expect(find.byType(VersionsPage), findsNothing);
  });
}

const _subtitleEs =
    'Store Desk prepara la versión. Nunca la envía a revisión ni la publica.';
const kNotInStoreEs = 'No tiene esta versión';
