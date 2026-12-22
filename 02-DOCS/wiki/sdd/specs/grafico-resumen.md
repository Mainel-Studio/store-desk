---
type: spec
title: Spec — Gráfico de evolución en el Resumen
description: QUÉ y POR QUÉ de ver la evolución de descargas, ingresos y anuncios, y qué pasó después de cada cambio enviado.
tags: [sdd, spec]
timestamp: 2026-12-22T14:42:00Z
topic: sdd
slug: grafico-resumen
branch: claude/project-thread-53qd8i
status: approved
---

# Spec — Gráfico de evolución en el Resumen

> Slug: `grafico-resumen` · Estado: aprobada por Manel sobre bocetos (22 dic 2026)
> Hereda: [constitución](../constitution.md) · Se apoya en [historico-local-metricas](historico-local-metricas.md), [ingresos-admob](ingresos-admob.md) y el Historial

## Problem & why
El Resumen dice cuánto (58.265 descargas, +3 %), no cuándo ni por qué. Manel quiere responder a dos
preguntas: «¿cómo van mis apps?» y «¿funcionó el cambio que hice?».

## What the user can do
- Pulsar Descargas, Ingresos o Anuncios en los totales para ver su gráfico. Pulsar otra vez la
  elegida lo oculta, junto con la tabla de cambios. La app recuerda la última elección; la primera
  vez sale abierto en Descargas.
- Verlo en el Resumen de todas las apps y en el de cada app, que gana los totales y el selector de
  periodo (7, 30 y 90 días, 1 año y todo).
- Separar el total por tienda y, en todas las apps, por app.
- Recorrer el gráfico con el ratón, el dedo o las flechas del teclado y leer cada punto.
- Ver los cambios enviados desde Store Desk como marcas numeradas y, debajo, la media diaria de
  los 7 días anteriores y los 7 posteriores.

## Behaviour
- **Una sola escala.** Nunca se mezclan descargas y dólares en el mismo gráfico.
- **Tramos:** días en 7 y 30 días, semanas en 90, meses en un año. «Todo» elige según la
  duración; si alguna parte solo existe como bloque de Apple (meses o años), va por años.
- **Periodo anterior** en gris, solo en «Total» y nunca con «Todo».
- **Sin dato no es cero.** La línea se corta tras el último día publicado de todas las tiendas que
  suman en ella, y deja un hueco en un día que falló. Un tramo de varios días al que le falta
  alguno se une con línea discontinua. Los días anteriores al primer dato de una app no cuentan.
- **Por app:** las 4 con más cifra; las demás, juntas en «Otras».
- **Cambios:** una marca por día, app y tipo, si se aplicó algo. La comparación usa solo esa app y
  las tiendas cambiadas, y no cuenta el día del cambio. Si aún faltan días publicados, lo dice.
- Todo sale del histórico local: no pide nada a las tiendas.
- Sin histórico de la app (sin acceso a informes), el Resumen de una app sigue como antes.

## Límites que se dicen en pantalla o en la ayuda
- La fecha de un cambio es la del envío desde Store Desk: una versión o unos textos pueden llegar
  al público después, y los cambios hechos fuera no aparecen.
- Antes y después no demuestra la causa.

## Out of scope
Países, exportar, comparar dos apps a elección, una sección «Estadísticas» propia, widgets, CLI y MCP.

## Acceptance criteria
- **CA1:** la suma de los puntos de un periodo completo es la cifra del total. *(`metric_trend_test`)*
- **CA2:** un día sin publicar no es 0: la línea se corta. *(idem)*
- **CA3:** un bloque anual de Apple nunca se reparte entre meses ni días. *(idem)*
- **CA4:** antes/después usa 7 días a cada lado, solo de la app y tiendas cambiadas. *(idem)*
- **CA5:** pulsar la cifra elegida oculta gráfico y cambios, y se recuerda. *(`overview_chart_test`)*
- **CA6:** el Resumen de una app enseña totales y gráfico con su histórico, y sin él sigue igual. *(idem)*
