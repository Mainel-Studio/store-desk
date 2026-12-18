import 'package:file_selector/file_selector.dart' show XFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/versions/versions_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// «Preparar versión» (gestion-de-versiones, fase 2: CA-4, CA-5, CA-7, CA-8).
// Nada llega a una tienda: los envíos se apuntan en una lista.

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

const _live = AppleStoreVersion(
    id: 'v220',
    platform: 'IOS',
    versionString: '2.2.0',
    state: 'READY_FOR_DISTRIBUTION');
const _created = AppleStoreVersion(
    id: 'v230',
    platform: 'IOS',
    versionString: '2.3.0',
    state: 'PREPARE_FOR_SUBMISSION');

AppleListingSnapshot _listing(bool created) => AppleListingSnapshot(
      liveVersion: const AppleVersionRef(
          id: 'v220',
          platform: 'IOS',
          versionString: '2.2.0',
          state: 'READY_FOR_DISTRIBUTION'),
      editableVersion: created
          ? const AppleVersionRef(
              id: 'v230',
              platform: 'IOS',
              versionString: '2.3.0',
              state: 'PREPARE_FOR_SUBMISSION')
          : null,
      platforms: const ['IOS'],
      platform: 'IOS',
      locales: {
        'es-ES': AppleLocaleTexts(
            values: const {ListingField.appleWhatsNew: 'Correcciones.'},
            versionLocId: created ? 'vl-230' : 'vl-220'),
      },
    );

GoogleTracksSnapshot _tracks() => GoogleTracksSnapshot(
      PlayClient.trackReleasesFromJson('production', {
        'releases': [
          {
            'name': '41 (2.2.0)',
            'versionCodes': ['41'],
            'status': 'completed',
          },
        ],
      }),
      bundleVersionCodes: const ['41', '43'],
    );

GoogleBundleFile _bundle(String path) => GoogleBundleFile(
    path: path,
    packageName: 'com.example.orbit',
    versionCode: '44',
    versionName: '2.3.0',
    size: 3 * 1024 * 1024,
    sha256: 'ab' * 32);

class _Harness {
  final sent = <String>[];
  final deleted = <String>[];
  var created = false;
  late _MemoryStore store;

  Future<void> open(WidgetTester tester, ReleaseDraft draft,
      {String opener = 'versions-prepare',
      Map<String, CachedGoogleListing> googleListing = const {}}) async {
    tester.view.physicalSize = const Size(1400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store = _MemoryStore(LocalData(
        apps: const [_app],
        releaseDrafts: {'a1': draft},
        googleListingCache: googleListing));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_Connected.new),
        appleVersionsProvider.overrideWith((ref, _) async =>
            ReleaseSnapshots(apple: [if (created) _created, _live])),
        googleTracksProvider.overrideWith((ref, _) async => ReleaseSnapshots(
            google: _tracks(), googleReadAt: DateTime.utc(2026, 12, 10))),
        appleListingProvider.overrideWith(
            (ref, _) async => ListingSnapshots(apple: _listing(created))),
        appleShotsProvider.overrideWith((ref, _) async => null),
        listingSendersProvider.overrideWithValue((
          apple: (w) async {
            sent.add('${w.method} ${w.url}');
            if (w.method == 'POST' && w.url.endsWith('/v1/appStoreVersions')) {
              created = true;
              return {
                'data': {'id': 'v230'}
              };
            }
            return {};
          },
          google: (w) async {
            sent.add('${w.method} ${w.url}');
            return w.url.endsWith('/edits') ? {'id': 'e1'} : {};
          },
          microsoft: (w) async => throw StateError('sin Microsoft'),
        )),
        bundleFilePickerProvider
            .overrideWithValue(() async => XFile('/Users/m/app-release.aab')),
        releaseOpsProvider.overrideWithValue((
          appleVersions: (_) async => [if (created) _created, _live],
          appleBuilds: (appId, version, platform) async => const [
                AppleBuildRef(id: 'build-77', version: '77'),
              ],
          googleTrack: (pkg, editId, track) async => _tracks().inTrack(track),
          googleDeleteEdit: (pkg, editId) async => deleted.add(editId),
          googleUploadBundle: (pkg, editId, file, {onBytes}) async {
            sent.add('UPLOAD ${file.fileName}');
            onBytes?.call(file.size, file.size);
            return file.versionCode;
          },
          inspectBundle: (path) async => _bundle(path),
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
    await tester.tap(find.byKey(ValueKey(opener)));
    await tester.pumpAndSettle();
  }
}

final _seed = ReleaseDraft(
  versionString: '2.3.0',
  applePlatform: 'IOS',
  appleBuildId: 'build-77',
  appleBuildVersion: '77',
  appleReleaseType: 'AFTER_APPROVAL',
  google: true,
);

void main() {
  testWidgets('prepara la versión en las dos tiendas sin enviarla a revisión',
      (tester) async {
    final h = _Harness();
    await h.open(tester, _seed);
    expect(find.byKey(const ValueKey('prepare-release')), findsOneWidget);

    // versionCode subido y aún no publicado; el nombre se propone solo.
    expect(find.byKey(const ValueKey('release-code-41')), findsNothing,
        reason: 'el 41 ya está en producción');
    await tester.tap(find.byKey(const ValueKey('release-code-43')));
    await tester.pumpAndSettle();
    expect(h.store.data.releaseDrafts['a1']!.googleVersionCodes, ['43']);
    expect(h.store.data.releaseDrafts['a1']!.googleName, '43 (2.3.0)');

    // Cada tienda lleva sus novedades dentro de su bloque.
    final appleNotes = find.byKey(const ValueKey('release-notes-apple'));
    final googleNotes = find.byKey(const ValueKey('release-notes-google'));
    expect(
        find.descendant(
            of: appleNotes,
            matching: find.byKey(const ValueKey('release-apple-notes-es-ES'))),
        findsOneWidget);
    expect(
        find.descendant(
            of: googleNotes,
            matching: find.byKey(const ValueKey('release-copy-es-ES'))),
        findsOneWidget);
    double top(Finder f) => tester.getTopLeft(f).dy;
    final appleHead = find.byKey(const ValueKey('release-store-apple'));
    final googleHead = find.byKey(const ValueKey('release-store-google'));
    expect(top(appleHead), lessThan(top(appleNotes)));
    expect(top(appleNotes), lessThan(top(googleHead)));
    expect(top(googleHead), lessThan(top(googleNotes)));

    // Novedades de App Store en el borrador de Textos; Google las copia.
    await tester.enterText(
        find.descendant(
            of: find.byKey(const ValueKey('release-apple-notes-es-ES')),
            matching: find.byType(TextField)),
        'Modo oscuro.');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('release-copy-es-ES')));
    await tester.pumpAndSettle();
    expect(h.store.data.releaseDrafts['a1']!.googleNotes,
        {'es-ES': 'Modo oscuro.'});
    expect(h.store.data.listingDrafts['a1']!.edits.values.single.value,
        'Modo oscuro.');

    await tester.tap(find.byKey(const ValueKey('release-simulate')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('release-plan-dialog')), findsOneWidget);
    expect(
        find.text('App Store · Crear la versión 2.3.0 (iOS)'), findsOneWidget);
    expect(find.text('App Store · Novedades de App Store (es-ES)'),
        findsOneWidget);
    expect(find.text('App Store · Build: 77'), findsOneWidget);
    expect(find.text('Google Play · Producción, en borrador: 43 (2.3.0)'),
        findsOneWidget);
    expect(h.sent, isEmpty, reason: 'Simular no envía nada');
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('release-apply')));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('release-confirm-dialog')), findsOneWidget);
    expect(h.sent, isEmpty, reason: 'nada antes de confirmar');
    await tester.tap(find.byKey(const ValueKey('release-confirm-apply')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('release-result-dialog')), findsOneWidget);

    expect(h.sent, [
      'POST https://api.appstoreconnect.apple.com/v1/appStoreVersions',
      'PATCH https://api.appstoreconnect.apple.com/v1/appStoreVersionLocalizations/vl-230',
      'PATCH https://api.appstoreconnect.apple.com/v1/appStoreVersions/v230',
      'PATCH https://api.appstoreconnect.apple.com/v1/appStoreVersions/v230/relationships/build',
      'POST https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits',
      'PUT https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits/e1/tracks/production',
      'POST https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits/e1:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW',
    ]);
    expect(h.sent.where((s) => s.contains('reviewSubmission')), isEmpty);
    expect(h.deleted, isEmpty);
    expect(h.store.data.releaseDrafts, isEmpty,
        reason: 'todo aplicado: no queda borrador');
    expect(
        h.store.data.history.map((e) => e.kind).toSet(), {'texts', 'versions'});
  });

  testWidgets(
      'sube un .aab y deja el borrador en el carril elegido, sin '
      'lanzarlo', (tester) async {
    final h = _Harness();
    await h.open(tester, ReleaseDraft(versionString: '2.3.0', google: true));

    // Carril: prueba interna.
    await tester.tap(find.byKey(const ValueKey('release-google-track')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('release-track-internal')).last);
    await tester.pumpAndSettle();
    expect(h.store.data.releaseDrafts['a1']!.googleTrack, 'internal');

    // El .aab se lee al elegirlo: su versionCode entra en la versión.
    await tester.tap(find.byKey(const ValueKey('release-bundle-pick')));
    await tester.pumpAndSettle();
    final d = h.store.data.releaseDrafts['a1']!;
    expect(d.googleBundle, _bundle('/Users/m/app-release.aab'));
    expect(d.googleVersionCodes, ['44']);
    expect(d.googleName, '44 (2.3.0)');
    expect(find.byKey(const ValueKey('release-bundle-info')), findsOneWidget);
    expect(h.sent, isEmpty, reason: 'elegir no sube nada');

    await tester.tap(find.byKey(const ValueKey('release-simulate')));
    await tester.pumpAndSettle();
    expect(
        find.text('Google Play · Subir app-release.aab · 44'), findsOneWidget);
    expect(find.text('Google Play · Pruebas internas, en borrador: 44 (2.3.0)'),
        findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('release-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('release-confirm-apply')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('release-result-dialog')), findsOneWidget);
    expect(h.sent, [
      'POST https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits',
      'UPLOAD app-release.aab',
      'PUT https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits/e1/tracks/internal',
      'POST https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits/e1:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW',
    ]);
    expect(h.deleted, isEmpty);
    expect(h.store.data.releaseDrafts, isEmpty);
  });

  testWidgets(
      'las notas de versión de Google salen con los idiomas de su ficha '
      'y viajan con el .aab', (tester) async {
    final h = _Harness();
    await h.open(tester, ReleaseDraft(versionString: '2.3.0', google: true),
        googleListing: {
          'a1': CachedGoogleListing(
              snapshot: GoogleListingSnapshot(locales: const {
                'en-US': {},
                'fr-FR': {},
              }),
              readAt: DateTime.utc(2026, 12, 13)),
        });
    for (final loc in ['en-US', 'fr-FR']) {
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('release-notes-google')),
              matching: find.byWidgetPredicate((w) =>
                  w.key is ValueKey<String> &&
                  (w.key as ValueKey<String>)
                      .value
                      .startsWith('release-google-notes-$loc-'))),
          findsOneWidget,
          reason: loc);
    }
    await tester.tap(find.byKey(const ValueKey('release-bundle-pick')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byWidgetPredicate((w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>)
                    .value
                    .startsWith('release-google-notes-fr-FR-')),
            matching: find.byType(TextField)),
        'Mode sombre.');
    await tester.pumpAndSettle();
    final d = h.store.data.releaseDrafts['a1']!;
    expect(d.googleNotes, {'fr-FR': 'Mode sombre.'});
    expect(googleDraftRelease(d)['releaseNotes'], [
      {'language': 'fr-FR', 'text': 'Mode sombre.'}
    ]);
  });

  testWidgets('quitar el .aab quita también su versionCode', (tester) async {
    final h = _Harness();
    await h.open(tester, ReleaseDraft(versionString: '2.3.0', google: true));
    await tester.tap(find.byKey(const ValueKey('release-bundle-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('release-code-43')));
    await tester.pumpAndSettle();
    expect(h.store.data.releaseDrafts['a1']!.googleVersionCodes, ['44', '43']);
    await tester.tap(find.byKey(const ValueKey('release-bundle-remove')));
    await tester.pumpAndSettle();
    final d = h.store.data.releaseDrafts['a1']!;
    expect(d.googleBundle, isNull);
    expect(d.googleVersionCodes, ['43']);
    expect(find.byKey(const ValueKey('release-bundle-pick')), findsOneWidget);
  });

  testWidgets('con un bloqueo, Aplicar enseña el motivo y no envía nada',
      (tester) async {
    final h = _Harness();
    await h.open(
        tester,
        _seed.copyWith(
            googleVersionCodes: ['43'],
            googleNotes: {'es-ES': 'a' * (kGoogleReleaseNotesLimit + 1)}));
    await tester.tap(find.byKey(const ValueKey('release-apply')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('release-plan-dialog')), findsOneWidget);
    expect(
        find.text(
            'Google Play · Las novedades de Google en es-ES pasan de 500 caracteres.'),
        findsOneWidget);
    expect(find.byKey(const ValueKey('release-confirm-dialog')), findsNothing);
    expect(h.sent, isEmpty);
  });

  testWidgets(
      'la tarjeta de App Store de la versión en preparación abre '
      'Preparar', (tester) async {
    final h = _Harness()..created = true;
    await h.open(tester, _seed, opener: 'versions-edit-apple-IOS');
    expect(find.byKey(const ValueKey('prepare-release')), findsOneWidget);
    expect(h.sent, isEmpty);
  });

  testWidgets('una versión publicada no se prepara desde su tarjeta',
      (tester) async {
    final h = _Harness();
    await h.open(tester, _seed, opener: 'versions-item-2.2.0');
    expect(find.byKey(const ValueKey('versions-edit-apple-IOS')), findsNothing);
    expect(find.byKey(const ValueKey('versions-prepare-google')), findsNothing);
    expect(find.byKey(const ValueKey('prepare-release')), findsNothing);
  });

  testWidgets('descartar borra el borrador de versión y vuelve',
      (tester) async {
    final h = _Harness();
    await h.open(tester, _seed);
    await tester.tap(find.byKey(const ValueKey('release-discard')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('release-discard-confirm')));
    await tester.pumpAndSettle();
    expect(h.store.data.releaseDrafts, isEmpty);
    expect(find.byKey(const ValueKey('prepare-release')), findsNothing);
    expect(h.sent, isEmpty);
  });
}
