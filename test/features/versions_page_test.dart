import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/versions/versions_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Pantalla «Versiones» (gestion-de-versiones, fase 1: CA-1, CA-2, CA-6).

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

Future<void> _open(WidgetTester tester, {Object? appleError}) async {
  tester.view.physicalSize = const Size(1400, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider
          .overrideWithValue(_MemoryStore(const LocalData(apps: [_app]))),
      credentialsProvider.overrideWith(_Connected.new),
      appleVersionsProvider.overrideWith((ref, appId) async =>
          appleError == null
              ? ReleaseSnapshots(apple: _appleVersions)
              : ReleaseSnapshots(appleError: appleError)),
      googleTracksProvider.overrideWith((ref, appId) async => ReleaseSnapshots(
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
}

void main() {
  testWidgets('muestra cada versión con su estado en las dos tiendas',
      (tester) async {
    await _open(tester);
    expect(find.text('2.3.0'), findsOneWidget);
    expect(find.text('2.2.0'), findsOneWidget);
    expect(find.text('iOS · En preparación'), findsOneWidget);
    expect(find.text('iOS · Publicando'), findsOneWidget);
    expect(find.text('Build 41 · 10 % · día 4 de 7'), findsOneWidget);
    expect(find.text('Producción · Publicando'), findsOneWidget);
    expect(find.text('Código 41 · 20 % · Notas en 1 idioma'), findsOneWidget);
    expect(find.text('macOS · Publicada'), findsOneWidget);
  });

  testWidgets('el filtro de plataforma deja solo las de esa plataforma',
      (tester) async {
    await _open(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'macOS'));
    await tester.pumpAndSettle();
    expect(find.text('macOS · Publicada'), findsOneWidget);
    expect(find.text('iOS · Publicando'), findsNothing);
    expect(find.text('iOS · En preparación'), findsNothing);
    expect(find.text('Producción · Publicando'), findsOneWidget,
        reason: 'Google no tiene plataformas de App Store');
  });

  testWidgets('un fallo de App Store se ve y Google sigue', (tester) async {
    await _open(tester, appleError: ApiException(403, 'Sin permiso'));
    expect(
        find.textContaining('No se pudieron leer las versiones de App Store'),
        findsOneWidget);
    expect(find.text('Producción · Publicando'), findsOneWidget);
  });

  testWidgets(
      'la tabla de alcance dice que las capturas de Google son de la '
      'app', (tester) async {
    await _open(tester);
    await tester.scrollUntilVisible(
        find.text('Qué cambia con cada versión'), 200);
    expect(find.text('Capturas y vídeos'), findsOneWidget);
    expect(find.text('De toda la app'), findsWidgets);
  });
}
