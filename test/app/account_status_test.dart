import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/features/accounts/mcp_server.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Cuentas en la barra lateral (FTD admob-ignorar-apps): AdMob solo aparece si
// está conectada; verde si funciona, rojo si la última sincronización falló.

const _admob = AdMobCredentials(
    clientId: 'c', clientSecret: 's', refreshToken: 'r', publisherId: 'pub-1');

void main() {
  test('sin AdMob conectada, no hay fila de AdMob', () {
    final rows = accountStatusRows(const Credentials());
    expect(rows.map((r) => r.label), ['App Store', 'Google Play']);
  });

  test('AdMob conectada y sin error: fila en verde', () {
    final rows = accountStatusRows(const Credentials(admob: _admob));
    expect(rows.last.label, 'AdMob');
    expect(rows.last.state, AccountState.connected);
  });

  test('AdMob conectada con error en la última sincronización: en rojo', () {
    final rows =
        accountStatusRows(const Credentials(admob: _admob), failing: {'admob'});
    expect(rows.last.state, AccountState.failing);
  });

  test('Microsoft Store solo sale si está conectada', () {
    expect(
        accountStatusRows(const Credentials(
                microsoft: MicrosoftCredentials('t', 'c', 's')))
            .map((r) => r.label),
        ['App Store', 'Google Play', 'Microsoft Store']);
  });

  test('las tiendas siguen como antes: conectada o sin conectar', () {
    final rows = accountStatusRows(const Credentials(), failing: {'admob'});
    expect(rows.map((r) => r.state),
        [AccountState.notConnected, AccountState.notConnected]);
  });

  group('servidor MCP (spec mcp-en-ajustes)', () {
    List<String> labels(McpStatus s) =>
        accountStatusRows(const Credentials(), mcp: s)
            .map((r) => r.label)
            .toList();

    test('apagado, en la demo o arrancando: no aparece', () {
      for (final s in [McpStatus.off, McpStatus.demo, McpStatus.starting]) {
        expect(labels(s), isNot(contains('MCP')), reason: '$s');
      }
    });

    test('atendiendo: en verde; sin poder atender: en rojo', () {
      final ok =
          accountStatusRows(const Credentials(), mcp: McpStatus.listening);
      expect(ok.last, (label: 'MCP', state: AccountState.serving));
      final bad = accountStatusRows(const Credentials(), mcp: McpStatus.failed);
      expect(bad.last, (label: 'MCP', state: AccountState.failing));
    });
  });
}
