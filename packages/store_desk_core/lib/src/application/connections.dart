import '../core/models.dart';

// Registro de conexiones: las tiendas y los servicios con los que habla
// Store Desk, descritos con datos. Lo que tiene que saber «qué conexiones
// hay» (el llavero, la lista de cuentas, la barra lateral) recorre el
// registro en vez de nombrar cada una. Añadir una conexión es escribir su
// descriptor en `adapters/` y apuntarlo en `kConnections`.

/// Tienda (publica apps y vende) o servicio (aporta datos, como AdMob).
enum ConnectionKind { store, service }

/// Lo que una conexión sabe hacer. Una pantalla pregunta por la capacidad,
/// no por el nombre de la conexión.
enum ConnectionCapability {
  pricing,
  discounts,
  listing,
  screenshots,
  releases,
  reports,
  adRevenue,
}

/// Una conexión, descrita sin código de su API.
class ConnectionDescriptor {
  const ConnectionDescriptor({
    required this.id,
    required this.kind,
    required this.name,
    required this.secrets,
    required this.capabilities,
    this.store,
  }) : assert((kind == ConnectionKind.store) == (store != null),
            'una tienda lleva su `store`; un servicio, no');

  /// Identificador estable: no se traduce ni cambia entre versiones.
  final String id;
  final ConnectionKind kind;

  /// Nombre propio, igual en todos los idiomas («App Store», «AdMob»).
  final String name;

  /// Cuentas del llavero donde vive su credencial. La credencial no está en
  /// ningún otro sitio.
  final List<String> secrets;

  final Set<ConnectionCapability> capabilities;

  /// La tienda del dominio, si es una tienda.
  final Store? store;

  bool can(ConnectionCapability capability) =>
      capabilities.contains(capability);
}

/// Las conexiones que existen, en el orden en que se enseñan.
class ConnectionRegistry {
  const ConnectionRegistry(this.all);

  final List<ConnectionDescriptor> all;

  Iterable<ConnectionDescriptor> get stores =>
      all.where((c) => c.kind == ConnectionKind.store);

  Iterable<ConnectionDescriptor> get services =>
      all.where((c) => c.kind == ConnectionKind.service);

  /// La conexión con ese id, o null.
  ConnectionDescriptor? byId(String id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// La conexión de una tienda del dominio.
  ConnectionDescriptor of(Store store) =>
      all.firstWhere((c) => c.store == store);

  Iterable<ConnectionDescriptor> having(ConnectionCapability capability) =>
      all.where((c) => c.can(capability));

  /// Todas las cuentas del llavero que usan las conexiones.
  List<String> get secrets => [for (final c in all) ...c.secrets];
}
