---
type: progress
title: Progreso — tablas-ppa-fx
description: Registro del bucle de implementación y cola de decisiones.
tags: [sdd, progress]
timestamp: 2026-12-02T12:45:00Z
topic: sdd
slug: tablas-ppa-fx
---

# Progreso — tablas-ppa-fx

Modo: piloto automático (Manel, 2026-12-02). Rama `feat/tablas-ppa-fx`, worktree `.worktrees/tablas-ppa-fx`.

## Tareas

### T1 + T2 — modelo y cálculo (hechas juntas: los tests de T1 no compilaban sin recablear el dominio)

- Riesgo: `rsc risk --base main` → tier 2 (`pricing_service.dart`, escrituras a tiendas).
- Revisión: panel de tres (corrección, seguridad, tests) sobre `6405e74`, ronda 1 de 3. 11 hallazgos (L1–L11).
  - Arreglados: NaN/infinito en el CSV y en el JSON (L1, L3), la integrada elegida por una app daba la por defecto (L2), la vista previa de CLI/MCP rechazaba las apps con tabla (L4), y los tests que faltaban (L6–L10).
  - Aparcado: L5, aviso de valores lejanos a los de fábrica → Q7.
  - Intencional: L11, la igualdad CA-9 la cubren además los tests `compute_rows*` adaptados.
- Controles: tests `flutter test test/core test/domain` → 323 pasan. El test de L4 falla sin el arreglo (comprobado). Build de la app: todavía no compila (T3/T4 pendientes). Seguridad: sin secretos ni red en el diff. Trazabilidad: CA-1..9, 11 (modelo), 12 (parser), 13.

### T3 + T4 — Ajustes › Tablas, selector en Precios, historial

- Riesgo: `rsc risk` sobre los archivos de `649527c` → tier 1. Un revisor de contexto limpio (Flutter), ronda 1 de 3. 6 hallazgos (L12–L17).
  - Arreglados: el guardado con pausa de la versión de regiones se completa al cerrar (L12; en la app Ajustes no se desmonta, así que no se perdía, pero queda cubierto); comprobaciones `mounted` tras cada `await` (L13); importar no mezcla si se cambió de tabla mientras tanto (L14).
  - Intencional: L15, cambiar de tabla descarta lo no guardado; la spec dice «nada se guarda hasta pulsar Guardar».
  - Falso: L16, el desbordamiento en ventana estrecha. El test «Tablas cabe en una ventana estrecha» (720 px) pasa también con los anchos fijos de antes: el `Wrap` ya encoge a sus hijos. Queda como guarda.
  - Aparcado: L17, `ref.read` tras aplicar sin `mounted`; ya existía antes de esta rama → Q8.
- CSV: la mezcla pasó a una función pura del núcleo (`mergeRateLines`) con test; el selector de archivos en sí no se prueba (necesitaría otra dependencia de desarrollo).
- Controles: verify completo verde (format, analyze sin avisos, tests). Tests de widgets: `test/features/rate_tables_ui_test.dart` (CA-3, 4, 7, 8, 10, 11, nueva/duplicar, versión de regiones). Captura nueva `settings-tables-light`; `pricing-*` y `settings-light` regeneradas y revisadas a ojo.

### Cierre

- Gate en `f716b8f`: format, analyze sin avisos, 561 tests. `main` no ha avanzado (`e0b899a`). Registro: `verifications/tablas-ppa-fx-2026-12-02.md` → PASS.
- Revisión de cierre (rama entera contra la spec): todos los CA con evidencia. Hallazgos L18–L22 arreglados: un guardado fallido ahora deja la tabla como estaba; se borraron las imágenes de goldens fallidos que se habían colado; el test CA-10 comprueba la columna PPA; Precios no vuelve a guardar una tabla borrada; guardar solo el nombre lo dice.
- Ledger: 22 hallazgos, 0 abiertos.

## Fusionado

- 2026-12-02: Manel aprobó el merge («Yes, merge it»). `main` avanzó en fast-forward hasta `db30b69`; gate en main verde (analyze sin avisos, 561 tests).

## Aparcado para Manel (tier 2) — resuelto

La rama toca `pricing_service.dart` (cálculo de lo que se escribe en las tiendas), así que el merge necesita tu aprobación. No hay remoto: la rama queda guardada, sin fusionar.

**Qué cambia, en corto:** puedes tener varias tablas de índices y tipos de cambio, con versiones fechadas. Se gestionan en Ajustes › Tablas. Cada app elige la suya en Precios (o sigue la predeterminada). El Historial anota la tabla y la versión usadas al aplicar. Tus valores editados de antes pasan a la tabla «Personalizada», que queda como predeterminada: los precios propuestos no cambian.

**Para fusionar** (desde la carpeta principal del repo, en `main`):

```bash
git merge --ff-only feat/tablas-ppa-fx
```

**Abiertos para después** (no bloquean): Q1–Q8 abajo.

## Decision queue

- [review-after] Q1 — una app sigue siempre la última versión de su tabla, spec › Points to clarify, T1
- [review-after] Q2 — una tabla guarda solo las diferencias con fábrica, spec › Points to clarify, T1
- [review-after] Q3 — CSV `CÓDIGO;valor`, un archivo por tipo de dato, importar mezcla, spec › Behaviour, T3
- [review-after] Q4 — la sección Tablas vive en Ajustes y General pierde los editores, spec › Points to clarify, T3
- [review-after] Q5 — valores migrados como «Personalizada» / «Ajustes anteriores», spec › Points to clarify, T1
- [review-after] Q6 — la referencia de «Qué resultado obtiene» la escribió el agente en piloto automático, spec › What result they get, T3/T4
- [review-after] Q7 — no se avisa de un índice o tipo de cambio muy lejano al de fábrica (posible error al teclear); los límites del cálculo y la confirmación humana acotan el daño, hallazgo L5 del panel, T2
  - Resuelto 2026-12-02: aviso al guardar una PPP con valores lejanos a fábrica (`02-DOCS/wiki/ftd/ppp-far-values.md`).
- [review-after] Q8 — tras aplicar, `ref.read` sin comprobar `mounted` podría perder la entrada del historial si la página se cierra a mitad; ya existía antes de esta rama, hallazgo L17, T4
  - Resuelto 2026-12-02: el historial se guarda aunque Precios se cierre a mitad de aplicar (`02-DOCS/wiki/ftd/apply-history-survives-close.md`).
