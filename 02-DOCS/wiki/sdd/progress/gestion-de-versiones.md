---
type: progress
title: Progreso — Gestión de versiones
topic: sdd
slug: gestion-de-versiones
---

# Progreso — Gestión de versiones

> Spec: [gestion-de-versiones](../specs/gestion-de-versiones.md) · Plan fase 1:
> [gestion-de-versiones](../plans/gestion-de-versiones.md)

## Estado

- 2026-12-10 — spec aprobada por Manel (orden de fases propuesto, sin subir binarios).
- 2026-12-10 — fase 1 (ver versiones) implementada: T1–T6 hechas.
  [Verificación](../verifications/gestion-de-versiones-fase-1-2026-12-10.md).

## Decision queue

| # | Tipo | Decisión tomada | Qué confirmar |
|---|------|-----------------|---------------|
| 1 | review-after | Los lanzamientos de Google se agrupan con App Store por el número del último paréntesis de su nombre («43 (2.3.0)» → 2.3.0), que es el nombre por defecto de Play Console. | Que tus lanzamientos usan ese nombre; si no, saldrán en su propia fila. |
| 2 | review-after | Se muestran todas las pistas de Google (producción, pruebas abiertas, cerradas, internas y propias), no solo producción. | Que te sirve ver también las de pruebas. |
| 3 | review-after | La lista de Google para la CLI y el MCP se guarda en una caché nueva (`googleTracksCache`), separada de la de textos. | Nada, salvo que prefieras no guardarla. |
