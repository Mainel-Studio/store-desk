---
type: progress
title: Progreso — Copia local de informes de las tiendas
topic: sdd
slug: cache-informes-tiendas
---

# Progreso — Copia local de informes de las tiendas

> Spec: [cache-informes-tiendas](../specs/cache-informes-tiendas.md) · modo: autopiloto (Manel, 2026-12-08)

## Estado

- 2026-12-08 — spec aprobada; plan en autopiloto.
- 2026-12-08 — T1–T3 hechas con TDD; T4 hecha. [Verificación](../verifications/cache-informes-tiendas-2026-12-08.md): PASS.

## Decision queue

| # | Tipo | Decisión tomada | Qué confirmar |
|---|------|-----------------|---------------|
| 1 | review-after | Un 404 de Apple para un día de 8 a 359 días se guarda como «sin ventas». | Que una app sin ventas ese día da 404 en tu cuenta. |
| 2 | review-after | Los 3 últimos días de Apple son provisionales (se renuevan cada 60 min). | Si Apple corrige días más viejos en tus informes. |
| 3 | review-after | Un mes de Google pasa a definitivo el día 15 del mes siguiente; los 7 días finales sin datos son «no publicados». | Si ves cifras de Google que cambian más tarde. |
| 4 | review-after | El botón «Borrar» va en una fila propia bajo el campo de la cuenta en Ajustes. | Aspecto en móvil y escritorio. |
| 5 | review-after | `rsc risk` y el panel de tres refutadores no se ejecutaron. | Si quieres el panel antes de fusionar. |
