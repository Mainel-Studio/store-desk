---
type: spec
title: Spec — Estimación de descargas recientes con Firebase
description: QUÉ y POR QUÉ de estimar las descargas de los días que Google Play y App Store aún no han publicado.
tags: [sdd, spec]
timestamp: 2026-12-24T11:45:00Z
topic: sdd
slug: estimacion-firebase
branch: claude/project-thread-0uucuo
status: approved
---

# Spec — Estimación de descargas recientes con Firebase

> Slug: `estimacion-firebase` · Estado: aprobada por Manel (24 dic 2026)
> Hereda: [constitución](../constitution.md) · Se apoya en [historico-local-metricas](historico-local-metricas.md) y [grafico-resumen](grafico-resumen.md)

## Problem & why
Los informes de descargas de Google Play llegan con varios días de retraso y no hay otra API oficial.
Las apps con Firebase registran la primera apertura tras instalar o reinstalar, y Google Analytics la
da al día siguiente.

iOS se añadió después, a petición de Manel (24 dic 2026). Apple publica antes, así que ahí suele
faltar como mucho un día.

## Behaviour
- Se activa en **Ajustes › Cuentas › Google Play Console** con la cuenta de servicio que ya hay. Cada
  app se reconoce por su package (Android) o su bundle ID (iOS).
- Estima los días posteriores al último publicado por la tienda, hasta el último día completo que
  Analytics tenga procesado. Nunca el día en curso.
- Cada estimación se multiplica por la proporción entre descargas y primeras aperturas de esa app en
  los últimos 28 días publicados.
- Las descargas del Resumen son las publicadas más las estimadas (Manel, 24 dic 2026). Debajo:
  «Incluye ~120 estimadas con Firebase del 20 al 23 dic». Con varias apps, cuántas la tienen. En los
  totales, una línea por tienda: cada una publica hasta un día distinto.
- Los widgets suman las mismas estimadas y dicen cuántas son (Manel, 24 dic 2026).
- En una pantalla estrecha, solo «~120 estimadas»; al pulsarlo se abre el aviso entero. «Datos
  parciales» se ve siempre, porque ahí falta un informe.
- La comparación con el periodo anterior, también en los widgets, sigue usando solo días publicados.
- En el gráfico por días, línea discontinua. En «Total», «Por tienda» y «Por app» se suma lo
  que hay, como en la cifra de encima; si falta una app o tienda con descargas y sin estimación, una nota avisa de
  que puede parecer una bajada (Manel, 31 dic 2026). *(`install_estimate_test`, `firebase_estimate_test`)*
- El dato real sustituye a la estimación en cuanto llega.
- Se lee a la vez que los informes. Un fallo se ve en Cuentas y conserva lo anterior.

## Out of scope
Microsoft Store, ingresos, tramos semanales o mensuales del gráfico, CLI y MCP.

## Límites
- Una apertura no es una descarga: quien no abre la app no cuenta.
- La tienda y Analytics pueden cortar el día en zonas horarias distintas.
- Analytics puede corregir sus cifras durante 24-48 horas.

## Acceptance criteria
- **CA1:** solo se estiman días posteriores al último publicado. *(`install_estimate_test`)*
- **CA2:** el ajuste usa solo días publicados con Firebase, y sin bastantes no ajusta. *(idem)*
- **CA3:** el histórico, la comparación y el efecto de los cambios no varían con la estimación. *(idem)*
- **CA4:** el token de Analytics es de solo lectura y solo viaja a Analytics. *(`analytics_client_test`)*
- **CA5:** una propiedad que falla no borra lo que ya se sabía. *(`install_estimate_test`)*
- **CA7:** las apps de iOS se estiman con las descargas de Apple y no se mezclan con las de Android.
  *(`install_estimate_test`, `firebase_estimate_test`)*
- **CA8:** el resumen de los widgets lleva las estimadas aparte de los días publicados y se vuelve a guardar
  al leerlas. *(`widget_snapshot_test`, `widget_bridge_test`)*
- **CA6:** activar, desactivar y el fallo se ven en Cuentas. *(`firebase_estimate_test`)*

## Fuentes
- [`first_open`](https://support.google.com/analytics/answer/9234069) ·
  [retraso](https://support.google.com/analytics/answer/11198161) ·
  [Data API](https://developers.google.com/analytics/devguides/reporting/data/v1) ·
  [Admin API](https://developers.google.com/analytics/devguides/config/admin/v1/rest)
