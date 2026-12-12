import 'dart:io';

/// Si [e] es macOS negando el acceso a los datos de otra app (EPERM).
bool isMacAppDataDenied(Object e) =>
    e is FileSystemException && e.osError?.errorCode == 1;

/// Explica qué hacer cuando macOS no deja leer los datos de Store Desk.
const kMacAppDataDeniedHelp =
    'macOS no deja leer los datos de Store Desk. Acepta el aviso de acceder a '
    'datos de otras apps o, si no sale, activa «Acceso total al disco» en '
    'Ajustes del Sistema → Privacidad y seguridad para la app desde la que '
    'lanzas la CLI o el MCP (Terminal, Claude…) y vuelve a abrirla.';
