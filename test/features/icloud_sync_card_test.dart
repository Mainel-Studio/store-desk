import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/accounts/icloud_sync_card.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';

// «Sincronizar claves con iCloud» (Manel, 2026-12-19): apagada por defecto,
// avisa de lo que pasa antes de cambiar y no cambia nada si se cancela.

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

late List<bool> _writes;

Future<void> _pump(WidgetTester tester,
    {bool initial = false, bool fail = false}) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _writes = [];
  var stored = initial;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      icloudSyncStoreProvider.overrideWithValue((
        read: () async => stored,
        write: (on) async {
          _writes.add(on);
          if (fail) throw Exception('keychain_sync_failed');
          stored = on;
        },
      )),
      credentialsProvider.overrideWith(_NoCredentials.new),
    ],
    child: MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: const Locale('es'),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: IcloudSyncCard()),
    ),
  ));
  await tester.pumpAndSettle();
}

bool _switchValue(WidgetTester tester) =>
    tester.widget<Switch>(find.byType(Switch)).value;

void main() {
  testWidgets('apagada por defecto: claves solo en este dispositivo',
      (tester) async {
    await _pump(tester);
    expect(find.text('Sincronizar claves con iCloud'), findsOneWidget);
    expect(find.text('Las claves están solo en este dispositivo.'),
        findsOneWidget);
    expect(_switchValue(tester), isFalse);
  });

  testWidgets('activar avisa de permisos compartidos y cuentas distintas',
      (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('¿Sincronizar las claves con iCloud?'), findsOneWidget);
    expect(find.textContaining('con los mismos permisos'), findsOneWidget);
    expect(find.textContaining('crea cuentas distintas'), findsOneWidget);
    expect(find.textContaining('se borrarán las de este'), findsOneWidget);
    expect(_writes, isEmpty, reason: 'nada cambia hasta confirmar');
    await tester.tap(find.text('Sincronizar'));
    await tester.pumpAndSettle();
    expect(_writes, [true]);
    expect(_switchValue(tester), isTrue);
    expect(find.textContaining('Llavero de iCloud y las usan'), findsOneWidget);
  });

  testWidgets('cancelar no cambia nada', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(_writes, isEmpty);
    expect(_switchValue(tester), isFalse);
  });

  testWidgets('desactivar avisa de que los otros dispositivos las pierden',
      (tester) async {
    await _pump(tester, initial: true);
    expect(_switchValue(tester), isTrue);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('¿Dejar de sincronizar las claves?'), findsOneWidget);
    expect(find.textContaining('dejarán de tenerlas'), findsOneWidget);
    await tester.tap(find.text('Dejar de sincronizar'));
    await tester.pumpAndSettle();
    expect(_writes, [false]);
    expect(_switchValue(tester), isFalse);
  });

  testWidgets('si falla, avisa y el interruptor sigue como estaba',
      (tester) async {
    await _pump(tester, fail: true);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sincronizar'));
    await tester.pumpAndSettle();
    expect(_writes, [true]);
    expect(
        find.text('No se pudo cambiar la sincronización. '
            'Las claves siguen como estaban.'),
        findsOneWidget);
    expect(_switchValue(tester), isFalse);
  });

  test('no existe en Windows ni en el modo demo', () {
    final demo = ProviderContainer(overrides: [
      demoControlsProvider.overrideWithValue((active: true, change: (_) {})),
    ]);
    addTearDown(demo.dispose);
    expect(demo.read(icloudSyncSupportedProvider), isFalse);
  });
}
