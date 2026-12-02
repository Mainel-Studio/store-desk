---
type: spec
title: Spec — Harness rsc 4.2.2 versionado
description: WHAT y WHY de subir la actualización local del harness rsc (4.2.1 → 4.2.2) sin dejar de versionar el propio harness.
tags: [sdd, spec, harness]
timestamp: 2026-12-02T09:00:00Z
topic: sdd
slug: harness-rsc-4-2-2
branch: main
status: approved
---

# Spec — Harness rsc 4.2.2 versionado

> Slug: `harness-rsc-4-2-2` · Status: aprobada por Manel (2026-12-02: «Sube también los cambios del harness»).
> Created: 2026-12-02 · Inherits: [constitution](../constitution.md)

## Problem & why

La copia local tenía sin commit la actualización de rsc a 4.2.2 (versión, digests, sincronización de
conocimiento, una URL de proveedor) y un `.gitignore` ampliado. Quien clone Mainel-Studio tendría el
harness en 4.2.1 y un estado distinto al de Manel.

## Cost of not building it

Cada sesión vería esos ficheros como cambiados, y el repositorio compartido quedaría en otra versión
del harness.

## The cheapest alternative

Descartar los cambios locales. Se perdería la actualización y rsc la volvería a escribir.

## Goals

- El repositorio declara rsc 4.2.2 con sus ficheros gestionados al día.
- `.gitignore` ignora el estado de verdad local (memoria, copias, registros, `.worktrees/`, ficheros
  gestionados de Codex) y no ignora el harness versionado.

## Non-goals / out of scope

- Cambiar código de la app.
- Reglas de `.git/info/exclude` (local, no se versiona).

## Users & context

Manel y quien clone Mainel-Studio con el harness.

## What the user can do

Clonar el repositorio y obtener el harness en la misma versión que usa Manel.

## What result they get

`.rsc.json` y `.rsc/.version` en 4.2.2, y `git ls-files -ci --exclude-standard` sin ficheros del
harness ignorados por `.gitignore`.

## What it must respect

- Decisión de versionar el harness (unificar-mainel: «Mainel + harness subido»).
- Nada de rutas personales ni secretos en lo versionado.

## How it proves it

`git check-ignore` sobre los ficheros versionados solo señala reglas de `.git/info/exclude`; escaneo
del diff sin `/Users/`, correos ni claves; panel de tres revisores registrado.

## Behaviour

Sin cambio de comportamiento de la app. El harness pasa a 4.2.2.

## Acceptance criteria

```text
Given el repositorio tras el commit
When se ejecuta git ls-files -ci --exclude-standard
Then ningún fichero listado lo ignora una regla de .gitignore
```

## Points to clarify

- **suposición tomada** — rsc podría volver a añadir a `.gitignore` las reglas que ignoran el harness
  en una próxima actualización. *Base:* las escribió la actualización 4.2.2. *Riesgo:* habría que
  quitarlas de nuevo.

## Revisions

- 2026-12-02 — creada.
- 2026-12-02 — el cursor de sincronización y los ficheros de auto-actualización de rsc se ignoran; `.rsc/knowledge-sync.json` deja de versionarse (rsc lo recrea en local).
