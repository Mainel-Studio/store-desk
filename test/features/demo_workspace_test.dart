import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/app.dart' show SideNav;
import 'package:store_desk/src/workspace.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

class _LiveStore extends LocalStore {
  final data = const LocalData(
    apps: [LinkedApp(id: 'real', name: 'Real Workspace App')],
  );

  int saves = 0;

  @override
  Future<LocalData> load() async => data;

  @override
  Future<void> save(LocalData data) async => saves++;
}

class _LiveCredentials extends CredentialsNotifier {
  _LiveCredentials(this.onRead);

  final void Function() onRead;

  @override
  Future<Credentials> build() async {
    onRead();
    return const Credentials();
  }
}

class _BrokenStore extends LocalStore {
  @override
  Future<LocalData> load() async => throw StateError('Catalog unavailable');
}

void main() {
  testWidgets('demo can start even when the live catalog fails to load',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StoreDeskWorkspace(liveOverrides: [
      localStoreProvider.overrideWithValue(_BrokenStore()),
      credentialsProvider.overrideWith(() => _LiveCredentials(() {})),
    ]));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('demo-mode-switch')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Demo Notes'), findsWidgets);
  });

  for (final (size, brightness) in [
    (const Size(1440, 1000), Brightness.light),
    (const Size(1050, 780), Brightness.dark),
  ]) {
    testWidgets('demo is isolated at $size in $brightness', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final store = _LiveStore();
      var realCredentialReads = 0;
      await tester.pumpWidget(StoreDeskWorkspace(liveOverrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(
          () => _LiveCredentials(() => realCredentialReads++),
        ),
      ]));
      await tester.pumpAndSettle();

      final side = find.byType(SideNav);
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        // El desplazamiento se ve en el fotograma siguiente.
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> nav(String label) =>
          tap(find.descendant(of: side, matching: find.text(label)));
      const toggle = ValueKey('demo-mode-switch');
      Future<void> switchMode() async {
        await tap(find.descendant(
            of: side, matching: find.byIcon(Icons.settings_outlined)));
        await tap(find.byKey(toggle));
      }

      expect(find.text('Real Workspace App'), findsWidgets);
      final savesBeforeDemo = store.saves;
      final readsBeforeDemo = realCredentialReads;
      await switchMode();
      expect(find.text('Demo mode'), findsOneWidget);
      await tap(find.byKey(const ValueKey('trend-metric-downloads')));
      expect(find.text('12,480'), findsOneWidget);
      expect(find.text('Published'), findsAtLeastNWidgets(2));
      expect(find.text('Real Workspace App'), findsNothing);

      await nav('History');
      expect(find.text('Demo Focus Plus Monthly'), findsOneWidget);
      await nav('Overview');
      // El último «Demo Notes» es la cabecera de la app; los de antes son
      // sus borradores pendientes.
      await tap(find.text('Demo Notes').last);
      await nav('Pricing');

      final productKey = find.byKey(const ValueKey('group-subscription'));
      if (find.text('Demo Notes Plus Monthly').evaluate().isEmpty) {
        await tap(productKey);
      }
      await tap(find.text('Demo Notes Plus Monthly'));
      expect(find.text('Regional prices'), findsOneWidget);
      final applyPrice = find.ancestor(
          of: find.textContaining('Apply '),
          matching: find.byWidgetPredicate((widget) => widget is FilledButton));
      expect(tester.widget<FilledButton>(applyPrice).onPressed, isNull);

      Future<void> simulatePrice() async {
        final simulate = find.textContaining(RegExp(r'^Simulate \d+ change'));
        expect(
            tester
                .widget<OutlinedButton>(find.ancestor(
                  of: simulate,
                  matching: find
                      .byWidgetPredicate((widget) => widget is OutlinedButton),
                ))
                .onPressed,
            isNotNull);
        await tap(simulate);
        expect(find.textContaining('Nothing has been sent'), findsOneWidget);
        expect(find.textContaining('Apply would fail'), findsNothing);
        Navigator.of(tester.element(find.byType(AlertDialog))).pop();
        await tester.pumpAndSettle();
      }

      await simulatePrice();
      await tap(find.byKey(const ValueKey('group-iap')));
      await tap(find.text('Demo Notes Plus Lifetime'));
      await simulatePrice();

      await nav('Texts');
      final locale = find.byKey(const ValueKey('locale-header-apple-en-US'));
      final input = find.descendant(
        of: find.byKey(const ValueKey('cell-apple-en-US-appleName')),
        matching: find.byType(TextField),
      );
      if (input.evaluate().isEmpty) {
        // Con tres tiendas, el selector ocupa más y el idioma puede quedar
        // por debajo en ventanas pequeñas.
        await tester.ensureVisible(locale);
        await tester.pumpAndSettle();
        await tap(locale);
      }
      await tester.enterText(input, 'Edited Demo Notes');
      await tester.pumpAndSettle();
      final ctx = tester.element(input);
      final demo = ProviderScope.containerOf(ctx);
      expect(demo.read(localDataProvider).value!.listingDrafts,
          contains('demo-notes'));
      expect(demo.read(ascClientProvider), isNull);
      expect(demo.read(playClientProvider), isNull);
      expect(
          tester
              .widget<FilledButton>(find.byKey(const ValueKey('listing-apply')))
              .onPressed,
          isNull);
      expect(realCredentialReads, readsBeforeDemo);
      expect(store.saves, savesBeforeDemo);

      await switchMode();
      expect(find.text('Demo mode'), findsNothing);
      expect(find.text('Real Workspace App'), findsWidgets);
      expect(store.data.listingDrafts, isEmpty);
      await switchMode();
      final restoredDemo =
          ProviderScope.containerOf(tester.element(find.text('Demo mode')));
      // La demo vuelve a su estado inicial: el borrador de ejemplo, sin
      // el cambio de nombre de antes.
      final restoredDraft = restoredDemo
          .read(localDataProvider)
          .value!
          .listingDrafts['demo-notes']!;
      expect(restoredDraft.edits.keys.map((k) => k.field),
          isNot(contains(ListingField.appleName)));
      expect(tester.takeException(), isNull);
    });
  }
}
