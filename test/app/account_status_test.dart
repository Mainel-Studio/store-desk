import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Cuentas en la barra lateral (FTD admob-ignorar-apps): AdMob solo aparece si
// está conectada; verde si funciona, rojo si la última sincronización falló.

const _admob = AdMobCredentials(
    clientId: 'c', clientSecret: 's', refreshToken: 'r', publisherId: 'pub-1');

void main() {
  test('sin AdMob conectada, no hay fila de AdMob', () {
    final rows = accountStatusRows(const Credentials(), admobFailed: false);
    expect(rows.map((r) => r.label), ['App Store', 'Google Play']);
  });

  test('AdMob conectada y sin error: fila en verde', () {
    final rows =
        accountStatusRows(const Credentials(admob: _admob), admobFailed: false);
    expect(rows.last.label, 'AdMob');
    expect(rows.last.state, AccountState.connected);
  });

  test('AdMob conectada con error en la última sincronización: en rojo', () {
    final rows =
        accountStatusRows(const Credentials(admob: _admob), admobFailed: true);
    expect(rows.last.state, AccountState.failing);
  });

  test('las tiendas siguen como antes: conectada o sin conectar', () {
    final rows = accountStatusRows(const Credentials(), admobFailed: true);
    expect(rows.map((r) => r.state),
        [AccountState.notConnected, AccountState.notConnected]);
  });
}
