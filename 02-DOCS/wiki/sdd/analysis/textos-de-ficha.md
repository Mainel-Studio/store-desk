---
type: analysis
title: Análisis — Textos de ficha
description: Lectura cruzada de constitución, spec, plan y tareas de textos-de-ficha antes de implementar.
tags: [sdd, analysis]
timestamp: 2026-12-02T14:00:00Z
topic: sdd
slug: textos-de-ficha
---

# Análisis — Textos de ficha

> [Spec](../specs/textos-de-ficha.md) · [Plan y tareas](../plans/textos-de-ficha.md) · [Constitución](../constitution.md)

**GATE: PASS** (2026-12-02, tras resolver) — inicialmente BLOCKED: 0 CRITICAL · 1 HIGH · 5 MEDIUM · 2 LOW.

Resolución: hallazgo 1 → Manel elige la opción (b), CA-19; hallazgos 2–5, 7, 8 → resueltos en plan y
tareas (commit 90b345f); hallazgo 6 → aceptado.

## Cobertura

| REQ | Requisito (spec) | Plan | Tareas | Estado |
|-----|------------------|------|--------|--------|
| CA-1 | ver textos de las dos tiendas | §3 lectura, §4 | T004, T005, T010, T011 | covered |
| CA-2 | borrador persiste | §4 | T003, T011 | covered |
| CA-3 | límite superado no se simula | §3 validate | T002, T008 | covered |
| CA-4 | avisos de keywords | §3 validate | T002, T011 | covered |
| CA-5 | confirmado = enviado | §0, §3 | T008, T009, T012 | covered |
| CA-6 | solo lectura sin versión | §3 | T004, T011 | covered |
| CA-7 | preparar versión | §3 | T006, T009, T012 | covered |
| CA-8 | idioma nuevo incompleto | §3 | T002, T008, T012 | covered |
| CA-9 | conflictos | §3 reconcile | T008, T009, T012 | covered |
| CA-10 | App Store parcial | §3 apply | T009, T012 | covered |
| CA-11 | Google todo o nada | §3 apply | T007, T009 | covered |
| CA-12 | CLI/MCP simulan igual | §2 | T013 | covered (ver hallazgo 1) |
| CA-13 | datos antiguos cargan | §4 | T003 | covered |
| CA-14 | solo hosts permitidos | §0 | T001, T006, T007 | covered |
| CA-15 | versión + textos en un Aplicar | §2, §3 | T008, T009, T012 | covered |
| CA-16 | idioma en info y versión | §3 | T006, T008 | covered |
| CA-17 | no cancelar revisión en Google | §0, §3 | T007, T009 | covered |
| CA-18 | nombre/subtítulo bloqueados | §3 | T002, T004, T011 | covered |
| — | Descartar borrador (campo, idioma, app) | §3 draft | — | GAP |
| — | Elegir plataforma en App Store | §3 snapshot | — | GAP |
| — | Aviso de ediciones de Google en la confirmación | §7 riesgo 1 | — | GAP |

Sin DRIFT: todas las tareas trazan a un criterio.

## Hallazgos

| # | Sev. | Tipo | A | B | Conflicto | Se resuelve en |
|---|------|------|---|---|-----------|----------------|
| 1 | HIGH | Contradicción | plan §3 `play.readListings` (abre y borra una edición) | decisions.md 2026-11-30 («MCP opcional y de solo lectura») y constitución §14 | Leer la ficha de Google exige crear y borrar una edición, lo que invalida otra edición abierta de la misma cuenta. Desde la GUI lo dispara Manel al abrir «Textos»; desde MCP lo dispararía un agente, y «solo lectura» deja de ser cierto en el efecto. | clarify (decisión de Manel) |
| 2 | MEDIUM | GAP | spec «What the user can do» (descartar) | tareas | Ninguna tarea ni CA cubre descartar el borrador. | tasks (añadir a T011) |
| 3 | MEDIUM | GAP | spec «Varias plataformas» | tareas | Elegir plataforma no tiene done-check. | tasks (añadir a T011) |
| 4 | MEDIUM | GAP | spec clarify «aviso en la confirmación» | tareas | El aviso sobre ediciones de Google no tiene tarea. | tasks (añadir a T012) |
| 5 | MEDIUM | Constitución | plan §3 snapshot `appInfo.editable` en data | constitución §8 | Decidir si algo es editable es regla de negocio; el cliente debe devolver el estado y `core` decidir. | plan (mover a `core`) |
| 6 | MEDIUM | Ambigüedad | plan §7 riesgo 2 | doc Apple | Estados editables de la información de la app sin documentar; se acepta con la lista de `core` y la prueba real. | aceptar |
| 7 | LOW | Ambigüedad | spec «Recargar» | tareas | Sin done-check explícito. | tasks |
| 8 | LOW | Ambigüedad | suposición «número de versión +1» | T012 | Sin done-check. | tasks |

**Por qué importa el 1.** Si Manel usa la misma cuenta de servicio en CI, una consulta del MCP
mientras sube un build rompe esa subida. Pasaría sin que nadie lo haya pedido de forma explícita.

## Enrutado

- **clarify (Manel):** hallazgo 1. Opciones: (a) aceptar: abrir y borrar una edición cuenta como
  lectura; (b) CLI/MCP leen Google solo de la última lectura que hizo la GUI y lo dicen; (c) CLI/MCP
  no leen Google, solo App Store. Recomendada: (b).
- **plan:** hallazgo 5.
- **tasks:** hallazgos 2, 3, 4, 7, 8 (ampliar done-checks de T011 y T012, sin tareas nuevas).
- **aceptar:** hallazgo 6.
