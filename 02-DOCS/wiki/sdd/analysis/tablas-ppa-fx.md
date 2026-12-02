---
type: analysis
title: Análisis — tablas-ppa-fx
description: Lectura cruzada de constitución, spec y plan antes de escribir código.
tags: [sdd, analysis]
timestamp: 2026-12-02T12:40:00Z
topic: sdd
slug: tablas-ppa-fx
---

# Análisis — tablas-ppa-fx

- **Cobertura:** los 13 criterios de la spec tienen tarea (T1–T4). CA-9 y CA-13 tienen prueba dedicada en T2.
- **Contradicción encontrada y corregida:** el plan decía que `toJson` dejaba de escribir las claves antiguas y, a la vez, que las seguía escribiendo para poder volver atrás. Queda: se siguen escribiendo con los valores de la tabla por defecto y se ignoran al leer si ya hay tablas.
- **Constitución:** principio 5 (tests sin red en core/domain) cubierto por T1–T2. Principio 7: todo en `store_desk_core`. Principio 14: el selector solo guarda ajustes locales. Principio 15: T2 es tier 2 → panel de tres revisores y merge humano. Principio 17 dice «Material 3»; la app ya sigue estilo macOS → área no formulable registrada en la spec, fuera de este ciclo.
- **Riesgo de deriva:** ninguno detectado; descargas automáticas, versión fijada y elección por producto siguen fuera de alcance.
- **Sin `config.yaml` de SDD:** las órdenes de verificación salen de la skill `flutter` (`verify.sh`). Riesgo bajo; recomendable `sdd-init` en otro momento.

Veredicto: listo para implementar.
