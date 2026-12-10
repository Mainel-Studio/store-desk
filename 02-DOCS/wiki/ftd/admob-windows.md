---
author: Manel Fernandez
branch: feature/admob-windows
status: done
merged: 2026-12-10
pr: #14
---
# AdMob en Windows

## Intent
Enlazar AdMob y traer sus ingresos también en Windows, como en el Mac.

## Scope
Abrir el navegador del sistema en Windows, guardar el histórico de AdMob en la carpeta de datos de la app y dejar enlazar en Windows. macOS e iOS no cambian. La CLI y el MCP siguen leyendo la copia del Mac.

## Checklist
- [x] Navegador: `rundll32 url.dll,FileProtocolHandler <url>` en Windows, sin shell; `/usr/bin/open` en macOS.
- [x] Histórico en Windows en la carpeta de datos de la app (`AppReportCacheStore`), publisher leído del almacén de credenciales de Windows.
- [x] Enlazar y traer histórico en macOS y Windows; iOS sigue importando desde el Mac.
- [ ] Probar el enlace real en un equipo Windows.

## Evidence
- `test/features/admob_windows_test.dart`: 4 tests, vistos en rojo (símbolos sin definir) y luego en verde.
- `flutter test`: 1465 pasan. `flutter analyze`: sin avisos. `rsc risk`: tier 1.

## Next
Fusionado en main el 2026-12-10 (2ec0f03).
