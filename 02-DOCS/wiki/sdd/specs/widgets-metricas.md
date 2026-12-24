---
type: spec
title: Spec — Widgets de descargas e ingresos
description: QUÉ y POR QUÉ de los widgets de macOS e iOS con descargas e ingresos recientes del portafolio.
tags: [sdd, spec]
timestamp: 2026-12-09T07:30:00Z
topic: sdd
slug: widgets-metricas
branch: claude/project-thread-1le49o
status: draft
---

# Spec — Widgets de descargas e ingresos

> Slug: `widgets-metricas` · Estado: borrador (petición de Manel, 9 dic 2026) · Creada: 2026-12-09
> Hereda: [constitución](../constitution.md) · Se apoya en [historico-local-metricas](historico-local-metricas.md)

## Problema y porqué

Manel quiere ver las descargas y los ingresos recientes de todas sus apps sin abrir Store Desk: en el
escritorio del Mac y en la pantalla de inicio del iPhone/iPad.

## Qué puede hacer el usuario

- Añadir el widget «Descargas e ingresos» en tamaño pequeño o mediano (macOS 14+, iOS 17+).
- Elegir el periodo en «Editar widget»: hoy, 7 días, 30 días, 90 días o este mes. Por defecto 7 días.
- Con Store Desk abierta, el histórico se refresca solo cada 3 horas y el widget con él.
- En iPhone/iPad, también con la app cerrada: la app pide a iOS un refresco en segundo plano cada 3 horas
  (`BGAppRefreshTask`). iOS decide cuándo según uso y batería, así que la hora es aproximada.

## Qué resultado obtiene

- Total de descargas y de ingresos netos (ventas menos devoluciones) en US$ de todas las apps y las dos
  tiendas en el periodo elegido, con «Actualizado hace X».
- Un periodo sin datos enseña «—», nunca 0. Si una tienda da descargas pero ningún ingreso (Google sin
  permiso de datos financieros), el widget lo avisa: «Sin ingresos de Google Play».
- Días sin publicar: «Datos hasta el X». Días fallidos o meses de Apple que el periodo corta: «Faltan
  algunos días».
- El mediano dice también cuántos borradores locales hay por aplicar en todas las apps («3 borradores
  por aplicar»), si hay alguno (rediseño de pantallas, fase 9). El resumen lo lleva en la clave
  opcional `pendingDrafts`, solo cuando es mayor que 0.
- Con la estimación de Firebase activada, las descargas incluyen las estimadas, y el pie dice cuántas son
  («~41 estimadas») en lugar de «Datos hasta el X» (spec [estimacion-firebase](estimacion-firebase.md)). Van en la clave opcional `estimates`, un mapa por
  ficha para redondear igual que la app.
- El pequeño enseña lo mínimo (Manel, 24 dic 2026): el periodo, una línea por cifra con el valor a la
  derecha y el cambio reducido a una flecha de color. El porcentaje se ve en el mediano, que
  añade un gráfico por días.
- En «Editar widget» se elige qué cifras salen, en los dos tamaños: descargas, ingresos y anuncios (Manel, 24 dic
  2026). Sin ninguna, salen todas. Con una sola, va en grande. El pie solo avisa de lo que se ve.
- En el mediano, las cifras ocupan lo que necesitan y el gráfico, el resto. Si no caben los porcentajes, todos los
  cambios pasan a ser solo la flecha. Todas las cifras van siempre al mismo tamaño.
- En «Editar widget», el mediano deja además elegir qué dibuja (descargas, ingresos, anuncios, o ingresos y anuncios
  juntos) y si va en barras o en línea. Descargas e ingresos no se combinan: no comparten escala.

## Qué debe respetar

- El widget no llama a las tiendas ni lee el Llavero: solo lee el resumen que la app deja en el App Group
  (`widget-snapshot.json`). Sin red, sin credenciales (principio 13).
- Las cifras salen del mismo histórico local que el Resumen; los periodos usan la misma ventana (de hoy
  menos N días a hoy), así que cuadran con la app.
- El modo demo no escribe en el widget.
- iOS en segundo plano: si la app sigue viva, refresca su propio motor (nunca dos descargas a la vez);
  si no, un motor sin pantalla con `backgroundRefreshMain`. Corta a los 25 s y guarda lo que haya. Las
  claves del Llavero de iOS solo se leen con el dispositivo desbloqueado: con él bloqueado el refresco
  no descarga nada y el widget sigue con lo último.
- App Groups y entitlements son *always-human* (principio 15): los revisa y firma Manel.

## Cómo lo demuestra

- `test/domain/widget_snapshot_test.dart`: suma por día de las dos tiendas, sin contar dos veces una
  ficha compartida, ingresos que faltan, recorte a 182 días (90 + los 90 anteriores, para comparar), JSON.
  También el número de borradores por aplicar (`pendingDrafts`).
- `test/widget_bridge_test.dart`: envío por el canal `store_desk/widgets`, fallo nativo silencioso,
  refresco cada 3 horas, refresco en segundo plano (guarda aunque no dé tiempo a descargar), y
  vuelve a guardar cuando cambia el número de borradores por aplicar.
- Prueba manual en el Mac y en un iPhone/iPad: añadir el widget, cambiar el periodo, comparar con el
  Resumen de la app.

## Fuera de alcance (siguiente paso)

- Refresco con la app cerrada en macOS (Manel, 9 dic: de momento no).
- Desglose por app dentro del widget.
