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
- 2026-12-08 — Rediseño `d05d935`: cola de disco por cuenta y solo se guarda la cuenta actual.
- 2026-12-08 — Unión del arreglo remoto `8f8ec89` (`552f34d`), con sus reglas llevadas a la copia, al filtro y al resumen de cada app. Pruebas `b68a6fb`.
- 2026-12-08 — Panel sobre `b68a6fb` → `add645f` (cobros tardíos en el resumen de cada app; versión de copia por tienda). Panel sobre `add645f` → `74bec82` (pruebas y filtro de filas cobradas).
- 2026-12-08 — Panel final sobre `74bec82` sin hallazgos que corregir, registrado. 1319 pruebas. Rama subida y PR [Mainel-Studio/store-desk#2](https://github.com/Mainel-Studio/store-desk/pull/2) abierto.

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
| 8 | review-after | Apple y Google llevan versión de copia propia (Apple 1, Google 2); las copias v1 de Google se ignoran y se vuelven a pedir, sin borrar el fichero. | Que no te importa que el fichero viejo quede hasta que se sobrescriba. |
| 9 | review-after | El resumen de cada app lee también el informe de ventas de Google del mes siguiente a su ventana, si no es futuro. | Que las cifras de los primeros días de mes coinciden con la consola. |
