---
type: spec
title: Spec — Fase 1, que compile y arranque
description: WHAT y WHY de dejar Store Desk 0.1 compilando, sin avisos del analizador y arrancando, sin cambiar su comportamiento.
tags: [sdd, spec]
timestamp: 2026-11-29T12:30:00Z
topic: sdd
slug: fase-1-compilar-y-arrancar
branch: main
status: approved
---

# Spec — Fase 1, que compile y arranque

> Slug: `fase-1-compilar-y-arrancar` · Status: approved · Created: 2026-11-29
> Inherits: [constitution](../constitution.md) · Feature document: [FTD](../../ftd/fase-1-compilar-y-arrancar.md)
> Promovida desde FTD porque `rsc risk` dio tier 2: el formateo toca las rutas always-human de escritura en tiendas.

## Problem & why

Store Desk 0.1 se escribió sin Flutter a mano. No pasaba el analizador (4 errores) y no tenía el
formato que exige la constitución. Sin esto no se puede trabajar en las fases siguientes.

## Cost of not building it

Ninguna fase posterior puede empezar: no hay tests, ni modo Simular, ni lecturas reales sobre una
base que no compila.

## The cheapest alternative

Corregir solo los 4 errores y dejar el formato. No basta: el principio 4 exige formato limpio en
cada commit, y dejar las rutas de escritura fuera del formato aplaza el mismo diff a la Fase 3.

## Goals

- El código compila, el analizador no da avisos y el formato está limpio.
- La app arranca en macOS y se recorre sin claves.

## Non-goals / out of scope

- Ningún cambio de comportamiento: ni de cálculo de precios, ni de peticiones a las tiendas, ni de UI.
- Tests del núcleo (Fase 2), modo Simular y llamadas reales (Fase 3), mejoras (Fase 4).

## Users & context

Manel, único usuario, en su Mac, preparando la herramienta interna antes de usarla con cuentas reales.

## What the user can do

Abrir la app sin claves, moverse por Precios, Cuentas, Historial y Ajustes, y crear una app en el
registro local.

## What result they get

La misma app que describe el README, ahora arrancando. En las rutas de escritura a las tiendas el
código es equivalente al original token a token, salvo espacios, saltos de línea, llaves y comas.

## What it must respect

- Constitución v1.0.0, principios 4 (formato y analizador), 7–9 (capas, clientes, errores), 13–15
  (secretos, escrituras, rutas always-human).
- Decisión registrada: las rutas `store-writes` requieren revisión humana.

## How it proves it

- `flutter analyze`: «No issues found!»; `dart format --set-exit-if-changed`: 0 cambiados.
- Comparación token a token de cada archivo de `lib/` contra `HEAD` tras las sustituciones previstas.
- `flutter build macos --debug` y `flutter run -d macos` sin excepciones.
- `flutter test` con `test/app_smoke_test.dart` en verde.
- Revisión de tres refuters y aprobación de Manel del diff en las rutas always-human.

## Behaviour

- Main path: la app arranca y muestra Precios; la barra lateral cambia de pantalla.
- Edge cases: sin claves en el llavero, Cuentas muestra el aviso y nada falla.
- Error paths: sin cambios respecto al original (los errores de API siguen en `ApiException`).

## Acceptance criteria

- Given el código de la fase, When se ejecuta `flutter analyze`, Then no hay errores, avisos ni infos.
- Given el código de la fase, When se ejecuta `dart format --set-exit-if-changed lib test`, Then sale 0.
- Given `asc_client.dart`, `play_client.dart` y `pricing_service.dart`, When se comparan sin espacios, llaves ni comas con `HEAD`, Then son idénticos.
- Given la app sin claves, When se recorren las cuatro pantallas y se guarda una app nueva, Then no hay excepciones y el registro local contiene la app.

## Points to clarify

- **suposición tomada** — `material_ui` sustituye a `package:flutter/material.dart` sin cambios de API. *Base:* paquete oficial de Flutter, indicado por el aviso de obsolescencia, y el analizador y la build pasan. *Riesgo:* una diferencia visual sutil; se vería al recorrer la app.
- **suposición tomada** — `initialValue` equivale a `value` en el desplegable de apps de Apple. *Base:* el valor solo cambia con `onChanged` del propio campo, y el campo se recrea al cargar la lista. *Riesgo:* el desplegable no reflejaría un cambio externo de `_appleId`, que hoy no existe.
- **suposición tomada** — Las rutas always-human cambian solo en 10 llaves de un `if` de una sentencia. *Base:* `dart format` del original contra el actual; aprobado por Manel el 2026-11-29. *Riesgo:* ninguno conocido; sin tests de esas rutas hasta la Fase 2.
