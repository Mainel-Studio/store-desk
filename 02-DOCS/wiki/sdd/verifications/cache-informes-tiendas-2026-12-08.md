---
type: verification
title: Verificación — cache-informes-tiendas — 2026-12-08
description: Veredicto con evidencia de la copia local de informes de App Store y Google Play — controles del stack, compilación iOS, prueba nativa y criterios CA1–CA14.
tags: [sdd, verification]
timestamp: 2026-12-08T09:30:00Z
topic: sdd
slug: cache-informes-tiendas
source_state: 7d30535 + árbol de trabajo (este commit)
---

# Verificación — cache-informes-tiendas — 2026-12-08

Trabajo en la rama `feature/ios-target`, en autopiloto. Spec: [cache-informes-tiendas](../specs/cache-informes-tiendas.md). Plan: [plan](../plans/cache-informes-tiendas.md).

**Veredicto: PASS**, con lectura pendiente de Manel: la cola `review-after` del [progreso](../progress/cache-informes-tiendas.md). Nada en la cola bloquea.

## Controles del stack

- `.claude/skills/flutter/scripts/verify.sh` → formato, `flutter analyze` sin avisos, `flutter test` 1235 tests pasan, «all checks passed».
- `flutter build ios --simulator --no-pub` → `Runner.app` compilada.
- `xcodebuild test -only-testing:RunnerTests` en el simulador iPhone Air → `TEST SUCCEEDED` (incluye `testReportCopyFolderIsExcludedFromBackup`).
- Mutantes en una copia aislada (nunca en el árbol compartido): 3 de 3 rompen las pruebas.

## Comprobaciones de las tareas

- [x] T1 — `ReportLibrary`, almacenes y reglas de vigencia → `test/data/report_library_test.dart` (16 pruebas).
- [x] T2 — Filtro y resumen sobre la biblioteca; `downloadsThrough`/`revenueThrough` → `test/domain/report_cache_flow_test.dart` (6).
- [x] T3 — Proveedor, demo, Ajustes, «Datos hasta» e iCloud → `test/features/report_copy_test.dart` (8) + `RunnerTests`.
- [x] T4 — Política de privacidad (`ftd/store-desk-privacidad.md`) y esta verificación.

## Criterios de aceptación

| CA | Evidencia | Estado |
|---|---|---|
| CA1 | biblioteca: días definitivos no se piden otra vez | ✅ |
| CA2 | flujo: un día por cuenta se pide una vez con varias apps | ✅ |
| CA3 | flujo: día fallido no suma, «parcial», no se guarda y se vuelve a pedir | ✅ |
| CA4 | flujo (404 y 500) + tarjeta «Datos hasta el 6 dic» | ✅ |
| CA5 | flujo: A = 290, B = 150 tras reintento | ✅ |
| CA6 | flujo: resumen de 30 días y filtro coinciden | ✅ |
| CA7 | biblioteca: provisional caduca a los 60 min; mes de Google cerrado no se pide | ✅ |
| CA8 | biblioteca: dos vendedores y dos buckets separados | ✅ |
| CA9 | biblioteca + Ajustes: «Borrar» quita solo esa cuenta | ✅ |
| CA10 | Ajustes: quitar y volver a poner credenciales conserva la copia | ✅ |
| CA11 | biblioteca: entrada dañada se lee como vacía | ✅ |
| CA12 | demo: el proveedor usa memoria, sin disco | ✅ |
| CA13 | `AppReportCacheStore` llama al canal + `RunnerTests` nativo | ✅ |
| CA14 | biblioteca: el JSON no contiene claves; el nombre de carpeta es un hash | ✅ |

## No ejecutado

- `rsc risk` sobre el diff: el permiso lo denegó. El riesgo se tomó del plan (tier 2 en T1–T3).
- Panel de revisión adversarial de tres refutadores: no se lanzó. Hubo autorrevisión y mutantes.
- Prueba con cuentas reales de App Store Connect y Google Play: no se hizo (sin red ni claves en las pruebas).

## Rollback

Revertir el commit de este slug. La copia vive en `Application Support/report_cache`, aparte de `store_desk.json`; se puede borrar sin perder configuración.
