import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/accounts/mcp_server.dart';
import 'package:store_desk/src/providers.dart';

// La barra lateral de la app enseña el estado real del servidor MCP (spec
// mcp-en-ajustes, CA1, CA2, CA4, CA7): verde si atiende, rojo si no puede,
// y nada si está apagado.

class _Store extends LocalStore {
  @override
  Future<LocalData> load() async => const LocalData(language: AppLanguage.es);
  @override
  Future<void> save(LocalData d) async {}
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

class _Fixed extends McpServerController {
  _Fixed(this.s);
  final McpState s;
  @override
  McpState build() => s;
}

Future<void> _pump(WidgetTester tester, McpState s) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_Store()),
      credentialsProvider.overrideWith(_NoCredentials.new),
      mcpServerProvider.overrideWith(() => _Fixed(s)),
    ],
    child: const StoreDeskApp(),
  ));
  await tester.pumpAndSettle();
}

/// La fila «MCP» de la barra lateral: su palabra y el color de su punto.
({String word, Color? dot})? _mcpRow(WidgetTester tester) {
  final label = find.text('MCP');
  if (label.evaluate().isEmpty) return null;
  final row = find.ancestor(of: label, matching: find.byType(Row)).first;
  final texts = tester
      .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
      .map((t) => t.data)
      .where((t) => t != 'MCP');
  final dots = tester
      .widgetList<Container>(
          find.descendant(of: row, matching: find.byType(Container)))
      .map((c) => c.decoration)
      .whereType<BoxDecoration>()
      .where((d) => d.shape == BoxShape.circle);
  return (word: texts.single!, dot: dots.single.color);
}

void main() {
  testWidgets('atendiendo: «MCP» encendido, con el punto verde',
      (tester) async {
    await _pump(tester, const McpState(McpStatus.listening, key: 'k'));
    final row = _mcpRow(tester)!;
    expect(row.word, 'Encendido');
    expect(row.dot, DeskStatus.of(tester.element(find.text('MCP'))).success);
  });

  testWidgets('sin poder atender: «MCP» con error, en rojo', (tester) async {
    await _pump(
        tester,
        const McpState(McpStatus.failed,
            key: 'k', failure: McpFailure.portBusy));
    final row = _mcpRow(tester)!;
    expect(row.word, 'Con error');
    expect(
        row.dot, Theme.of(tester.element(find.text('MCP'))).colorScheme.error);
  });

  testWidgets('apagado: no aparece', (tester) async {
    await _pump(tester, const McpState(McpStatus.off));
    expect(_mcpRow(tester), isNull);
    expect(find.text('App Store'), findsWidgets, reason: 'la barra sí está');
  });
}
