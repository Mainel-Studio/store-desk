---
type: verification
title: Verificación — tablas-ppa-fx — 2026-12-02
description: Veredicto con evidencia de las tablas de índices y tipos de cambio con versiones — gate de Flutter, comprobaciones de tareas y criterios de aceptación.
tags: [sdd, verification]
timestamp: 2026-12-02T15:00:00Z
topic: sdd
slug: tablas-ppa-fx
source_state: f716b8f (clean)
---

# Verificación — tablas-ppa-fx — 2026-12-02

Rama `feat/tablas-ppa-fx` sobre `main` en `e0b899a`. `main` no ha avanzado desde que se abrió la rama, así que el gate se corrió sobre el estado que se fusionaría.

## Gate del stack

- `bash .claude/skills/flutter/scripts/verify.sh` en `f716b8f` → PASS:
  - `dart format`: sin cambios.
  - `dart analyze --fatal-infos`: «No issues found!».
  - `flutter test --coverage`: 561 tests pasan.

## Comprobaciones de las tareas

- [x] T1 — `flutter test test/core/rate_tables_test.dart` verde (26 tests).
- [x] T2 — `flutter test test/domain` verde, con la igualdad CA-9 y la vista previa CA-13 (`rate_table_pricing_test.dart`, `local_preview_test.dart`).
- [x] T3 — tests de widgets de Tablas verdes (`test/features/rate_tables_ui_test.dart`); `l10n_test` verde.
- [x] T4 — test de widget del selector (CA-10) y del historial, al aplicar y al mostrar (CA-11), verdes.

## Criterios de aceptación

- [x] CA-1 — `rate_tables_test`: «valores editados pasan a «Personalizada» v1», «basta con haber editado solo índices o solo tipos de cambio».
- [x] CA-2 — `rate_tables_test`: «sin valores editados solo existe la integrada».
- [x] CA-3 — núcleo («crea la versión 2 y conserva la 1», «cambiar solo un tipo de cambio…») y UI («CA-3/CA-4: guardar crea la v2»).
- [x] CA-4 — núcleo («guardar sin cambios no crea versión») y UI (mismo test).
- [x] CA-5 — `rate_table_pricing_test` y `rate_tables_test` «CA-5».
- [x] CA-6 — `rate_table_pricing_test` y `rate_tables_test` «CA-6».
- [x] CA-7 — núcleo (solo se reinician las apps de esa tabla) y UI (la confirmación nombra la app).
- [x] CA-8 — núcleo (lanza error) y UI (sin Guardar, Borrar ni Importar; editores de solo lectura).
- [x] CA-9 — `rate_table_pricing_test` «CA-9» y los tests `compute_rows*` adaptados.
- [x] CA-10 — UI: la columna PPA de Jordania pasa a 0.31, `rateTableId` queda guardado en la app, ningún PATCH.
- [x] CA-11 — núcleo (JSON, entradas antiguas sin tabla) y UI (aplicar con la tienda falsa anota «Banco Mundial», v2; el Historial muestra «Tabla: Banco Mundial · v2»).
- [x] CA-12 — `parseRateLines` y `mergeRateLines` con líneas válidas e inválidas, NaN e infinito.
- [x] CA-13 — `local_preview_test` «una app con tabla elegida también se simula desde CLI y MCP» y `rate_table_pricing_test` «CA-13».
- [x] Behaviour «Error al guardar» — UI «si no se puede guardar, se ve el error y la tabla sigue igual». Falla con el `mutate` anterior (comprobado).

## Revisión

- T2 (tier 2): panel de tres (corrección, seguridad, tests) sobre `6405e74`, ronda 1. `pricing_service.dart` no ha cambiado desde entonces.
- T3/T4 (tier 1): un revisor Flutter, ronda 1.
- Cierre: revisión de toda la rama contra la spec.
- Ledger: 22 hallazgos. 17 arreglados, 1 falso, 2 intencionales, 2 aparcados (Q7, Q8), ninguno abierto.

## Plan de vuelta atrás

- `git revert` del merge. `toJson` sigue escribiendo `plrOverrides` / `fxOverrides` con la tabla por defecto, así que la versión anterior lee los mismos valores (test «toJson sigue escribiendo las claves antiguas»).
- Lo que se pierde al volver: las otras tablas y sus versiones, y la tabla elegida por cada app. El JSON las conserva, así que volver a esta versión las recupera.
- No hay migración de esquema que deshacer ni flag.

## Capas no ejecutadas

- **SUSTITUIDA** — importar CSV desde el selector de archivos: no se abre el diálogo de macOS en los tests (haría falta otra dependencia de desarrollo). En su lugar se prueba la mezcla pura `mergeRateLines`. No detecta un fallo en la llamada a `openFile` ni en la lectura del archivo.
- **SUSTITUIDA** — que Precios no vuelva a guardar el id de una tabla borrada: revisado leyendo el código (`_scheduleSave`), sin test propio. No detecta una regresión en ese guardado.
- **NO-APLICA** — escrituras reales a tiendas: el principio 14 las prohíbe sin el OK de Manel; todo se probó con tiendas falsas.
- **SUSTITUIDA** — cobertura: el gate genera `coverage/lcov.info` sin umbral. Es un informe, no una barrera; no detecta que baje.

## Hallazgos descartados

- L16 «desborda en ventana estrecha» — falso: el test «Tablas cabe en una ventana estrecha» (720 px) pasa también con los anchos fijos anteriores, porque el `Wrap` encoge a sus hijos.

## Veredicto: PASS — falta la aprobación humana del merge (tier 2).
