---
author: Manel Fernandez
branch: feature/ios-target
status: done
---
# Compilación para iOS

## Intent
Preparar el proyecto Flutter para compilar para iOS.

## Scope
Configuración nativa y verificación de compilación; la adaptación completa de la interfaz y distribución quedan fuera.

## Checklist
- [x] Generar y configurar el proyecto iOS: proyecto Xcode y metadatos Flutter presentes.
- [x] Comprobar la compilación y registrar sus límites: compilación de simulador y documentación en README.

## Evidence
- El proyecto inicial no contiene directorio `ios`.
- `flutter pub get --enforce-lockfile` recuperó las versiones fijadas.
- `flutter build ios --simulator --no-pub` terminó correctamente y generó `build/ios/iphonesimulator/Runner.app`.
- Al cerrar esta tarea, credenciales e interfaz aún no estaban adaptadas a iOS. Su seguimiento está en [credenciales-ios](credenciales-ios.md) y en el [plan de interfaz móvil](../sdd/plans/interfaz-movil.md). No se ha probado la firma para dispositivos.

## Next
Ninguno en esta tarea; ver los documentos enlazados.
