---
author: Manel Fernandez
branch: main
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
- No se ha validado el funcionamiento en iOS: las credenciales utilizan implementaciones de escritorio y la interfaz no está adaptada a móvil. No se ha probado la firma para dispositivos.

## Next
Adaptar credenciales e interfaz antes de usar o distribuir la app en iOS.
