---
type: progress
title: Progreso — tablas-ppa-fx
description: Registro del bucle de implementación y cola de decisiones.
tags: [sdd, progress]
timestamp: 2026-12-02T12:45:00Z
topic: sdd
slug: tablas-ppa-fx
---

# Progreso — tablas-ppa-fx

Modo: piloto automático (Manel, 2026-12-02). Rama `feat/tablas-ppa-fx`, worktree `.worktrees/tablas-ppa-fx`.

## Tareas

### T1 + T2 — modelo y cálculo (hechas juntas: los tests de T1 no compilaban sin recablear el dominio)

- Riesgo: `rsc risk --base main` → tier 2 (`pricing_service.dart`, escrituras a tiendas).
- Revisión: panel de tres (corrección, seguridad, tests) sobre `6405e74`, ronda 1 de 3. 11 hallazgos (L1–L11).
  - Arreglados: NaN/infinito en el CSV y en el JSON (L1, L3), la integrada elegida por una app daba la por defecto (L2), la vista previa de CLI/MCP rechazaba las apps con tabla (L4), y los tests que faltaban (L6–L10).
  - Aparcado: L5, aviso de valores lejanos a los de fábrica → Q7.
  - Intencional: L11, la igualdad CA-9 la cubren además los tests `compute_rows*` adaptados.
- Controles: tests `flutter test test/core test/domain` → 323 pasan. El test de L4 falla sin el arreglo (comprobado). Build de la app: todavía no compila (T3/T4 pendientes). Seguridad: sin secretos ni red en el diff. Trazabilidad: CA-1..9, 11 (modelo), 12 (parser), 13.

## Decision queue

- [review-after] Q1 — una app sigue siempre la última versión de su tabla, spec › Points to clarify, T1
- [review-after] Q2 — una tabla guarda solo las diferencias con fábrica, spec › Points to clarify, T1
- [review-after] Q3 — CSV `CÓDIGO;valor`, un archivo por tipo de dato, importar mezcla, spec › Behaviour, T3
- [review-after] Q4 — la sección Tablas vive en Ajustes y General pierde los editores, spec › Points to clarify, T3
- [review-after] Q5 — valores migrados como «Personalizada» / «Ajustes anteriores», spec › Points to clarify, T1
- [review-after] Q6 — la referencia de «Qué resultado obtiene» la escribió el agente en piloto automático, spec › What result they get, T3/T4
- [review-after] Q7 — no se avisa de un índice o tipo de cambio muy lejano al de fábrica (posible error al teclear); los límites del cálculo y la confirmación humana acotan el daño, hallazgo L5 del panel, T2
