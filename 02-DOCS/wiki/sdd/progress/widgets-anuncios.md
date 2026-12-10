---
type: progress
slug: widgets-anuncios
branch: feature/widget-anuncios
---

# Progreso — widgets-anuncios

## Ledger

- 2026-12-10 — spec escrita y aprobada en autopilot; plan con T1–T7.

- 2026-12-10 — T1 `adEarningsBySpan` (anuncios del portafolio por tramo) — commit 90a4fab — `flutter test test/domain/ad_revenue_test.dart`: 22 pasan (3 nuevos, primero en rojo)
- 2026-12-10 — T2 resumen del widget con `ads`, `adsUnconverted` y `ads: true` (CA1–CA6) — commit b6fbf50 — `flutter test test/domain/widget_snapshot_test.dart test/domain/ad_revenue_test.dart`: 30 pasan (7 nuevos; CA1 cuadra con `adsPortfolioTotal`)
- 2026-12-10 — T3 la app pasa AdMob al resumen (abierta y en el refresco) — commit a4e3d64 — `flutter test test/widget_bridge_test.dart`: 9 pasan (2 nuevos)
- 2026-12-10 — T4 iOS trae AdMob (histórico propio, automático, Asociar, Actualizar; se quita «se traen desde el Mac») — commit 37e08bc — `flutter test test/features/admob_windows_test.dart test/features/admob_auto_refresh_test.dart test/features/admob_card_test.dart test/features/admob_association_test.dart`: 43 pasan; `flutter analyze` limpio en esos archivos
- 2026-12-10 — T5 refresco en segundo plano trae AdMob dentro de los 25 s — commit 0f8b86e — `flutter test test/widget_bridge_test.dart test/features/admob_auto_refresh_test.dart`: 22 pasan (3 nuevos)
- 2026-12-10 — T6 widget Swift: lectura de `ads`, suma del periodo y del anterior, tres cifras (fila en mediano, columna en pequeño), «Anuncios» en el catálogo — commit bfc8013 — `xcrun swiftc -typecheck` macOS e iOS simulador: sin errores; `flutter build macos --debug`: OK (incluye StoreDeskWidget.appex); `flutter build ios --simulator --debug --no-codesign`: OK (incluye StoreDeskWidget.appex). Sin tests unitarios de Swift.
- 2026-12-10 — cierre de implementación: `flutter analyze` sin incidencias; `flutter test` completo: 1522 pasan; `npx @ericrisco/rsc risk --base main`: tier 1, 1 revisor, sin aprobación humana. Pendiente: revisor de tier 1 (no lanzado), T7 (prueba manual de Manel en Mac y iPhone) y la verificación de la descarga real de AdMob en iOS con la compilación de iOS.

- 2026-12-10 — T7 (parcial): Manel prueba el widget en el Mac: «Se ve bien». iPhone pendiente (instalar en el dispositivo, importar credencial, añadir widget).

## Decision queue

- [review-after] Q1 — referencia del widget escrita por el agente (mediano en fila, pequeño en columna), spec «What result they get», T6 — confirmada en el Mac por Manel el 2026-12-10 («Se ve bien»); falta el iPhone
- [review-after] Q2 — sin marca «estimado» en el widget, spec «Points to clarify», T6
- [review-after] Q3 — iOS también ofrece «Asociar apps»; sus asociaciones e ignoradas viven en el iPhone (no se copian del Mac), plan §3, T4
- 2026-12-10 — revisión tier 1 (flutter-reviewer): 2 hallazgos corregidos. (1) iPhone bloqueado: el refresco de fondo ya no reescribe el widget sin poder leer el Llavero (test en `test/widget_bridge_test.dart`). (2) Swift: la cobertura del periodo anterior y «Datos hasta» solo cuentan tramos de tiendas; comprobado con un programa Swift aparte que falla con el fichero anterior y pasa con el arreglo. Pendiente visual: que el widget pequeño quepa con las tres cifras y el pie completo (prueba de Manel).
