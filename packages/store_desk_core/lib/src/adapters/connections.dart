import '../application/connections.dart';
import '../core/models.dart';
import '../data/local/ad_history_file.dart' show kAdMobKeychainAccount;

// Las conexiones de Store Desk. Este archivo y los adaptadores son el único
// sitio que nombra cada tienda y cada servicio.

/// App Store Connect.
const appleConnection = ConnectionDescriptor(
  id: 'apple',
  kind: ConnectionKind.store,
  name: 'App Store',
  store: Store.apple,
  secrets: ['apple.issuer', 'apple.keyId', 'apple.p8'],
  capabilities: {
    ConnectionCapability.pricing,
    ConnectionCapability.discounts,
    ConnectionCapability.listing,
    ConnectionCapability.screenshots,
    ConnectionCapability.releases,
    ConnectionCapability.reports,
  },
);

/// Google Play Console.
const googlePlayConnection = ConnectionDescriptor(
  id: 'google',
  kind: ConnectionKind.store,
  name: 'Google Play',
  store: Store.google,
  secrets: ['google.serviceAccount'],
  capabilities: {
    ConnectionCapability.pricing,
    ConnectionCapability.discounts,
    ConnectionCapability.listing,
    ConnectionCapability.screenshots,
    ConnectionCapability.releases,
    ConnectionCapability.reports,
  },
);

/// Microsoft Store (Partner Center). Lo que sabe hacer crece por fases: cada
/// capacidad se apunta aquí cuando su adaptador está hecho.
const microsoftConnection = ConnectionDescriptor(
  id: 'microsoft',
  kind: ConnectionKind.store,
  name: 'Microsoft Store',
  store: Store.microsoft,
  secrets: ['microsoft.credentials'],
  capabilities: {
    ConnectionCapability.reports,
  },
);

/// AdMob: ingresos por anuncios. No es una tienda.
const admobConnection = ConnectionDescriptor(
  id: 'admob',
  kind: ConnectionKind.service,
  name: 'AdMob',
  secrets: [kAdMobKeychainAccount],
  capabilities: {ConnectionCapability.adRevenue},
);

/// Todas, en el orden en que se enseñan.
const kConnections = ConnectionRegistry([
  appleConnection,
  googlePlayConnection,
  microsoftConnection,
  admobConnection,
]);
