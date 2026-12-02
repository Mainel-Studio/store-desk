---
type: worklog
title: Estilo Apple del contenido y tablas de índices y tipos de cambio con versiones
description: Restyle del contenido, diálogos y Ajustes por secciones (en main), y la rama de tablas versionadas de índices y tipos de cambio.
timestamp: 2026-12-02T14:00:00Z
topic: sdd
status: processed
sources: [wiki/ftd/apple-content-style.md, wiki/sdd/specs/tablas-ppa-fx.md]
---

## What we did

- Restyle estilo macOS del contenido, los diálogos y Ajustes con secciones (General, Cuentas), por FTD. En main: `3cbed88`, cierre `e0b899a`.
- Tablas de índices de nivel de precios y tipos de cambio, con nombre y versiones fechadas, por ASDD en piloto automático, rama `feat/tablas-ppa-fx`:
  - Núcleo y cálculo (`6405e74`): modelo, migración de los valores de Ajustes a «Personalizada», tabla por app, historial.
  - Ronda 1 del panel de tres revisores (`8608897`): NaN/infinito rechazados, la integrada elegible por app, vista previa CLI/MCP con tabla.
  - Interfaz (`649527c`): Ajustes › Tablas, selector «Tabla» en Precios, tabla y versión en el Historial.

## Why

Manel quería varias tablas configurables, que se actualicen con el tiempo y se elijan desde Precios. La rama toca `pricing_service.dart` (escrituras a tiendas), así que es tier 2: panel de tres revisores y merge con su aprobación.

## Files touched

- `packages/store_desk_core/lib/src/core/rate_tables.dart` (nuevo), `local_data.dart`, `pricing_engine.dart`, `models.dart`.
- `packages/store_desk_core/lib/src/domain/pricing_service.dart`, `price_table.dart`, `desk_queries.dart`.
- `lib/src/features/settings/rate_tables_page.dart` (nuevo), `settings_page.dart`, `pricing/pricing_page.dart`, `history/history_page.dart`, `lib/l10n/*.arb`.
- Tests: `test/core/rate_tables_test.dart`, `test/domain/rate_table_pricing_test.dart`, `test/features/rate_tables_ui_test.dart`, goldens.

## Open

- Merge de la rama: pendiente de la aprobación de Manel (tier 2).
- Cola de decisiones `review-after` Q1–Q7 en `wiki/sdd/progress/tablas-ppa-fx.md`.
