import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/accounts/firebase_estimate_row.dart';
import 'package:store_desk/src/features/overview/all_apps_overview_page.dart';
import 'package:store_desk/src/features/overview/estimate_provider.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Estimación con Firebase (spec estimacion-firebase): activarla en Cuentas y
// verla en el Resumen.

class _MemoryStore extends LocalStore {
  @override
  Future<LocalData> load() async => const LocalData(apps: [
        LinkedApp(
            id: 'a',
            name: 'Orbit',
            googlePackage: 'com.orbit',
            appleAppId: '1',
            bundleId: 'com.orbit'),
        LinkedApp(id: 'b', name: 'Tiles', googlePackage: 'com.tiles'),
      ]);
  @override
  Future<void> save(LocalData d) async {}
}

const _email = 'svc@example.invalid';

class _Creds extends CredentialsNotifier {
  @override
  Future<Credentials> build() async =>
      Credentials(google: GoogleCredentials(_email, 'pem', 'https://t.test'));
}

final _now = DateTime(2026, 12, 24, 10);

ProductHistory _product(int value, [int last = 20]) => ProductHistory(
      downloads: MetricSeries(spans: [
        for (var d = DateTime.utc(2026, 9, 1);
            !d.isAfter(DateTime.utc(2026, 12, last));
            d = DateTime.utc(d.year, d.month, d.day + 1))
          Span(d, d, value),
      ], pending: {
        for (var i = last + 1; i <= 24; i++) DateTime.utc(2026, 12, i),
      }),
    );

class _Metrics extends MetricsHistoryNotifier {
  _Metrics(this.ios);
  final bool ios;

  @override
  Future<MetricsHistories> build() async => MetricsHistories(
      apple: ios
          ? MetricsHistory(
              store: Store.apple,
              syncedAt: _now,
              products: {'1': _product(5, 22)})
          : null,
      google: MetricsHistory(store: Store.google, syncedAt: _now, products: {
        'com.orbit': _product(30),
        'com.tiles': _product(7),
      }));
  @override
  Future<void> sync({bool force = false}) async {}
}

class _Source implements FirstOpensSource {
  Object? error;
  List<AnalyticsApp> streams = const [
    AnalyticsApp(
        property: 'properties/1',
        streamId: '7',
        app: (Store.google, 'com.orbit')),
  ];

  @override
  Future<List<String>> properties() async =>
      error == null ? ['properties/1'] : throw error!;
  @override
  Future<List<AnalyticsApp>> apps(String property) async => streams;
  @override
  Future<Map<String, Map<DateTime, int>>> firstOpens(
          String property, Set<String> streamIds, int days) async =>
      {
        '7': {
          for (var d = DateTime.utc(2026, 11, 12);
              !d.isAfter(DateTime.utc(2026, 12, 23));
              d = DateTime.utc(d.year, d.month, d.day + 1))
            d: 20,
        },
      };
}

void main() {
  late _Source source;
  late MemoryReportCacheStore disk;
  setUp(() {
    source = _Source();
    disk = MemoryReportCacheStore();
  });

  Future<void> open(WidgetTester tester, Widget page,
      {Size size = const Size(1280, 1800), bool ios = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(_MemoryStore()),
        credentialsProvider.overrideWith(_Creds.new),
        firstOpensSourceProvider.overrideWithValue(source),
        reportCacheStoreProvider.overrideWithValue(disk),
        metricsHistoryProvider.overrideWith(() => _Metrics(ios)),
        overviewClockProvider.overrideWithValue(() => _now),
        overviewRefresherProvider.overrideWithValue((
                {required app,
                required data,
                required asc,
                required play,
                required now,
                previous}) =>
            Completer<AppOverview>().future),
      ],
      child: MaterialApp(
        theme: storeTheme(Brightness.light),
        locale: const Locale('es'),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: page),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  const row = FirebaseEstimateRow(email: _email);
  final connect = find.byKey(const ValueKey('firebase-estimate-connect'));
  final off = find.byKey(const ValueKey('firebase-estimate-off'));

  testWidgets('CA6: se activa, dice en qué apps y se desactiva',
      (tester) async {
    await open(tester, row);
    expect(find.text('Activar'), findsOneWidget);
    await tester.tap(connect);
    await tester.pumpAndSettle();
    expect(find.text('Activada en: Orbit (Google Play)'), findsOneWidget);
    expect(disk.entries[firebaseReportSpace(_email)], isNotEmpty);
    await tester.tap(off);
    await tester.pumpAndSettle();
    expect(find.text('Activar'), findsOneWidget);
    expect(disk.entries, isEmpty);
  });

  testWidgets('CA6: el fallo de Google se ve y no queda activada',
      (tester) async {
    source.error = ApiException(403, 'API has not been used');
    await open(tester, row);
    await tester.tap(connect);
    await tester.pumpAndSettle();
    expect(find.text('(403) API has not been used'), findsOneWidget);
    expect(find.text('Activar'), findsOneWidget);
    expect(disk.entries, isEmpty);
  });

  testWidgets('sin apps que coincidan lo dice y no queda activada',
      (tester) async {
    source.streams = const [];
    await open(tester, row);
    await tester.tap(connect);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ninguna app coincide'), findsOneWidget);
    expect(find.text('Activar'), findsOneWidget);
  });

  testWidgets('copia el email de la cuenta de servicio', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await open(tester, row);
    await tester.tap(find.byKey(const ValueKey('firebase-estimate-copy')));
    await tester.pump();
    expect(copied, _email);
  });

  Future<void> saved({bool ios = false}) async => disk.write(
      firebaseReportSpace(_email),
      'first-opens',
      jsonEncode(FirstOpens(
              apps: source.streams,
              opens: {
                (Store.google, 'com.orbit'):
                    (await source.firstOpens('', {}, 0))['7']!,
                if (ios)
                  (Store.apple, 'com.orbit'):
                      (await source.firstOpens('', {}, 0))['7']!,
              },
              appsReadAt: _now,
              syncedAt: _now)
          .toJson()));

  for (final (name, size) in [
    ('escritorio', const Size(1280, 1800)),
    ('teléfono', const Size(390, 2600)),
  ]) {
    testWidgets('el total la incluye y dice cuánto es ($name)', (tester) async {
      await saved();
      await open(tester, const AllAppsOverviewPage(), size: size);
      // 27 días publicados, Orbit a 30 y Tiles a 7, más 3 estimados a 30.
      expect(find.text('1.089'), findsOneWidget);
      final full = find
          .textContaining('Incluye ~90 estimadas con Firebase del 21 dic al '
              '23 dic · 1 de 2 apps · Google Play');
      if (size.width < 640) {
        // En el teléfono, cuántas son y que falta un informe; el resto, al
        // pulsarlo.
        expect(full, findsNothing);
        final short = find.byKey(const ValueKey('estimate-details'));
        expect(
            find.descendant(
                of: short.first,
                matching: find.text('Datos parciales · ~90 estimadas')),
            findsOneWidget);
        await tester.tap(short.first);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Datos parciales · Datos hasta el 20 dic'),
            findsOneWidget);
      }
      expect(full, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('CA7: iOS suma en el total, con su propia línea', (tester) async {
    await saved(ios: true);
    await open(tester, const AllAppsOverviewPage(), ios: true);
    // Lo de Google (1.089), 29 días de Apple a 5 y uno estimado a 5.
    expect(find.text('1.239'), findsOneWidget);
    expect(
        find.textContaining(
            'Incluye ~5 estimadas con Firebase del 23 dic · App Store\n'
            'Incluye ~90 estimadas'),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trend-group-store')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Línea discontinua al final'), findsOneWidget);
  });

  testWidgets('en el gráfico sale lo estimado en total y por app',
      (tester) async {
    await saved();
    await open(tester, const AllAppsOverviewPage());
    // Tiles no tiene estimación: la nota lo dice.
    final note = find.textContaining('Línea discontinua al final');
    final missing = find.textContaining('Faltan las apps y tiendas sin');
    expect(note, findsOneWidget);
    expect(missing, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trend-group-app')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(note, findsOneWidget);
    expect(missing, findsNothing);
    Focus.of(tester.element(find.byKey(const ValueKey('trend-chart'))))
        .requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(find.text('~30 (estimado)'), findsOneWidget);
  });
}
