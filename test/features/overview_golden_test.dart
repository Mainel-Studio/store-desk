import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Goldens del Resumen en claro y oscuro (T009): una tarjeta con todo y otra
// con lo que falta en gris, un valor antiguo y un aviso de moneda
// (CA-1, CA-4..CA-7, CA-10).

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

  for (final appearance in [Appearance.light, Appearance.dark]) {
    testWidgets('overview in ${appearance.name}', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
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
            apps: const [app],
            lastAppId: app.id,
            appearance: appearance,
            overviews: {app.id: shot},
          ))),
          credentialsProvider.overrideWith(_NoCredentials.new),
          overviewRefresherProvider.overrideWithValue(_neverRefreshes),
          overviewClockProvider.overrideWithValue(() => _now),
        ],
        child: const StoreDeskApp(),
      ));
      await tester.pumpAndSettle();
      expect(find.text('12.840'), findsOneWidget);
      expect(find.text('4,2'), findsOneWidget);
      expect(find.text('antiguo'), findsOneWidget);
      expect(find.text('Actualizando…'), findsNothing);
      expect(tester.takeException(), isNull);
      await expectLater(find.byType(StoreDeskApp),
          matchesGoldenFile('goldens/overview-${appearance.name}.png'));
    });
  }
}
