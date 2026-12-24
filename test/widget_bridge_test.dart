import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/background_refresh.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/features/accounts/admob_association.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart';
import 'package:store_desk/src/features/overview/estimate_provider.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk/src/widget_bridge.dart';
import 'package:store_desk_core/store_desk_core.dart';

/// Nada de leer el AdMob real de quien ejecuta los tests (su llavero puede
/// tenerlo enlazado; su histórico está en el contenedor de la app).
Override _noRealAdMob() => admobLocalHistoryProvider.overrideWithValue(
    LocalAdHistory(MemoryReportCacheStore(), () async => null));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final snapshot = WidgetSnapshot(
    generatedAt: DateTime.utc(2026, 12, 8),
    spans: [
      WidgetSpan(
          from: DateTime.utc(2026, 12, 7),
          through: DateTime.utc(2026, 12, 7),
          downloads: 3,
          revenue: 1.234),
    ],
  );

  tearDown(
      () => messenger.setMockMethodCallHandler(WidgetBridge.channel, null));

  test('envía el resumen en JSON al lado nativo', () async {
    MethodCall? sent;
    messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
      sent = call;
      return null;
    });
    await WidgetBridge.save(snapshot);
    expect(sent?.method, 'save');
    final json = jsonDecode((sent!.arguments as Map)['json'] as String);
    expect(json['v'], kWidgetSnapshotVersion);
    expect(json['spans'], [
      {
        'from': '2026-12-07',
        'through': '2026-12-07',
        'downloads': 3,
        'revenue': 1.23
      }
    ]);
  });

  test('un fallo nativo no llega al usuario', () async {
    messenger.setMockMethodCallHandler(WidgetBridge.channel,
        (call) async => throw PlatformException(code: 'no_group'));
    await WidgetBridge.save(snapshot);
  });

  test('con la app abierta, pide un refresco cada 3 horas', () {
    fakeAsync((async) {
      final fake = _CountingHistory();
      final container = ProviderContainer(overrides: [
        _noRealAdMob(),
        metricsHistoryProvider.overrideWith(() => fake)
      ]);
      container.read(metricsAutoRefreshProvider);
      async.elapse(const Duration(hours: 2, minutes: 59));
      expect(fake.syncs, 0);
      async.elapse(const Duration(minutes: 1));
      expect(fake.syncs, 1);
      async.elapse(const Duration(hours: 6));
      expect(fake.syncs, 3);
      container.dispose();
      async.elapse(const Duration(hours: 6));
      expect(fake.syncs, 3);
    });
  });

  group('modo demo', () {
    ProviderContainer scope({required bool demo}) => ProviderContainer(
          overrides: [
            _noRealAdMob(),
            widgetsSupportedProvider.overrideWithValue(true),
            demoControlsProvider
                .overrideWithValue((active: demo, change: (_) {})),
            metricsHistoryProvider.overrideWith(_CountingHistory.new),
            localDataProvider.overrideWith(_FixedData.new),
          ],
        );

    test('la demo no guarda en el widget ni le quita el canal a la app real',
        () async {
      final saved = <String>[];
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        saved.add(call.method);
        return null;
      });
      final live = scope(demo: false);
      addTearDown(live.dispose);
      await live.read(localDataProvider.future);
      live.read(widgetSyncProvider);
      await live.read(metricsHistoryProvider.future);
      await Future<void>.delayed(Duration.zero);
      expect(saved, ['save']);

      final demo = scope(demo: true);
      await demo.read(localDataProvider.future);
      demo.read(widgetSyncProvider);
      await demo.read(metricsHistoryProvider.future);
      await Future<void>.delayed(Duration.zero);
      expect(saved, ['save'], reason: 'la demo no escribe');
      demo.dispose();

      // iOS sigue pudiendo pedir el refresco a la app real.
      ByteData? reply;
      await messenger.handlePlatformMessage(
          WidgetBridge.channel.name,
          WidgetBridge.channel.codec
              .encodeMethodCall(const MethodCall('refresh')),
          (data) => reply = data);
      expect(reply, isNotNull);
      expect(() => WidgetBridge.channel.codec.decodeEnvelope(reply!),
          returnsNormally);
    });
  });

  group('refresco en segundo plano', () {
    test('refresca y guarda el resumen para los widgets', () async {
      String? json;
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        json = (call.arguments as Map)['json'] as String;
        return null;
      });
      final fake = _CountingHistory();
      final container = ProviderContainer(overrides: [
        _noRealAdMob(),
        metricsHistoryProvider.overrideWith(() => fake),
        localDataProvider.overrideWith(_FixedData.new),
        overviewClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
      ]);
      addTearDown(container.dispose);
      expect(await refreshForWidgets(container.read), true);
      expect(fake.syncs, 1);
      expect(jsonDecode(json!)['v'], kWidgetSnapshotVersion);
    });

    test('si la descarga no cabe en el tiempo, guarda lo que ya hay', () async {
      String? json;
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        json = (call.arguments as Map)['json'] as String;
        return null;
      });
      final container = ProviderContainer(overrides: [
        _noRealAdMob(),
        metricsHistoryProvider.overrideWith(_SlowHistory.new),
        localDataProvider.overrideWith(_FixedData.new),
        overviewClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
      ]);
      addTearDown(container.dispose);
      await refreshForWidgets(container.read,
          budget: const Duration(milliseconds: 50));
      expect(jsonDecode(json!)['spans'], [
        {'from': '2026-12-07', 'through': '2026-12-07', 'downloads': 4}
      ]);
    });

    test('con AdMob conectado, el resumen del refresco lleva los anuncios',
        () async {
      String? json;
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        json = (call.arguments as Map)['json'] as String;
        return null;
      });
      final container = ProviderContainer(overrides: [
        _noRealAdMob(),
        metricsHistoryProvider.overrideWith(_CountingHistory.new),
        localDataProvider.overrideWith(_FixedData.new),
        admobHistoryProvider.overrideWith((ref) async => _adHistory),
        overviewClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
      ]);
      addTearDown(container.dispose);
      expect(await refreshForWidgets(container.read), true);
      final sent = jsonDecode(json!) as Map<String, Object?>;
      expect(sent['ads'], true);
      expect(sent['spans'], [
        {'from': '2026-12-07', 'through': '2026-12-07', 'ads': 2.5}
      ]);
    });
  });

  group('refresco en segundo plano con AdMob (spec widgets-anuncios)', () {
    const creds = AdMobCredentials(
        clientId: 'c', clientSecret: 's', refreshToken: 'r', publisherId: 'p');

    ProviderContainer scope({
      required bool canSync,
      required Future<Object?> Function(AdMobCredentials) sync,
      required LocalAdHistory local,
    }) =>
        ProviderContainer(overrides: [
          metricsHistoryProvider.overrideWith(_CountingHistory.new),
          localDataProvider.overrideWith(_FixedData.new),
          credentialsProvider.overrideWith(() => _LinkedAdMob(creds)),
          admobCanSyncProvider.overrideWithValue(canSync),
          admobSyncProvider.overrideWithValue(sync),
          admobLocalHistoryProvider.overrideWithValue(local),
          overviewClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
        ]);

    test('en iOS, AdMob se trae en el refresco y su resumen lleva los anuncios',
        () async {
      String? json;
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        json = (call.arguments as Map)['json'] as String;
        return null;
      });
      final local = LocalAdHistory(MemoryReportCacheStore(), () async => 'p');
      var calls = 0;
      final c = scope(
        canSync: true,
        local: local,
        sync: (_) async {
          calls++;
          await local.write(_adHistory);
          return null;
        },
      );
      addTearDown(c.dispose);
      expect(await refreshForWidgets(c.read), true);
      expect(calls, 1);
      final sent = jsonDecode(json!) as Map<String, Object?>;
      expect(sent['ads'], true);
    });

    test(
        'con el Llavero cerrado (iPhone bloqueado) no reescribe el widget: '
        'se queda con los anuncios de la última vez', () async {
      var saves = 0;
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        saves++;
        return null;
      });
      final c = ProviderContainer(overrides: [
        _noRealAdMob(),
        metricsHistoryProvider.overrideWith(_CountingHistory.new),
        localDataProvider.overrideWith(_FixedData.new),
        credentialsProvider.overrideWith(_LockedKeychain.new),
        admobCanSyncProvider.overrideWithValue(true),
        overviewClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
      ]);
      addTearDown(c.dispose);
      expect(await refreshForWidgets(c.read), false);
      expect(saves, 0);
    });

    test('si AdMob falla, el resumen de las tiendas se guarda igual', () async {
      String? json;
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        json = (call.arguments as Map)['json'] as String;
        return null;
      });
      final local = LocalAdHistory(MemoryReportCacheStore(), () async => 'p');
      final c = scope(
        canSync: true,
        local: local,
        sync: (_) async => StateError('sin red'),
      );
      addTearDown(c.dispose);
      await refreshForWidgets(c.read);
      expect(c.read(admobSyncFailedProvider), isTrue);
      expect(jsonDecode(json!)['v'], kWidgetSnapshotVersion);
    });

    test('sin capacidad de AdMob en este equipo no lo toca', () async {
      final local = LocalAdHistory(MemoryReportCacheStore(), () async => 'p');
      var calls = 0;
      final c = scope(
        canSync: false,
        local: local,
        sync: (_) async {
          calls++;
          return null;
        },
      );
      addTearDown(c.dispose);
      await refreshForWidgets(c.read);
      expect(calls, 0);
    });
  });

  group('CA8: descargas estimadas con Firebase', () {
    late MemoryReportCacheStore disk;
    late _FirstOpens source;
    late List<Map<String, Object?>> saved;
    setUp(() async {
      disk = MemoryReportCacheStore();
      source = _FirstOpens();
      saved = [];
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        saved.add(jsonDecode((call.arguments as Map)['json'] as String)
            as Map<String, Object?>);
        return null;
      });
    });

    ProviderContainer scope() {
      final c = ProviderContainer(overrides: [
        _noRealAdMob(),
        widgetsSupportedProvider.overrideWithValue(true),
        demoControlsProvider.overrideWithValue((active: false, change: (_) {})),
        credentialsProvider.overrideWith(_GoogleAccount.new),
        reportCacheStoreProvider.overrideWithValue(disk),
        firstOpensSourceProvider.overrideWithValue(source),
        metricsHistoryProvider.overrideWith(_PublishedHistory.new),
        localDataProvider.overrideWith(_AndroidData.new),
        admobHistoryProvider.overrideWith((ref) async => null),
        overviewClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    Future<void> activated() => disk.write(
        firebaseReportSpace(_googleEmail),
        'first-opens',
        jsonEncode(
            FirstOpens(apps: source.streams, syncedAt: DateTime(2026, 12, 8))
                .toJson()));

    test('al activarla y al desactivarla el resumen se vuelve a guardar',
        () async {
      final c = scope();
      await c.read(credentialsProvider.future);
      await c.read(localDataProvider.future);
      await c.read(metricsHistoryProvider.future);
      c.read(widgetSyncProvider);
      await c.read(firstOpensProvider.future);
      await Future<void>.delayed(Duration.zero);
      expect(saved.last.containsKey('estimates'), isFalse);
      await c.read(firstOpensProvider.notifier).connect();
      await Future<void>.delayed(Duration.zero);
      expect(saved.last['estimates'], [
        {'2026-12-07': 6.0}
      ]);
      await c.read(firstOpensProvider.notifier).disconnect();
      await Future<void>.delayed(Duration.zero);
      expect(saved.last.containsKey('estimates'), isFalse);
    });

    test('el refresco en segundo plano lee Firebase y la guarda', () async {
      await activated();
      expect(await refreshForWidgets(scope().read), true);
      expect(source.reads, 1);
      expect(saved.single['estimates'], [
        {'2026-12-07': 6.0}
      ]);
    });

    test('si Firebase falla, las cifras de las tiendas se guardan igual',
        () async {
      await activated();
      source.error = StateError('sin red');
      expect(await refreshForWidgets(scope().read), true);
      expect(saved.single['spans'], isNotEmpty);
    });
  });

  group('borradores por aplicar en el resumen (rediseño, fase 9)', () {
    test('al cambiar los borradores se vuelve a guardar con su número',
        () async {
      final saved = <Map<String, Object?>>[];
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        saved.add(jsonDecode((call.arguments as Map)['json'] as String)
            as Map<String, Object?>);
        return null;
      });
      final container = ProviderContainer(overrides: [
        _noRealAdMob(),
        widgetsSupportedProvider.overrideWithValue(true),
        demoControlsProvider.overrideWithValue((active: false, change: (_) {})),
        metricsHistoryProvider.overrideWith(_CountingHistory.new),
        localDataProvider.overrideWith(_FixedData.new),
        localStoreProvider.overrideWithValue(_NoDiskStore()),
        admobHistoryProvider.overrideWith((ref) async => null),
        overviewClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
      ]);
      addTearDown(container.dispose);
      await container.read(localDataProvider.future);
      await container.read(metricsHistoryProvider.future);
      container.read(widgetSyncProvider);
      await container.read(admobHistoryProvider.future);
      await Future<void>.delayed(Duration.zero);
      expect(saved, isNotEmpty);
      expect(saved.last.containsKey('pendingDrafts'), isFalse);
      final before = saved.length;

      final notifier = container.read(localDataProvider.notifier);
      await notifier.mutate((d) => d.copyWith(releaseDrafts: {
            'a': ReleaseDraft(versionString: '2.4.0', applePlatform: 'IOS'),
          }));
      await Future<void>.delayed(Duration.zero);
      expect(saved.length, before + 1);
      expect(saved.last['pendingDrafts'], 1);

      // Un cambio que no toca los borradores no vuelve a guardar.
      await notifier.mutate((d) => d.copyWith(useStoreFx: true));
      await Future<void>.delayed(Duration.zero);
      expect(saved.length, before + 1);

      await notifier.mutate((d) => d.copyWith(releaseDrafts: const {}));
      await Future<void>.delayed(Duration.zero);
      expect(saved.length, before + 2);
      expect(saved.last.containsKey('pendingDrafts'), isFalse);
    });
  });

  group('anuncios de AdMob en el resumen (spec widgets-anuncios)', () {
    /// Lo último que se guarda con [history] como AdMob (null: sin cuenta).
    Future<Map<String, Object?>> savedWith(AdHistory? history) async {
      final saved = <String>[];
      messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
        saved.add((call.arguments as Map)['json'] as String);
        return null;
      });
      final container = ProviderContainer(overrides: [
        _noRealAdMob(),
        widgetsSupportedProvider.overrideWithValue(true),
        demoControlsProvider.overrideWithValue((active: false, change: (_) {})),
        metricsHistoryProvider.overrideWith(_CountingHistory.new),
        localDataProvider.overrideWith(_FixedData.new),
        admobHistoryProvider.overrideWith((ref) async => history),
        overviewClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
      ]);
      addTearDown(container.dispose);
      await container.read(localDataProvider.future);
      await container.read(metricsHistoryProvider.future);
      container.read(widgetSyncProvider);
      // Al resolverse el histórico de AdMob, el resumen se vuelve a guardar.
      await container.read(admobHistoryProvider.future);
      await Future<void>.delayed(Duration.zero);
      return jsonDecode(saved.last) as Map<String, Object?>;
    }

    test('con AdMob conectado, cada cambio guarda el resumen con anuncios',
        () async {
      final json = await savedWith(_adHistory);
      expect(json['ads'], true);
      expect(json['spans'], [
        {'from': '2026-12-07', 'through': '2026-12-07', 'ads': 2.5}
      ]);
    });

    test('sin cuenta de AdMob el resumen no lleva anuncios', () async {
      final json = await savedWith(null);
      expect(json.containsKey('ads'), isFalse);
      expect(json['spans'], isEmpty);
    });
  });
}

final _adHistory = AdHistory(publisherId: 'p', apps: {
  'ios-1': AdApp(
      name: 'Uno iOS',
      platform: AdPlatform.ios,
      storeId: '1',
      earnings: MetricSeries(spans: [
        Span(DateTime.utc(2026, 12, 7), DateTime.utc(2026, 12, 7),
            const {'USD': 2.5}),
      ])),
});

class _LinkedAdMob extends CredentialsNotifier {
  _LinkedAdMob(this.admob);
  final AdMobCredentials admob;
  @override
  Future<Credentials> build() async => Credentials(admob: admob);
}

const _googleEmail = 'svc@example.invalid';

class _GoogleAccount extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => Credentials(
      google: GoogleCredentials(_googleEmail, 'pem', 'https://t.test'));
}

class _AndroidData extends LocalDataNotifier {
  @override
  Future<LocalData> build() async => const LocalData(
      apps: [LinkedApp(id: 'a', name: 'A', googlePackage: 'com.a')]);
}

class _PublishedHistory extends MetricsHistoryNotifier {
  @override
  Future<MetricsHistories> build() async => MetricsHistories(
        google: MetricsHistory(store: Store.google, products: {
          'com.a': ProductHistory(
              downloads: MetricSeries(spans: [
            Span(DateTime.utc(2026, 12, 6), DateTime.utc(2026, 12, 6), 4)
          ])),
        }),
      );

  @override
  Future<void> sync({bool force = false}) async {}
}

/// Google Analytics con 6 primeras aperturas el 7 de diciembre.
class _FirstOpens implements FirstOpensSource {
  Object? error;
  int reads = 0;
  final streams = const [
    AnalyticsApp(
        property: 'properties/1', streamId: '7', app: (Store.google, 'com.a')),
  ];

  @override
  Future<List<String>> properties() async => ['properties/1'];
  @override
  Future<List<AnalyticsApp>> apps(String property) async => streams;
  @override
  Future<Map<String, Map<DateTime, int>>> firstOpens(
      String property, Set<String> streamIds, int days) async {
    reads++;
    if (error case final e?) throw e;
    return {
      '7': {DateTime.utc(2026, 12, 7): 6},
    };
  }
}

class _FixedData extends LocalDataNotifier {
  @override
  Future<LocalData> build() async =>
      const LocalData(apps: [LinkedApp(id: 'a', name: 'A', appleAppId: '1')]);
}

class _SlowHistory extends MetricsHistoryNotifier {
  @override
  Future<MetricsHistories> build() async => MetricsHistories(
        apple: MetricsHistory(store: Store.apple, products: {
          '1': ProductHistory(
              downloads: MetricSeries(spans: [
            Span(DateTime.utc(2026, 12, 7), DateTime.utc(2026, 12, 7), 4)
          ])),
        }),
      );

  @override
  Future<void> sync({bool force = false}) =>
      Future.delayed(const Duration(hours: 1));
}

class _CountingHistory extends MetricsHistoryNotifier {
  var syncs = 0;

  @override
  Future<MetricsHistories> build() async => const MetricsHistories();

  @override
  Future<void> sync({bool force = false}) async => syncs++;
}

/// El Llavero no se puede leer: iPhone bloqueado en un refresco de fondo.
class _LockedKeychain extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => throw StateError('llavero cerrado');
}

/// Guardar los datos locales no toca el disco.
class _NoDiskStore extends LocalStore {
  @override
  Future<void> save(LocalData data) async {}
}
