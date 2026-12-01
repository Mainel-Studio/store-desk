---
type: progress
title: Progreso — Precio de la app y tipos de producto separados
description: Registro del bucle ASDD de precio-app-y-tipos, con la cola de decisiones.
tags: [sdd, progress, pricing]
topic: sdd
slug: precio-app-y-tipos
branch: feat/precio-app
---

# Progreso — precio-app-y-tipos

Spec: [../specs/precio-app-y-tipos.md](../specs/precio-app-y-tipos.md) ·
Plan: [../plans/precio-app-y-tipos.md](../plans/precio-app-y-tipos.md) · Rama `feat/precio-app`
(worktree `.worktrees/precio-app`). Modo: autopiloto (Manel, 2026-12-01).

## Registro

- 2026-12-01 — T1–T4 hechas en `b375211`. Evidencia: `dart format` sin cambios, `flutter analyze`
  sin avisos, `flutter test` 476 en verde, `dart test` de `store_desk_tools` 11 en verde.
- 2026-12-01 — `rsc risk --base main`: tier 2 (`store-writes`: `asc_client.dart`,
  `pricing_service.dart`). Panel de tres refuters lanzado (corrección, seguridad, tests).
- 2026-12-01 — Ronda 1 del panel. Los tres aprueban, ninguno bloquea.
  - Corrección (should-fix, *fixed*): la vista previa de CLI/MCP preparaba un plan para una app
    gratuita. Ahora `planChanges` y `preview` rechazan una app no editable, y el catálogo expone
    `state` y `editable`.
  - Seguridad (nit, *fixed*): el mismo bloqueo como defensa en profundidad. Nits *intentional*: ids
    de Apple sin codificar en rutas GET (mismo patrón que IAP, host fijo); `listAppPrice` ya está
    aislado por la captura de errores de `listProducts` (ahora con test).
  - Tests (should-fix, *fixed*): territorio base no USA, selección recordada de una app gratuita
    (mutante comprobado: falla sin la guarda), pantalla de la app de pago (CA-3), error de lectura
    aislado, etiqueta «Sin precio».
  - Nits sin cambio (*intentional*): `appleScheduleId ?? id` (siempre viene relleno desde
    `listAppPrice`); un error no-404 del territorio base se muestra como error de tienda.
- 2026-12-01 — Verificación tras la ronda 1: `dart format` sin cambios, `flutter analyze` sin avisos,
  `flutter test` 483 en verde, `dart test` de `store_desk_tools` en verde. Sin escrituras reales.
- 2026-12-01 — Revisiones de Manel tras ver capturas: bloques App, Productos y Suscripciones bajo la
  columna Precios (`5d3ff68`) y grupos colapsables con un solo grupo abierto (`873fd81`, CA-11).
  `flutter test` 485 en verde. Merge a `main` aprobado por Manel.
- 2026-12-01 — Validación de Manel: el precio de una app de pago de prueba parecía cargar sin fin. Medido
  con la CLI contra la tienda real: 64 s (≈175 territorios paginados a 200, en tandas de 8). Rama
  `fix/precio-app-carga`: cola de hasta 24 lecturas, avance por territorio en pantalla y parada al
  primer fallo. Medido después: 22 s. Revisión de corrección: aprobada; su should-fix (parar al
  primer fallo) corregido con test. `flutter test` 488 en verde.

## Cómo unir la rama (para Manel)

```bash
git -C ~/development/workshop/store_desk merge --no-ff feat/precio-app
```

## Decision queue

- [resolved] Q1 — Merge a main aprobado por Manel el 2026-12-01: «Sí, únela», tier 2 de rsc risk (store-writes), T5
- [review-after] Q2 — Goldens regenerados como referencia de la lista con bloques App, Compras y Suscripciones, test/features/goldens/pricing-*.png, T4
- [review-after] Q3 — Cuerpo de POST /v1/appPriceSchedules según el ejemplo oficial (esquema AppPriceV2InlineCreate sin expandir), plan §1, T2
- [review-after] Q4 — Una app es gratuita si su precio vigente en el territorio base es 0, spec «Points to clarify», T2
- [review-after] Q5 — Puntos de precio de la app leídos por territorio (página máx. 200) sin caché; carga más lenta aceptada, spec «Points to clarify», T2
- [review-after] Q6 — Prueba real contra App Store Connect pendiente de Manel (constitución 14), T5
