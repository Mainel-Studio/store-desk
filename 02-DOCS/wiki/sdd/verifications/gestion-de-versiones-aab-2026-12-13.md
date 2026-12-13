---
type: verification
title: Verificación — gestion-de-versiones (subir .aab) — 2026-12-13
description: Puerta de cierre de la subida de .aab a Google Play con elección de carril.
tags: [sdd, verification]
timestamp: 2026-12-13T19:40:00Z
topic: sdd
slug: gestion-de-versiones
source_state: fe315e3 (dirty: cambios de esta rama sin confirmar)
---

# Verificación — subir .aab a Google Play — 2026-12-13

## Puerta de la pila (Flutter, Linux, Flutter 3.50.3)
- `dart format --output=none --set-exit-if-changed lib test packages` → PASS (0 cambiados)
- `flutter analyze` → PASS (sin problemas)
- `flutter test --exclude-tags golden test/all_tests_bundle.dart` → PASS (1963, 2 omitidos)
- `flutter test test/data/credential_writer_test.dart` → PASS (9)
- `packages/store_desk_tools`: `dart test` → PASS (50, 1 omitido)

## Criterios (spec «Subir .aab a Google Play»)
- [x] CA-B1 carril — `prepare_release_test`: «sube un .aab y deja el borrador en el carril elegido»
  (PUT `.../tracks/internal`); `release_service_test`: carril beta y pista propia `qa` (`alreadyInTrack`).
- [x] CA-B2 leer el .aab — `aab_upload_test` «inspectAab» (zip con deflate y sin comprimir, valor
  compilado); widget test: versionCode 44 entra en la versión y no se envía nada.
- [x] CA-B3 Simular — widget test: «Subir app-release.aab · 44» y «Pruebas internas, en borrador».
- [x] CA-B4 bloqueos — `release_service_test` «.aab de otra app, ya subido o sin marcar».
- [x] CA-B5 aplicar — `release_service_test` (orden edición → subida → pista → commit; otro
  versionCode → conflicto y edición borrada); `aab_upload_test` (trozos de 8 MiB, 308, 503 con
  consulta de lo recibido; archivo cambiado → no se envía nada).
- [x] CA-B6 siempre borrador — `googleDraftRelease` fija `status: draft`; test de plan lo comprueba.

## Capas no ejecutadas
- **HERRAMIENTA-AUSENTE** — goldens: solo en Mac (CI los excluye).
- **SUSTITUIDA** — API real de Google: cliente HTTP falso. No detecta diferencias reales del
  protocolo de subida reanudable ni del sandbox de macOS. Lo prueba Manel en su Mac.

## Hallazgos descartados
- ninguno

## Vuelta atrás
Revertir el merge. El borrador guarda `googleTrack` y `googleBundle` como claves opcionales: una
versión anterior las ignora.

## Veredicto: PASS (pendiente la prueba real de Manel en el Mac)
