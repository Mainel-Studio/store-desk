import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/data/local/shot_library.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/pages/pages_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/pages_support.dart';

// «Páginas» (spec paginas-personalizadas). Nada llega a una tienda: las
// peticiones se apuntan.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _MemoryLibrary extends ShotLibrary {
  @override
  Future<Uint8List> bytes(String appId, LibraryImage img) async =>
      Uint8List(1000);
  @override
  Future<File> file(String appId, LibraryImage img) =>
      Future.error(StateError('sin archivos en la prueba'));
}

class _Harness {
  _Harness(
      {PagesDraft? draft,
      this.demo = false,
      this.viewOnly = false,
      this.account = true})
      : local = _MemoryStore(LocalData(
            apps: const [pagesApp],
            pageDrafts: draft == null ? const {} : {pagesApp.id: draft}));
  final bool demo;
  final bool viewOnly;
  final bool account;
  final _MemoryStore local;
  final store = FakePagesStore()
    ..pages = [
      customPage('p1', name: 'Verano'),
      customPage('p2', name: 'Publicada', state: 'APPROVED'),
    ]
    ..appKeywords = ['one', 'two']
    ..content['p1-v1'] = {
      'en-US': PageLocale(id: 'l1', promo: 'Old', keywords: const ['one']),
    }
    ..content['p2-v1'] = {
      'en-US': PageLocale(id: 'l2', promo: 'Live'),
    };

  PagesDraft get draft => local.data.pageDrafts[pagesApp.id] ?? PagesDraft();

  Future<void> pump(WidgetTester tester, {double width = 1200}) async {
    tester.view.physicalSize = Size(width, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      retry: noRetry,
      overrides: [
        localStoreProvider.overrideWithValue(local),
        demoModeProvider.overrideWithValue(demo),
        viewOnlyProvider.overrideWithValue(viewOnly),
        shotLibraryProvider.overrideWithValue(_MemoryLibrary()),
        customPagesStoreProvider.overrideWithValue(account ? store : null),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: storeTheme(Brightness.light),
        home: Scaffold(
          body: Consumer(builder: (_, ref, __) {
            final app = ref.watch(localDataProvider).value?.apps.first;
            return app == null ? const SizedBox() : CustomPagesPage(app: app);
          }),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }
}

Finder _key(String k) => find.byKey(ValueKey(k));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  final f = find.descendant(of: _key(key), matching: find.byType(TextField));
  await tester.ensureVisible(f);
  await tester.enterText(f, text);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lista, estado y copiar el enlace', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') {
        copied = (c.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final h = _Harness();
    await h.pump(tester);
    expect(find.text('2 de 70 páginas'), findsOneWidget);
    expect(
        find.descendant(
            of: _key('page-row-p2'), matching: find.text('Publicada')),
        findsNWidgets(2),
        reason: 'el nombre y el estado');
    await _tap(tester, 'page-copy-link');
    expect(copied, 'https://apps.apple.com/app/id111?ppid=p1');
  });

  testWidgets('editar, simular y aplicar', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await _type(tester, 'page-promo-en-US', 'New');
    await _tap(tester, 'page-keywords-assign');
    await _tap(tester, 'pages-keyword-two');
    await _tap(tester, 'pages-keywords-ok');
    expect(h.draft.of('p1').promo['en-US']!.value, 'New');
    expect(h.draft.of('p1').keywords, {
      'en-US': {'two': true}
    });

    await _tap(tester, 'pages-simulate');
    expect(find.textContaining('PATCH https://'), findsOneWidget);
    expect(h.store.sent, isEmpty);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    await _tap(tester, 'pages-apply');
    expect(find.text('Old → New'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(h.store.sent, isEmpty);

    await _tap(tester, 'pages-apply');
    await _tap(tester, 'pages-confirm-apply');
    expect(h.store.log, [
      'PATCH appCustomProductPageLocalizations/l1',
      'POST appCustomProductPageLocalizations/l1/relationships/searchKeywords',
    ]);
    expect(_key('pages-result-dialog'), findsOneWidget);
    expect(h.draft.isEmpty, isTrue);
    expect(h.local.data.history.single.kind, 'pages');
  });

  testWidgets('si la tienda cambia tras confirmar, no se envía nada',
      (tester) async {
    final h = _Harness(
        draft: PagesDraft()
            .withPage('p1', (e) => e.withPromo('en-US', 'Old', 'New')));
    await h.pump(tester);
    await _tap(tester, 'pages-apply');
    h.store.content['p1-v1'] = {
      'en-US': PageLocale(id: 'l1', promo: 'Otro'),
    };
    await _tap(tester, 'pages-confirm-apply');
    expect(h.store.sent, isEmpty);
    expect(h.draft.isEmpty, isFalse);
  });

  testWidgets('una aprobada no se edita: prepara una versión nueva',
      (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await _tap(tester, 'page-row-p2');
    expect(_key('page-locked'), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.descendant(
                of: _key('page-promo-en-US'), matching: find.byType(TextField)))
            .readOnly,
        isTrue);
    h.store
      ..versions['p2'] = const [
        CustomPageVersion(
            id: 'v2', number: '2', state: 'PREPARE_FOR_SUBMISSION'),
      ]
      ..content['v2'] = {'en-US': PageLocale(id: 'n2', promo: 'Live')};
    await _tap(tester, 'page-new-version');
    expect(h.store.sent, isEmpty);
    await _tap(tester, 'pages-action-confirm');
    expect(h.store.log, ['POST appCustomProductPageVersions']);
  });

  testWidgets('las palabras de una publicada avisan antes de enviar',
      (tester) async {
    final h = _Harness(
        draft: PagesDraft().withPage('p2',
            (e) => e.withKeyword('en-US', 'two', on: true, stored: false)));
    await h.pump(tester);
    await _tap(tester, 'pages-apply');
    expect(
        find.descendant(
            of: _key('pages-confirm-dialog'),
            matching: find.textContaining('sin pasar por revisión')),
        findsOneWidget);
  });

  testWidgets('ocultar una publicada avisa y envía solo eso', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await _tap(tester, 'page-row-p2');
    await _tap(tester, 'page-more');
    await _tap(tester, 'page-visibility');
    expect(_key('pages-action-warning'), findsOneWidget);
    expect(h.store.sent, isEmpty);
    await _tap(tester, 'pages-action-confirm');
    expect(h.store.log, ['PATCH appCustomProductPages/p2']);
    expect(jsonEncode(h.store.sent.single.body), contains('"visible":false'));
  });

  testWidgets('crear una página parte de la versión publicada', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await _tap(tester, 'pages-new');
    expect(
        tester
            .widget<ButtonStyleButton>(_key('pages-create-confirm'))
            .onPressed,
        isNull);
    await tester.enterText(_key('pages-create-name'), 'Otoño');
    await tester.pumpAndSettle();
    h.store.versions['new1'] = const [
      CustomPageVersion(id: 'v9', number: '1', state: 'PREPARE_FOR_SUBMISSION')
    ];
    await _tap(tester, 'pages-create-confirm');
    expect(h.store.log, ['POST appCustomProductPages']);
    expect(jsonEncode(h.store.sent.single.body),
        allOf(contains('Otoño'), contains('appStoreVersionTemplate')));
  });

  testWidgets('añadir a revisión crea el borrador y no lo envía',
      (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await _tap(tester, 'page-more');
    await _tap(tester, 'page-review');
    expect(_key('pages-review-dialog'), findsOneWidget);
    await _tap(tester, 'pages-review-confirm');
    expect(
        h.store.log, ['POST reviewSubmissions', 'POST reviewSubmissionItems']);
    expect(find.textContaining('Falta enviarlo'), findsOneWidget);
  });

  testWidgets('en la demo se puede mirar, no enviar', (tester) async {
    final h = _Harness(
        demo: true,
        draft: PagesDraft()
            .withPage('p1', (e) => e.withPromo('en-US', 'Old', 'New')));
    await h.pump(tester);
    expect(tester.widget<ButtonStyleButton>(_key('pages-apply')).onPressed,
        isNull);
    await _tap(tester, 'page-more');
    await _tap(tester, 'page-visibility');
    expect(
        tester
            .widget<ButtonStyleButton>(_key('pages-action-confirm'))
            .onPressed,
        isNull);
  });

  testWidgets('en modo consulta no hay nada que cambiar', (tester) async {
    final h = _Harness(viewOnly: true);
    await h.pump(tester);
    for (final k in [
      'pages-new',
      'pages-apply',
      'page-more',
      'page-keywords-assign'
    ]) {
      expect(_key(k), findsNothing, reason: k);
    }
    expect(_key('page-copy-link'), findsOneWidget);
  });

  testWidgets('estrecho: primero la lista, luego la ficha', (tester) async {
    final h = _Harness();
    await h.pump(tester, width: 400);
    expect(_key('page-editor'), findsNothing);
    await _tap(tester, 'page-row-p1');
    expect(_key('pages-list'), findsNothing);
    expect(tester.takeException(), isNull);
    await _tap(tester, 'page-back');
    expect(_key('pages-list'), findsOneWidget);
  });

  testWidgets('sin cuenta y con error se dice', (tester) async {
    await _Harness(account: false).pump(tester);
    expect(_key('pages-error'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    final h = _Harness()..store.readError = ApiException(403, 'FORBIDDEN');
    await h.pump(tester);
    expect(find.textContaining('FORBIDDEN'), findsOneWidget);
    h.store.readError = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(_key('pages-list'), findsOneWidget);
  });
}
