import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show Divider, Text, VerticalDivider;
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/features/overview/overview_page.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Goldens del Resumen de todas las apps en claro y oscuro (FTD
// resumen-todas-las-apps): dos apps, cada una con su icono, su nombre y sus
// tarjetas; la segunda sin Google Play.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  final LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {}
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

final _now = DateTime(2026, 12, 3, 10, 30);

/// La foto es reciente: no hay refresco y la imagen no cambia.
Future<AppOverview> _neverRefreshes({
  required LinkedApp app,
  required LocalData data,
  required AscClient? asc,
  required PlayClient? play,
  required DateTime now,
  AppOverview? previous,
}) =>
    Completer<AppOverview>().future;

void main() {
  const app = LinkedApp(
      id: 'demo',
      name: 'Atlas de bolsillo',
      appleAppId: '1',
      googlePackage: 'com.ejemplo.atlas');
  const second = LinkedApp(id: 'tiles', name: 'Mosaico', appleAppId: '2');
  final secondShot = AppOverview(
    appId: second.id,
    refreshedAt: _now.subtract(const Duration(minutes: 20)),
    apple: StoreOverview(
      store: Store.apple,
      linked: true,
      published: const Value(true),
      downloads: const Value(312),
      revenue: const Value(Revenue(usd: 45.5, unconverted: {})),
      rating: const Unavailable(UnavailableReason.noRatings),
      dataUntil: DateTime.utc(2026, 12, 1),
    ),
    google: const StoreOverview.notLinked(Store.google),
  );
  final shot = AppOverview(
    appId: app.id,
    refreshedAt: _now.subtract(const Duration(minutes: 5)),
    apple: StoreOverview(
      store: Store.apple,
      linked: true,
      published: const Value(true),
      downloads: const Value(12840),
      revenue: const Value(Revenue(usd: 3456.78, unconverted: {'XTS': 120})),
      rating: const Value(Rating(average: 4.6, count: 1321)),
      dataUntil: DateTime.utc(2026, 12, 1),
    ),
    google: StoreOverview(
      store: Store.google,
      linked: true,
      published: const Value(true),
      downloads: const Unavailable(UnavailableReason.missingBucket),
      revenue: const Unavailable(UnavailableReason.missingBucket),
      rating: const Failed(
          status: 503,
          message: 'Play: Backend error',
          stale: Rating(average: 4.2, count: null)),
      dataUntil: null,
    ),
  );

  for (final (appearance, mobile) in [
    (Appearance.light, false),
    (Appearance.dark, false),
    (Appearance.dark, true),
  ]) {
    testWidgets('all apps overview in ${appearance.name}, mobile: $mobile',
        (tester) async {
      if (mobile) {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
      }
      tester.view.physicalSize =
          mobile ? const Size(390, 844) : const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        for (final entry in {
          'Inter': 'assets/fonts/Inter.ttf',
          'JetBrains Mono': 'assets/fonts/JetBrainsMono.ttf',
          'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
        }.entries) {
          final loader = FontLoader(entry.key)
            ..addFont(rootBundle.load(entry.value));
          await loader.load();
        }
      });

      await tester.pumpWidget(ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(_MemoryStore(LocalData(
            apps: const [app, second],
            appearance: appearance,
            overviews: {app.id: shot, second.id: secondShot},
          ))),
          credentialsProvider.overrideWith(_NoCredentials.new),
          overviewRefresherProvider.overrideWithValue(_neverRefreshes),
          portfolioOverviewProvider.overrideWith((ref, period) async =>
              PortfolioOverview(portfolioWindow(period, _now), {
                app.id: {
                  Store.apple: const PortfolioMetrics(
                      downloads: 12840,
                      downloadsPartial: true,
                      revenue:
                          Revenue(usd: 3456.78, unconverted: {'XTS': 120})),
                  Store.google: const PortfolioMetrics(),
                },
                second.id: {
                  Store.apple: const PortfolioMetrics(
                      downloads: 312,
                      revenue: Revenue(usd: 45.5, unconverted: {})),
                },
              })),
          overviewClockProvider.overrideWithValue(() => _now),
        ],
        child: const StoreDeskApp(),
      ));
      await tester.pumpAndSettle();
      expect(find.text('13.152'), findsOneWidget);
      expect(find.text('12.840'), findsOneWidget);
      if (!mobile) {
        expect(find.text('4,2'), findsOneWidget);
        expect(find.text('antiguo'), findsOneWidget);
        expect(find.text('312'), findsOneWidget);
      }
      final summary = find.byType(OverviewMetricPair).first;
      final metric =
          find.descendant(of: summary, matching: find.text('13.152'));
      final storeMetric = find.text('12.840');
      final expectedNumberStyle = tester.widget<Text>(storeMetric).style;
      expect(tester.widget<Text>(metric).style, expectedNumberStyle);
      final warning = find
          .descendant(of: summary, matching: find.text('Datos parciales'))
          .first;
      expect(tester.widget<Text>(warning).style?.color,
          DeskStatus.of(tester.element(warning)).warning);
      expect(
          find.descendant(
              of: summary,
              matching: find.byType(mobile ? Divider : VerticalDivider)),
          findsOneWidget);
      expect(find.text('Actualizar todas'), findsOneWidget);
      expect(find.text('Actualizando…'), findsNothing);
      expect(tester.takeException(), isNull);
      await expectLater(
          find.byType(StoreDeskApp),
          matchesGoldenFile(
              'goldens/all-apps-overview-${appearance.name}${mobile ? '-ios' : ''}.png'));
    }, tags: 'golden');
  }
}
