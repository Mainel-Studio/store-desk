import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/data/local/report_cache.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/demo/demo_data.dart';
import 'package:store_desk/src/features/overview/overview_page.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../core/overview_test.dart' show appleRow, tsv;
import '../support/fake_store.dart';

// Copia local de informes en la app (spec cache-informes-tiendas): CA9,
// CA10, CA12, CA13 y «Datos hasta el X» (CA4) en pantalla.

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

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  group('CA9: Settings › Accounts deletes one account copy', () {
    late MemoryReportCacheStore cache;

    Future<void> open(WidgetTester tester, LocalData data,
        {List<Override> extra = const []}) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      cache = MemoryReportCacheStore()
        ..entries[appleReportSpace('85')] = {'DAILY-2026-11-20': '{}'}
        ..entries[appleReportSpace('99')] = {'DAILY-2026-11-20': '{}'}
        ..entries[googleReportSpace('pubsite_prod_x')] = {'sales-202611': '{}'};
      await tester.pumpWidget(ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(_MemoryStore(data)),
          credentialsProvider.overrideWith(_NoCredentials.new),
          reportLibraryProvider.overrideWithValue(ReportLibrary(store: cache)),
          ...extra,
        ],
        child: const StoreDeskApp(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Abrir cuentas de las tiendas'));
      await tester.pumpAndSettle();
    }

    testWidgets('the Apple button deletes only that vendor, after confirming',
        (tester) async {
      await open(
          tester,
          const LocalData(
              appleVendorNumber: '85', googleReportsBucket: 'pubsite_prod_x'));
      final buttons = find.widgetWithText(TextButton, 'Borrar copia local');
      expect(buttons, findsNWidgets(2));
      await tester.ensureVisible(buttons.first);
      await tester.pumpAndSettle();
      await tester.tap(buttons.first);
      await tester.pumpAndSettle();
      expect(find.text('¿Borrar la copia local de informes?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(cache.entries, hasLength(3));
      await tester.ensureVisible(buttons.first);
      await tester.pumpAndSettle();
      await tester.tap(buttons.first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-clear-report-copy')));
      await tester.pumpAndSettle();
      expect(cache.entries.keys, {
        appleReportSpace('99'),
        googleReportSpace('pubsite_prod_x'),
      });
      expect(find.textContaining('Copia local de informes borrada.'),
          findsOneWidget);
    });

    testWidgets('the Google button deletes only that bucket', (tester) async {
      await open(
          tester,
          const LocalData(
              appleVendorNumber: '85', googleReportsBucket: 'pubsite_prod_x'));
      final buttons = find.widgetWithText(TextButton, 'Borrar copia local');
      await tester.ensureVisible(buttons.last);
      await tester.pumpAndSettle();
      await tester.tap(buttons.last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-clear-report-copy')));
      await tester.pumpAndSettle();
      expect(
          cache.entries.keys, {appleReportSpace('85'), appleReportSpace('99')});
    });

    Future<void> saveField(
        WidgetTester tester, String key, String value) async {
      final field = find.byKey(ValueKey(key));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.enterText(field, value);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    const both = LocalData(
        appleVendorNumber: '85', googleReportsBucket: 'pubsite_prod_x');

    testWidgets('CA15: another vendor number deletes the previous copy',
        (tester) async {
      await open(tester, both);
      await saveField(tester, 'vendor-number', '99');
      expect(cache.entries.keys,
          {appleReportSpace('99'), googleReportSpace('pubsite_prod_x')});
    });

    testWidgets('CA15: another bucket deletes the previous copy',
        (tester) async {
      await open(tester, both);
      await saveField(tester, 'reports-bucket', 'pubsite_prod_y');
      expect(
          cache.entries.keys, {appleReportSpace('85'), appleReportSpace('99')});
    });

    testWidgets('CA15: emptying the field deletes the previous copy',
        (tester) async {
      await open(tester, both);
      await saveField(tester, 'vendor-number', '');
      expect(cache.entries.keys,
          {appleReportSpace('99'), googleReportSpace('pubsite_prod_x')});
    });

    testWidgets('CA15: saving the same vendor number keeps the copy',
        (tester) async {
      await open(tester, both);
      await saveField(tester, 'vendor-number', ' 85 ');
      expect(cache.entries, hasLength(3));
    });

    testWidgets('CA15: a first vendor number clears nothing', (tester) async {
      await open(tester, const LocalData());
      await saveField(tester, 'vendor-number', '85');
      expect(tester.takeException(), isNull);
      expect(cache.entries, hasLength(3));
      expect(find.text('Borrar copia local'), findsOneWidget);
      // The save went on to its usual status, not into an error.
      expect(find.textContaining('Conecta la cuenta para comprobarlo.'),
          findsOneWidget);
      expect(find.textContaining('la tienda respondió'), findsNothing);
    });

    testWidgets('CA15: the period figures reload after an account change',
        (tester) async {
      var builds = 0;
      await open(tester, both, extra: [
        portfolioOverviewProvider.overrideWith((ref, period) async {
          builds++;
          return PortfolioOverview(
              portfolioWindow(period, DateTime(2026, 12, 8)), {});
        }),
      ]);
      final container =
          ProviderScope.containerOf(tester.element(find.byType(StoreDeskApp)));
      final sub = container.listen(
          portfolioOverviewProvider(PortfolioPeriod.month), (_, __) {});
      addTearDown(sub.close);
      await tester.pumpAndSettle();
      final before = builds;
      await saveField(tester, 'vendor-number', '99');
      await tester.pumpAndSettle();
      expect(builds, greaterThan(before));
    });

    testWidgets('no button without a saved vendor number or bucket',
        (tester) async {
      await open(tester, const LocalData());
      expect(find.text('Borrar copia local'), findsNothing);
    });
  });

  test('CA10: removing and re-adding the keys keeps the account copy',
      () async {
    final hits = <String>[];
    AscClient client(String issuer) =>
        AscClient(AppleCredentials(issuer, 'KEY123', keys.ecPem),
            retryDelay: (_) async {}, httpClient: MockClient((r) async {
          hits.add(r.url.queryParameters['filter[reportDate]']!);
          return http.Response(
              tsv([appleRow('1', '1', '3', '0', 'USD', '11/20/2026')]), 200);
        }));
    final store = MemoryReportCacheStore();
    final now = DateTime(2026, 12, 8);
    final day = DateTime.utc(2026, 11, 20);
    await ReportLibrary(store: store, clock: () => now)
        .appleRows(client('old-issuer'), '85', 'DAILY', day);
    // New keys, same vendor: a fresh session reads the kept copy.
    final rows = await ReportLibrary(store: store, clock: () => now)
        .appleRows(client('new-issuer'), '85', 'DAILY', day);
    expect(rows!.single.units, 3);
    expect(hits, hasLength(1));
  });

  test('the app library keeps its copy on disk', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(reportLibraryProvider).store,
        isA<AppReportCacheStore>());
  });

  test('CA15: the app keeps copies only of the accounts saved in Settings',
      () async {
    final hits = <String>[];
    final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
        retryDelay: (_) async {}, httpClient: MockClient((r) async {
      hits.add(r.url.queryParameters['filter[vendorNumber]'] ?? '');
      return http.Response(
          tsv([appleRow('1', '1', '3', '0', 'USD', '11/20/2026')]), 200);
    }));
    addTearDown(asc.close);
    final cache = MemoryReportCacheStore();
    final container = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(
          _MemoryStore(const LocalData(appleVendorNumber: '85'))),
      reportCacheStoreProvider.overrideWithValue(cache),
    ]);
    addTearDown(container.dispose);
    await container.read(localDataProvider.future);
    final library = container.read(reportLibraryProvider);
    final day = DateTime.utc(2026, 11, 20);
    // A late request of a replaced account: answered, but nothing kept.
    expect((await library.appleRows(asc, '11', 'DAILY', day))!.single.units, 3);
    await library.appleRows(asc, '11', 'DAILY', day);
    expect(cache.entries, isEmpty);
    expect(hits, hasLength(2));
    await library.appleRows(asc, '85', 'DAILY', day);
    expect(cache.entries.keys, {appleReportSpace('85')});
  });

  test('CA15: a saved Google bucket is kept; another bucket is not', () async {
    final objects = <String, List<int>>{
      for (final pkg in ['com.x'])
        'stats/installs/installs_${pkg}_202610_overview.csv': utf16le(
            'Date,Package Name,Daily User Installs\n2026-10-01,$pkg,5\n'),
    };
    final play = PlayClient(
        GoogleCredentials(
            'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token'),
        httpClient: MockClient((r) async {
      if (r.url.host == 'oauth2.test') {
        return http.Response('{"access_token":"t","expires_in":3600}', 200);
      }
      if (r.url.queryParameters['alt'] == 'media') {
        return http.Response.bytes(
            objects[Uri.decodeComponent(r.url.pathSegments.last)]!, 200);
      }
      final prefix = r.url.queryParameters['prefix'] ?? '';
      final names = [
        for (final n in objects.keys)
          if (n.startsWith(prefix)) '{"name":"$n"}'
      ];
      return http.Response('{"items":[${names.join(',')}]}', 200);
    }));
    addTearDown(play.close);
    final cache = MemoryReportCacheStore();
    final container = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(_MemoryStore(
          const LocalData(googleReportsBucket: 'pubsite_prod_kept'))),
      reportCacheStoreProvider.overrideWithValue(cache),
    ]);
    addTearDown(container.dispose);
    await container.read(localDataProvider.future);
    final library = container.read(reportLibraryProvider);
    await library.googleInstalls(play, 'pubsite_prod_other', 'com.x', '202610');
    expect(cache.entries, isEmpty);
    await library.googleInstalls(play, 'pubsite_prod_kept', 'com.x', '202610');
    expect(cache.entries.keys, {googleReportSpace('pubsite_prod_kept')});
  });

  test('CA2/CA6: summaries and the period filter share one library', () async {
    final hits = <String>[];
    final asc = AscClient(AppleCredentials('issuer', 'KEY123', keys.ecPem),
        retryDelay: (_) async {}, httpClient: MockClient((r) async {
      final p = r.url.path;
      if (r.url.host == 'itunes.apple.com') {
        return http.Response('{"results":[]}', 200);
      }
      if (p.endsWith('/appStoreVersions')) {
        return http.Response(
            '{"data":[{"id":"v","attributes":'
            '{"appVersionState":"READY_FOR_SALE"}}]}',
            200);
      }
      if (p.startsWith('/v1/apps/')) {
        return http.Response('{"data":{"attributes":{"sku":"sku1"}}}', 200);
      }
      if (p != '/v1/salesReports') return http.Response('{}', 404);
      final date = r.url.queryParameters['filter[reportDate]']!;
      hits.add(date);
      final d = DateTime.parse(date);
      final us = '${d.month.toString().padLeft(2, '0')}/'
          '${d.day.toString().padLeft(2, '0')}/${d.year}';
      return http.Response(tsv([appleRow('1', '1', '4', '0', 'USD', us)]), 200);
    }));
    addTearDown(asc.close);
    final now = DateTime(2026, 12, 8, 10);
    final cache = MemoryReportCacheStore();
    const app = LinkedApp(id: 'a', name: 'A', appleAppId: '1');
    const data = LocalData(appleVendorNumber: '85', apps: [app]);
    final container = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(_MemoryStore(data)),
      credentialsProvider.overrideWith(_NoCredentials.new),
      ascClientProvider.overrideWithValue(asc),
      playClientProvider.overrideWithValue(null),
      overviewClockProvider.overrideWithValue(() => now),
      reportLibraryProvider
          .overrideWithValue(ReportLibrary(store: cache, clock: () => now)),
    ]);
    addTearDown(container.dispose);
    await container.read(overviewRefresherProvider)(
        app: app, data: data, asc: asc, play: null, now: now);
    final summaryDays = hits.toSet();
    expect(summaryDays, isNotEmpty);
    expect(cache.entries[appleReportSpace('85')], isNotEmpty);
    hits.clear();
    final filter = portfolioOverviewProvider(PortfolioPeriod.week);
    final sub = container.listen(filter, (_, __) {});
    addTearDown(sub.close);
    await container.read(filter.future);
    expect(hits, isNotEmpty);
    expect(hits.toSet().intersection(summaryDays), isEmpty);
  });

  test('CA12: demo mode uses a library that keeps nothing', () {
    final container = ProviderContainer(overrides: demoOverrides());
    addTearDown(container.dispose);
    expect(container.read(reportLibraryProvider).store, isNull);
  });

  group('CA13: the copy folder is kept out of the iCloud backup', () {
    late Directory base;
    final calls = <MethodCall>[];
    setUp(() async {
      base = await Directory.systemTemp.createTemp('support');
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AppReportCacheStore.backupChannel,
              (call) async {
        calls.add(call);
        return null;
      });
    });
    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AppReportCacheStore.backupChannel, null);
      await base.delete(recursive: true);
    });

    test('on iOS the folder is excluded once, before the first copy', () async {
      final store =
          AppReportCacheStore(base: () async => base, excludeFromBackup: true);
      await store.write('apple-x', 'k', '{}');
      await store.read('apple-x', 'k');
      expect(calls, hasLength(1));
      expect(calls.single.method, 'exclude');
      expect(calls.single.arguments, {'path': '${base.path}/report_cache'});
      expect(await store.read('apple-x', 'k'), '{}');
    });

    test('elsewhere nothing is asked of the native side', () async {
      final store =
          AppReportCacheStore(base: () async => base, excludeFromBackup: false);
      await store.write('apple-x', 'k', '{}');
      expect(calls, isEmpty);
    });

    test('a failing native call does not stop the copy', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AppReportCacheStore.backupChannel,
              (call) async => throw PlatformException(code: 'exclude_failed'));
      final store =
          AppReportCacheStore(base: () async => base, excludeFromBackup: true);
      await store.write('apple-x', 'k', '{}');
      expect(await store.read('apple-x', 'k'), '{}');
    });
  });

  testWidgets('CA4: the card says "data up to" instead of partial',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: const Locale('es'),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: OverviewMetricPair(
          customPeriod: true,
          downloads: const Value(290),
          revenue: const Value(Revenue(usd: 10, unconverted: {})),
          downloadsThrough: DateTime.utc(2026, 12, 6),
          revenueThrough: DateTime.utc(2026, 12, 6),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Datos hasta el 6 dic'), findsNWidgets(2));
    expect(find.text('Datos parciales'), findsNothing);
  });
}

/// UTF-16 LE with a byte order mark, as Google Play writes its CSV files.
List<int> utf16le(String text) => [
      0xFF,
      0xFE,
      for (final unit in text.codeUnits) ...[unit & 0xFF, unit >> 8],
    ];
