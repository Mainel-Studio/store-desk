import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/desk_layout.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/features/accounts/admob_association.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Asociación de apps de AdMob (spec admob-ciclo2, CA5). Sin llavero, sin red:
// el histórico, las apps y el guardado son sustituidos.

final _history = AdHistory(
  publisherId: 'pub-1',
  apps: {
    'ca-app-pub-1~auto': const AdApp(name: 'Auto App', storeId: 'com.auto'),
    'ca-app-pub-1~free': const AdApp(name: 'Free App'),
  },
);

const _apps = [
  LinkedApp(id: 'L1', name: 'Uno', googlePackage: 'com.auto'),
  LinkedApp(id: 'L2', name: 'Dos', appleAppId: '123'),
];

class _Store extends LocalStore {
  @override
  Future<LocalData> load() async => const LocalData(apps: _apps);
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget child,
  required void Function(String adAppId, String? appId) save,
}) async {
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_Store()),
      admobHistoryProvider.overrideWith((ref) async => _history),
      admobSaveLinkProvider.overrideWithValue((adId, appId) async {
        save(adId, appId);
      }),
    ],
    child: MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: const Locale('es'),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  ));
  await tester.pumpAndSettle();
}

class _WithAdMob extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials(
      admob: AdMobCredentials(
          clientId: 'c',
          clientSecret: 's',
          refreshToken: 'r',
          publisherId: 'pub-1'));
}

Future<void> _pumpReal(WidgetTester tester,
    {required LocalAdHistory local, required Widget child}) async {
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_Store()),
      credentialsProvider.overrideWith(_WithAdMob.new),
      admobOnMacProvider.overrideWithValue(true),
      admobLocalHistoryProvider.overrideWithValue(local),
    ],
    child: MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: const Locale('es'),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'la lista muestra la coincidencia automática y guarda la '
      'asociación elegida a mano', (tester) async {
    final saved = <(String, String?)>[];
    await _pump(tester,
        child: const AdMobAssociationPanel(),
        save: (a, b) => saved.add((a, b)));

    expect(find.textContaining('Auto App'), findsOneWidget);
    expect(find.text('Coincide automáticamente con Uno'), findsOneWidget);
    expect(find.text('Free App'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('link-ca-app-pub-1~free')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dos').last);
    await tester.pumpAndSettle();

    expect(saved, [('ca-app-pub-1~free', 'L2')]);
  });

  testWidgets('«Ignorar esta app» se guarda como app ignorada', (tester) async {
    final saved = <(String, String?)>[];
    await _pump(tester,
        child: const AdMobAssociationPanel(),
        save: (a, b) => saved.add((a, b)));

    await tester.tap(find.byKey(const ValueKey('link-ca-app-pub-1~free')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ignorar esta app').last);
    await tester.pumpAndSettle();

    expect(saved, [('ca-app-pub-1~free', kAdMobIgnoreChoice)]);
  });

  testWidgets(
      'ignorar por la ruta real se guarda, la app sale del banner y se '
      'puede deshacer', (tester) async {
    final store = MemoryReportCacheStore();
    final local = LocalAdHistory(store, () async => 'pub-1');
    await local.write(_history);
    await _pumpReal(tester,
        local: local,
        child: const Column(children: [
          AdMobUnassignedBanner(),
          AdMobAssociationPanel(),
        ]));
    expect(find.text('1 app de AdMob sin asignar'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('link-ca-app-pub-1~free')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ignorar esta app').last);
    await tester.pumpAndSettle();

    expect((await local.read())!.ignored, {'ca-app-pub-1~free'});
    expect(find.text('1 app de AdMob sin asignar'), findsNothing);
    expect(find.text('Ignorada'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('link-ca-app-pub-1~free')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sin asociar').last);
    await tester.pumpAndSettle();
    expect((await local.read())!.ignored, isEmpty);
    expect(find.text('1 app de AdMob sin asignar'), findsOneWidget);
  });

  testWidgets(
      'el banner cuenta las apps sin asignar y «Asignar» abre la '
      'lista', (tester) async {
    await _pump(tester, child: const AdMobUnassignedBanner(), save: (a, b) {});

    expect(find.text('1 app de AdMob sin asignar'), findsOneWidget);
    await tester.tap(find.text('Asignar'));
    await tester.pumpAndSettle();
    expect(find.text('Asociar apps de AdMob'), findsOneWidget);
    expect(find.text('Free App'), findsOneWidget);
    // Las elecciones se guardan al momento: un solo botón, «Cerrar».
    expect(find.widgetWithText(FilledButton, 'Cerrar'), findsOneWidget);
    expect(find.text('Cancelar'), findsNothing);
    expect(find.byType(DeskGroup), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Asociar apps de AdMob'), findsNothing);
  });

  // Con el histórico real en un almacén de memoria (sin llavero ni disco).
  testWidgets(
      'elegir una app guarda la asociación en el histórico y se '
      'recuerda', (tester) async {
    final store = MemoryReportCacheStore();
    final local = LocalAdHistory(store, () async => 'pub-1');
    await local.write(_history);
    await _pumpReal(tester, local: local, child: const AdMobAssociationPanel());

    await tester.tap(find.byKey(const ValueKey('link-ca-app-pub-1~free')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dos').last);
    await tester.pumpAndSettle();

    expect((await local.read())?.links, {'ca-app-pub-1~free': 'L2'});
    final again = await LocalAdHistory(store, () async => 'pub-1').read();
    expect(again?.links, {'ca-app-pub-1~free': 'L2'});
  });

  testWidgets('elegir «Sin asociar» quita la asociación a mano',
      (tester) async {
    final store = MemoryReportCacheStore();
    final local = LocalAdHistory(store, () async => 'pub-1');
    await local.write(_history.withLink('ca-app-pub-1~free', 'L2'));
    await _pumpReal(tester, local: local, child: const AdMobAssociationPanel());

    await tester.tap(find.byKey(const ValueKey('link-ca-app-pub-1~free')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sin asociar').last);
    await tester.pumpAndSettle();

    expect((await local.read())?.links, isEmpty);
  });

  testWidgets('el aviso cuenta en plural las apps sin asignar', (tester) async {
    final two = AdHistory(publisherId: 'pub-1', apps: {
      'x': const AdApp(name: 'X'),
      'y': const AdApp(name: 'Y'),
      'auto': const AdApp(name: 'Auto App', storeId: 'com.auto'),
    });
    final local = LocalAdHistory(MemoryReportCacheStore(), () async => 'pub-1');
    await local.write(two);
    await _pumpReal(tester, local: local, child: const AdMobUnassignedBanner());

    expect(find.text('2 apps de AdMob sin asignar'), findsOneWidget);
  });

  testWidgets('sin cuenta o sin apps sin asignar, el aviso no muestra nada',
      (tester) async {
    final linked = _history.withLink('ca-app-pub-1~free', 'L2');
    final local = LocalAdHistory(MemoryReportCacheStore(), () async => 'pub-1');
    await local.write(linked.withLink('ca-app-pub-1~auto', 'L1'));
    await _pumpReal(tester, local: local, child: const AdMobUnassignedBanner());
    expect(find.textContaining('sin asignar'), findsNothing);

    final none = LocalAdHistory(MemoryReportCacheStore(), () async => null);
    await _pumpReal(tester, local: none, child: const AdMobUnassignedBanner());
    expect(find.textContaining('sin asignar'), findsNothing);
  });

  testWidgets('el portafolio muestra el aviso de apps sin asignar',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final local = LocalAdHistory(MemoryReportCacheStore(), () async => 'pub-1');
    await local.write(_history);
    final never = Completer<AppOverview>();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(_Store()),
        credentialsProvider.overrideWith(_WithAdMob.new),
        admobOnMacProvider.overrideWithValue(true),
        admobLocalHistoryProvider.overrideWithValue(local),
        overviewRefresherProvider.overrideWithValue(({
          required app,
          required data,
          required asc,
          required play,
          required now,
          previous,
        }) =>
            never.future),
        productsProvider.overrideWith((ref) async => const ProductsResult([])),
      ],
      child: const StoreDeskApp(),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }

    expect(find.byType(AdMobUnassignedBanner), findsOneWidget);
    expect(find.text('1 app de AdMob sin asignar'), findsOneWidget);
  });
}
