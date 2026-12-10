---
type: spec
title: Spec — Importar borrador de fichas e imágenes desde una carpeta
description: QUÉ y POR QUÉ de cargar textos e imágenes de una app desde una carpeta al borrador local, y de que aplicar un idioma nuevo de App Store no falle con 409.
tags: [sdd, spec, textos, capturas, importar]
timestamp: 2026-12-10T16:40:00Z
topic: sdd
slug: importar-borrador
branch: claude/project-thread-8s502u
status: approved (Manel pidió la función el 2026-12-10, la usó con Sudokuly 1.2.0 y pidió el PR tras documentar el formato; spec escrita a posteriori desde el FTD)
---

# Spec — Importar borrador de fichas e imágenes desde una carpeta

> Slug: `importar-borrador` · Estado: aprobada · Creada: 2026-12-10
> Viene de: [FTD importar-borrador](../../ftd/importar-borrador.md) · Formato: `docs/import-draft.md`
> Se apoya en: [textos-de-ficha](textos-de-ficha.md) y [gestion-de-versiones](gestion-de-versiones.md) (fase 5b).

## Problem & why

Preparar una versión en 15 idiomas a mano en Store Desk son cientos de campos y de imágenes. El MCP
solo lee, así que un agente no puede dejar el borrador listo. Manel pidió que Store Desk facilite esta
operación (2026-12-10, Sudokuly 1.2.0).

## Cost of not building it

Cada versión cuesta horas de copiar y pegar, con riesgo de equivocarse de idioma o de ranura.

## The cheapest alternative

Escribir a mano en el fichero de datos de la app: imposible, está en el sandbox y no es un formato público.

## Goals

- Cargar en el borrador local los textos de un JSON y las imágenes de una carpeta, para una app.
- Que aplicar un idioma nuevo de App Store funcione a la primera.

## Non-goals / out of scope

- Enviar nada a las tiendas al importar. Enviar a revisión. Vídeos. Notas de versión de Google Play.

## Users & context

Manel, con la carpeta preparada por él o por un agente, en la app de escritorio.

## What the user can do

- Pulsar «Importar borrador…» en Textos, elegir una carpeta, ver el resumen con los avisos y confirmar o cancelar.

## What result they get

- Los campos y ranuras importados quedan en el borrador, como si los hubiera escrito a mano. Lo demás del borrador sigue igual.
- Al aplicar un idioma nuevo de App Store, la localización de versión que Apple crea sola se rellena en vez de fallar con 409.

## What it must respect

- Nada se envía al importar. Nada se guarda antes de confirmar.
- Las imágenes se validan con las especificaciones que da App Store Connect en cada lectura; lo que no encaja se avisa y no se importa.
- Tras un 409, solo se rellena una localización vacía en los campos del paso; si tiene texto, no se pisa y queda el fallo.

## How it proves it

- `test/domain/draft_import_test.dart`, `test/features/draft_import_flow_test.dart`.
- `test/data/screenshots_data_test.dart`: forma real de la ref data (cabecera y búsqueda en `DEFAULT_PROFILE`, plataforma `ANY`).
- `test/domain/listing_apply_test.dart`: los dos casos del 409.
- Uso real: Sudokuly 1.2.0, 15 idiomas, 131 campos y 90 ranuras (2026-12-10).

## Behaviour

1. Elegir carpeta → leer el primer JSON válido y las imágenes de las carpetas de idioma.
2. Leer las fichas y los grupos de imágenes de cada tienda.
3. Mostrar el resumen con contadores y avisos; cancelar no cambia nada.
4. Confirmar → copiar las imágenes usadas a la biblioteca y guardar el borrador.
5. Aplicar (botones de siempre) → si App Store responde 409 al crear la localización de versión,
   releer y rellenar con PATCH la que creó Apple, solo si está vacía en esos campos.

## Acceptance criteria

1. Una carpeta con el formato de `docs/import-draft.md` llena el borrador sin enviar nada.
2. Sin JSON válido, se avisa y no se cambia nada.
3. Cabecera y búsqueda de App Store se colocan en el grupo de todos los dispositivos.
4. Un 409 al crear la localización de versión de un idioma recién creado termina en «Applied».

## Points to clarify

Ninguno abierto. Queda para después: limpiar del borrador los idiomas nuevos que ya existen en la
tienda (hoy sale un aviso «falta el nombre» que no bloquea).
