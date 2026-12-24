---
type: spec
title: Spec — Estimación de descargas recientes con Firebase
description: QUÉ y POR QUÉ de estimar las descargas de Google Play de los días que Google aún no ha publicado.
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

## Behaviour
- Se activa en **Ajustes › Cuentas › Google Play Console** con la cuenta de servicio que ya hay. Cada
  app se reconoce por su nombre de paquete.
- Estima los días posteriores al último publicado por Google, hasta el último día completo que
  Analytics tenga procesado. Nunca el día en curso.
- Cada estimación se multiplica por la proporción entre descargas y primeras aperturas de esa app en
  los últimos 28 días publicados.
- Las descargas del Resumen son las publicadas más las estimadas (Manel, 24 dic 2026). Debajo:
  «Incluye ~120 estimadas con Firebase del 20 al 23 dic». Con varias apps, cuántas la tienen.
- La comparación con el periodo anterior sigue usando solo días publicados.
- En el gráfico por días, línea discontinua. Un total en el que falte alguna fuente no se estima.
- El dato real sustituye a la estimación en cuanto llega.
- Se lee a la vez que los informes. Un fallo se ve en Cuentas y conserva lo anterior.

## Out of scope
iOS, ingresos, tramos semanales o mensuales del gráfico, widgets, CLI y MCP.

## Límites
- Una apertura no es una descarga: quien no abre la app no cuenta.
- Google Play y Analytics pueden cortar el día en zonas horarias distintas.
- Analytics puede corregir sus cifras durante 24-48 horas.

## Acceptance criteria
- **CA1:** solo se estiman días posteriores al último publicado. *(`install_estimate_test`)*
- **CA2:** el ajuste usa solo días publicados con Firebase, y sin bastantes no ajusta. *(idem)*
- **CA3:** el histórico, la comparación y el efecto de los cambios no varían con la estimación. *(idem)*
- **CA4:** el token de Analytics es de solo lectura y solo viaja a Analytics. *(`analytics_client_test`)*
- **CA5:** una propiedad que falla no borra lo que ya se sabía. *(`install_estimate_test`)*
- **CA6:** activar, desactivar y el fallo se ven en Cuentas. *(`firebase_estimate_test`)*

## Fuentes
- [`first_open`](https://support.google.com/analytics/answer/9234069) ·
  [retraso](https://support.google.com/analytics/answer/11198161) ·
  [Data API](https://developers.google.com/analytics/devguides/reporting/data/v1) ·
  [Admin API](https://developers.google.com/analytics/devguides/config/admin/v1/rest)
