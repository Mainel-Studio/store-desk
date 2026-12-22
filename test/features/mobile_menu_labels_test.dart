import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/demo/demo_data.dart';
import 'package:store_desk/src/providers.dart';

// En el teléfono no hay barra superior: el botón del menú vive en la
// cabecera de cada pantalla y no se repiten la app ni la sección.

class _Store extends LocalStore {
  @override
  Future<LocalData> load() async => const LocalData();
}

class _Credentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

const _menu = ValueKey('mobile-open-navigation');

Future<void> _phone(WidgetTester tester, List<Override> overrides) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.localesTestValue = const [Locale('en')];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const StoreDeskApp()));
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, String destination) async {
  await tester.tap(find.byKey(_menu));
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(
      of: find.byType(SideNav), matching: find.text(destination)));
  await tester.pumpAndSettle();
}

/// The menu button sits on the same line as [title].
void _menuBeside(WidgetTester tester, Finder title) {
  final button = tester.getRect(find.byKey(_menu));
  final text = tester.getRect(title);
  expect(button.right, lessThanOrEqualTo(text.left));
  expect(button.center.dy, closeTo(text.center.dy, text.height));
}

void main() {
  testWidgets('apps list: one title, menu in its header', (tester) async {
    await _phone(tester, [
      localStoreProvider.overrideWithValue(_Store()),
      credentialsProvider.overrideWith(_Credentials.new),
    ]);
    expect(find.byKey(_menu), findsOneWidget);
    expect(find.text('All apps'), findsNothing);
    expect(find.text('Apps'), findsOneWidget);
    _menuBeside(tester, find.text('Apps'));

    await _open(tester, 'History');
    expect(find.byKey(_menu), findsOneWidget);
    expect(find.text('All apps'), findsNothing);
    _menuBeside(tester, find.text('Change history'));

    await _open(tester, 'Settings');
    expect(find.byKey(_menu), findsOneWidget);
    expect(find.text('All apps'), findsNothing);
    expect(find.text('Settings'), findsNothing);
    _menuBeside(tester, find.text('General').first);
    // The section header comes before the section chips.
    expect(
        tester.getTopLeft(find.byKey(_menu)).dy,
        lessThan(tester
            .getTopLeft(find.byKey(const ValueKey('mobile-settings-sections')))
            .dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('open app: menu replaces back, name and section shown once',
      (tester) async {
    await _phone(tester, [
      ...demoOverrides(),
      demoControlsProvider.overrideWithValue((active: true, change: (_) {})),
    ]);
    // Con el gráfico plegado la app queda a la vista.
    await tester.tap(find.byKey(const ValueKey('trend-metric-downloads')));
    await tester.pumpAndSettle();
    // El último «Demo Notes» es la cabecera de la app; los de antes son sus
    // borradores pendientes.
    await tester.ensureVisible(find.text('Demo Notes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo Notes').last);
    await tester.pumpAndSettle();

    expect(find.byKey(_menu), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    expect(find.text('Demo Notes'), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    _menuBeside(tester, find.text('Demo Notes'));

    await _open(tester, 'Pricing');
    expect(find.byKey(_menu), findsOneWidget);
    expect(find.text('Demo Notes'), findsOneWidget);
    // No «Pricing» label over the product groups.
    expect(find.text('Pricing'), findsNothing);
    expect(find.byKey(const ValueKey('group-subscription')), findsOneWidget);

    await _open(tester, 'Texts');
    expect(find.byKey(_menu), findsOneWidget);
    expect(find.text('Texts'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawer is painted in the sidebar colour', (tester) async {
    await _phone(tester, [
      localStoreProvider.overrideWithValue(_Store()),
      credentialsProvider.overrideWith(_Credentials.new),
    ]);
    await tester.tap(find.byKey(_menu));
    await tester.pumpAndSettle();
    final drawer = tester.widget<Drawer>(find.byType(Drawer));
    expect(drawer.backgroundColor,
        DeskSurfaces.of(tester.element(find.byType(SideNav))).sidebar);
  });

  testWidgets('desktop keeps the back button and has no menu button',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(ProviderScope(overrides: [
      ...demoOverrides(),
      demoControlsProvider.overrideWithValue((active: true, change: (_) {})),
    ], child: const StoreDeskApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trend-metric-downloads')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo Notes').last);
    await tester.pumpAndSettle();
    expect(find.byKey(_menu), findsNothing);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
  });
}
