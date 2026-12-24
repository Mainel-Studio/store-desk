---
type: verification
title: Verification — estimacion-firebase — 2026-12-24 (r5)
description: Widgets con estimadas, cifras y gráfico a elegir; compilados en el Mac y vistos en imágenes, falta un iPhone.
tags: [sdd, verification]
timestamp: 2026-12-24T13:46:57Z
topic: sdd
slug: estimacion-firebase
source_state: 50ac421 (dirty, justo antes del commit con el arreglo final del widget)
---

# Verification — estimacion-firebase — 2026-12-24 (r5)

## Stack gate
- Con main unido (PR 103): suite sin goldens, en cuatro partes → PASS (2237 pruebas, 2 omitidas); `flutter analyze`
  y `dart format` → PASS. Después no cambió nada de Dart.
- `store_desk_tools` → PASS (50 pruebas, 1 omitida). Ayuda, tras el último cambio → PASS (15).
- Widget, en el Mac de Manel y en una copia aparte → PASS: tipos y extensión sin firmar en macOS 14 e iOS 17, sin
  errores ni avisos. App Intents acepta `PeriodIntent`.

## Acceptance criteria (spec)
- [x] CA8 (resumen que recibe el widget) — `test/domain/widget_snapshot_test.dart`, `test/widget_bridge_test.dart`
- [x] CA1 a CA7 — sin cambios; sus pruebas pasan en la misma suite
- [x] Diseño — ocho imágenes de iPhone con cifras de ejemplo: nada cortado, cifras del mismo tamaño, porcentajes en el
  mediano y solo flechas en un móvil de 292 puntos de ancho

## Rollback plan
- Revertir el commit. La clave `estimates` es opcional: un widget anterior la ignora.

## Capas no ejecutadas
- **SUSTITUIDA** — widget en un iPhone: se vieron imágenes generadas con cifras de ejemplo. No detectan fallos de
  lectura del App Group, de «Editar widget» ni de la recarga.
- **HERRAMIENTA-AUSENTE** — pruebas automáticas de la suma en Swift: el proyecto no las tiene.
- **HERRAMIENTA-AUSENTE** — goldens y cuentas reales: solo en los dispositivos de Manel.

## Verdict: FAIL — falta ver el widget con datos reales en un iPhone
