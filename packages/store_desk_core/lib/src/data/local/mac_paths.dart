// Dónde guarda sus datos la app de macOS (FTD admob-historico-cli).
//
// La app va en sandbox: todo lo que guarda (catálogo, histórico de AdMob)
// queda en su contenedor. La CLI y el MCP corren fuera y tienen que leer ese
// contenedor; macOS pide una vez permiso para «acceder a datos de otras apps»
// a la app desde la que se lanzan (Terminal, Claude…). Dentro de la app, HOME
// ya es el contenedor.

import 'dart:io';

const kStoreDeskBundleId = 'com.mainelstudio.store-desk';

/// La carpeta `Application Support` de Store Desk para [home]. [exists] dice si
/// una carpeta existe (inyectable en tests).
String storeDeskSupportDir(String home, {bool Function(String path)? exists}) {
  final isDir = exists ?? (p) => Directory(p).existsSync();
  final root = home.endsWith('/') ? home.substring(0, home.length - 1) : home;
  const tail = 'Library/Application Support/$kStoreDeskBundleId';
  final container = '$root/Library/Containers/$kStoreDeskBundleId';
  // Dentro de la app: HOME es «…/Containers/<app>/Data».
  if (root.endsWith('/Library/Containers/$kStoreDeskBundleId/Data')) {
    return '$root/$tail';
  }
  if (isDir(container)) return '$container/Data/$tail';
  return '$root/$tail';
}

/// Lo mismo con el HOME de este proceso.
String storeDeskSupportDirForThisUser() =>
    storeDeskSupportDir(Platform.environment['HOME'] ?? '');

/// Si [e] es macOS negando el acceso a los datos de otra app (EPERM).
bool isMacAppDataDenied(Object e) =>
    e is FileSystemException && e.osError?.errorCode == 1;

/// Explica qué hacer cuando macOS no deja leer los datos de Store Desk.
const kMacAppDataDeniedHelp =
    'macOS no deja leer los datos de Store Desk. Acepta el aviso de acceder a '
    'datos de otras apps o, si no sale, activa «Acceso total al disco» en '
    'Ajustes del Sistema → Privacidad y seguridad para la app desde la que '
    'lanzas la CLI o el MCP (Terminal, Claude…) y vuelve a abrirla.';
