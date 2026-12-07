---
author: Manel Fernandez
branch: feature/ios-target
status: in-progress
---
# Preparación de iOS en Xcode Cloud

## Intent
Preparar Flutter y las dependencias del target de iOS tras un checkout limpio.

## Scope
Script post-clone de iOS. No cambia macOS, firma, publicación ni los workflows de App Store Connect.

## Checklist
- [x] Preparar Flutter fijado, dependencias del lockfile y archivos generados de Xcode/SwiftPM.
- [x] Verificar sintaxis, modo ejecutable y bootstrap desde una copia limpia.

## Evidence
- Bash validó la sintaxis del script ejecutable.
- En una copia limpia con Xcode 27.2, el script descargó Flutter 3.50.0, resolvió el lockfile sin cambios y generó `Generated.xcconfig` y `FlutterGeneratedPluginSwiftPackage/Package.swift`; salió con código 0.
- RSC 4.2.3, alcance incremental: tier 1 con revisión independiente sin bloqueos. No se ejecutó un archive firmado ni un workflow de Xcode Cloud.

## Next
Probar un primer archive del esquema `Runner` de `ios/Runner.xcworkspace` en Xcode Cloud sin distribución.
