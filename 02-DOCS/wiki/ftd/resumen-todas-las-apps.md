---
author: Manel Fernandez
branch: resumen-todas-apps
status: in-progress
---

# Resumen de todas las apps

**Intención.** Sin app elegida en el selector («Todas las apps») hoy solo se ve la lista de apps.
Manel quiere ver de un vistazo cómo van todas: un listado, una entrada por app, con las mismas
tarjetas por tienda del Resumen de cada app y, encima, el icono y el nombre de la app. Inspiración
lejana: la lista «Todas las apps» de Play Console. Pedido por Manel el 2026-12-03; la spec
`overview-de-app` lo había dejado fuera de alcance (non-goal, no decisión).

**Alcance.**
- Dentro: entrada «Resumen» en la barra lateral cuando no hay app elegida, primera y abierta por
  defecto; «Apps» sigue como segunda entrada, sin cambios. Cada app: icono + nombre (pulsar abre
  la app) y sus tarjetas App Store / Google Play, el mismo componente que el Resumen de la app.
  Al abrir, se pinta lo guardado y se refrescan en segundo plano las apps con foto de más de una
  hora (la regla de CA-15). Botón para refrescar todas.
- Fuera: totales o sumas entre apps (fechas de datos distintas por app y tienda), ordenar o
  filtrar, columnas nuevas, cambios en el Resumen de una app, CLI/MCP.
- Decisiones tomadas por defecto (Manel no las fijó): Resumen primero y por defecto, igual que al
  elegir una app; refresco con la misma regla de una hora que ya existe. Sin apps, la barra solo
  enseña Apps (un Resumen vacío no sirve y el botón «Recuperar apps» vive en Apps). «Volver a las
  apps» desde una app deja «Todas las apps» en la opción donde estaba.
- Riesgo conocido, no resuelto aquí: cada app descarga los mismos resúmenes diarios de ventas de
  Apple (son de toda la cuenta). Con N apps antiguas a la vez son N×30 descargas. Con pocas apps
  cabe en el límite de la API; compartirlas entre apps sería un cambio en la capa de datos.

## Checklist
- [x] Tarjetas del Resumen extraídas a `OverviewCards` público, sin cambio visual — goldens
      `overview-light/dark.png` sin cambios y `overview_page_test` en verde.
- [x] Sin app elegida, la barra muestra Resumen, Apps, Historial; Resumen abierto por defecto —
      test «sin app elegida: Resumen primero y abierto, con cada app».
- [x] Listado: una entrada por app con icono, nombre y sus tarjetas; pulsar el nombre (o Tab +
      Enter) abre la app en su Resumen — tests «pulsar la cabecera…» y «la tecla Tab…».
- [x] Al abrir, solo se refrescan las apps con foto antigua o sin foto; «Actualizar todas» fuerza
      todas; el fallo de una app se ve en su entrada — tests con refresco simulado que anota las
      apps pedidas (59 min no, 61 min y sin foto sí).
- [x] Sin apps: solo Apps en la barra — test «sin apps…»; `apps_flow_test` (CA-12, CA-13) en verde.
- [x] Goldens claro/oscuro `all-apps-overview-*.png`, revisados a ojo.
- [x] Sin apps y en Apps, al llegar las primeras la vista sigue en Apps (hallazgo 1 del revisor)
      — test «sin apps en Apps…», que falla sin el arreglo (comprobado quitándolo).
- [x] `flutter analyze` sin issues y `flutter test` en verde; `rsc risk` tier 1 y un revisor.

## Evidencia
- 2026-12-03: `flutter analyze lib test` → «No issues found!». `flutter test` → «+1150: All tests
  passed!». `dart format --set-exit-if-changed lib test` → 0.
- `rsc risk` → tier 1 (sin rutas de autenticación ni capa de datos).
- Revisor (flutter-reviewer, contexto limpio): aprobado, sin hallazgos altos ni medios. H1 (salto
  a Resumen al llegar las primeras apps) corregido; H2 (N refrescos a la vez) es el riesgo ya
  anotado en Alcance; H3 (un acceso nuevo refresca aunque se esté en Ajustes) igual que el Resumen
  de una app, se deja.
- Tras el arreglo: `flutter analyze` → «No issues found!»; `flutter test` → «+1151: All tests
  passed!»; formato → 0.
- verify (por tarea, antes del commit): `flutter/scripts/verify.sh` → «all checks passed» (format
  0 cambios, `dart analyze --fatal-infos` sin issues, `flutter test --coverage` +1151). Primera
  pasada falló solo en `packages/store_desk_tools` por faltar `pub get` en el worktree nuevo (no
  por este cambio); tras `dart pub get` en verde. Build: `flutter build macos --debug` → «Built
  Store Desk.app». Seguridad: NO-APLICA (sin credenciales, red ni capa de datos tocadas).
  Trazabilidad: cada comportamiento nuevo tiene su línea en el Checklist y su test.
- `apps_flow_test`: dos pruebas actualizadas («lista → ficha → Precios» y «el selector… vuelve a
  todas»), que daban por hecho que sin app se abría la lista; ahora pasan por Apps.

## Next
Commit hecho en `resumen-todas-apps`. Pendiente de Manel: probarlo en la app real y decidir la
fusión en `main`.
