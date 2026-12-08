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
- 2026-12-08 — Panel de tres refutadores: 5 fallos reales y huecos de pruebas. Ronda 1 (`34774dc`) y ronda 2 de pruebas; segunda revisión de pruebas hecha.
- 2026-12-08 — Manel: la copia antigua se borra al cambiar de cuenta → CA15 (`77523b5`).
- 2026-12-08 — Panel sobre `54c9933`: carrera al borrar durante una escritura → `97afdab`. Panel corto sobre `97afdab`: más carreras y una petición tardía de la cuenta antigua. Manel aprueba rediseñar: cola por cuenta y solo la cuenta actual.

## Decision queue

| # | Tipo | Decisión tomada | Qué confirmar |
|---|------|-----------------|---------------|
| 1 | review-after | Un 404 de Apple para un día de 8 a 359 días se guarda como «sin ventas». | Que una app sin ventas ese día da 404 en tu cuenta. |
| 2 | review-after | Los 3 últimos días de Apple son provisionales (se renuevan cada 60 min). | Si Apple corrige días más viejos en tus informes. |
| 3 | review-after | Un mes de Google pasa a definitivo el día 15 del mes siguiente; los 7 días finales sin datos son «no publicados». | Si ves cifras de Google que cambian más tarde. |
| 4 | review-after | El botón «Borrar» va en una fila propia bajo el campo de la cuenta en Ajustes. | Aspecto en móvil y escritorio. |
| 5 | review-after | `rsc risk` no se ejecutó (permiso denegado). El panel sí. | Si quieres `rsc risk` antes de fusionar. |
| 6 | review-after | Vaciar el campo de vendedor o bucket cuenta como cambio de cuenta y borra la copia. | Que es lo esperado. |
| 7 | review-after | Un mes de Apple con error 429 no se reparte en días; queda «parcial». | Que prefieres «parcial» a más peticiones. |
