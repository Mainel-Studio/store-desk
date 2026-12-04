---
type: spec
title: Retirar las reexportaciones transitorias del core
description: Publicar la retirada de rutas privadas que ya no tienen consumidores conocidos.
topic: sdd
slug: retirar-reexportaciones-core
branch: main
status: approved
timestamp: 2026-12-04T10:00:00Z
---

# Retirar las reexportaciones transitorias del core

## Problem & why

Las rutas transitorias de la app conservan una segunda vía de acceso a símbolos del core. La retirada reduce la superficie de compatibilidad después de migrar a sus consumidores.

## Cost of not building it

Los consumidores nuevos pueden volver a depender de rutas privadas que ya cumplieron su función de transición.

## The cheapest alternative

Mantener las reexportaciones conserva compatibilidad con consumidores externos desconocidos, a costa de mantener dos vías de acceso.

## Goals

- Mantener una vía pública de acceso a los símbolos compartidos.
- Conservar el comportamiento de la app, la CLI y MCP.

## Non-goals / out of scope

- Cambiar el canal de credenciales, el acceso al Llavero o los envíos a tiendas.
- Incluir Windows/MSIX o cambios locales ajenos en la publicación.

## Users & context

El equipo mantiene Store Desk y sus herramientas en un repositorio privado. El acceso público al paquete está disponible para todos los consumidores del repositorio.

## What the user can do

Seguir usando las funciones de Store Desk, la CLI y MCP a través de sus entradas actuales.

## What result they get

Los consumidores del repositorio acceden a los mismos símbolos sin depender de los 19 archivos transitorios.

## What it must respect

Se conservan los contratos del Llavero, la confirmación de escrituras y los datos locales. Los cambios ajenos siguen en el checkout y la verificación utiliza tiendas simuladas.

## How it proves it

La [revisión ASDD](../reviews/retirar-reexportaciones-core.md) registra las tres lentes sobre el diff de `10a7fac`. La [ficha de retirada](../../ftd/retirar-reexportaciones-core.md) recoge los análisis y las suites completas. La búsqueda externa cubrió los repositorios y checkouts accesibles.

## Behaviour

Los flujos de aplicación, simulación y lectura conservan su comportamiento. Las 19 rutas privadas retiradas dejan de estar disponibles.

## Acceptance criteria

- [ ] Las 19 rutas del inventario están ausentes y el repositorio tiene cero referencias a ellas.
- [ ] El análisis y las suites completas de Flutter y CLI/MCP pasan.
- [ ] El panel de corrección, seguridad y pruebas revisa el diff y se registra para la publicación.
- [ ] El remoto recibe la retirada sin incluir el trabajo de Windows/MSIX.

## Points to clarify

Ninguno sobre el alcance. Manel aprobó la especificación el 4 de diciembre de 2026 y autorizó la publicación de la retirada sin Windows/MSIX ni cambios locales ajenos.
