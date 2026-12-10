---
type: spec
title: Spec — Arreglos del enlace de AdMob tras la primera prueba real
description: QUÉ y POR QUÉ de cancelar la espera del enlace, leer bien la cuenta de AdMob y permitir el retorno en la versión publicada de macOS.
tags: [sdd, spec, admob]
timestamp: 2026-12-10T20:00:00Z
topic: sdd
slug: admob-enlace-arreglos
branch: fix/admob-cancelar-enlace
status: approved (pedido por Manel el 2026-12-10 durante la prueba real del enlace; el enlace funcionó en su Mac con estos arreglos)
---

# Arreglos del enlace de AdMob

## Problem & why
La primera prueba real del enlace (spec `admob-ciclo2`) falló en tres puntos: (1) si Google muestra su propio error, no vuelve a la app y el botón «Enlazar AdMob» queda desactivado hasta 5 minutos; (2) la app decía «Esta cuenta de Google no tiene una cuenta de AdMob» aunque sí la tenía, porque leía `accounts` y la API devuelve `account`; (3) la versión publicada de macOS no tenía el permiso `network.server` del sandbox para recibir la vuelta en 127.0.0.1.

## Cost of not building it
Nadie puede enlazar AdMob: ni en depuración (punto 2) ni en la versión publicada (punto 3). Un error de Google bloquea la tarjeta 5 minutos.

## The cheapest alternative
Solo corregir la clave `account`. Deja el enlace roto en la versión publicada y el botón bloqueado tras un error de Google.

## Goals
- El enlace funciona con una cuenta real de AdMob.
- Mientras se espera a Google se puede cancelar al momento.
- La versión publicada de macOS puede recibir la vuelta.

## Non-goals / out of scope
- Cambiar el flujo OAuth, los scopes o el plazo de 5 minutos.
- Mostrar el error de forma persistente en la tarjeta (sigue siendo un aviso; además queda en el registro de depuración).

## Users & context
Manel, enlazando su cuenta de AdMob desde Store Desk en macOS.

## What the user can do
Pulsar «Enlazar AdMob», aceptar en Google y quedar enlazado; o, mientras espera, pulsar «Cancelar».

## What result they get
- Con una cuenta real: la tarjeta pasa a «Conectado» con su publisher. Referencia: la prueba de Manel del 2026-12-10, «Sí, funciona».
- Esperando: la tarjeta muestra «Esperando a Google…» y «Cancelar»; al pulsarlo, «Enlazar AdMob» vuelve a estar activo y no se guarda nada.

## What it must respect
- `admob-ciclo2`: PKCE, `state`, retorno solo en 127.0.0.1, errores sin código, token ni secreto.
- El permiso de red nuevo es solo `network.server`; nada más se amplía.

## How it proves it
- Test con la respuesta real `{"account": [...]}` de `accounts.list` (falló antes del arreglo).
- Test de núcleo: `cancel()` corta `link()` con motivo `cancelled` sobre un puerto real.
- Test de la tarjeta: «Esperando a Google…», «Cancelar», el botón vuelve a activarse, el llavero no cambia.
- `plutil -lint` de `Release.entitlements`.
- Prueba manual de Manel en su Mac: enlace correcto y credencial en el llavero.

## Behaviour
`AdMobOAuth.cancel()` cierra el puerto de retorno y `link()` acaba como cancelado. La tarjeta guarda cómo cancelar el enlace en curso y lo usa su botón «Cancelar». Los fallos del enlace se escriben con `debugPrint` (textos fijos).

## Acceptance criteria
- CA1: Dada una respuesta `{"account":[{"publisherId":"pub-7"}]}`, cuando se enlaza, entonces la credencial lleva `pub-7`.
- CA2: Dado un enlace esperando, cuando se pulsa «Cancelar», entonces el enlace acaba como cancelado, el botón vuelve a estar activo y el llavero no cambia.
- CA3: Dada la versión publicada de macOS, entonces `Release.entitlements` incluye `com.apple.security.network.server`.

## Points to clarify
- **suposición tomada** — el `debugPrint` de los fallos no filtra secretos. *Base:* todos los mensajes de `AdMobLinkException` son textos fijos (revisión de seguridad del ciclo 2). *Riesgo:* un error de otra clase podría llevar más texto.
- **decisión diferida** — probar el enlace en una compilación publicada (Xcode Cloud) con el permiso nuevo.
