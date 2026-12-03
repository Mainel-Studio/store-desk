---
type: analysis
title: Análisis — Overview de la app
description: Lectura cruzada de constitución, spec, plan y tareas de overview-de-app antes de implementar.
tags: [sdd, analysis]
timestamp: 2026-12-03T13:30:00Z
topic: sdd
slug: overview-de-app
---

# Análisis — Overview de la app

> [Spec](../specs/overview-de-app.md) · [Plan y tareas](../plans/overview-de-app.md) · [Constitución](../constitution.md)

**GATE: PASS** — 0 CRITICAL · 0 HIGH · 6 MEDIUM · 2 LOW.

## Mapa de cobertura

| REQ | Requisito (spec) | Plan | Tareas | Estado |
| --- | --- | --- | --- | --- |
| CA-1 | Resumen primera y por defecto | §2, §4.1 | T007 | covered |
| CA-2 | Foto sin red, con fecha y hora | §2, §4.2 | T006, T007 | covered (ver M2) |
| CA-3 | Foto nueva guardada y primera al reabrir | §4.4 | T002, T006 | covered |
| CA-4 | No enlazada en gris, sin peticiones | §4.3 | T005, T007 | covered |
| CA-5 | No publicada en gris | §0, §4.3 | T003, T005, T007 | covered |
| CA-6 | Sin vendedor o sin rol de ventas | §4.3, §7.4 | T003, T005, T007 | covered |
| CA-7 | Sin bucket o sin permiso de informes | §4.3 | T004, T005, T007 | covered |
| CA-8 | 30 días hasta el último con datos | §0, §3 | T001 | covered (ver M1) |
| CA-9 | US$ con la tabla; moneda sin tipo aparte con aviso | §0, §3 | T001, T005 | covered (ver M3) |
| CA-10 | Fuentes independientes, foto antigua marcada | §2, §3 | T005, T007 | covered |
| CA-11 | Sin escrituras ni ediciones abiertas | §0 | T004 | covered |
| CA-12 | Comprobar accesos en Ajustes | §3 | T008 | covered (ver M5) |
| CA-13 | Actualizar a mano con progreso | §3 | T006, T007 | covered |
| CA-14 | Respuesta de otra app no aparece | §4.5 | T006 | covered |
| CA-15 | 59 / 61 minutos | §0, §3 | T001, T006 | covered |
| Edge | Sin foto → cargando | §4.2 | T007 | AMBIGUOUS (M2) |
| Edge | Sin valoraciones → «Sin valoraciones» | §3 (`noRatings`) | T001, T005 | AMBIGUOUS (L1) |
| — | Bucket validado con patrón | §3 T004 | T004 | DRIFT aceptable (L2) |

## Hallazgos

| # | Sev. | Tipo | A (loc) | B (loc) | Conflicto | Resolver en |
| --- | --- | --- | --- | --- | --- | --- |
| M1 | MEDIUM | Contradicción | Spec › suposición «sin devoluciones restadas» | Plan §0 Ingresos/Descargas App Store | El informe de Apple trae devoluciones como filas con `Units` negativas; sumar todas las filas las resta, contra la spec, y además resta descargas. | plan |
| M2 | MEDIUM | Ambigüedad | Spec › Behaviour (sin foto → cargando) y CA-2 (fecha y hora) | T007 done-check | El done-check no pide el estado de carga ni la fecha de datos y la hora de actualización. | tasks |
| M3 | MEDIUM | Ambigüedad | Spec CA-9 («con un aviso») | T007 done-check | Ninguna tarea muestra el aviso de monedas sin convertir. | tasks |
| M4 | MEDIUM | Portador | Spec › Qué podrá hacer (ir a Ajustes › Cuentas) | T007 Interfaces (ausente) | El estado del shell es privado en `app.dart`; T007 no dice cómo navega la página a Cuentas. Un implementador aislado no lo puede deducir. | tasks |
| M5 | MEDIUM | Ambigüedad | Spec CA-12 («ve si el acceso funciona») | Plan §3 (404 = acceso correcto) | Un número de vendedor erróneo podría devolver 404 y verse como correcto: falso positivo posible. | plan |
| M6 | MEDIUM | Constitución (suelo) | Constitución principio 17 (teclado) | T007, T008 done-checks | Ningún done-check pide uso con teclado (Tab, Enter) en las tarjetas, el enlace a Cuentas y los campos nuevos. | tasks |
| L1 | LOW | Ambigüedad | Spec › Edge sin valoraciones | T001/T005 done-checks | `noRatings` está en el modelo, pero ningún test lo nombra. | tasks |
| L2 | LOW | Drift | Plan T004 (patrón del bucket) | Spec (no lo pide) | Validación extra; protege el token (principio 13). Aceptable. | — |

Nota (no hallazgo): iTunes Lookup no es App Store Connect, pero ya se usa para los iconos y es de
Apple; la decisión 2026-12-02 excluye terceros, no fuentes públicas de la propia tienda. Se deja como
`review-after` para que Manel lo confirme.

## Encaminamiento

- **plan:** M1 (excluir filas con `Units` < 0 de descargas e ingresos de App Store), M5 (definir qué
  cuenta como acceso correcto de Apple).
- **tasks:** M2, M3, M4, M6, L1 (ampliar done-checks e interfaces de T001, T005, T007, T008).
- Ningún hallazgo pide volver a `clarify` ni a `constitution`.
