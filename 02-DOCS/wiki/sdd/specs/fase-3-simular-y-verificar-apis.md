---
type: spec
title: Spec — Fase 3, modo Simular y verificación de las APIs
description: WHAT y WHY de ver las peticiones de escritura exactas antes de enviarlas y de alinear los clientes con la documentación oficial vigente.
tags: [sdd, spec]
timestamp: 2026-11-29T14:00:00Z
topic: sdd
slug: fase-3-simular-y-verificar-apis
branch: main
status: approved
---

# Spec — Fase 3, modo Simular y verificación de las APIs

> Slug: `fase-3-simular-y-verificar-apis` · Status: approved · Created: 2026-11-29
> Inherits: [constitution](../constitution.md) · Origen: `TAREA.md`, Fase 3
> Tier 2: toca `lib/src/data/apple/`, `lib/src/data/google/` y `pricing_service.dart` (rutas always-human).

## Problem & why

Hoy «Aplicar» envía a App Store Connect o a Google Play peticiones que nadie ha visto. Si el cuerpo
está mal, el error llega a la tienda real: un calendario de Apple sustituido entero o un producto de
Google reescrito. Además, parte del código se escribió de memoria y no se había contrastado con la
documentación oficial (constitución, principio 16).

## Cost of not building it

La primera escritura real sería también la primera prueba del formato de las peticiones. Un fallo
cambia precios de verdad a jugadores reales.

## The cheapest alternative

Registrar las peticiones en la consola en vez de una pantalla. No basta: el principio 15 exige que
Manel vea lo que se va a enviar, y la constitución pide que Simular envíe exactamente lo mismo que
Aplicar, lo que obliga a separar «construir» de «enviar» de todos modos.

## Goals

- Un botón «Simular» junto a «Aplicar» que muestra las peticiones exactas (método, URL completa,
  cuerpo JSON) sin enviar nada, con un botón para copiarlas.
- Simular y Aplicar salen del mismo plan: Aplicar envía, una a una, las peticiones que Simular mostró.
- Los clientes coinciden con la documentación oficial leída el 2026-11-29 (ver Evidencia de la verificación).

## Non-goals / out of scope

- Cualquier escritura real en las tiendas: la primera se hará solo con el OK explícito de Manel,
  nombrando producto y países (principio 15).
- Cambios en el cálculo de precios (`PricingEngine`, `computeRows`).
- Exportar CSV, recordar la última app y avisos de cambio de respaldo (Fase 4).
- El filtro `filter[territory]` obligatorio a futuro en `GET /v1/subscriptions/{id}/pricePoints`:
  hoy es opcional; se anota como riesgo.

## Users & context

Manel, único usuario, en su Mac, antes de la primera escritura real en Demo App y Demo Tiles.

## What the user can do

- Seleccionar países en la tabla de precios y pulsar «Simular N cambios».
- Ver un diálogo con cada petición: método y URL, y debajo el cuerpo JSON con sangría.
- Pulsar «Copiar» para llevarse todas las peticiones al portapapeles.
- Cerrar el diálogo sin que se haya enviado nada ni se haya escrito historial.

## What result they get

- Apple IAP: una sola petición `POST /v1/inAppPurchasePriceSchedules` con el calendario completo
  (los territorios no seleccionados con su punto actual).
- Apple suscripción: una `POST /v1/subscriptionPrices` por país seleccionado.
- Google: un `PATCH` del producto con los precios nuevos solo en las regiones ya configuradas; las
  regiones seleccionadas que no están configuradas se listan aparte como «no se enviarán».
- Si falta algo para poder aplicar (territorio base sin precio, package de Android), Simular muestra
  ese mismo error y no muestra peticiones.

## What it must respect

- Constitución v1.0.0: principios 7–9 (capas; los clientes construyen las peticiones; errores en
  `ApiException`), 13 (ningún secreto en lo mostrado o copiado: sin cabecera `Authorization`),
  15 (no escribir sin OK), 16 (verificar contra la doc oficial), 17 (Simular ≡ Aplicar).
- REVIEW.md: clases de fallo «escritura que toca territorios no seleccionados», «Simular ≠ Aplicar»,
  «errores tragados».

## How it proves it

- Tests sin red: para cada tipo (Apple IAP, Apple suscripción, Google one-time, Google suscripción,
  Google legacy) se ejecuta Aplicar contra `FakeStore` y se compara cada petición registrada
  (método, URL, cuerpo) con las que devuelve Simular: idénticas y en el mismo orden.
- Tests de forma del cuerpo contra la doc: tipos JSON:API de Apple y `Money` de Google.
- Test de widget: Simular abre el diálogo, el botón Copiar existe y no se envía ninguna petición.
- Revisión de tres refuters y aprobación de Manel.
- Lecturas reales (solo GET y `convertRegionPrices`, que no escribe) de Demo App y Demo Tiles,
  hechas por Manel en la app, con el resultado anotado en el FTD.

## Behaviour

- Main path: Simular → diálogo con N peticiones → Copiar → Cerrar. Aplicar sigue pidiendo confirmación.
- Edge cases: ningún país con punto de Apple → 0 peticiones y aviso; Google sin regiones
  configuradas entre las elegidas → 0 peticiones y la lista de no enviadas.
- Error paths: los mismos `StateError` que Aplicar, mostrados en el diálogo.

## Correcciones que salen de la verificación

1. **Google, ruta de lectura de one-time:** la doc usa `oneTimeProducts` (P mayúscula) en `list` y
   `get`, y `onetimeproducts` solo en `patch`. El código usa minúsculas en las tres. Se alinea con la doc.
   Hipótesis: esto explicaría que hoy se caiga siempre al respaldo `inappproducts`.
2. **Google, `regionsVersion`:** la doc no publica un valor fijo; `convertRegionPrices` devuelve
   `regionVersion` con la versión vigente. Se usa esa; el ajuste local (`2022/02`) queda como respaldo.
3. **Google, respaldo a `inappproducts`:** hoy salta con cualquier error salvo 401. Pasa a saltar
   solo con 403 y 404; 401, 429 y 5xx se muestran (principio 9: errores visibles, no tragados).

4. **Apple IAP, precios automáticos (enmienda del 2026-11-29, aprobada por Manel):** la primera
   simulación real mostró que el calendario fijaba como *manuales* los territorios que Apple calcula
   de forma *automática* desde el territorio base, y los congelaba. Ahora se envían solo los precios
   que ya eran manuales (de `manualPrices`) más los seleccionados; los automáticos no se envían y
   Apple los sigue calculando.

## Acceptance criteria

- Given un IAP de Apple con 3 países seleccionados, When se simula y se aplica contra `FakeStore`,
  Then la única petición enviada es igual a la simulada y lleva todos los territorios con precio.
- Given una suscripción de Apple con 2 países, When se simula y se aplica, Then hay 2 `POST
  /v1/subscriptionPrices`, iguales a las simuladas y en el mismo orden.
- Given un producto de Google (one-time, suscripción o legacy), When se simula y se aplica, Then el
  `PATCH` enviado es igual al simulado y las regiones no configuradas no aparecen en el cuerpo.
- Given un IAP de Apple con un territorio de precio automático sin seleccionar, When se simula,
  Then ese territorio no aparece en la petición.
- Given cualquier simulación, When se copia, Then el texto no contiene `Authorization` ni `Bearer`.
- Given el territorio base sin precio, When se simula, Then se muestra el mismo error que al aplicar.
- Given `convertRegionPrices` devuelve `regionVersion.version = X`, When se aplica en Google, Then
  la URL lleva `regionsVersion.version=X`; si no lo devuelve, lleva el valor de Ajustes.
- Given `oneTimeProducts` responde 500, When se listan productos, Then se muestra el error y no se
  consulta `inappproducts`.

## Evidencia de la verificación (doc oficial, 2026-11-29)

Leída por las páginas JSON de developer.apple.com y la referencia REST de Google.

- Apple `GET /v2/inAppPurchases/{id}/pricePoints` y `/v1/subscriptions/{id}/pricePoints`: `limit`
  máximo 8000. **Coincide** (`limit=8000`). En suscripciones, Apple avisa de que `filter[territory]`
  será obligatorio en el futuro (riesgo anotado).
- Apple `manualPrices`/`automaticPrices` y `/v1/subscriptions/{id}/prices`: `limit` máximo 200 e
  `include` con el punto y el territorio. **Coincide.**
- Apple `POST /v1/inAppPurchasePriceSchedules`: relaciones obligatorias `inAppPurchase`
  (`inAppPurchases`), `baseTerritory` (`territories`) y `manualPrices` (lista de `inAppPurchasePrices`);
  en `included`, `InAppPurchasePriceInlineCreate` con `startDate`/`endDate` y relaciones
  `inAppPurchaseV2` (`inAppPurchases`) e `inAppPurchasePricePoint`, sin `territory`. Ids locales
  `${price1}` como en los ejemplos de Apple. **Coincide.**
- Apple `POST /v1/subscriptionPrices`: atributos opcionales `startDate`, `preserveCurrentPrice`,
  `planType`; relaciones `subscription` y `subscriptionPricePoint` obligatorias, `territory` opcional.
  **Coincide.**
- Apple equivalencias: `limit` máximo 8000; el código usa 200 con paginación. **Válido.**
- Google `Money`: `currencyCode`, `units` (cadena int64), `nanos` (entero). **Coincide.**
- Google `onetimeproducts.patch`: `updateMask` y `regionsVersion` obligatorios; cuerpo
  `OneTimeProduct` completo. **Coincide**; rutas de `list`/`get` **no coinciden** (corrección 1).
- Google `subscriptions.patch`: `updateMask` y `regionsVersion` obligatorios; `regionalConfigs` con
  `regionCode`, `price`. **Coincide.**
- Google `inappproducts`: sigue documentado para productos de pago único; `maxResults` está
  obsoleto e ignorado (inofensivo); paginación por `tokenPagination.nextPageToken`. **Coincide.**

## Points to clarify

- **suposición tomada** — `updateMask=purchaseOptions` y `updateMask=basePlans` son válidos. *Base:*
  son nombres de campo del recurso y la doc pide nombres de campo; la doc no enumera valores.
  *Riesgo:* la primera escritura real fallaría con 400, sin cambiar nada.
- **suposición tomada** — La versión de `convertRegionPrices.regionVersion` sirve para el `PATCH`.
  *Base:* es la versión que Google usó para convertir y la doc dice que se incrementa al cambiar las
  regiones. *Riesgo:* un 400 en la primera escritura, sin cambios.
- **suposición tomada** — `startDate: null` en Apple significa «desde ya». *Base:* campo opcional en
  el esquema; mismo comportamiento que hoy. *Riesgo:* ninguno nuevo.
- **suposición tomada** — Las lecturas reales las hace Manel en la app; el agente no usa claves.
  *Base:* principio 13 (secretos solo en el llavero) y no hay acceso del agente al llavero.
