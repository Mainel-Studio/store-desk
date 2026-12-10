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
- 2026-12-10 — fase 1 probada por Manel en su Mac («Lo veo bien»); PR 13 fusionado.
- 2026-12-10 — fase 2 (preparar, sin enviar a revisión ni publicar; Manel: «Sí, solo preparar»)
  implementada: T7–T11 hechas. Falta la prueba con cuentas reales en el Mac de Manel.
  [Verificación](../verifications/gestion-de-versiones-fase-2-2026-12-10.md).

## Decision queue

| # | Tipo | Decisión tomada | Qué confirmar |
|---|------|-----------------|---------------|
| 1 | review-after | Los lanzamientos de Google se agrupan con App Store por el número del último paréntesis de su nombre («43 (2.3.0)» → 2.3.0), que es el nombre por defecto de Play Console. | Que tus lanzamientos usan ese nombre; si no, saldrán en su propia fila. |
| 2 | review-after | Se muestran todas las pistas de Google (producción, pruebas abiertas, cerradas, internas y propias), no solo producción. | Que te sirve ver también las de pruebas. |
| 3 | review-after | La lista de Google para la CLI y el MCP se guarda en una caché nueva (`googleTracksCache`), separada de la de textos. | Nada, salvo que prefieras no guardarla. |
| 4 | review-after | Fase 2: si App Store ya tiene una versión en preparación con otro número, no se prepara nada y se explica (solo cabe una por plataforma). No se cambia su número desde Store Desk. | Que prefieres cambiarlo tú en App Store Connect. |
| 5 | review-after | Fase 2: un borrador anterior en producción de Google se sustituye por el nuevo, y la simulación y la confirmación lo dicen. | Que no quieres conservar borradores viejos. |
| 6 | review-after | Fase 2: las novedades de App Store se guardan en el borrador de «Textos» (se ven también allí); las de Google, en el borrador de versión. | Nada. |
| 7 | review-after | Fase 2: con el tipo «Programada», la fecha se guarda a las 9:00 hora local del día elegido. | Si prefieres elegir también la hora. |
