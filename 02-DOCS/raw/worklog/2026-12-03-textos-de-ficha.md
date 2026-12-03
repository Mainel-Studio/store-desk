---
type: worklog
title: Worklog — textos-de-ficha T009 a T014
date: 2026-12-03
feature: textos-de-ficha
---

# Worklog — textos-de-ficha, T009 a T014 (2026-12-02 → 2026-12-03)

Sigue a `2026-12-02-textos-de-ficha.md`. Autopiloto; todo en `main`, sin subir.

## What we did

- T009 (`e1057c9`): Aplicar paso a paso. Si el commit de Google falla sin estado o con 5xx, el resultado es «desconocido» y no se borra la edición; un 4xx sí la borra. Un idioma nuevo sin información de app creada se omite tras conciliar.
- T010 (`71a2a92`, `2a1a0bb`, `5e7d296`): carga de las dos lecturas y caché de la de Google. Si la caché no se puede guardar, se conservan las dos lecturas y memoria y disco no se separan.
- T011 (`e1d7da9`): página «Textos». Un proveedor de lectura para App Store por (app, plataforma) y otro para Google por app; marca «Borrador», contador y descartar.
- T012 (`137d45f`): Simular, Aplicar, añadir idioma y preparar versión. Tras confirmar se relee; si el plan nuevo trae algo que no estaba en la lista confirmada (`planCovers`), no se envía nada. Lista de idiomas de Google comprobada contra la ayuda de Play Console; la de App Store, no (cola #15).
- T013 (`904c3f0`, `2bff8a4`): `texts list|preview` en la CLI y `list_texts` / `preview_texts` en el MCP. La vista previa y Simular usan la misma función de core, `previewListingPlan`. El primer commit se hizo antes de arreglar el bloqueante de la ronda 1; el arreglo va en el segundo.
- T014: verificación final PASS (917 tests de la app, 27 de las herramientas, analyze y format limpios).

## Why

La CLI y el MCP tenían que dar la misma lista que la GUI (CA-12). Al principio copiaban los pasos y se separaron; una sola función lo garantiza por construcción.

## Files touched

- Core: `domain/listing_service.dart`, `listing_queries.dart`, `listing_preview.dart` (nuevo), `desk_queries.dart`, `core/listing_text.dart`, `core/listing_locales.dart` (nuevo).
- App: `lib/src/providers.dart`, `features/listing/listing_page.dart`, `listing_flow.dart` (nuevo), `features/history/history_page.dart`, `lib/l10n/*`.
- Herramientas: `packages/store_desk_tools/lib/src/cli.dart`, `mcp.dart` y sus tests de proceso.
- Wiki: progreso, `sdd/decisions.md`, verificación `sdd/verifications/textos-de-ficha-2026-12-03.md`.

## Open

- Cola `review-after` #1–#16 para Manel (ninguna `blocking`); la #6 es la captura de «Textos».
- Ninguna escritura real en tiendas todavía: la primera necesita el OK de Manel con app, tienda, idiomas y campos.
- Commits sin subir a `origin`.
