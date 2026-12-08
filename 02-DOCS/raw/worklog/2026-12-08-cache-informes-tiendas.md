---
type: worklog
title: Worklog — cache-informes-tiendas
date: 2026-12-08
feature: cache-informes-tiendas
---

# Worklog — cache-informes-tiendas (2026-12-08)

Autopiloto en `feature/ios-target`. Origen: el filtro de fechas daba menos descargas que el resumen de 30 días, y a veces 0.

## What we did

- Causa: días que fallaban se perdían sin avisar, la ventana acababa hoy (sin informe publicado) y cada app pedía los mismos días a Apple, lo que provocaba límites.
- `ReportLibrary` en core: copia por cuenta en disco, memoria de sesión, una petición por día, reintento, estados definitivo/provisional/no publicado.
- Resumen y filtro usan la misma biblioteca; las cifras muestran «Datos hasta el X» en lugar de «parcial» cuando solo faltan días no publicados.
- Ajustes: botón «Borrar» por cuenta. iOS: la carpeta se excluye de iCloud por un canal nativo.
- Política de privacidad actualizada.

- Panel de tres refutadores: 5 fallos reales (3 en las cifras) y huecos de pruebas. Arreglados en `34774dc` más pruebas de la segunda revisión.
- Decisión de Manel: la copia antigua se borra al cambiar de cuenta (CA15, `77523b5`).
- Más paneles sobre `54c9933` y `97afdab`: carreras al borrar. Rediseño aprobado por Manel (`d05d935`): cola por cuenta y solo la cuenta actual.
- Unión del arreglo remoto `8f8ec89` (`552f34d`); sus reglas de Google y Apple se llevan a la copia. Pruebas `b68a6fb`.
- Panel sobre `b68a6fb`: el resumen de cada app perdía cobros tardíos (CA6) y la versión de copia descartaba Apple → `add645f`. Huecos de pruebas → `74bec82`, que además evita que un reembolso tape un cobro.
- Panel final sobre `74bec82` registrado; rama subida; PR [Mainel-Studio/store-desk#2](https://github.com/Mainel-Studio/store-desk/pull/2).

## Evidence

verify.sh (1319 tests en `74bec82`), compilación iOS para simulador y `RunnerTests` nativo (en `d0aad40`). Ver la [verificación](../../wiki/sdd/verifications/cache-informes-tiendas-2026-12-08.md).

## Open

Cola `review-after` en el [progreso](../../wiki/sdd/progress/cache-informes-tiendas.md). `rsc risk` sin ejecutar (permiso denegado). Prueba con cuentas reales y en iPhone/iPad físicos pendientes. Detalles menores en la verificación.
