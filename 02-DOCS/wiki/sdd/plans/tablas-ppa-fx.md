---
type: plan
title: Plan — Tablas de índices y tipos de cambio con versiones
description: Cómo se construyen las tablas versionadas de índices y tipos de cambio, en qué capas y en qué orden.
tags: [sdd, plan, pricing, ppa, fx]
timestamp: 2026-12-02T12:30:00Z
topic: sdd
slug: tablas-ppa-fx
status: approved-autopilot
---

# Plan — Tablas de índices y tipos de cambio con versiones

> Spec: [tablas-ppa-fx](../specs/tablas-ppa-fx.md) · Constitución v1.0.0

## Arquitectura

Todo el modelo vive en `packages/store_desk_core` (lógica pura, principio 7). Las pantallas solo lo usan.

- **`core/rate_tables.dart` (nuevo):**
  - `RateTableVersion`: número, fecha, índices por ISO2 y tipos por moneda. Solo guarda lo que difiere de fábrica.
  - `RateTable`: id, nombre, origen y versiones (solo se añaden).
  - `RateSet`: la versión resuelta que usa el cálculo (id, nombre, número; `plrFor(country)`, `fxFor(currency)`, `hasFx(currency)`).
  - Funciones puras: `parseRateLines` (CSV `CÓDIGO;valor`: válidas + número de ignoradas), `factoryDiff` (quita lo que coincide con fábrica).
  - La tabla integrada «Por defecto» es virtual: id `builtin`, versión 0, sin valores propios.
- **`LocalData`:**
  - Sustituye `plrOverrides` / `fxOverrides` por `rateTables` y `defaultRateTableId`.
  - Operaciones puras que devuelven un `LocalData` nuevo: `ratesFor(appTableId)`, `saveRateVersion`, `createRateTable`, `deleteRateTable`, `setDefaultRateTable`, `appsUsingTable`.
  - `fromJson` migra: sin `rateTables` y con algún override distinto de fábrica → tabla `custom` «Personalizada», origen «Ajustes anteriores», v1, por defecto. `toJson` sigue escribiendo también las claves antiguas con los valores de la tabla por defecto (ver Rollback); `fromJson` las ignora cuando ya hay `rateTables`.
- **`PricingSettings`:** `rateTableId` opcional (null = la de Ajustes), con `withRateTable(id)` para poder volver a null.
- **`HistoryEntry`:** `rateTableName` y `rateTableVersion` opcionales, guardados como texto y número al aplicar.

## Flujo de datos

- `computeRows` resuelve `local.ratesFor(settings.rateTableId)` y usa `rates.plrFor` / `rates.fxFor`. La precedencia no cambia: tienda (si el interruptor está activo) → tabla → fábrica → USD = 1.
- `fxSourceFor`, `rowsOnFallbackFx` y `pricesCsv` reciben el `rateTableId` como parámetro con nombre obligatorio. `FxSource.settings` pasa a significar «tabla».
- `preparePricePreview` (CLI / MCP / ventana) pasa `settings.rateTableId`. Así CLI y MCP usan la tabla de la app (CA-13).

## Interfaz

- **Ajustes:** sección nueva «Tablas» en la columna (General, Cuentas, Tablas).
  - Lista de tablas en un grupo, con la de por defecto marcada.
  - Debajo, el detalle: nombre y origen, selector de versión, dos editores (índices, tipos de cambio) con «Importar CSV…», «Guardar como versión nueva», «Usar por defecto», «Duplicar» y «Eliminar» (con confirmación que nombra las apps).
  - La integrada se ve en solo lectura.
- **General** pierde los dos editores y «Restaurar valores por defecto». La versión de regiones de Google se guarda sola, con una pausa corta tras escribir.
- **Precios:** `DeskSelect` «Tabla» en la línea de factores, con «Ajustes (nombre)» y cada tabla. Al cambiarlo, `_changed(settings.withRateTable(id))`.
- **Historial:** el subtítulo añade «Tabla: nombre · vN» si la entrada lo tiene.
- **Aplicar:** `HistoryEntry` lleva el nombre y la versión de `ratesFor(_settings.rateTableId)`.

## Estrategia de pruebas

- Tests sin red en `test/core/rate_tables_test.dart`: CA-1 a CA-9, CA-11 (JSON), CA-12.
- `test/domain/price_table_test.dart` y `compute_rows*` se adaptan. Un test nuevo de igualdad (CA-9) y de `preparePricePreview` con tabla (CA-13).
- Tests de widgets: Ajustes › Tablas (crear, guardar versión, CSV) y selector de Precios (CA-10).
- La captura `settings-light` sigue en General; se añade `settings-tables-light`.

## Riesgos

- **Tier 2:** `pricing_service.dart` está en la lista de escrituras a tiendas. Revisión con los tres revisores y merge con aprobación humana.
- **Migración:** un error perdería los valores editados. Se mitiga con tests de ida y vuelta del JSON y conservando la lectura de las claves antiguas.
- **Precios distintos sin querer:** se mitiga con la prueba de igualdad CA-9.

## Rollback

`git revert` de la rama. El JSON nuevo deja de tener `plrOverrides` / `fxOverrides`: si se vuelve atrás después de guardar, la versión antigua leería tablas vacías y volvería a los valores de fábrica. Mitigación: hasta que este cambio esté asentado, `toJson` sigue escribiendo también `plrOverrides` / `fxOverrides` con los valores de la tabla por defecto.

## Tareas

| # | Tarea | Criterios | Riesgo previsto | Comprobación | Depende de | Paralelo |
|---|---|---|---|---|---|---|
| T1 | Modelo de tablas, versiones, resolución, migración, CSV, `rateTableId` e historial en el núcleo | CA-1, 2, 3, 4, 5, 6, 7, 8, 11 (modelo), 12 (parser) | 1 | `flutter test test/core/rate_tables_test.dart` verde | — | no |
| T2 | Cálculo con la tabla de la app: `computeRows`, fuente del tipo de cambio, CSV de precios, vista previa CLI/MCP | CA-5, 9, 13 | 2 | `flutter test test/domain` verde, con el test de igualdad nuevo | T1 | no |
| T3 | Ajustes › Tablas y limpieza de General, con textos en/es | CA-3, 4, 7, 8, 12 (UI) | 1 | tests de widgets de Tablas verdes; `l10n_test` verde | T1 | sí (con T4) |
| T4 | Selector de tabla en Precios, historial que anota y muestra la tabla | CA-10, 11 | 1 | test de widget del selector verde; historial con tabla en el test | T2 | sí (con T3) |
