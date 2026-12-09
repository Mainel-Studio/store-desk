---
type: spec
title: Spec — Histórico local de cifras y filtros sin red
description: QUÉ y POR QUÉ de guardar por día las descargas, ingresos y valoraciones de cada app y filtrar solo en local.
tags: [sdd, spec]
timestamp: 2026-12-08T18:30:00Z
topic: sdd
slug: historico-local-metricas
branch: claude/project-thread-3ut1fi
status: approved
---

# Spec — Histórico local de cifras y filtros sin red

> Slug: `historico-local-metricas` · Estado: aprobada (diseño de Manel, 8 dic 2026) · Creada: 2026-12-08
> Hereda: [constitución](../constitution.md) · Sustituye la lectura por periodo de [portfolio-overview](portfolio-overview.md) · Se apoya en [cache-informes-tiendas](cache-informes-tiendas.md)

## Problem & why
Con los filtros de fechas del Resumen de todas las apps, las descargas, las valoraciones y los ingresos siguen saliendo mal (Manel, 8 dic 2026).

La causa está en cómo se calculaba cada periodo:

- Cada cambio de filtro lanzaba una lectura nueva a las tiendas, con un reparto de informes distinto por periodo (días, meses o años de Apple), reintentos y cortes por límite de peticiones.
- El resultado dependía de qué peticiones salían bien en ese momento. Dos periodos que comparten días podían no cuadrar.
- «Todo» salía siempre «parcial» en Apple.
- La puntuación no seguía al filtro: era la de la última foto de cada app.

## Diseño (Manel)
- Al enlazar una app se descargan de App Store Connect y de Play Console **todos** los valores de todos los tiempos.
- Se guardan en el dispositivo **por día**: descargas, ingresos y valoraciones de cada app.
- El botón **Actualizar** fuerza un refresco de esos datos.
- **Cambiar el filtro solo filtra** los datos ya guardados. No pide nada a la red.

## What the user can do
- Abrir el Resumen de todas las apps. La primera vez, la app descarga el histórico completo y muestra una barra de progreso hasta tenerlo.
- Cambiar entre 7 días, 30 días, 90 días, año y todo. Las cifras cambian al momento y sin red.
- Pulsar «Actualizar todas» (o «Actualizar» en una app) para volver a pedir lo que aún puede cambiar.
- Borrar la copia local de una cuenta en Ajustes. El histórico de esa cuenta se borra con ella y se vuelve a descargar.

## What result they get
- Descargas e ingresos del periodo, sumados día a día desde el histórico local. Los ingresos son siempre **ingresos menos devoluciones** (regla de Manel, 9 dic 2026).
- La puntuación de cada tienda al final del periodo: la del último día con valor que no pasa de la fecha final.
- «Datos hasta el X» si los últimos días del periodo aún no están publicados.
- «Parcial» solo si algún día del periodo falló al descargarse, o si un mes o un año de Apple cae solo en parte dentro del periodo y no se puede repartir.
- Un periodo sin ningún dato se ve como «Sin datos en el periodo», nunca como 0.

## Behaviour
- **Histórico por cuenta:** uno para el número de vendedor de Apple y otro para el bucket de Google. Vive junto a la copia de informes de esa cuenta (`metrics-history`), así que se borra con ella.
- **App Store:**
  - Los últimos 360 días se guardan día a día, con el informe diario. Apple conserva unos 365 días; los últimos 5 se dejan de margen porque un informe que falta tan cerca del límite puede haber caducado.
  - Antes de eso, años enteros (informes anuales). Apple solo guarda los informes mensuales 12 meses (responde 410 a los más antiguos), así que no se usan para el histórico; el año en el que empiezan los diarios es el informe anual menos sus días diarios (o el mensual, en los primeros días de enero).
  - Del año (o mes) en el que empiezan los diarios se guarda «el informe menos sus días con informe diario», como un solo tramo.
  - Un informe que Apple ya no guarda (responde 410) no es un error ni hace parcial el periodo: no hay forma de leerlo.
  - Los días guardados se conservan aunque Apple deje de darlos. Un tramo nuevo no sustituye días que ya están todos guardados.
  - Valoración: la media y el número de valoraciones de iTunes Lookup el día del refresco. Se acumula un punto por día.
- **Google Play:**
  - Instalaciones por día de cada mes del bucket (`stats/installs`).
  - Ingresos por día de todos los archivos de ventas (`sales/`), con un cargo repetido en dos archivos contado una vez. Las filas `Refund`, `Partial refund` y `Chargeback` restan su importe en el día del cargo.
  - Valoración media total por día (`stats/ratings`, `Total Average Rating`). Google no da el número de valoraciones.
  - Lo que falta tras el último día con datos está pendiente («Datos hasta el X»), no fallido.
- **Cuándo se pregunta a las tiendas:**
  - Al abrir, si no hay histórico, si tiene más de 60 minutos o si falta alguna app enlazada.
  - Siempre al pulsar Actualizar. Entonces también se vuelven a pedir los días provisionales (los últimos 3 de Apple y los meses abiertos de Google) y los fallidos.
- **Lo definitivo no se vuelve a pedir:** la copia de informes ([cache-informes-tiendas](cache-informes-tiendas.md)) guarda los informes definitivos, y los meses y años antiguos ya guardados no se releen.
- **Fallos:** un día que falla queda marcado y se vuelve a pedir en el siguiente refresco. Si ya tenía dato guardado, se conserva. El error se ve en la cabecera de totales. Las cifras guardadas siguen a la vista.

## What it must respect
- Lo de [cache-informes-tiendas](cache-informes-tiendas.md): separación por cuenta, borrar con el botón de Ajustes, nada de credenciales en disco, fuera de la copia de iCloud, el modo demo no guarda nada.
- Constitución, principios 5 y 6: pruebas sin red ni claves reales.

## Acceptance criteria
- **CA1:** Given el histórico ya descargado, When se cambia de periodo, Then la tienda no recibe ninguna petición. *(test `metrics_history_provider_test`)*
- **CA2:** Given el histórico guardado hace menos de 60 minutos, When se vuelve a abrir la app, Then las cifras salen del disco sin red. *(idem)*
- **CA3:** Given un histórico guardado, When se pulsa Actualizar, Then solo se piden los días que aún pueden cambiar. *(idem, `metrics_sync_test`)*
- **CA4:** Given la primera apertura, When se descarga el histórico, Then incluye los años y meses antiguos de Apple y todos los meses del bucket de Google. *(`metrics_sync_test`)*
- **CA5:** Given un día que falla en un refresco y ya tenía dato, When se filtra, Then cuenta el dato guardado y la cifra no es parcial. *(`metrics_history_test`, `metrics_sync_test`)*
- **CA6:** Given valoraciones por día, When se elige un periodo, Then se ve la del último día del periodo. *(`metrics_history_test`, `metrics_sync_test`)*
- **CA7:** Given un histórico dañado en disco, When se abre, Then se descarga de nuevo sin fallar. *(`metrics_history_provider_test`)*

## Pendiente de comprobar con cuentas reales
- La primera descarga completa con la cuenta de Apple de Manel: tiempo, número de peticiones y que no salte el límite de App Store Connect.
- Que los informes anuales antiguos de Apple coinciden con lo que muestra App Store Connect.
- Que el `Total Average Rating` de Google y la media de iTunes Lookup cuadran con las consolas.
- El Resumen de una app (sin filtro) sigue con su foto de 30 días; pasarlo también al histórico queda para otra tarea.
