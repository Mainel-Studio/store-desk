import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/apps/app_detail.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// «Pendiente de aplicar» en el Resumen de todas las apps, «Pendiente en esta
// app» en el de una app y la marca de la barra lateral (rediseño de
// pantallas, fase 6). Solo con lo guardado en este equipo.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

final _now = DateTime(2026, 12, 3, 10, 30);

const _orbit = LinkedApp(
    id: 'a', name: 'Orbit', appleAppId: '1', googlePackage: 'com.orbit');
const _tiles = LinkedApp(id: 'b', name: 'Tiles', appleAppId: '2');

StoreOverview _store(Store s) => StoreOverview(
      store: s,
      linked: true,
      published: const Value(true),
      downloads: const Value(10),
      revenue: const Value(Revenue(usd: 10, unconverted: {})),
      rating: const Value(Rating(average: 4.5, count: 10)),
      dataUntil: DateTime.utc(2026, 12, 1),
    );

AppOverview _shot(String id) => AppOverview(
      appId: id,
      apple: _store(Store.apple),
      google: _store(Store.google),
      refreshedAt: _now.subtract(const Duration(minutes: 5)),
    );

Future<AppOverview> _neverRefreshes({
  required LinkedApp app,
  required LocalData data,
  required AscClient? asc,
  required PlayClient? play,
  required DateTime now,
  AppOverview? previous,
}) =>
    Completer<AppOverview>().future;

late _MemoryStore _local;

Future<void> _open(WidgetTester tester, LocalData data,
    {Size size = const Size(1280, 1100), bool mobile = false}) async {
  if (mobile) {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _local = _MemoryStore(data);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_local),
      credentialsProvider.overrideWith(_NoCredentials.new),
      overviewRefresherProvider.overrideWithValue(_neverRefreshes),
      portfolioOverviewProvider.overrideWith((ref, period) async =>
          PortfolioOverview(portfolioWindow(period, _now), const {})),
      overviewClockProvider.overrideWithValue(() => _now),
      productsProvider.overrideWith((ref) async => const ProductsResult([])),
    ],
    child: const StoreDeskApp(),
  ));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

LocalData _withDrafts({String? lastAppId}) => LocalData(
      apps: const [_orbit, _tiles],
      lastAppId: lastAppId,
      overviews: {'a': _shot('a'), 'b': _shot('b')},
      listingDrafts: {
        'b': ListingDraft(edits: {
          const DraftKey(
                  store: Store.apple,
                  locale: 'es-ES',
                  field: ListingField.appleDescription):
              const DraftValue(base: 'x', value: 'y'),
        }),
      },
      screenshots: {
        'a': AppScreenshots(draft: {
          const ShotSlot(Store.apple, 'es-ES', 'IPHONE'): ['i1', 'i2'],
          const ShotSlot(Store.apple, 'ja', 'IPHONE'): ['i1'],
        }),
      },
      releaseDrafts: {
        'a': ReleaseDraft(
            versionString: '2.4.0', applePlatform: 'IOS', google: true),
      },
    );

int? _selected(WidgetTester tester) =>
    tester.widget<SideNav>(find.byType(SideNav)).selectedIndex;

Finder _row(String app, PendingDraftKind kind) =>
    find.byKey(ValueKey('pending-$app-${kind.name}'));

void main() {
  group('Resumen de todas las apps', () {
    testWidgets('sin borradores no hay tarjeta', (tester) async {
      await _open(
          tester,
          LocalData(
              apps: const [_orbit, _tiles],
              overviews: {'a': _shot('a'), 'b': _shot('b')}));
      expect(find.byKey(const ValueKey('portfolio-totals')), findsOneWidget);
      expect(find.byKey(const ValueKey('pending-drafts')), findsNothing);
      expect(find.text('Pendiente de aplicar'), findsNothing);
    });

    testWidgets('lista cada borrador por app, bajo los totales',
        (tester) async {
      await _open(tester, _withDrafts());
      final card = find.byKey(const ValueKey('pending-drafts'));
      expect(card, findsOneWidget);
      expect(
          find.descendant(
              of: card, matching: find.text('Pendiente de aplicar')),
          findsOneWidget);
      expect(
          find.descendant(
              of: card,
              matching: find.textContaining('3 borradores guardados')),
          findsOneWidget);
      // Debajo de los totales y encima de la primera app.
      final totals =
          tester.getTopLeft(find.byKey(const ValueKey('portfolio-totals')));
      final pending = tester.getTopLeft(card);
      final firstApp =
          tester.getTopLeft(find.byKey(const ValueKey('overview-app-a')));
      expect(pending.dy, greaterThan(totals.dy));
      expect(pending.dy, lessThan(firstApp.dy));

      final shots = _row('a', PendingDraftKind.screenshots);
      expect(find.descendant(of: shots, matching: find.text('Orbit')),
          findsOneWidget);
      expect(find.descendant(of: shots, matching: find.text('Capturas')),
          findsOneWidget);
      expect(
          find.descendant(
              of: shots,
              matching:
                  find.text('App Store: 2 idiomas, 2 ranuras, 2 imágenes')),
          findsOneWidget);
      expect(
          find.descendant(
              of: _row('a', PendingDraftKind.release),
              matching: find.text(
                  'Versión 2.4.0 en preparación: App Store, Google Play')),
          findsOneWidget);
      final texts = _row('b', PendingDraftKind.texts);
      expect(find.descendant(of: texts, matching: find.text('Tiles')),
          findsOneWidget);
      expect(
          find.descendant(
              of: texts, matching: find.text('App Store: 1 idioma, 1 campo')),
          findsOneWidget);
    });

    testWidgets('«Abrir» en unos textos abre Textos de esa app',
        (tester) async {
      await _open(tester, _withDrafts());
      await tester.tap(find.byKey(const ValueKey('pending-open-b-texts')));
      await tester.pumpAndSettle();
      expect(_local.data.lastAppId, 'b');
      expect(_selected(tester), AppOption.texts.index);
    });

    testWidgets('«Abrir» en unas capturas abre Capturas e imágenes',
        (tester) async {
      await _open(tester, _withDrafts());
      await tester
          .tap(find.byKey(const ValueKey('pending-open-a-screenshots')));
      await tester.pumpAndSettle();
      expect(_local.data.lastAppId, 'a');
      expect(_selected(tester), AppOption.screenshots.index);
    });

    testWidgets('«Abrir» en una versión abre Versiones', (tester) async {
      await _open(tester, _withDrafts());
      await tester.tap(find.byKey(const ValueKey('pending-open-a-release')));
      await tester.pumpAndSettle();
      expect(_local.data.lastAppId, 'a');
      expect(_selected(tester), AppOption.versions.index);
    });

    testWidgets('a 390 px en iPhone se lee sin desbordes', (tester) async {
      await _open(tester, _withDrafts(),
          size: const Size(390, 844), mobile: true);
      await tester.scrollUntilVisible(_row('b', PendingDraftKind.texts), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('App Store: 1 idioma, 1 campo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Resumen de una app', () {
    testWidgets('«Pendiente en esta app» solo con lo de esa app',
        (tester) async {
      await _open(tester, _withDrafts(lastAppId: 'a'));
      final card = find.byKey(const ValueKey('pending-drafts'));
      expect(card, findsOneWidget);
      expect(
          find.descendant(
              of: card, matching: find.text('Pendiente en esta app')),
          findsOneWidget);
      expect(_row('a', PendingDraftKind.screenshots), findsOneWidget);
      expect(_row('a', PendingDraftKind.release), findsOneWidget);
      expect(_row('b', PendingDraftKind.texts), findsNothing);
      // El nombre de la app no se repite en cada fila.
      expect(
          find.descendant(
              of: _row('a', PendingDraftKind.release),
              matching: find.text('Orbit')),
          findsNothing);
      await tester.tap(find.byKey(const ValueKey('pending-open-a-release')));
      await tester.pumpAndSettle();
      expect(_selected(tester), AppOption.versions.index);
    });

    testWidgets('sin borradores en la app no hay tarjeta', (tester) async {
      await _open(
          tester,
          _withDrafts(lastAppId: 'b').copyWith(
            listingDrafts: const {},
          ));
      expect(find.byKey(const ValueKey('pending-drafts')), findsNothing);
    });
  });

  group('barra lateral', () {
    testWidgets('marca las secciones con borrador', (tester) async {
      await _open(tester, _withDrafts(lastAppId: 'a'));
      expect(
          find.byKey(const ValueKey('nav-pending-versions')), findsOneWidget);
      // Las capturas marcan su propia sección, no Versiones.
      expect(find.byKey(const ValueKey('nav-pending-screenshots')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('nav-pending-texts')), findsNothing);
      expect(find.byKey(const ValueKey('nav-pending-pricing')), findsNothing);
      expect(find.byKey(const ValueKey('nav-pending-overview')), findsNothing);
    });

    testWidgets('sin app abierta no hay marcas', (tester) async {
      await _open(tester, _withDrafts());
      expect(find.byKey(const ValueKey('nav-pending-versions')), findsNothing);
      expect(find.byKey(const ValueKey('nav-pending-texts')), findsNothing);
    });
  });
}
