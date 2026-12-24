---
type: verification
title: Verification — estimacion-firebase — 2026-12-24 (r3)
description: Tercera pasada, con la estimación también para iOS; falta comprobarla con cuentas reales.
tags: [sdd, verification]
timestamp: 2026-12-24T12:25:00Z
topic: sdd
slug: estimacion-firebase
source_state: 1958bc3 (dirty, justo antes del commit que añade iOS)
---

# Verification — estimacion-firebase — 2026-12-24 (r3)

## Stack gate
- `dart format` y `flutter analyze` → PASS, sin avisos.
- Suite sin goldens, en cuatro partes → PASS (2225 pruebas, 2 omitidas).
- `store_desk_tools` → PASS (50 pruebas, 1 omitida).

## Acceptance criteria (spec)
- [x] CA1, CA2, CA3, CA5 — `test/domain/install_estimate_test.dart`
- [x] CA4 — `test/data/analytics_client_test.dart`
- [x] CA6 — `test/features/firebase_estimate_test.dart`
- [x] CA7 — `install_estimate_test`, `analytics_client_test` y `firebase_estimate_test`
- [x] La cifra del Resumen incluye las estimadas y dice cuántas son — `test/features/firebase_estimate_test.dart`

## Rollback plan
- Revertir el commit. Lo guardado (`report_cache/firebase-…`) queda sin usar y no afecta al histórico.

## Capas no ejecutadas
- **HERRAMIENTA-AUSENTE** — Google Analytics real: las respuestas son simuladas, con la forma del
  documento de descubrimiento oficial. No detecta permisos ni datos inesperados de una cuenta real.
- **HERRAMIENTA-AUSENTE** — goldens y compilación en Mac, iOS y Windows: solo corren en el Mac de Manel.

## Verdict: FAIL — los criterios tienen prueba, pero falta comprobarlo con una cuenta real y pasar los goldens en el Mac
