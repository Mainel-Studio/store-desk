import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

/// Registro en memoria que imita una carga con problemas.
class _Store extends LocalStore {
  _Store({this.issue, this.fail = false});
  final LocalLoadIssue? issue;
  final bool fail;
  @override
  LocalLoadIssue? get loadIssue => issue;
  @override
  Future<LocalData> load() async {
    if (fail) throw StateError('disco');
    return const LocalData(apps: [LinkedApp(id: 'a1', name: 'Uno')]);
  }

  @override
  Future<void> save(LocalData d) async {}
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

Future<void> _start(WidgetTester tester, LocalStore store,
    {bool settle = true}) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(store),
      credentialsProvider.overrideWith(_NoCredentials.new),
    ],
    child: const StoreDeskApp(),
  ));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // Ajustes muestra un indicador de carga sin fin si la carga falla.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  testWidgets('las entradas saltadas se avisan con la copia y se cierran',
      (tester) async {
    await _start(
        tester,
        _Store(
            issue: const LocalLoadIssue(
          problem: LocalLoadProblem.skippedEntries,
          backupPath: '/tmp/store_desk.json.bak-1',
          skipped: ['listingDrafts.a2', 'history[0]'],
        )));

    final notice = find.textContaining('Se saltaron 2 entradas dañadas');
    expect(notice, findsOneWidget);
    expect(find.textContaining('listingDrafts.a2, history[0]'), findsOneWidget);
    expect(find.textContaining('/tmp/store_desk.json.bak-1'), findsOneWidget);

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
  });

  testWidgets('un archivo ilegible se avisa con el motivo y la copia',
      (tester) async {
    await _start(
        tester,
        _Store(
            issue: const LocalLoadIssue(
          problem: LocalLoadProblem.unreadable,
          backupPath: '/tmp/store_desk.json.bak-2',
          detail: 'Formato de catálogo no reconocido.',
        )));

    expect(
        find.textContaining('No se pudo leer el archivo de datos locales '
            '(Formato de catálogo no reconocido.)'),
        findsOneWidget);
    expect(find.textContaining('/tmp/store_desk.json.bak-2'), findsOneWidget);
  });

  testWidgets('un error al leer se avisa sin botón de cerrar', (tester) async {
    await _start(tester, _Store(fail: true), settle: false);

    expect(
        find.textContaining('No se pudieron leer los datos locales: '
            'Bad state: disco'),
        findsOneWidget);
    expect(find.text('Cerrar'), findsNothing);
  });

  testWidgets('una carga limpia no muestra aviso', (tester) async {
    await _start(tester, _Store());

    expect(find.textContaining('datos locales'), findsNothing);
  });

  testWidgets('tras un error de carga, editar no deja la app vacía sin aviso',
      (tester) async {
    await _start(tester, _Store(fail: true), settle: false);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(StoreDeskApp)));
    final notifier = container.read(localDataProvider.notifier);

    await expectLater(notifier.mutate((d) => d.copyWith(useStoreFx: false)),
        throwsStateError);
    await expectLater(
        notifier.mutateOrRevert((d) => d.copyWith(useStoreFx: false)),
        throwsStateError);
    await tester.pump();

    expect(container.read(localDataProvider).hasValue, isFalse);
    expect(find.textContaining('No se pudieron leer los datos locales'),
        findsOneWidget);
  });
}
