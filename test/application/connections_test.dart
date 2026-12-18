import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/credential_writer.dart';
import 'package:store_desk/src/features/accounts/accounts_page.dart';
import 'package:store_desk_core/store_desk_core.dart';

// El registro de conexiones: una sola lista dice qué tiendas y servicios
// hay, y el llavero, Cuentas y la barra lateral salen de ella.

void main() {
  test('cada conexión tiene un id único y su credencial en el llavero', () {
    final ids = [for (final c in kConnections.all) c.id];
    expect(ids.toSet(), hasLength(ids.length));
    for (final c in kConnections.all) {
      expect(c.secrets, isNotEmpty, reason: c.id);
      expect(kConnections.byId(c.id), same(c));
    }
    expect(kConnections.secrets.toSet(), hasLength(kConnections.secrets.length),
        reason: 'dos conexiones no comparten cuenta del llavero');
    expect(kConnections.byId('microsoft'), same(microsoftConnection));
  });

  test('cada tienda del dominio tiene exactamente una conexión', () {
    for (final store in Store.values) {
      final found = kConnections.stores.where((c) => c.store == store);
      expect(found, hasLength(1), reason: '$store');
      expect(kConnections.of(store).name, store.label);
    }
    expect(kConnections.stores.length, Store.values.length);
  });

  test('un servicio no es una tienda: AdMob solo aporta anuncios', () {
    expect(admobConnection.kind, ConnectionKind.service);
    expect(admobConnection.store, isNull);
    expect(
        kConnections.having(ConnectionCapability.adRevenue), [admobConnection]);
    expect(kConnections.having(ConnectionCapability.pricing),
        [appleConnection, googlePlayConnection]);
    expect(admobConnection.can(ConnectionCapability.pricing), isFalse);
  });

  test('el llavero acepta las cuentas del registro y la clave del MCP', () {
    expect(CredentialWriter.accounts,
        [...kConnections.secrets, CredentialWriter.mcpKey]);
    // Los nombres con los que la app lee son los del registro.
    expect(appleConnection.secrets, [
      CredentialWriter.appleIssuer,
      CredentialWriter.appleKeyId,
      CredentialWriter.applePem,
    ]);
    expect(
        googlePlayConnection.secrets, [CredentialWriter.googleServiceAccount]);
    expect(admobConnection.secrets, [CredentialWriter.admobCredentials]);
    expect(
        microsoftConnection.secrets, [CredentialWriter.microsoftCredentials]);
  });

  test('toda conexión del registro tiene su tarjeta en Cuentas, en orden', () {
    expect([for (final ui in kConnectionUis) ui.connection], kConnections.all);
  });
}
