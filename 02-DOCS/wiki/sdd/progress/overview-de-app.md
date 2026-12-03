---
type: progress
title: Progreso — Overview de la app
description: Registro del bucle ASDD de overview-de-app y su cola de decisiones.
tags: [sdd, progress]
timestamp: 2026-12-03T12:30:00Z
topic: sdd
slug: overview-de-app
---

# Progreso — Overview de la app

> Spec: [overview-de-app](../specs/overview-de-app.md) · Modo: autopiloto

## Registro

- 2026-12-03 — `specify`: spec escrita, revisión en frío (5 hallazgos, incorporados), gate PASS.
- 2026-12-03 — `clarify`: sin preguntas que bloqueen; supuestos anotados abajo.
- 2026-12-03 — `plan` + `tasks`: 9 tareas + cierre; T003 y T004 tier 2.
- 2026-12-03 — `analyze`: GATE PASS (6 MEDIUM, 2 LOW, resueltos en plan/tasks).

## T003 — 2026-12-03
- status: complete (pendiente de aprobación humana, tier 2)
- files: packages/store_desk_core/lib/src/data/apple/asc_client.dart, test/data/asc_overview_test.dart
- risk: tier 2 (store-writes path, solo lecturas) — 3 refutadores
- review: ronda 1 → errores tipados de cuerpos ilegibles y 429 probado (f89bc72); ronda 2 → seguridad y corrección limpias, tests: 2 hallazgos (número de reintentos sin fijar, resultado que no es objeto) arreglados en 9064215
- controls: tests ✅ build ✅ security ✅ (sin escrituras, sin credenciales en logs) traceability ✅ (CA-5, CA-6, CA-8, CA-9)
- decision: Q11 (blocking) — aprobación humana tier 2

## T004 — 2026-12-03
- status: complete (pendiente de aprobación humana, tier 2)
- files: packages/store_desk_core/lib/src/data/google/play_client.dart, test/data/play_overview_test.dart
- risk: tier 2 — 3 refutadores
- review: ronda 1 → nombres vacíos/punto rechazados, bordes de edición y paginado cubiertos (b688558); ronda 2 → los tres limpios
- controls: tests ✅ build ✅ security ✅ (bucket con patrón, host fijo, edición siempre borrada, nunca commit) traceability ✅ (CA-5, CA-7, CA-11)
- decision: Q11 (blocking) — aprobación humana tier 2

## T001 — 2026-12-03
- status: complete
- files: packages/store_desk_core/lib/src/core/overview.dart, test/core/overview_test.dart
- risk: tier 1 — 1 revisor
- review: ronda 1 → 5 hallazgos arreglados (3ba7310); ronda 2 → 2 should-fix + 1 nit arreglados (07f557c): fecha de datos cuando ninguna cifra trae dato nuevo; prueba de zona horaria saltada y anunciada con TZ=UTC
- controls: tests ✅ (TZ=Europe/Madrid y TZ=UTC) build ✅ security n/a traceability ✅ (CA-8, CA-9, CA-10, CA-15)

## T002 — 2026-12-03
- status: complete
- red: 9 de 10 pruebas de `test/core/local_data_overview_test.dart` fallaban con los campos sin comportamiento
- green: 13/13 tras implementar y cerrar los dos nits de la revisión
- files: packages/store_desk_core/lib/src/core/local_data.dart, packages/store_desk_core/lib/src/core/overview.dart (`StoreOverview.notLinked`), test/core/local_data_overview_test.dart
- risk: tier 1 — 1 revisor
- review: 2 reportados → 2 nits (pruebas combinadas de unir y separar con borrador y caché) arreglados
- controls: tests ✅ (1040 en total) build ✅ security n/a traceability ✅ (CA-3)

## T005 — 2026-12-03
- status: complete
- red: las pruebas de `test/domain/overview_service_test.dart` fallaban sin `refreshOverview`
- green: 20/20 tras la ronda 1 y el refactor
- files: packages/store_desk_core/lib/src/domain/overview_service.dart, lib/src/domain/overview_service.dart, packages/store_desk_core/lib/store_desk_core.dart, test/domain/overview_service_test.dart
- risk: tier 1 — 1 revisor
- review: ronda 1 → F1-F4 + nits arreglados (915b46a): un fallo del SKU solo afecta a ingresos; la fecha de datos de Google sigue a ingresos si faltan instalaciones; los meses de instalaciones siguen la ventana; sin informes no se pide el SKU (6941a6e)
- controls: tests ✅ build ✅ security ✅ (solo lectura, hosts fijos) traceability ✅ (CA-2, CA-5..CA-11)

## T006 — 2026-12-03
- status: complete
- red: `test/features/overview_provider_test.dart` fallaba sin el proveedor
- green: 14/14
- files: lib/src/features/overview/overview_provider.dart, test/features/overview_provider_test.dart
- risk: tier 1 — 1 revisor
- review: ronda 1 → F1-F5 + nits arreglados (ccf929c, 6941a6e): error del refresco visible; temporizador cancelado al desechar; una app borrada no se guarda ni se muestra; refresco ligado a su build
- controls: tests ✅ build ✅ security n/a traceability ✅ (CA-2, CA-15)

## Decision queue

- [review-after] Q1 — ingresos = ventas brutas estimadas, no lo que cobra Mainel, spec › Points to clarify, clarify
- [review-after] Q2 — ingresos en US$ con los tipos de la tabla de índices de la app, spec › CA-9, clarify
- [review-after] Q3 — puntuación de App Store del escaparate de EE. UU., spec › Points to clarify, clarify
- [review-after] Q4 — puntuación de Google = Total Average Rating del último día, sin número si no viene, spec › Points to clarify, clarify
- [review-after] Q5 — descargas = primeras descargas / instalaciones de usuario, spec › Points to clarify, clarify
- [review-after] Q6 — refresco automático solo si la foto tiene más de una hora, spec › CA-15, clarify
- [review-after] Q7 — sección «Resumen» en español y «Overview» en inglés, spec › Points to clarify, clarify
- [review-after] Q8 — App Store con varias plataformas: publicada si alguna lo está, cifras sumadas, spec › Points to clarify, clarify
- [review-after] Q9 — boceto de la tarjeta escrito por el agente como referencia, spec › What result they get, specify
- [review-after] Q10 — puntuación de App Store por iTunes Lookup (pública de Apple, ya usada para iconos), plan §0, analyze
- [blocking] Q11 — T003 y T004 (tier 2, lecturas de App Store Connect y Google Play): aprobación humana antes de fusionar. Recomendación: aprobar; panel de 3 limpio en ronda 2. Evidencia: commits 93f4314..9064215, este registro.
