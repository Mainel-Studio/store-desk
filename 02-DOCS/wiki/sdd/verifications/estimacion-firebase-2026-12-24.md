---
type: verification
title: Verification — estimacion-firebase — 2026-12-24
description: Pruebas de la estimación de descargas con Firebase; falta comprobarla con cuentas reales.
tags: [sdd, verification]
timestamp: 2026-12-24T11:56:00Z
topic: sdd
slug: estimacion-firebase
source_state: 70ea987 (dirty, justo antes del commit de la función)
---

# Verification — estimacion-firebase — 2026-12-24

## Stack gate
- `dart format` y `flutter analyze` → PASS, sin avisos.
- Suite sin goldens, en dos partes → PASS (2223 pruebas, 2 omitidas).
- `store_desk_tools` → PASS (50 pruebas, 1 omitida).

## Acceptance criteria (spec)
- [x] CA1, CA2, CA3, CA5 — `test/domain/install_estimate_test.dart`
- [x] CA4 — `test/data/analytics_client_test.dart`
- [x] CA6 — `test/features/firebase_estimate_test.dart`

## Rollback plan
- Revertir el commit. Lo guardado (`report_cache/firebase-…`) queda sin usar y no afecta al histórico.

## Capas no ejecutadas
- **HERRAMIENTA-AUSENTE** — Google Analytics real: las respuestas son simuladas, con la forma del
  documento de descubrimiento oficial. No detecta permisos ni datos inesperados de una cuenta real.
- **HERRAMIENTA-AUSENTE** — goldens y compilación en Mac, iOS y Windows: solo corren en el Mac de Manel.

## Verdict: FAIL — los criterios tienen prueba, pero falta comprobarlo con una cuenta real y pasar los goldens en el Mac
