---
type: verification
title: Verification — apps-como-centro — 2026-11-30
description: Veredicto con evidencia de Store Desk centrado en las apps — gate de Flutter, done-checks y criterios de aceptación.
tags: [sdd, verification]
timestamp: 2026-11-30T12:00:00Z
topic: sdd
slug: apps-como-centro
source_state: 8eeb077 (dirty: el cambio de esta spec, aún sin commit)
---

# Verification — apps-como-centro — 2026-11-30

## Stack gate
- `.claude/skills/flutter/scripts/verify.sh` → PASS: `dart format` 0 cambios · `dart analyze --fatal-infos` sin avisos · `flutter test --coverage` verde.
- `flutter test` → 371 verdes (incluye T009 de descuentos, fusionado en `main` por otra sesión durante la verificación).
- `flutter analyze` → sin avisos.

## Task done-checks
- [x] T1 — `test/data/play_list_apps_test.dart` (9) y `asc_client_test.dart` listApps verdes.
- [x] T2 — `test/domain/app_catalog_test.dart` verde.
- [x] T3 — `test/domain/remember_selection_test.dart` verde.
- [x] T4 — `test/features/apps_flow_test.dart` (8) y `test/app_smoke_test.dart` verdes.
- [x] T5 — gate completo verde; tres refuters, ronda 1 arreglada (ver progreso). Las capturas pasan a DQ-6 (revisión de Manel en la app real).

## Acceptance criteria
- [x] CA-1 — flow «CA-1/2/4»; `listApps` solo hace GET (`play_list_apps_test`), `send` rechaza la URL de informes.
- [x] CA-2 — `app_catalog_test` «CA-2» + flow.
- [x] CA-3 — `app_catalog_test` «CA-3» (solo en dominio; la UI no prueba el rechazo).
- [x] CA-4 — `app_catalog_test` «CA-4» + flow «Añadir (1)».
- [x] CA-5 — `app_catalog_test` «CA-5» ×2 (ya añadida, dos importaciones).
- [x] CA-6 — `app_catalog_test` «CA-6» y «registrada solo con Google».
- [x] CA-7 — `app_catalog_test` mergeApps + canMerge (dos Apple / dos Google rechazadas).
- [x] CA-8 — `app_catalog_test` splitApp + flow «CA-8».
- [x] CA-9 — flow «CA-9» (motivo, Apple visible, «Añadir paquete a mano»); fixture `service_disabled.json`.
- [x] CA-10 — flow «CA-10» con JSON de la versión anterior.
- [x] CA-11 — flow «CA-11»; simular/aplicar/descuentos sin cambios: sus suites siguen verdes.
- [x] CA-12 — flow «CA-12» + smoke (sin tiendas).
- [x] CA-13 — flow «CA-13».
- [x] CA-14 — paginación en `play_list_apps_test` y `asc_client_test`.
- [x] CA-15 — `remember_selection_test` «CA-15» + flow «CA-15».

## Rollback plan
- `git revert <sha del commit>`. El formato del archivo local no cambia: los datos guardados siguen valiendo con la versión anterior. Ninguna escritura en tiendas.

## Capas no ejecutadas
- **SUSTITUIDA** — lectura real de las tiendas: se probó con respuestas simuladas sin red. No detecta si el servicio de informes de Google está activado en la cuenta de Manel ni qué permisos pide (DQ-5).
- **SUSTITUIDA** — UI: tests de widget con fuente de test. No detectan problemas visuales con la fuente real; capturas en DQ-6.
- **NO-APLICA** — migraciones de datos: el formato no cambia.
- **SUSTITUIDA** — mutación: el refuter de tests corrió 21 de 33 mutantes; los 12 restantes no se ejecutaron.

## Hallazgos descartados
- «Apple: dos apps con el mismo bundle id podrían compartir un Google» — equivalente: Apple no permite bundle ids repetidos (refuter de tests).
- «Precedencia de precios base al unir» — equivalente: las claves llevan la tienda delante (`app_catalog.dart`, `splitApp`).
- «`AscClient._get` sigue `links.next` a cualquier host» — código previo fuera de este cambio; anotado en el progreso como mejora aparte.

## Verdict: PASS — con las capas sustituidas arriba. Aprobación humana del tier 2: Manel, 2026-11-30 («si, haz el commit»).
