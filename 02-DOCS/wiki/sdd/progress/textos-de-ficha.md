---
type: progress
title: Progreso — Textos de ficha
topic: sdd
slug: textos-de-ficha
---

# Progreso — Textos de ficha

> Spec: [textos-de-ficha](../specs/textos-de-ficha.md) · modo: autopiloto (Manel, 2026-12-02)

## Estado

- 2026-12-02 — spec escrita, revisada con ojos frescos y aclarada (status: clarified).

## Decision queue

| # | Tipo | Decisión tomada | Qué confirmar |
|---|------|-----------------|---------------|
| 1 | review-after | Aplicar en Google nunca cancela un envío en revisión (CA-17). | Que prefieres el rechazo con aviso a cancelar y reenviar. |
| 2 | review-after | Nombre y subtítulo de App Store se bloquean sin información editable (CA-18). | Que es lo esperado. |
| 3 | review-after | Número de versión propuesto: el publicado con el último componente +1, editable. | Formato de tus versiones. |
| 4 | review-after | Historial de textos con antes/después completos. | Tamaño del archivo local aceptable. |
| 5 | review-after | Aviso en la confirmación de Google sobre ediciones abiertas por otras herramientas. | Si usas la misma cuenta de servicio en CI. |
| 6 | review-after | Primera captura de «Textos» como referencia visual. | Aprobarla cuando exista. |
| 7 | review-after | T004: el ledger avisa de posible hueco de evidencia en CA-1 y CA-14 (objeciones distintas en las rondas 1 y 2, convergidas en la 3). Se demuestra con la lista explícita de entradas hostiles (R2-H1, 9 casos) y los mutantes comprobados. | Si quieres que CA-14 diga en la spec qué entradas hostiles se prueban. |

## Implementación

> Fallbacks: no existe `02-DOCS/wiki/sdd/config.yaml` ni `.rsc/skill-registry.json`; se usan los
> comandos de la constitución (`dart format --set-exit-if-changed lib test`, `flutter analyze`,
> `flutter test`), como en `descuentos-temporales`. Modelos (pedido de Manel, 2026-11-29):
> implementadores `developer` en Sonnet; revisión en Opus. `main` abierto (principio 11).

## T001 — 2026-12-02
- status: complete
- done-check: `REVIEW.md` lista `listing_service.dart`; `rsc risk …/domain/listing_service.dart` → tier 2 (antes tier 1)
- files: REVIEW.md, .rsc/sello-config.json
- risk: tier 0 (docs) — sin revisión
- controls: tests no ejecutados (sin código) · build no ejecutado (sin código) · traceability ✅ (CA-5, CA-14)

## T002 — 2026-12-02
- status: complete
- red: reconstruido por el implementador (escribió el código antes que el test y luego lo probó contra un stub sin lógica: `+15 -10` en aserciones). Las correcciones de la revisión sí fueron test-first: `palabra repetida entre términos distintos` y `App Store usa la plataforma de la versión pendiente` en rojo por aserción.
- green: `flutter test test/core` → `+133: All tests passed!`
- files: packages/store_desk_core/lib/src/core/listing_text.dart, packages/store_desk_core/lib/store_desk_core.dart, test/core/listing_text_test.dart
- risk: tier 1 — 1 revisor (Opus)
- review: 5 reportados → 5 únicos → 1 a verificador (reproducido en rojo) → 2 arreglados (F1 should-fix, F2 question), 3 nits cerrados (L6 irrelevant, L7 intentional, L8 irrelevant). Ronda 1 de 3.
- controls: tests ✅ build/analyze ✅ format ✅ security n/a (sin E/S ni secretos) · traceability ✅ (CA-3, CA-4, CA-6, CA-8, CA-18)

## T003 — 2026-12-02
- status: complete
- red: `flutter test test/core/local_data_listing_test.dart` → `+3 -4` (ida y vuelta, quitar, splitListingDraft, separar), contra stubs que compilan. Arreglo de la revisión: `unir dos apps…` en rojo (`['a1','g1']` en vez de `['a1']`) antes de implementar.
- green: `flutter test` → `+601` (más el test de precedencia al unir); `flutter analyze` sin avisos; formato limpio.
- triangulation: el test «la app que queda gana» mata el mutante que invierte la precedencia (comprobado).
- files: packages/store_desk_core/lib/src/core/{listing_text,local_data,models}.dart, lib/src/providers.dart, lib/src/features/apps/app_detail.dart, test/core/local_data_listing_test.dart
- risk: tier 1 — 1 revisor (Opus), 2 rondas
- review: r1 2 reportados → L9 should-fix (unir apps dejaba borrador y caché huérfanos) arreglado; L10 nit (un JSON corrupto vacía los datos al guardar) fuera de alcance, ya existía antes → tarea aparte. r2: pass, 1 hueco de test (L11) arreglado.
- controls: tests ✅ build/analyze ✅ format ✅ security n/a (sin red ni secretos) · traceability ✅ (CA-2, CA-13, CA-19, suposición «los borradores son de la app»)

## T004 y T005 — 2026-12-02
- status: complete
- red: T004 `+0 -13` y T005 `+0 -5` en aserciones contra stubs vacíos. Ronda 1: A1, A2b, A3, A6, A7, G1b en rojo antes del arreglo; A2a, A4, A5, G1a, G2, G3 eran guardas (ya pasaban) y se comprobó que matan sus mutantes (M3, M7, M1, M13, M17, M16). Ronda 2: R2-H1 en rojo con 4 de 8 entradas hostiles; R2-H2/H3 matan `liveInfo = publishedInfo` y `platforms.length > 1`. Ronda 3: la entrada `http://…:443` mata el mutante sin comprobación de esquema.
- green: `flutter test` → `+660` (incluye el arreglo de carga local fusionado en `main`, 10977e7); `flutter analyze` sin avisos; formato limpio.
- files: packages/store_desk_core/lib/src/data/apple/asc_client.dart, packages/store_desk_core/lib/src/data/google/play_client.dart, test/data/asc_listing_read_test.dart, test/data/play_listing_read_test.dart, test/fixtures/listing/*
- risk: tier 2 (store-writes) — panel de tres refuters (Opus) en cada ronda
- review: r1 12 reportados → 11 únicos (2+2 should-fix reproducidos) → arreglados; r2 4 (host check por texto, confirmado por seguridad y corrección; 2 mutantes) → arreglados con `_ascUri` (URL analizada: https, host exacto, sin usuario, puerto 443), también en `send`; r3 seguridad+corrección pass (25 entradas hostiles), tests 1 should-fix (esquema sin test) → arreglado como trivial. L25 (plataforma explícita sin versiones) intentional: hace falta para preparar la primera versión de una app nueva.
- controls: tests ✅ build/analyze ✅ format ✅ security ✅ (panel; token solo a App Store Connect) · traceability ✅ (CA-1, CA-6, CA-14, CA-18)
- aprobación humana: según la decisión de Manel del 2026-12-02 (basta el resumen tras el panel).

## T006-prep (marcadores) — 2026-12-02
- status: complete
- red: `test/core/listing_placeholders_test.dart`: 4 tests fallaron contra funciones stub (aserción, no import)
- green: mismos tests en verde; triangulación con id real, `{a` y valor ausente (StateError)
- files: packages/store_desk_core/lib/src/core/listing_text.dart, test/core/listing_placeholders_test.dart
- risk: tier 1 — un revisor (Opus)
- review: 3 reportados → 3 únicos (nits) → 3 arreglados test-first en ronda 1 (L29 marcador codificado en URL, L30 idioma inválido en `newVersionLocId`, L31 tipos de mapas anidados)
- controls: tests ✅ analyze ✅ format ✅ security n/a (sin E/S) ✅ traceability ✅ (plan §0 Marcadores; CA-5, CA-15)

## T006 + T007 — 2026-12-02
- status: complete
- red: T006 `test/data/asc_listing_requests_test.dart` y T007 `test/data/play_listing_requests_test.dart` fallaron por compilación (constructores ausentes), no por aserción. Desviación del rojo pedido (stub + aserción), registrada; los rojos de los arreglos de ronda 1 y 2 sí fallaron por aserción
- green: 12 tests (T006) y 10 (T007); tras rondas, 44 en los tres archivos de la tarea
- files: packages/store_desk_core/lib/src/data/apple/asc_client.dart, packages/store_desk_core/lib/src/data/google/play_client.dart, packages/store_desk_core/lib/src/core/listing_text.dart, test/data/asc_listing_requests_test.dart, test/data/play_listing_requests_test.dart, test/core/listing_placeholders_test.dart
- risk: tier 2 (data/apple, data/google) — tres refuters (Opus)
- review ronda 1: 9 hallazgos (L32–L40). Causa común: el marcador se sustituía como texto. Arreglo: en la URL el valor va como segmento codificado (`encodeListingSegment`, rechaza '', '.', '..'); en el cuerpo solo campos `id` con el marcador entero; el texto de la ficha nunca se toca. Decisión en `decisions.md`
- review ronda 2: seguridad y corrección sin hallazgos nuevos; tests 6 huecos (L41–L46: L35 no podía fallar, ramas de listas sin fijar, `key == 'id'` sin fijar en detección, coincidencia entera, `pkg` en `_editUrl`, doc). Arreglo solo de tests + doc; los 7 mutantes que sobrevivían ahora mueren (script `mut2.py`), así que no se abrió ronda 3
- proceso: en ronda 2 el refuter de tests mutó el árbol compartido mientras el de corrección leía. Antes del commit se comprobó que el árbol = diff revisado. Siguiente panel: el de tests trabaja en una copia aislada
- controls: tests ✅ (704) analyze ✅ format ✅ security ✅ (panel) traceability ✅ (CA-5, CA-7, CA-11, CA-14, CA-15, CA-16, CA-17)
- nota para T009: ningún `send` rechaza marcadores sin resolver; `applyListingChanges` debe llamar `writeRequestHasPlaceholder` tras resolver y antes de cada `send`
