---
type: progress
title: Progreso — Overview de la app
description: Registro del bucle ASDD de overview-de-app y su cola de decisiones.
tags: [sdd, progress]
timestamp: 2026-12-03T12:30:00Z
topic: sdd
slug: overview-de-app
---

# Progreso — Overview de la app

> Spec: [overview-de-app](../specs/overview-de-app.md) · Modo: autopiloto

## Registro

- 2026-12-03 — `specify`: spec escrita, revisión en frío (5 hallazgos, incorporados), gate PASS.
- 2026-12-03 — `clarify`: sin preguntas que bloqueen; supuestos anotados abajo.
- 2026-12-03 — `plan` + `tasks`: 9 tareas + cierre; T003 y T004 tier 2.
- 2026-12-03 — `analyze`: GATE PASS (6 MEDIUM, 2 LOW, resueltos en plan/tasks).

## Decision queue

- [review-after] Q1 — ingresos = ventas brutas estimadas, no lo que cobra Mainel, spec › Points to clarify, clarify
- [review-after] Q2 — ingresos en US$ con los tipos de la tabla de índices de la app, spec › CA-9, clarify
- [review-after] Q3 — puntuación de App Store del escaparate de EE. UU., spec › Points to clarify, clarify
- [review-after] Q4 — puntuación de Google = Total Average Rating del último día, sin número si no viene, spec › Points to clarify, clarify
- [review-after] Q5 — descargas = primeras descargas / instalaciones de usuario, spec › Points to clarify, clarify
- [review-after] Q6 — refresco automático solo si la foto tiene más de una hora, spec › CA-15, clarify
- [review-after] Q7 — sección «Resumen» en español y «Overview» en inglés, spec › Points to clarify, clarify
- [review-after] Q8 — App Store con varias plataformas: publicada si alguna lo está, cifras sumadas, spec › Points to clarify, clarify
- [review-after] Q9 — boceto de la tarjeta escrito por el agente como referencia, spec › What result they get, specify
- [review-after] Q10 — puntuación de App Store por iTunes Lookup (pública de Apple, ya usada para iconos), plan §0, analyze
