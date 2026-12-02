---
type: worklog
title: Textos de ficha — de la spec a la lectura de las dos tiendas
description: Cadena ASDD en piloto automático para gestionar nombre, subtítulo, descripción y keywords; lectura de App Store y Google Play ya en main.
timestamp: 2026-12-02T20:10:00Z
topic: sdd
status: processed
sources: [wiki/sdd/specs/textos-de-ficha.md, wiki/sdd/plans/textos-de-ficha.md, wiki/sdd/progress/textos-de-ficha.md]
---

## What we did

- Spec, aclaración, plan, tareas y análisis de `textos-de-ficha` (CA-1 a CA-19). Gate de análisis: PASS.
- T001 (`9995b16`): `listing_service.dart` pasa a ruta tier 2.
- T002 (`c383d1f`): campos, límites, borrador y validación en `core/listing_text.dart`.
- T003 (`b39811d`): borradores y caché de lectura de Google en los datos locales; quitar, separar y fusionar apps los mueven.
- T004 + T005 (`78c82dc`): lectura de la ficha en App Store y Google Play. Tres rondas de tres revisores; la ronda 2 encontró que la comprobación del host comparaba texto (`@evil.com` pasaba) y se arregló con `_ascUri`.
- Marcadores (`ad78119`): `{versión nueva}`, `{info nueva}`, `{edición}` y sus variantes por idioma. Solo se resuelven en la URL y en campos `id` enteros; el texto de la ficha nunca se interpreta.
- T006 + T007 (`83f03d1`): constructores de escritura de App Store y Google Play. El commit de Google lleva siempre `ERROR_IF_IN_REVIEW`.
- T008 (`028a627`): plan de cambios y conciliación con una lectura fresca. Lo que cambió en la tienda desde la base pasa a conflicto.
- T009 (en revisión, ronda 2): aplicar el plan paso a paso. Relee App Store tras crear la versión; si Google falla, borra la edición; si el resultado del commit es desconocido, no borra nada.
- T010 (en revisión): lectura de las dos tiendas en paralelo para la pantalla, y caché de la última lectura de Google para CLI/MCP.

## Why

Manel quiere editar los textos de la ficha desde Store Desk, sin herramientas de terceros: solo las APIs oficiales de Apple y Google. Leer Google exige abrir una edición, que invalida otras ediciones abiertas; por eso la CLI y el MCP leen la última lectura de la app (CA-19) y la app siempre borra su edición.

## Files touched

- `packages/store_desk_core/lib/src/core/listing_text.dart`, `local_data.dart`, `models.dart`.
- `packages/store_desk_core/lib/src/data/apple/asc_client.dart`, `data/google/play_client.dart`.
- `lib/src/providers.dart`, `lib/src/features/apps/app_detail.dart`.
- Tests: `test/core/listing_text_test.dart`, `local_data_listing_test.dart`, `listing_placeholders_test.dart`, `test/data/asc_listing_read_test.dart`, `play_listing_read_test.dart`, `test/fixtures/listing/*`.
- Wiki: spec, plan, análisis y progreso de `textos-de-ficha`; `sdd/decisions.md`; `REVIEW.md`, `.rsc/sello-config.json`.

## Open

- T011 a T014 (pantalla «Textos», flujos de simular/aplicar, CLI/MCP, verificación final).
- Cola `review-after` #1–#7 en `wiki/sdd/progress/textos-de-ficha.md`.
- Toda escritura real en las tiendas necesita el OK explícito de Manel.
