---
type: verification
title: Verificación — textos-de-ficha — 2026-12-03
description: Veredicto con evidencia de la gestión de textos de ficha (App Store y Google Play) — controles del stack, comprobaciones de tareas, criterios de aceptación y revisión.
tags: [sdd, verification]
timestamp: 2026-12-03T09:00:00Z
topic: sdd
slug: textos-de-ficha
source_state: 2bff8a4 (código limpio; solo cambian ficheros de rsc por su autoactualización)
---

# Verificación — textos-de-ficha — 2026-12-03

Trabajo hecho en `main` (rama por defecto abierta). Commits de la feature: de `12611c9` a `2bff8a4`, sin subir a `origin`.

**Veredicto: PASS**, con lectura pendiente de Manel: la cola `review-after` #1–#16 (la #6 es la captura de «Textos»). Nada en la cola es `blocking`.

## Controles del stack (en `2bff8a4`)

- `dart format --set-exit-if-changed lib test packages` → 140 ficheros, 0 cambios.
- `flutter analyze` → «No issues found!».
- `flutter test` → 917 tests pasan.
- `cd packages/store_desk_tools && dart test` → 27 tests pasan (procesos reales de CLI y MCP).

## Comprobaciones de las tareas

Cada tarea tiene su entrada en [el progreso](../progress/textos-de-ficha.md), con rojo, verde, revisión y controles.

- [x] T001–T003 — modelo, límites, validación, borradores y caché de Google en core.
- [x] T004/T005 — lectura y peticiones de App Store y Google Play (tier 2, panel de tres).
- [x] T006/T007 — marcadores y peticiones de escritura (tier 2).
- [x] T008 — plan y reconciliación con una lectura fresca (tier 2).
- [x] T009 — Aplicar paso a paso con resultado por paso (tier 2).
- [x] T010 — carga de lecturas y caché de Google.
- [x] T011 — página «Textos».
- [x] T012 — Simular, Aplicar, añadir idioma y preparar versión.
- [x] T013 — `texts list|preview` en la CLI y `list_texts` / `preview_texts` en el MCP.
- [x] T014 — esta verificación.

## Criterios de aceptación

- [x] CA-1 — `listing_page_test` (una tabla por tienda y fila por idioma), `asc_listing_read_test`, `play_listing_read_test`.
- [x] CA-2 — `listing_page_test` (el borrador se ve marcado tras reabrir) y `local_data_listing_test` (persistencia).
- [x] CA-3 — `listing_text_test` (límites) y `listing_plan_test` (lo que supera el límite no entra en el plan).
- [x] CA-4 — `listing_text_test` (avisos de keywords) y `listing_page_test` (aviso en la celda; se simula igual).
- [x] CA-5 — `listing_apply_flow_test` (`planCovers`: lo confirmado = lo enviado; un paso nuevo para todo) y `listing_apply_test`.
- [x] CA-6 — `listing_page_test` y `asc_listing_read_test` (solo lectura con motivo; promocional editable; «Preparar versión»).
- [x] CA-7 — `listing_apply_flow_test` y `asc_listing_requests_test` (la creación de versión va en la confirmación).
- [x] CA-8 — `listing_plan_test` y `listing_apply_flow_test` (idioma nuevo sin obligatorio → omitido con motivo).
- [x] CA-9 — `listing_plan_test` (`reconcile`) y `listing_apply_test` (conflicto con los dos valores, no se envía).
- [x] CA-10 — `listing_apply_test` y `listing_apply_flow_test` (mensaje de la tienda, sigue de borrador, historial).
- [x] CA-11 — `listing_apply_test` (commit rechazado: se borra la edición, nada cambia) y `listing_apply_flow_test`.
- [x] CA-12 — `process_test` (CLI y MCP dan la misma lista y no envían nada) y `listing_preview_test` (la GUI y la CLI usan la misma `previewListingPlan`).
- [x] CA-13 — `local_data_listing_test` (datos antiguos cargan) y la suite de Precios sin cambios (917 verde).
- [x] CA-14 — `asc_listing_requests_test` y revisión del diff: solo los hosts de App Store Connect y Google ya existentes; ningún `pubspec` cambia desde el inicio de la feature.
- [x] CA-15 — `listing_plan_test`, `listing_apply_test` y `listing_apply_flow_test` (versión primero, luego descripción con marcador).
- [x] CA-16 — `listing_plan_test` y `asc_listing_requests_test` (el idioma se crea en la información y en la versión).
- [x] CA-17 — `listing_apply_test` (`ERROR_IF_IN_REVIEW`; el envío en revisión no se cancela) y `listing_apply_flow_test`.
- [x] CA-18 — `listing_page_test`, `listing_plan_test` y `asc_listing_read_test`.
- [x] CA-19 — `process_test` (ningún cliente de Google se abre; textos y fecha de la última lectura, o «sin lectura»).

## Revisión

- Tier 2 (T004–T009): panel de tres refuters por ronda; el de tests, en copia aislada desde T006.
- Tier 1 (T001–T003, T010–T013): un revisor en Opus por ronda.
- Ledger de la feature: 135 hallazgos. 117 arreglados, 5 intencionales, 4 irrelevantes, 9 aparcados (cola), ninguno abierto.
- Desviación declarada: T013 se commiteó (`904c3f0`) antes de arreglar su bloqueante; el arreglo es `2bff8a4`.

## Plan de vuelta atrás

- `git revert` de los commits de la feature entre `12611c9` y `2bff8a4`, sin `10977e7` ni `1ac6bf6` (son de otro trabajo: datos locales dañados). No hay migración: los datos locales solo añaden `listingDrafts` y `googleListingCache`, y la versión anterior los ignora.
- Lo que no se deshace con un revert: lo que ya se aplicó en las tiendas. Store Desk no ha escrito en ninguna tienda real durante esta feature.

## Capas no ejecutadas

- **Escritura real en App Store y Google Play: no ejecutada.** Todo se probó con clientes falsos. Antes de la primera escritura real hace falta el OK de Manel con app, tienda, idiomas y campos (principio 14).
- **Captura de «Textos» con datos reales: no hecha** → cola #6, para Manel.
- **Códigos de idioma de App Store**: no comprobados en fuente oficial (cola #15).
