import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/desk_review_pieces.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Apps (rediseño de pantallas, fase 8): cada app dice en qué tiendas está
// vinculada y cuántos borradores tiene sin aplicar.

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

Future<AppOverview> _neverRefreshes({
  required LinkedApp app,
  required LocalData data,
  required AscClient? asc,
  required PlayClient? play,
  required DateTime now,
  AppOverview? previous,
}) =>
    Completer<AppOverview>().future;

const _both = LinkedApp(
    id: 'a', name: 'Orbit', appleAppId: '1', googlePackage: 'com.orbit');
const _apple = LinkedApp(id: 'b', name: 'Tiles', appleAppId: '2');
const _google = LinkedApp(id: 'c', name: 'Pulse', googlePackage: 'com.pulse');

late _MemoryStore _local;

Future<void> _open(WidgetTester tester,
    {Size size = const Size(1280, 900), bool mobile = false}) async {
  if (mobile) {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _local = _MemoryStore(LocalData(
    apps: const [_both, _apple, _google],
    listingDrafts: {
      'a': ListingDraft(newLocales: const {(Store.apple, 'ja'): null}),
    },
    releaseDrafts: {
      'a': ReleaseDraft(versionString: '2.4.0', applePlatform: 'IOS'),
    },
  ));
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_local),
      credentialsProvider.overrideWith(_NoCredentials.new),
      overviewRefresherProvider.overrideWithValue(_neverRefreshes),
      portfolioOverviewProvider.overrideWith((ref, period) async =>
          PortfolioOverview(
              portfolioWindow(period, DateTime(2026, 12, 3)), const {})),
      productsProvider.overrideWith((ref) async => const ProductsResult([])),
    ],
    child: const StoreDeskApp(),
  ));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  if (mobile) {
    await tester.tap(find.byKey(const ValueKey('mobile-open-navigation')));
    await _settle(tester);
  }
  await tester.tap(
      find.descendant(of: find.byType(SideNav), matching: find.text('Apps')));
  await _settle(tester);
}

/// Sin fotos del Resumen hay indicadores de carga que no paran: se avanza
/// a mano en lugar de esperar a que todo quede quieto.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

List<String> _pills(WidgetTester tester, String appId) => [
      for (final p in tester.widgetList<DeskStatusPill>(find.descendant(
          of: find.byKey(ValueKey('app-row-$appId')),
          matching: find.byType(DeskStatusPill))))
        p.label
    ];

void main() {
  testWidgets('cada app dice sus tiendas y sus borradores', (tester) async {
    await _open(tester);
    expect(_pills(tester, 'a'),
        ['2 borradores sin aplicar', 'App Store', 'Google Play']);
    expect(_pills(tester, 'b'),
        ['Al día', 'App Store', 'Google Play: sin vincular']);
    expect(_pills(tester, 'c'),
        ['Al día', 'App Store: sin vincular', 'Google Play']);
    final pending = tester.widget<DeskStatusPill>(find
        .descendant(
            of: find.byKey(const ValueKey('app-row-a')),
            matching: find.byType(DeskStatusPill))
        .first);
    expect(pending.state, DeskCellState.changed);
    // Pulsar la fila sigue abriendo la app.
    await tester.tap(find.byKey(const ValueKey('app-row-b')));
    await _settle(tester);
    expect(_local.data.lastAppId, 'b');
  });

  testWidgets('a 390 px en iPhone sin desbordes', (tester) async {
    await _open(tester, size: const Size(390, 844), mobile: true);
    expect(find.byKey(const ValueKey('app-row-a')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
