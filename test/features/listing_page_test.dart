import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/api_exception.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/domain/listing_queries.dart';
import 'package:store_desk/src/features/listing/listing_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _FailingStore extends _MemoryStore {
  _FailingStore(super.data);
  bool failing = false;
  @override
  Future<void> save(LocalData d) async {
    if (failing) throw FileSystemException('disco lleno');
    await super.save(d);
  }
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
    bundleId: 'com.example.orbit',
    googlePackage: 'com.example.orbit');

AppleListingSnapshot _apple({
  bool editable = true,
  List<String> platforms = const ['IOS'],
  String platform = 'IOS',
  String name = 'Orbit',
  String version = '1.0',
}) {
  AppleInfoRef info(String s) => AppleInfoRef(id: 'i', state: s);
  AppleVersionRef ver(String s) => AppleVersionRef(
      id: 'v', platform: platform, versionString: version, state: s);
  return AppleListingSnapshot(
    editableInfo: editable ? info('PREPARE_FOR_SUBMISSION') : null,
    liveInfo: info('READY_FOR_SALE'),
    editableVersion: editable ? ver('PREPARE_FOR_SUBMISSION') : null,
    liveVersion: ver('READY_FOR_SALE'),
    platforms: platforms,
    platform: platform,
    locales: {
      'es-ES': AppleLocaleTexts(values: {
        ListingField.appleName: name,
        ListingField.appleSubtitle: 'Notas',
        ListingField.appleDescription: 'Descripción vigente',
        ListingField.appleKeywords: 'notas,diario',
        ListingField.applePromotionalText: 'Promo vigente',
        ListingField.appleWhatsNew: 'Novedades vigentes',
      }),
      'en-US': AppleLocaleTexts(values: {
        ListingField.appleName: 'Orbit EN',
        ListingField.appleDescription: 'Live description',
      }),
    },
  );
}

GoogleListingSnapshot _google({Iterable<String> extra = const []}) =>
    GoogleListingSnapshot(
      defaultLanguage: 'es-ES',
      locales: {
        for (final loc in [...extra, 'es-ES'])
          loc: {
            ListingField.googleTitle: 'Orbit Google',
            ListingField.googleShortDescription: 'Corta',
            ListingField.googleFullDescription: 'Completa',
          },
      },
    );

class _Harness {
  _Harness(this.store);
  final _MemoryStore store;
  final keys = <ListingKey>[];
  int googleReads = 0;
  ListingSnapshots Function(ListingKey) snaps = (_) => ListingSnapshots(
      apple: _apple(), google: _google(), googleReadAt: DateTime.utc(2026));
}

Widget _scope(_Harness h, Widget child) => ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(h.store),
        credentialsProvider.overrideWith(_Connected.new),
        appleListingProvider.overrideWith((ref, key) async {
          h.keys.add(key);
          return h.snaps(key);
        }),
        googleListingProvider.overrideWith((ref, appId) async {
          h.googleReads++;
          return h.snaps((appId, null));
        }),
      ],
      child: child,
    );

Future<_Harness> _open(WidgetTester tester,
    {LocalData? data, _Harness? harness}) async {
  tester.view.physicalSize = const Size(1400, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final h =
      harness ?? _Harness(_MemoryStore(data ?? const LocalData(apps: [_app])));
  await tester.pumpWidget(_scope(
      h,
      MaterialApp(
        theme: storeTheme(Brightness.light),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: const Scaffold(body: ListingPage(app: _app)),
      )));
  await tester.pumpAndSettle();
  return h;
}

Finder _cell(Store s, String locale, ListingField f) =>
    find.byKey(ValueKey('cell-${s.name}-$locale-${f.name}'));
Finder _input(Store s, String locale, ListingField f) =>
    find.descendant(of: _cell(s, locale, f), matching: find.byType(TextField));

/// Elige la tienda en el menú y abre esos idiomas (los cerrados).
Future<void> _reveal(WidgetTester tester, Store s, List<String> locales) async {
  await tester.tap(find.byKey(ValueKey('listing-store-${s.name}')));
  await tester.pumpAndSettle();
  for (final loc in locales) {
    final open = find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('cell-${s.name}-$loc-'));
    if (open.evaluate().isNotEmpty) continue;
    final header = find.byKey(ValueKey('locale-header-${s.name}-$loc'));
    await tester.ensureVisible(header);
    await tester.tap(header);
    await tester.pumpAndSettle();
  }
}

DraftKey _key(String locale, ListingField f, {String platform = 'IOS'}) =>
    DraftKey(store: Store.apple, platform: platform, locale: locale, field: f);

LocalData _withDraft(ListingDraft d) =>
    LocalData(apps: const [_app], listingDrafts: {'a1': d});

void main() {
  testWidgets(
      'CA-1: app → Textos muestra una tienda a la vez, con un panel por idioma',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])));
    await tester.pumpWidget(_scope(h, const StoreDeskApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Orbit Notes'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(NavigationRail), matching: find.text('Textos')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('store-apple')), findsOneWidget);
    expect(find.text('es-ES'), findsOneWidget);
    expect(find.text('en-US'), findsOneWidget);
    await _reveal(tester, Store.apple, ['es-ES']);
    expect(find.text('Descripción vigente'), findsOneWidget);
    await _reveal(tester, Store.google, []);
    expect(find.byKey(const ValueKey('store-google')), findsOneWidget);
    expect(find.text('es-ES'), findsOneWidget);
    expect(find.text('Orbit Google'), findsOneWidget);
  });

  testWidgets('contador en runas con su límite, y error al pasarlo',
      (tester) async {
    await _open(tester);
    await _reveal(tester, Store.apple, ['es-ES']);
    final name = _input(Store.apple, 'es-ES', ListingField.appleName);
    expect(
        find.descendant(
            of: _cell(Store.apple, 'es-ES', ListingField.appleName),
            matching: find.text('5/30')),
        findsOneWidget);

    // Un emoji cuenta como un carácter, no como dos.
    await tester.enterText(name, 'Orbit 😀');
    await tester.pumpAndSettle();
    expect(find.text('7/30'), findsOneWidget);

    await tester.enterText(name, 'x' * 31);
    await tester.pumpAndSettle();
    expect(find.text('31/30'), findsOneWidget);
    expect(find.textContaining('Supera el límite'), findsOneWidget);
  });

  testWidgets('CA-4: aviso de keywords, y el cambio sigue siendo borrador',
      (tester) async {
    final h = await _open(tester);
    await _reveal(tester, Store.apple, ['es-ES']);
    final kw = _input(Store.apple, 'es-ES', ListingField.appleKeywords);
    await tester.enterText(kw, 'notas, diario,notas,orbit');
    await tester.pumpAndSettle();
    expect(find.textContaining('Palabra repetida: notas'), findsOneWidget);
    expect(find.textContaining('espacio junto a una coma'), findsOneWidget);
    expect(find.textContaining('«orbit»'), findsOneWidget);
    // Aviso, no error: el cambio queda en el borrador.
    expect(
        h.store.data.listingDrafts['a1']!.edits
            .containsKey(_key('es-ES', ListingField.appleKeywords)),
        isTrue);
  });

  testWidgets(
      'CA-6/CA-18: sin versión ni info editable, solo lectura con motivo',
      (tester) async {
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
      ..snaps = (_) =>
          ListingSnapshots(apple: _apple(editable: false), google: _google());
    await _open(tester, harness: h);
    await _reveal(tester, Store.apple, ['es-ES']);

    expect(find.textContaining('versión editable'), findsOneWidget);
    expect(
        find.textContaining('información de la app editable'), findsOneWidget);
    for (final f in [
      ListingField.appleName,
      ListingField.appleSubtitle,
      ListingField.appleDescription,
      ListingField.appleKeywords,
      ListingField.appleWhatsNew,
    ]) {
      expect(_input(Store.apple, 'es-ES', f), findsNothing, reason: f.name);
      expect(_cell(Store.apple, 'es-ES', f), findsOneWidget);
    }
    // El texto promocional siempre se edita.
    expect(_input(Store.apple, 'es-ES', ListingField.applePromotionalText),
        findsOneWidget);
    expect(find.text('Descripción vigente'), findsOneWidget);
  });

  testWidgets('CA-2: el borrador se marca y sobrevive a reabrir',
      (tester) async {
    final h = await _open(tester);
    await _reveal(tester, Store.apple, ['es-ES']);
    await tester.enterText(
        _input(Store.apple, 'es-ES', ListingField.appleName), 'Orbit Pro');
    await tester.pumpAndSettle();
    final cell = _cell(Store.apple, 'es-ES', ListingField.appleName);
    expect(find.descendant(of: cell, matching: find.text('Borrador')),
        findsOneWidget);
    // Los demás campos no están marcados.
    expect(find.text('Borrador'), findsOneWidget);

    // «Reiniciar»: nueva sesión con el mismo archivo.
    await tester.pumpWidget(const SizedBox());
    await _open(tester, harness: _Harness(h.store));
    await _reveal(tester, Store.apple, ['es-ES']);
    expect(find.text('Orbit Pro'), findsOneWidget);
    expect(find.text('Borrador'), findsOneWidget);
  });

  testWidgets('descartar un campo vuelve al valor de la tienda',
      (tester) async {
    final draft = ListingDraft()
        .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'Orbit Pro');
    final h = await _open(tester, data: _withDraft(draft));
    await _reveal(tester, Store.apple, ['es-ES']);
    expect(find.text('Orbit Pro'), findsOneWidget);
    await tester.tap(find.descendant(
        of: _cell(Store.apple, 'es-ES', ListingField.appleName),
        matching: find.byTooltip('Descartar este cambio')));
    await tester.pumpAndSettle();
    expect(find.text('Orbit Pro'), findsNothing);
    expect(find.text('Borrador'), findsNothing);
    expect(h.store.data.listingDrafts['a1']?.isEmpty ?? true, isTrue);
  });

  testWidgets('descartar un idioma solo quita sus cambios, tras confirmar',
      (tester) async {
    final draft = ListingDraft()
        .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'A')
        .withEdit(_key('es-ES', ListingField.appleSubtitle), 'Notas', 'B')
        .withEdit(_key('en-US', ListingField.appleName), 'Orbit EN', 'C');
    final h = await _open(tester, data: _withDraft(draft));
    await _reveal(tester, Store.apple, ['es-ES', 'en-US']);
    expect(find.text('Borrador'), findsNWidgets(3));

    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('locale-apple-es-ES')),
        matching: find.text('Descartar idioma')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Descartar'));
    await tester.pumpAndSettle();

    expect(find.text('Borrador'), findsOneWidget);
    expect(h.store.data.listingDrafts['a1']!.edits.keys,
        [_key('en-US', ListingField.appleName)]);
  });

  testWidgets('descartar todo el borrador de la app pide confirmar',
      (tester) async {
    final draft = ListingDraft()
        .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'A')
        .withEdit(_key('en-US', ListingField.appleName), 'Orbit EN', 'C');
    final h = await _open(tester, data: _withDraft(draft));
    await _reveal(tester, Store.apple, ['es-ES', 'en-US']);

    await tester.tap(find.text('Descartar borrador'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Borrador'), findsNWidgets(2));

    await tester.tap(find.text('Descartar borrador'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Descartar'));
    await tester.pumpAndSettle();
    expect(find.text('Borrador'), findsNothing);
    expect(h.store.data.listingDrafts.containsKey('a1'), isFalse);
  });

  testWidgets('con varias plataformas se elige y se relee con la elegida',
      (tester) async {
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
      ..snaps = (k) => ListingSnapshots(
          apple: _apple(
              platforms: const ['IOS', 'MAC_OS'], platform: k.$2 ?? 'IOS'),
          google: _google());
    await _open(tester, harness: h);
    expect(h.keys.last.$2, isNull);
    expect(find.text('macOS'), findsOneWidget);

    final googleBefore = h.googleReads;
    await tester.tap(find.text('macOS'));
    await tester.pumpAndSettle();
    expect(h.keys.last, ('a1', 'MAC_OS'));
    // Google Play no se relee: cada lectura abre y cierra una edición.
    expect(h.googleReads, googleBefore);
  });

  testWidgets('con una sola plataforma no hay selector', (tester) async {
    await _open(tester);
    expect(find.byType(SegmentedButton<String>), findsNothing);
  });

  testWidgets('Recargar vuelve a leer las tiendas', (tester) async {
    final h = await _open(tester);
    final before = h.keys.length;
    final googleBefore = h.googleReads;
    await tester.tap(find.text('Recargar'));
    await tester.pumpAndSettle();
    expect(h.keys.length, before + 1);
    expect(h.googleReads, googleBefore + 1);
  });

  testWidgets('el error de una tienda se ve tal cual y la otra sigue',
      (tester) async {
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
      ..snaps = (_) => ListingSnapshots(
          appleError: ApiException(403, 'Forbidden by Apple'),
          google: _google(),
          googleReadAt: DateTime.utc(2026),
          cacheError: StateError('disco lleno'));
    await _open(tester, harness: h);
    expect(find.textContaining('(403) Forbidden by Apple'), findsOneWidget);
    await _reveal(tester, Store.google, []);
    expect(find.text('Orbit Google'), findsOneWidget);
    expect(find.textContaining('disco lleno'), findsOneWidget);
  });

  testWidgets('tienda sin vincular o sin conectar se indica', (tester) async {
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
      ..snaps = (_) => ListingSnapshots(google: _google());
    await _open(tester, harness: h);
    expect(find.text('Cuenta sin conectar'), findsOneWidget);
  });

  testWidgets('T011-02: un campo de Google se edita y queda en el borrador',
      (tester) async {
    final h = await _open(tester);
    await _reveal(tester, Store.google, ['es-ES']);
    await tester.enterText(
        _input(Store.google, 'es-ES', ListingField.googleTitle), 'Orbit G2');
    await tester.pumpAndSettle();
    final key = DraftKey(
        store: Store.google,
        platform: null,
        locale: 'es-ES',
        field: ListingField.googleTitle);
    expect(h.store.data.listingDrafts['a1']!.edits[key],
        const DraftValue(base: 'Orbit Google', value: 'Orbit G2'));
  });

  group('borradores por plataforma', () {
    ListingSnapshots multi(ListingKey k) => ListingSnapshots(
        apple:
            _apple(platforms: const ['IOS', 'MAC_OS'], platform: k.$2 ?? 'IOS'),
        google: _google());
    final discardLocale = find.descendant(
        of: find.byKey(const ValueKey('locale-apple-es-ES')),
        matching: find.text('Descartar idioma'));

    testWidgets('«Descartar idioma» sigue a la plataforma que se ve',
        (tester) async {
      final draft = ListingDraft()
          .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'Solo iOS');
      final h = _Harness(_MemoryStore(_withDraft(draft)))..snaps = multi;
      await _open(tester, harness: h);
      expect(discardLocale, findsOneWidget);

      await tester.tap(find.text('macOS'));
      await tester.pumpAndSettle();
      expect(discardLocale, findsNothing);
      expect(find.text('Borrador'), findsNothing);
    });

    testWidgets('descartar el idioma en macOS conserva el borrador de iOS',
        (tester) async {
      final ios = _key('es-ES', ListingField.appleName);
      final mac = _key('es-ES', ListingField.appleName, platform: 'MAC_OS');
      final draft = ListingDraft()
          .withEdit(ios, 'Orbit', 'Borrador iOS')
          .withEdit(mac, 'Orbit', 'Borrador mac');
      final h = _Harness(_MemoryStore(_withDraft(draft)))..snaps = multi;
      await _open(tester, harness: h);

      await tester.tap(find.text('macOS'));
      await tester.pumpAndSettle();
      expect(find.text('Borrador mac'), findsOneWidget);
      await tester.tap(discardLocale);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Descartar'));
      await tester.pumpAndSettle();

      expect(h.store.data.listingDrafts['a1']!.edits.keys, [ios]);
    });
  });

  testWidgets(
      'T011-04: la base del borrador sobrevive a un cambio en la tienda',
      (tester) async {
    var name = 'Orbit';
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
      ..snaps =
          (_) => ListingSnapshots(apple: _apple(name: name), google: _google());
    await _open(tester, harness: h);
    await _reveal(tester, Store.apple, ['es-ES']);
    final input = _input(Store.apple, 'es-ES', ListingField.appleName);
    await tester.enterText(input, 'Orbit Pro');
    await tester.pumpAndSettle();

    name = 'Orbit X'; // alguien lo cambió en la consola
    await tester.tap(find.text('Recargar'));
    await tester.pumpAndSettle();
    await tester.enterText(input, 'Orbit Pro!');
    await tester.pumpAndSettle();

    final key = _key('es-ES', ListingField.appleName);
    expect(h.store.data.listingDrafts['a1']!.edits[key],
        const DraftValue(base: 'Orbit', value: 'Orbit Pro!'));
  });

  testWidgets(
      'T011-01: tras recargar, volver a la base sigue siendo un borrador',
      (tester) async {
    var name = 'Orbit';
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
      ..snaps =
          (_) => ListingSnapshots(apple: _apple(name: name), google: _google());
    await _open(tester, harness: h);
    await _reveal(tester, Store.apple, ['es-ES']);
    final input = _input(Store.apple, 'es-ES', ListingField.appleName);
    await tester.enterText(input, 'Orbit Pro');
    await tester.pumpAndSettle();
    name = 'Orbit X';
    await tester.tap(find.text('Recargar'));
    await tester.pumpAndSettle();

    await tester.enterText(input, 'Orbit');
    await tester.pumpAndSettle();

    final key = _key('es-ES', ListingField.appleName);
    expect(h.store.data.listingDrafts['a1']!.edits[key],
        const DraftValue(base: 'Orbit', value: 'Orbit'));
    expect(tester.widget<TextField>(input).controller!.text, 'Orbit');
    expect(find.text('Borrador'), findsOneWidget);

    // Escribir lo que ya hay en la tienda sí lo quita.
    await tester.enterText(input, 'Orbit X');
    await tester.pumpAndSettle();
    expect(h.store.data.listingDrafts['a1']?.edits.containsKey(key) ?? false,
        isFalse);
    expect(find.text('Borrador'), findsNothing);
  });

  testWidgets('T011-06: «Borrador» solo si el valor difiere de la tienda',
      (tester) async {
    final draft = ListingDraft()
        .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'Orbit X');
    final h = _Harness(_MemoryStore(_withDraft(draft)))
      ..snaps = (_) =>
          ListingSnapshots(apple: _apple(name: 'Orbit X'), google: _google());
    await _open(tester, harness: h);
    await _reveal(tester, Store.apple, ['es-ES']);
    expect(find.text('Borrador'), findsNothing);
    expect(find.byTooltip('Descartar este cambio'), findsNothing);
  });

  testWidgets('T011-07: encima de la tabla, la versión mostrada y si se edita',
      (tester) async {
    await _open(tester);
    expect(find.text('Versión 1.0 · PREPARE_FOR_SUBMISSION · Editable'),
        findsOneWidget);
  });

  testWidgets('T011-07: sin versión editable se ve la publicada, solo lectura',
      (tester) async {
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
      ..snaps = (_) => ListingSnapshots(
          apple: _apple(editable: false, version: '0.9'), google: _google());
    await _open(tester, harness: h);
    expect(find.text('Versión 0.9 · READY_FOR_SALE · Solo lectura'),
        findsOneWidget);
  });

  testWidgets('T011-05: si el borrador no se guarda, se avisa con el error',
      (tester) async {
    final store = _FailingStore(const LocalData(apps: [_app]));
    final h = _Harness(store);
    await _open(tester, harness: h);
    await _reveal(tester, Store.apple, ['es-ES']);
    store.failing = true;
    final input = _input(Store.apple, 'es-ES', ListingField.appleName);
    await tester.enterText(input, 'Orbit Pro');
    await tester.pumpAndSettle();

    expect(
        find.textContaining('No se pudo guardar el borrador'), findsOneWidget);
    expect(find.textContaining('disco lleno'), findsOneWidget);
    expect(store.data.listingDrafts, isEmpty);
    // El campo vuelve a lo guardado.
    expect(tester.widget<TextField>(input).controller!.text, 'Orbit');
  });

  testWidgets('T011-10: el idioma por defecto de Google va primero',
      (tester) async {
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
      ..snaps = (_) => ListingSnapshots(
          apple: _apple(), google: _google(extra: ['de-DE', 'en-US']));
    await _open(tester, harness: h);
    await _reveal(tester, Store.google, []);
    double top(String loc) =>
        tester.getTopLeft(find.byKey(ValueKey('locale-google-$loc'))).dy;
    expect(top('es-ES'), lessThan(top('de-DE')));
    expect(top('de-DE'), lessThan(top('en-US')));
  });

  testWidgets('T011-10: «Descartar borrador» está desactivado sin borrador',
      (tester) async {
    await _open(tester);
    final b = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Descartar borrador'));
    expect(b.onPressed, isNull);
  });

  testWidgets('T011-10: el segmento marcado es la plataforma que se ve',
      (tester) async {
    final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
      ..snaps = (_) => ListingSnapshots(
          apple: _apple(platforms: const ['MAC_OS', 'IOS'], platform: 'IOS'),
          google: _google());
    await _open(tester, harness: h);
    final sb = tester
        .widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>));
    expect(sb.selected, {'IOS'});
  });

  testWidgets('T011-10: «Descartar idioma» de Google solo quita lo de Google',
      (tester) async {
    final g = DraftKey(
        store: Store.google,
        platform: null,
        locale: 'es-ES',
        field: ListingField.googleTitle);
    final a = _key('es-ES', ListingField.appleName);
    final draft = ListingDraft()
        .withEdit(g, 'Orbit Google', 'G2')
        .withEdit(a, 'Orbit', 'A2');
    final h = await _open(tester, data: _withDraft(draft));
    await _reveal(tester, Store.google, []);
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('locale-google-es-ES')),
        matching: find.text('Descartar idioma')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Descartar'));
    await tester.pumpAndSettle();
    expect(h.store.data.listingDrafts['a1']!.edits.keys, [a]);
  });

  group('menú de tienda y acordeón por idioma', () {
    Finder storeItem(Store s) =>
        find.byKey(ValueKey('listing-store-${s.name}'));
    Finder header(Store s, String loc) =>
        find.byKey(ValueKey('locale-header-${s.name}-$loc'));

    testWidgets('se ve una tienda a la vez y se cambia desde el menú',
        (tester) async {
      await _open(tester);
      expect(storeItem(Store.apple), findsOneWidget);
      expect(storeItem(Store.google), findsOneWidget);
      expect(find.byKey(const ValueKey('store-apple')), findsOneWidget);
      expect(find.byKey(const ValueKey('store-google')), findsNothing);
      await tester.tap(storeItem(Store.google));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('store-apple')), findsNothing);
      expect(find.byKey(const ValueKey('store-google')), findsOneWidget);
    });

    testWidgets('app sin App Store empieza en Google Play', (tester) async {
      const googleOnly = LinkedApp(
          id: 'a1', name: 'Orbit Notes', googlePackage: 'com.example.orbit');
      tester.view.physicalSize = const Size(1400, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = _Harness(_MemoryStore(const LocalData(apps: [googleOnly])));
      await tester.pumpWidget(_scope(
          h,
          MaterialApp(
            theme: storeTheme(Brightness.light),
            localizationsDelegates: deskLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('es'),
            home: const Scaffold(body: ListingPage(app: googleOnly)),
          )));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('store-google')), findsOneWidget);
      expect(find.byKey(const ValueKey('store-apple')), findsNothing);
    });

    testWidgets('cerrado enseña idioma y nombre; al abrirlo, los campos',
        (tester) async {
      await _open(tester);
      expect(
          find.descendant(
              of: header(Store.apple, 'es-ES'), matching: find.text('es-ES')),
          findsOneWidget);
      expect(
          find.descendant(
              of: header(Store.apple, 'es-ES'), matching: find.text('Orbit')),
          findsOneWidget);
      expect(_cell(Store.apple, 'es-ES', ListingField.appleDescription),
          findsNothing);
      await tester.tap(header(Store.apple, 'es-ES'));
      await tester.pumpAndSettle();
      expect(_cell(Store.apple, 'es-ES', ListingField.appleDescription),
          findsOneWidget);
      // Solo se abre ese idioma.
      expect(_cell(Store.apple, 'en-US', ListingField.appleDescription),
          findsNothing);
      await tester.tap(header(Store.apple, 'es-ES'));
      await tester.pumpAndSettle();
      expect(_cell(Store.apple, 'es-ES', ListingField.appleDescription),
          findsNothing);
    });

    testWidgets(
        'la cabecera cerrada enseña el nombre del borrador, la marca '
        'y los avisos', (tester) async {
      final draft = ListingDraft()
          .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'Orbit Pro')
          .withEdit(_key('es-ES', ListingField.appleKeywords), 'notas,diario',
              'diario,diario');
      await _open(tester, data: _withDraft(draft));
      final es = header(Store.apple, 'es-ES');
      expect(find.descendant(of: es, matching: find.text('Orbit Pro')),
          findsOneWidget);
      expect(find.descendant(of: es, matching: find.text('Borrador')),
          findsOneWidget);
      expect(find.descendant(of: es, matching: find.text('1 aviso')),
          findsOneWidget);
      final en = header(Store.apple, 'en-US');
      expect(find.descendant(of: en, matching: find.text('Borrador')),
          findsNothing);
    });

    testWidgets('el menú marca la tienda que tiene borrador', (tester) async {
      final g = DraftKey(
          store: Store.google,
          platform: null,
          locale: 'es-ES',
          field: ListingField.googleTitle);
      await _open(tester,
          data: _withDraft(ListingDraft().withEdit(g, 'Orbit Google', 'G2')));
      expect(
          find.descendant(
              of: storeItem(Store.google), matching: find.text('Con borrador')),
          findsOneWidget);
      expect(
          find.descendant(
              of: storeItem(Store.apple), matching: find.text('Con borrador')),
          findsNothing);
    });

    Finder menuMark(Store s, String text) =>
        find.descendant(of: storeItem(s), matching: find.text(text));
    Finder menuIcon(Store s, String tooltip) =>
        find.descendant(of: storeItem(s), matching: find.byTooltip(tooltip));

    testWidgets('el menú marca la tienda con avisos, y solo esa',
        (tester) async {
      final draft = ListingDraft().withEdit(
          _key('es-ES', ListingField.appleKeywords),
          'notas,diario',
          'diario,diario');
      await _open(tester, data: _withDraft(draft));
      expect(menuIcon(Store.apple, 'Con avisos'), findsOneWidget);
      expect(menuIcon(Store.google, 'Con avisos'), findsNothing);
    });

    testWidgets('el menú marca un idioma nuevo o una versión pendiente',
        (tester) async {
      final draft = ListingDraft()
          .withNewLocale(Store.google, 'fr-FR', null)
          .withPendingVersion(
              const PendingVersion(platform: 'IOS', versionString: '1.1'));
      await _open(tester, data: _withDraft(draft));
      expect(menuMark(Store.google, 'Con borrador'), findsOneWidget);
      expect(menuMark(Store.apple, 'Con borrador'), findsOneWidget);
    });

    testWidgets('el menú no marca lo que ningún panel marca', (tester) async {
      // Igual a lo que la tienda ya tiene, y un borrador de otra plataforma.
      final g = DraftKey(
          store: Store.google,
          platform: null,
          locale: 'es-ES',
          field: ListingField.googleTitle);
      final draft = ListingDraft(edits: {
        g: const DraftValue(base: 'Viejo', value: 'Orbit Google'),
        _key('es-ES', ListingField.appleKeywords, platform: 'MAC_OS'):
            const DraftValue(base: 'notas,diario', value: 'a,a'),
      });
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..snaps = (_) => ListingSnapshots(
            apple: _apple(platforms: const ['IOS', 'MAC_OS']),
            google: _google());
      await _open(tester, harness: h);
      expect(menuMark(Store.google, 'Con borrador'), findsNothing);
      expect(menuMark(Store.apple, 'Con borrador'), findsNothing);
      expect(menuIcon(Store.apple, 'Con avisos'), findsNothing);
    });

    testWidgets('el menú marca la tienda que no se pudo leer', (tester) async {
      final h = _Harness(_MemoryStore(const LocalData(apps: [_app])))
        ..snaps = (_) => ListingSnapshots(
            apple: _apple(), googleError: ApiException(500, 'caída'));
      await _open(tester, harness: h);
      expect(menuIcon(Store.google, 'No se pudo leer'), findsOneWidget);
      expect(menuIcon(Store.apple, 'No se pudo leer'), findsNothing);
    });

    testWidgets('abierto, la cabecera no repite los avisos; sin nombre, «—»',
        (tester) async {
      final draft = ListingDraft()
          .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', '')
          .withEdit(_key('es-ES', ListingField.appleKeywords), 'notas,diario',
              'diario,diario');
      await _open(tester, data: _withDraft(draft));
      final es = header(Store.apple, 'es-ES');
      expect(find.descendant(of: es, matching: find.text('—')), findsOneWidget);
      await tester.tap(es);
      await tester.pumpAndSettle();
      expect(find.descendant(of: es, matching: find.textContaining('aviso')),
          findsNothing);
    });

    testWidgets('lo abierto se recuerda al cambiar de tienda', (tester) async {
      await _open(tester);
      await tester.tap(header(Store.apple, 'es-ES'));
      await tester.pumpAndSettle();
      await tester.tap(storeItem(Store.google));
      await tester.pumpAndSettle();
      await tester.tap(storeItem(Store.apple));
      await tester.pumpAndSettle();
      expect(_cell(Store.apple, 'es-ES', ListingField.appleDescription),
          findsOneWidget);
    });
  });
}
