---
type: spec
title: Spec — Google Play vuelve a enviar a revisión al aplicar
description: Quitar changesNotSentForReview del commit de Google Play porque Google lo rechaza, y avisar de que aplicar envía a revisión.
tags: [sdd, spec, google, revision, capturas, textos]
timestamp: 2026-12-11T13:00:00Z
topic: sdd
slug: google-enviar-a-revision
branch: claude/project-thread-h7vbku
status: approved (Manel lo pidió el 2026-12-11 tras ver los errores 400 al aplicar capturas de Sudokuly: «que envíe a revisión los cambios, mostramos el aviso y ya está»)
---

# Spec — Google Play vuelve a enviar a revisión al aplicar

> Slug: `google-enviar-a-revision` · Estado: aprobada · Creada: 2026-12-11
> Corrige: [gestion-de-versiones](gestion-de-versiones.md), plan §18 → §19.

## Problem & why

Desde el PR 28 todo commit de edición de Google Play lleva `changesNotSentForReview=true`.
Google lo rechaza en apps en estado normal (400 «Changes are sent for review automatically…
must not be set»), así que con Sudokuly no se aplicó ninguna captura. La API no tiene borrador
de ficha. Manel decide volver a enviar a revisión y avisarlo; cada usuario controla la
publicación con la publicación gestionada de Play Console.

## Cost of not building it

Ningún cambio de ficha llega a Google Play desde Store Desk: cada lote falla con 400.

## The cheapest alternative

Quitar el parámetro y ajustar los avisos (esto). Reintentar sin el parámetro tras el error
no aporta nada: en el estado normal la primera llamada falla siempre.

## Goals

- Volver a aplicar en Google Play.
- Que el usuario sepa que aplicar envía a revisión y cómo controlar la publicación.

## Non-goals / out of scope

- Activar o leer la publicación gestionada desde la app (la API no lo expone).
- Los 4 fallos de imágenes de referencia (overview, pricing workspace), que ya fallan en main.

## Users & context

Manel y cualquier usuario de Store Desk con apps en Google Play.

## What the user can do

Aplicar textos, capturas y versiones en Google Play otra vez.

## What result they get

Google recibe los cambios y los envía a revisión; con la publicación gestionada activa, no se
publican hasta que el usuario pulse «Publicar» en Play Console.

## What it must respect

- Sigue `ERROR_IF_IN_REVIEW`: nunca pisa un envío en revisión.
- Los avisos dicen la verdad: en Google Play aplicar envía a revisión.
- Si Google pide el parámetro (error contrario, p. ej. tras un rechazo), se explica en el
  idioma del usuario y no se aplica nada.

## How it proves it

`test/data/retry_policy_test.dart` (commit sin el parámetro, error contrario traducido, el
otro error se deja tal cual) y las pruebas de commits de Google con la URL sin el parámetro.

## Behaviour

Commit de edición: `POST …/edits/{id}:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW`.
El resto del flujo (lotes, borrado de la edición si falla) no cambia.

## Acceptance criteria

- CA-1: la URL de commit solo lleva `changesInReviewBehavior=ERROR_IF_IN_REVIEW`.
- CA-2: `listingConfirmGoogleWarning`, `shotsIntro`, `shotsConfirmNote` y
  `shotsGoogleWholeListing` (es/en) avisan del envío a revisión y de la publicación gestionada.
- CA-3: «Changes cannot be sent for review automatically…» → `CoreCode.googleManualReview`.

## Points to clarify

Ninguno abierto: decisión de Manel del 2026-12-11.
