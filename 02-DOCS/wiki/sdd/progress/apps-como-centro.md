---
type: progress
title: Progreso — Store Desk centrado en las apps
topic: sdd
slug: apps-como-centro
---

# Progreso — Store Desk centrado en las apps

> Spec: [apps-como-centro](../specs/apps-como-centro.md) · Modo: autopiloto (Manel, 2026-11-29)

## Decision queue

| Id | Tipo | Qué se supuso | Dónde | Estado |
|----|------|---------------|-------|--------|
| DQ-1 | review-after | Unir a mano conserva id, nombre y ajustes de la app de origen y junta precios base. | spec, Behaviour «Unir a mano», CA-7 | pendiente |
| DQ-2 | review-after | Separar: la app nueva se lleva los precios base de Google y una copia de los ajustes. | spec, «Separar», CA-8 | pendiente |
| DQ-3 | review-after | Se mantiene reabrir la última app y producto (fase 4); sin app recordada se abre la lista en vez de la primera app. | spec, CA-15 | pendiente |
| DQ-4 | review-after | Quitar una app conserva su historial; separar lo deja en la original. | spec, CA-13 | pendiente |
| DQ-5 | review-after | No se leyó la página oficial de configuración del servicio de informes de Google. El error debe bastar para activarlo. | spec, CA-9 | pendiente |
| DQ-6 | review-after | Sin referencia visual aprobada: capturas de la lista y de la ficha para que Manel las confirme. | spec, «What result they get» | pendiente |

## Ledger

| Tarea | Estado | Evidencia |
|-------|--------|-----------|
| T1 | hecho, pendiente de revisión tier 2 | `flutter test test/data/` 119 verdes; rojo previo: `play_list_apps_test.dart` no cargaba sin `listApps` |
| T2 | hecho | `flutter test test/domain/app_catalog_test.dart` 25 verdes; rojo previo: no existía `app_catalog.dart` |
| T3 | hecho | `remember_selection_test.dart`: 2 rojos (sin app recordada / volver a la lista) → verdes; `test/domain/` 125 verdes |
| T4 | hecho | `test/features/apps_flow_test.dart` + `app_smoke_test.dart` 8 verdes; corregido desbordamiento de la fila de unión |
| T5 | hecho · OK de Manel al tier 2 (2026-11-30: «si, haz el commit») | 2026-11-30: tres refuters. Seguridad: sin hallazgos. Corrección: 0 graves, 4 menores. Tests: 14 de 21 mutantes muertos, 3 vivos + 1 equivalente. Ronda 1 arreglada con tests: token de página repetido (era bucle infinito, test rojo), paquete vacío, `alreadyAdded` y `canMerge` fijados, unir/separar sobre datos del momento, guardado de precios descartado tras separar. Verify: format 0 cambios · analyze 0 avisos · `flutter test` 335 verdes. |

## Notas

- Durante la implementación otra sesión fusionó T007 de descuentos en `main` (`5bee6d4`). Sus
  registros (`AppleDiscountRecord`) van por id de IAP, no por id de app: unir, separar o quitar
  apps no los afecta. Los 332 tests incluyen los suyos.
- Fuera de alcance (refuter de seguridad, código previo): `AscClient._get` sigue `links.next` sin
  comprobar el host. Mejora aparte, no se toca aquí.
