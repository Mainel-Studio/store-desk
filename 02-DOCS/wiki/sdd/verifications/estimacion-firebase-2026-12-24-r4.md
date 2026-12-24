---
type: verification
title: Verification — estimacion-firebase — 2026-12-24 (r4)
description: Descargas estimadas en los widgets; falta compilar el widget y verlo en un dispositivo.
tags: [sdd, verification]
timestamp: 2026-12-24T13:30:02Z
topic: sdd
slug: estimacion-firebase
source_state: 3ef69c2 (dirty, justo antes del commit de los widgets)
---

# Verification — estimacion-firebase — 2026-12-24 (r4)

## Stack gate
- `dart format` y `flutter analyze` → PASS, sin avisos.
- Suite sin goldens, en cuatro partes → PASS (2237 pruebas, 2 omitidas).
  Después solo cambiaron el Swift del widget, sus textos, documentación y la Ayuda, cuyas pruebas se repitieron (PASS, 15).
- `store_desk_tools` → PASS (50 pruebas, 1 omitida).

## Acceptance criteria (spec)
- [x] CA8 (resumen que recibe el widget) — `test/domain/widget_snapshot_test.dart`, `test/widget_bridge_test.dart`
- [x] CA1 a CA7 — sin cambios; sus pruebas pasan en la misma suite

## Rollback plan
- Revertir el commit. La clave `estimates` es opcional: un widget anterior la ignora.

## Capas no ejecutadas
- **HERRAMIENTA-AUSENTE** — el widget en Swift: aquí no hay compilador de Swift ni pruebas del widget. Ni la
  suma ni el nuevo diseño (filas y gráfico por días) se han visto en pantalla.
- **HERRAMIENTA-AUSENTE** — goldens y cuentas reales: solo en los dispositivos de Manel.

## Verdict: FAIL — falta compilar el widget y verlo en un iPhone
