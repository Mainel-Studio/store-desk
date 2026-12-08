---
author: Manel Fernandez
branch: feature/ios-target
status: done
---
# Correcciones de la revisión de iOS

## Intent
Corregir los fallos pequeños encontrados al revisar la adaptación a iOS del 8 de diciembre de 2026.

## Scope
Clave de cifrado del `Info.plist` de iOS, errores de lectura y borrado del llavero en iOS, ayuda del botón de Ajustes, README y metadatos de rama de los documentos de iOS. Fuera de alcance: orientación horizontal en iPhone, manifiesto de Xcode Cloud, ficha compartida de App Store Connect, y el cierre de credenciales e interfaz móvil.

## Checklist
- [x] Declarar `ITSAppUsesNonExemptEncryption = false` en iOS, igual que en macOS.
- [x] Convertir los fallos del canal al leer y borrar en iOS en `KeychainException` con solo el código nativo.
- [x] Mostrar el atajo ⌘, solo en macOS.
- [x] Quitar CocoaPods del README: el proyecto usa Swift Package Manager.
- [x] Corregir `branch: main` por `feature/ios-target` en los documentos de iOS y actualizar la evidencia de compilacion-ios.
- [x] Análisis, pruebas y compilación iOS en verde.
- [x] Fijar Swift Package Manager en `pubspec.yaml` (`flutter: config: enable-swift-package-manager: true`) para no depender de la configuración global de cada máquina.

## Evidence
- `flutter analyze`: sin incidencias. Antes del commit, `.claude/skills/flutter/scripts/verify.sh` (formato, `dart analyze --fatal-infos`, `flutter test --coverage`) terminó con «all checks passed».
- CocoaPods: no hay `Podfile` ni referencias a Pods en `ios` ni en `macos`; ambos proyectos enlazan `FlutterGeneratedPluginSwiftPackage`.
- `flutter test`: 1205 pruebas superadas. Incluye pruebas nuevas: lectura y borrado en iOS lanzan `KeychainException` con solo el código nativo (sin el mensaje, que podría contener datos) y con `missing_plugin` si no hay canal. La lista de cuentas de `ios/Runner/AppDelegate.swift` ya se compara con la de Dart, como la de macOS.
- `flutter build ios --simulator --no-pub`: correcto. El `Info.plist` generado contiene `ITSAppUsesNonExemptEncryption = false`.
- La ayuda de Ajustes no tiene prueba automática: `Platform.isMacOS` depende del sistema que ejecuta las pruebas. No se comprobó en un simulador.
- No se ejecutó `rsc risk`: el permiso para ejecutarlo con `npx` fue denegado en esta sesión.
- SwiftPM fijado: en copias aisladas del proyecto, con una configuración global de Flutter que lo desactiva (`XDG_CONFIG_HOME` temporal, sin tocar la del equipo), `flutter build ios --release --config-only --no-codesign` sin la línea ejecutó `pod install` y creó `ios/Podfile`. Con la línea no creó `Podfile` y generó `FlutterGeneratedPluginSwiftPackage`. `flutter build macos --config-only` con la línea tampoco creó `Podfile`. `verify.sh` después del cambio: «all checks passed».

## Pending decisions
- El iPhone solo admite vertical. La especificación de interfaz móvil pide comprobar ambas orientaciones «cuando sea posible». Activar la horizontal sin probar las pantallas es arriesgado: queda pendiente de decisión.

## Next
Decidir la orientación horizontal en iPhone.
