---
author: Manel Fernandez
branch: fix/admob-historico-cli
status: review
---
# La CLI y el MCP leen los datos de la app del Mac

## Intent
Que la CLI y el MCP vean el histórico de AdMob y el catálogo actuales de la app del Mac.

## Causa
La app del Mac va en sandbox desde el principio: guarda catálogo e histórico de AdMob en su contenedor
(`~/Library/Containers/com.mainelstudio.store-desk/Data/Library/Application Support/…`). La CLI y el MCP
leían `~/Library/Application Support/com.mainelstudio.store-desk/`, donde solo quedaba un catálogo
viejo (7 de diciembre) y ningún histórico de AdMob.

## Scope
- Una sola función decide la carpeta de datos (`storeDeskSupportDir`): el contenedor de la app si
  existe; dentro de la app, la de siempre (su HOME ya es el contenedor); sin contenedor, la de siempre.
- El catálogo y el histórico de AdMob de la CLI y el MCP la usan.
- Si macOS niega el acceso (permiso de datos de otras apps), el error es `mac_app_data_denied` y dice
  qué hacer, en vez de «catálogo ilegible» o «AdMob sin enlazar».
- Decisión de Manel (opción 1): leer el contenedor y aceptar el permiso de macOS, sin tocar
  entitlements ni firmar la CLI.

## Checklist
- [x] Ruta: tests en `test/core/mac_paths_test.dart` (CLI con contenedor, dentro de la app, sin contenedor).
- [x] Permiso denegado: tests en `test/domain/mac_app_data_denied_test.dart`; dos fallan sin el cambio.
- [x] CLI real desde la sesión de Claude: `apps list` y `ads revenue` devuelven `mac_app_data_denied`
  (aún sin permiso); antes devolvían el catálogo viejo y «sin enlazar».
- [x] `flutter test` 1536 en verde; `dart test` de store_desk_tools 32 en verde; `flutter analyze` limpio.
- [ ] Probado por Manel: con el permiso concedido, `ads revenue` muestra el histórico de AdMob.

## Next
Manel concede el permiso y prueba la CLI; luego PR.
