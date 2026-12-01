---
type: plan
title: Plan — Precio de la app y tipos de producto separados
description: Plan técnico del precio de la app de App Store como un nuevo tipo de producto que reutiliza el calendario de los IAP, y de la lista agrupada por tipo.
tags: [sdd, plan, pricing, app-price]
timestamp: 2026-12-01T12:30:00Z
topic: sdd
slug: precio-app-y-tipos
branch: feat/precio-app
status: approved-autopilot
---

# Plan — Precio de la app y tipos de producto separados

> Spec: [../specs/precio-app-y-tipos.md](../specs/precio-app-y-tipos.md) (aprobada en autopiloto) ·
> Constitution: [../constitution.md](../constitution.md) · Status: aprobado en autopiloto

## 0. Restricciones globales

- Capas `features → domain → data | core`. `AscClient` solo lee, parsea y construye peticiones
  (constitución 7, 8). Errores como `ApiException` (9).
- Simular = Aplicar: el precio de la app pasa por `planChanges` y `applyChanges`, sin un segundo
  mecanismo.
- Tests sin red con `FakeStore`. `dart format` y `flutter analyze` limpios.
- Tier 2: `asc_client.dart` y `pricing_service.dart` escriben en la tienda. Panel de tres refuters y
  merge solo con OK humano. Ninguna escritura real.

## 1. Hechos de API verificados (2026-12-01)

Fuentes: páginas JSON de la documentación de App Store Connect
(`developer.apple.com/tutorials/data/documentation/appstoreconnectapi/<slug>.json`) y la referencia
de Android Publisher v3.

- `GET /v1/apps/{id}/appPriceSchedule` → `appPriceSchedules`. En el ejemplo, su `id` es el de la app.
  Se usa el `data.id` devuelto, sin suponer que coincide.
- `GET /v1/appPriceSchedules/{id}/manualPrices` y `/automaticPrices` → `appPrices` con `manual`,
  `startDate`, `endDate`; relaciones `appPricePoint` y `territory`; `include=appPricePoint,territory`;
  `filter[territory]` opcional; `limit` máx. 200; paginado con `links.next`.
- `GET /v1/appPriceSchedules/{id}/baseTerritory` → `territories`.
- `GET /v1/apps/{id}/appPricePoints` → `appPricePoints` con `customerPrice`, `proceeds`, relación
  `territory`; `filter[territory]` opcional; `include=territory`; `limit` máx. 200.
- `GET /v3/appPricePoints/{id}/equalizations` → `appPricePoints`; `include=territory`; `limit` máx. 200.
- `POST /v1/appPriceSchedules`: `data.type = appPriceSchedules`, relaciones `app`, `baseTerritory`,
  `manualPrices` (`appPrices` con id provisional); `included` de tipo `appPrices` con
  `attributes {startDate, endDate}` y relación `appPricePoint`. Sin relación `territory` (sale del
  punto). Igual que el calendario de los IAP: sustituye el calendario entero.
- Google Play: ninguna API lee ni cambia el precio de una app de pago.
- No verificado (queda `review-after`): el esquema expandido de `AppPriceV2InlineCreate`; se sigue el
  ejemplo oficial.

## 2. Arquitectura

**Nuevo tipo `ProductKind.app`.** La app de App Store es un `StoreProduct` más:
`id` = id de la app, `productId` = bundle id, `name` = nombre, `appleScheduleId` = id del calendario,
`state` = `PAID`, `FREE` o `NO_PRICE`. Clave `apple:app:<appId>`. Extensión
`usesAppleSchedule` (Apple y tipo `iap` o `app`): todos los sitios que hoy preguntan
`kind == iap` para el calendario de Apple pasan a usarla.

**Lectura (AscClient).**
- `listAppPrice(appId)` → lee el calendario (404 → `NO_PRICE`), el territorio base y los precios
  manuales del territorio base. Precio vigente 0 → `FREE`; mayor que 0 → `PAID`.
- `pricePoints(app)`: una lectura por territorio con `filter[territory]`, hasta 8 en paralelo, porque
  la página máxima es 200 (decisión: sin caché en esta entrega, con indicador de carga).
- `equalizations(app)`: `/v3/appPricePoints/{id}/equalizations`.
- `readPrices` y `_readBaseTerritory`: rutas de `appPriceSchedules`, relación `appPricePoint`. El
  resto del algoritmo (manual vigente, fechas, vencidos) es el mismo que en IAP.
- `ensureIapScheduleUnchanged` sirve igual para la app (usa `readPrices` y el territorio base).

**Escritura.** `AscClient.appScheduleRequest(appId, baseIso3, entries)` con la forma del §1.
`planChanges` elige `scheduleRequest` (IAP) o `appScheduleRequest` (app); el resto del plan es
idéntico. `applyChanges` comprueba el calendario antes de enviar en los dos casos.

**Catálogo.** `PricingReader.listProducts` añade `listAppPrice` a las lecturas de Apple; un fallo se
reporta como los demás y no bloquea compras ni suscripciones.

**Descuentos.** `unsupportedReason` devuelve «El precio de la app no admite descuentos en esta
versión.» para `ProductKind.app`.

**Interfaz.** `_ProductList`, bajo la columna «Precios», agrupa por tipo (App, Productos, Suscripciones) en cabeceras colapsables, con un solo grupo abierto y cada entrada lleva una
etiqueta de tienda. La entrada `FREE`/`NO_PRICE` muestra «Gratis»/«Sin precio» y no se puede elegir.
Si la app tiene package de Android, el bloque App añade el aviso de Play Console. La cabecera del
producto usa «App», «Compra» o «Suscripción». La nota de Apple para la app es la misma que la de IAP.

## 3. Riesgos

- Carga lenta de puntos (≈175 territorios, varias páginas cada uno). Mitigación: paralelo limitado;
  si molesta, caché local en otra entrega.
- Forma exacta del cuerpo POST sin esquema expandido → `review-after`, prueba real por Manel.
- Tier 2 → panel de tres refuters y merge humano.

## 4. Tareas

| # | Tarea | Criterio | Riesgo | Done-check | Depende |
| --- | --- | --- | --- | --- | --- |
| T1 | `ProductKind.app`, `appleScheduleId`, `usesAppleSchedule` en el modelo | CA-3 | 1 | tests de modelo en verde | — |
| T2 | `AscClient`: `listAppPrice`, puntos, equivalencias, `readPrices`, territorio base y `appScheduleRequest` para la app | CA-3, CA-4, CA-6 | 2 | `test/data/asc_app_price_test.dart` en verde | T1 |
| T3 | Dominio: `planChanges`/`applyChanges` con la app, catálogo y `unsupportedReason` | CA-6, CA-7, CA-8, CA-9 | 2 | `test/domain/app_price_plan_test.dart` en verde | T2 |
| T4 | Interfaz: lista por tipo, etiqueta de tienda, Gratis, aviso Google, cabecera | CA-1, CA-2, CA-4, CA-5 | 1 | `test/features/product_groups_test.dart` y goldens en verde | T1 |
| T5 | Verificación completa y revisión | CA-10 | 2 | format, analyze y test en verde | T1–T4 |

## 5. Análisis (gate)

Cada criterio CA-1…CA-10 tiene tarea. Ninguna tarea sale de la spec. Sin contradicciones con
`descuentos-temporales` (las reglas del calendario se reutilizan, no se cambian) ni con la
constitución (sin escrituras reales).
