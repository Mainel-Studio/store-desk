import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/accounts/admob_association.dart';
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

  testWidgets(
      'el banner cuenta las apps sin asignar y «Asignar» abre la '
      'lista', (tester) async {
    await _pump(tester, child: const AdMobUnassignedBanner(), save: (a, b) {});

    expect(find.text('1 app de AdMob sin asignar'), findsOneWidget);
    await tester.tap(find.text('Asignar'));
    await tester.pumpAndSettle();
    expect(find.text('Asociar apps de AdMob'), findsOneWidget);
    expect(find.text('Free App'), findsOneWidget);
  });
}
