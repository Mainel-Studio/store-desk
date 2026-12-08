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

## Evidence

verify.sh (1235 tests), compilación iOS para simulador, `RunnerTests` nativo. Ver la [verificación](../../wiki/sdd/verifications/cache-informes-tiendas-2026-12-08.md).

## Open

Cola `review-after` en el [progreso](../../wiki/sdd/progress/cache-informes-tiendas.md). `rsc risk` sin ejecutar (permiso denegado).
