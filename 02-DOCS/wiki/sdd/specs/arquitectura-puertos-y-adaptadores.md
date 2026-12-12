---
type: spec
title: Spec — Arquitectura de puertos y adaptadores, y la tienda como primer eje de la interfaz
description: WHAT y WHY de aplicar la revisión de arquitectura y de interfaz del 2026-12-12, para que una tienda o un servicio nuevo se añada sin tocar el dominio ni enredar las pantallas.
tags: [sdd, spec]
timestamp: 2026-12-12T13:40:00Z
topic: sdd
slug: arquitectura-puertos-y-adaptadores
branch: claude/project-thread-of8k1i
status: approved-autopilot (Manel aprobó el análisis y la propuesta el 2026-12-12: «solucionar los problemas detectados y aplicar la revisión realizada», sin integrar Microsoft Store; spec escrita a posteriori, no aprobada punto por punto)
---

# Arquitectura de puertos y adaptadores, y la tienda como primer eje de la interfaz

## Problem & why

La revisión del 2026-12-12 (documento «Store Desk: revisión de arquitectura y de interfaz») encontró que el dominio conoce a los clientes de las tiendas: 13 archivos de `domain/` importaban `AscClient` o `PlayClient`, el flujo de aplicar estaba copiado en cinco pantallas y AdMob estaba cableado a mano en 26 archivos. En la interfaz, Versiones, Capturas y Textos mezclaban las dos tiendas en la misma tabla y las novedades se escribían en dos sitios.

## Cost of not building it

Añadir otra tienda (por ejemplo Microsoft Store) u otro servicio como AdMob obliga a tocar el dominio, las pantallas y decenas de ternarios `apple ? … : …`, y cada tienda más enreda las pantallas.

## The cheapest alternative

Dejar la arquitectura como está y añadir cada tienda nueva con más ramas. Es más barato hoy y más caro con cada conexión que se añada.

## Goals

- El dominio, los puertos y la capa de aplicación no importan `data/` ni `adapters/`.
- Una tienda o un servicio nuevo es una carpeta en `adapters/` y una línea de registro.
- Un único flujo de aplicar (`ApplyFlow`) para todas las escrituras.
- En la interfaz la tienda es el primer eje: un selector único, color e icono por tienda, una tabla una tienda, lo pendiente separado por tienda y las novedades solo en Versiones.

## Non-goals / out of scope

- Construir el adaptador de Microsoft Store ni de ninguna tienda nueva.
- Cambiar las peticiones que se envían a las tiendas, el canal de credenciales, el Llavero o los entitlements.
- Enviar a revisión o publicar desde Store Desk.

## Users & context

Manel y el equipo de Mainel Studio, que mantienen Store Desk (app de macOS e iOS, CLI y MCP) y quieren poder añadir conexiones sin rehacer la app.

## What the user can do

Lo mismo que antes: ver y cambiar precios, descuentos, textos, capturas y versiones. En cada pantalla elige la tienda con el mismo selector y ve lo de esa tienda.

## What result they get

Las mismas peticiones a las tiendas que antes de la revisión, con pantallas que separan App Store y Google Play, y un código donde cada tienda vive en su adaptador.

## What it must respect

- Constitución, principio 14: ninguna escritura real sin el OK explícito de Manel; Simular construye exactamente las mismas peticiones que Aplicar.
- Principio 15: los cambios en rutas de escritura o de credenciales los revisa Manel. Cada puerto de escritura va en su PR y se fusiona con su visto bueno.
- Principio 16: no se cambia el comportamiento de las APIs; el código de planificación se mueve, no se reescribe.
- Principio 5: cada cambio de `core/`, `domain/` o `data/` lleva pruebas sin red.

## How it proves it

- `test/architecture/layers_test.dart`: lista de archivos del dominio que aún importan adaptadores; solo puede encoger.
- Las pruebas de «Simular = Aplicar» (`test/domain/simulate_equals_apply_test.dart` y afines) comparan método, URL y cuerpo de cada petición y pasan sin cambiar sus expectativas.
- Pruebas de cada puerto en `test/ports/` y `test/application/`.
- Batería completa y CI en verde en cada PR.
- Prueba de Manel en su Mac con cuentas reales: **pendiente** para todo lo fusionado el 2026-12-12.

## Behaviour

Fases, una o varias PR por fase:

1. Selector de tienda e identidad por tienda; nombres de idioma. Hecho (PR 38, 39).
2. Menú Resumen / Precios / Ficha (Textos, Capturas e imágenes) / Versiones; una tabla una tienda en Capturas. Hecho (PR 46, 47).
3. Barra de pendientes por tienda, novedades solo en Versiones, Preparar versión por tienda. Hecho (PR 48, 49, 50).
4. Capa de aplicación: `ApplyFlow` en las cinco escrituras. Hecho (PR 40, 41). Pendiente: controladores por pantalla y partir los archivos grandes.
5. Puertos y registro: registro de conexiones (PR 42), `AdRevenueSource` (PR 43), puertos de lectura (PR 44, 45), puerto de escritura de precios (PR 51). Pendiente: puertos de escritura de descuentos, textos, capturas y versiones, uno por PR; `ReportLibrary`; composición de `desk_queries`.
6. Repositorios sobre `LocalData` y objetos de valor. Pendiente.
7. Enmienda de la constitución (principios 7 y 8) con la regla de capas. Pendiente.

## Acceptance criteria

- [ ] `_pending` de `layers_test.dart` está vacío.
- [ ] Ningún archivo de `domain/`, `application/` o `ports/` nombra `AscClient`, `PlayClient` ni `AdMobClient`.
- [ ] Las pruebas de «Simular = Aplicar» pasan sin cambios en sus expectativas.
- [x] Cada pantalla con dos tiendas usa `DeskStoreSelector` y enseña una tienda por tabla.
- [x] Las novedades se escriben en un único sitio.
- [ ] Manel prueba en su Mac, con cuentas reales, precios, descuentos, textos, capturas y versiones.

## Points to clarify

- Las PR 40, 41 y 51 tocan rutas de escritura y se fusionaron a petición de Manel sin prueba con cuentas reales; la prueba queda pendiente.
- Esta spec se escribió después de empezar el trabajo: el control ASDD del Mac la pidió al intentar fusionar la PR 51 desde allí.
