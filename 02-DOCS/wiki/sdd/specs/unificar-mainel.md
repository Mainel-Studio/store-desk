---
type: spec
title: Spec — Un solo repositorio en Mainel-Studio
description: WHAT y WHY de unir el historial personal (precio de la app, i18n, harness) con la publicación de Mainel-Studio y dejar Mainel-Studio como único remoto.
tags: [sdd, spec, git, release]
timestamp: 2026-12-01T19:00:00Z
topic: sdd
slug: unificar-mainel
branch: chore/unificar-mainel
status: approved
---

# Spec — Un solo repositorio en Mainel-Studio

> Slug: `unificar-mainel` · Status: aprobada por Manel (2026-12-01: «Mainel + harness subido»,
> «Sí, fusiona», «Ya ha terminado la internacionalización, súbelo todo»).
> Created: 2026-12-01 · Inherits: [constitution](../constitution.md)

## Problem & why

Store Desk vivía en dos remotos con historiales distintos. El personal tenía el precio de la app,
los grupos de precios, la i18n y el harness. Mainel-Studio tenía la publicación en inglés: licencia,
documentación, iconos, entitlements y el guardado nativo en el Llavero. El trabajo se centra ahora
en Mainel-Studio, así que todo debe estar allí en una sola historia.

## Cost of not building it

Cada cambio habría que llevarlo a mano a dos sitios. Las ramas divergen más con cada commit, y la
publicación de Mainel-Studio se queda sin el precio de la app ni la i18n.

## The cheapest alternative

Copiar ficheros sueltos a Mainel-Studio sin fusionar historiales. Se pierde el historial del trabajo
personal y del harness, y los conflictos se resolverían a ciegas. No basta.

## Goals

- `main` de Mainel-Studio contiene el trabajo personal, la i18n y el harness, sobre su publicación.
- El proyecto tiene un solo remoto: Mainel-Studio, como `origin`.

## Non-goals / out of scope

- Ninguna funcionalidad nueva ni cambio de comportamiento propio de esta rama.
- No se toca ninguna tienda real.
- No se reescribe la historia de Mainel-Studio (sin push forzado).
- No se borra el remoto personal en GitHub; solo se quita de la configuración local.

## Users & context

Manel y quien clone el repositorio de Mainel-Studio.

## What the user can do

Clonar Mainel-Studio y obtener la app completa, con el harness, desde un único remoto.

## What result they get

Un `main` que avanza sin forzar desde `d0816b3` e incluye el precio de la app, los grupos de precios,
la i18n inglés/español, la documentación en inglés y el guardado nativo en el Llavero.

## What it must respect

- Constitución 14 y 15: ninguna escritura real en tienda.
- No versionar secretos.
- Los tests y fixtures usan nombres de demostración (Demo App, `demo_supporter_pack`), no apps reales.
- El guardado de credenciales va por el canal nativo `store_desk/keychain`; `Keychain.write` no vuelve.

## How it proves it

En la rama, antes de subir: `flutter analyze` y `dart analyze` sin avisos, 511 tests de la app y 11 de
las herramientas en verde, `flutter build macos --debug` correcto, `mainel/main` es ancestro de la
rama, y un escaneo del diff sin ficheros ni contenido de secretos.

## Behaviour

La rama `chore/unificar-mainel` une el `main` personal (con la i18n) y `mainel/main`. Los conflictos se
resuelven tomando de Mainel-Studio la publicación y el Llavero nativo, y del `main` personal las
funcionalidades y el harness.

## Acceptance criteria

```text
Given la rama chore/unificar-mainel
When se sube a Mainel-Studio main
Then el push avanza sin forzar y los tests, el análisis y la compilación están en verde
```

```text
Given el repositorio local tras la subida
When se listan los remotos
Then solo existe origin, apuntando a github.com/Mainel-Studio/store-desk
```

## Points to clarify

- **decisión diferida** — el mensaje nativo de error del Llavero (Swift) sigue solo en español.

## Revisions

- 2026-12-01 — creada para la subida de la unificación.
