---
type: spec
title: Spec — Descuentos temporales en IAP
description: WHAT y WHY de poder crear, ver y retirar un descuento con fecha de inicio y fin sobre el precio normal de un IAP, igual en App Store y Google Play.
tags: [sdd, spec, pricing, discounts]
timestamp: 2026-11-29T13:00:00Z
topic: sdd
slug: descuentos-temporales
branch: feat/descuentos
status: approved
---

# Spec — Descuentos temporales en IAP

> Slug: `descuentos-temporales` · Status: approved (Manel, 2026-11-29: «Apruebo la spec») · Created: 2026-11-29
> Inherits: [constitution](../constitution.md) v1.0.0
> Depende de: Fase 2 (tests del núcleo) y Fase 3 (modo Simular y APIs verificadas) de `TAREA.md`.

## Problem & why

Manel quiere lanzar ofertas puntuales (por ejemplo, −40 % durante una semana) en los IAP de sus
apps. Cada tienda lo resuelve distinto:

- **Google Play** tiene descuentos nativos en productos únicos: una oferta con fecha de inicio,
  fecha de fin y un descuento relativo o absoluto por región.
- **App Store Connect** no tiene "descuento" para IAP. Solo permite un **cambio de precio temporal**:
  un precio con fecha de inicio y de fin dentro del calendario de precios del producto. Al terminar,
  vuelve el precio normal.

Hoy Store Desk no hace ninguna de las dos cosas. Manel tiene que entrar en cada consola, calcular a
mano el precio rebajado en cada país (y en Apple, buscar el punto de precio más cercano) y fijar las
fechas dos veces. Store Desk debe ofrecer **un solo concepto, "descuento"**: un porcentaje sobre el
precio normal y un periodo de validez, y traducirlo a lo que cada tienda soporta.

## Cost of not building it

Cada oferta cuesta trabajo manual en dos consolas y en ~175 territorios. Con varios productos y dos
apps (Demo App, Demo Tiles), una campaña es una tarde. El riesgo real es otro: **el botón
Aplicar actual de Apple sustituye el calendario completo del IAP**. Si Manel crea un cambio temporal
en la consola y luego reaplica precios desde Store Desk, la oferta desaparece sin aviso. Sin esta
feature, Store Desk y las ofertas no pueden convivir.

## The cheapest alternative

1. **No construirlo y crear las ofertas a mano en cada consola.** Sirve para una campaña al año. No
   resuelve el borrado silencioso del punto anterior.
2. **Solo protección**: que Aplicar detecte un precio temporal en Apple y lo conserve o avise, sin
   crear descuentos. Es barato y elimina el riesgo, pero el trabajo manual sigue.

La alternativa 2 es el **suelo obligatorio** de esta spec (ver criterio CA-7). Construir el
descuento completo se justifica porque el cálculo por país ya existe en Store Desk y reutilizarlo
es lo que ahorra el trabajo.

## Goals

- Manel crea un descuento sobre un IAP indicando porcentaje, fecha de inicio y fecha de fin, y lo
  publica en App Store, Google Play o ambas con una sola acción.
- Ve, para cada país, el precio normal, el precio con descuento y el descuento real resultante.
- Ve qué descuentos están programados, activos o terminados por producto, y puede retirar uno
  programado o activo.
- Aplicar precios normales nunca borra un descuento existente sin que Manel lo vea y lo confirme.

## Non-goals / out of scope

- **Suscripciones.** En Apple, bajar el precio temporal de una suscripción afecta a los suscriptores
  existentes y volver a subirlo es una subida de precio con consentimiento. Los equivalentes reales
  (ofertas de introducción, promocionales, códigos de oferta, win-back en Apple; ofertas de plan
  base en Google) son otra feature.
- Productos de Google con la API antigua (`inappproducts`): no admiten descuentos. Se muestran como
  "sin soporte de descuentos".
- Límite de canjes, segmentación de usuarios, códigos promocionales y ofertas de pre-registro.
- Descuentos distintos por país dentro de una misma oferta: un único porcentaje para todos.
- Más de un descuento por producto: solo uno a la vez (programado o activo). Para crear otro, el
  anterior tiene que haber terminado o haberse retirado.
- Periodos con hora: el periodo va por días completos.
- Notificaciones, recordatorios o un calendario de campañas multi-producto.
- Cambiar el cálculo de poder adquisitivo: el descuento se aplica **sobre** el precio normal vigente.

## Users & context

Manel, único usuario, en su Mac, con las cuentas de App Store Connect y Google Play ya conectadas.
Prepara una campaña (rebajas, aniversario, Black Friday) para uno o varios IAP de una app.

## What the user can do

- Con un IAP seleccionado y precios cargados: abrir "Nuevo descuento", elegir porcentaje (1–99 %),
  día de inicio, día de fin y en qué tiendas publicarlo. Las fechas se interpretan en una única zona
  horaria, fija y visible en el formulario, igual para las dos tiendas.
- Revisar la tabla previa por país y lanzar **Simular** (ver peticiones) o **Aplicar** (escribir).
- Ver la lista de descuentos del producto con su estado y retirar uno programado o activo.
- Nadie más usa la app; no hay permisos por rol. Toda escritura exige la confirmación del principio 17.

## What result they get

- Tabla previa con, por país: precio normal, precio con descuento, descuento real (%) y, en Apple,
  el punto de precio elegido. Se marcan las filas cuyo descuento real se aleja del pedido más de
  5 puntos porcentuales (por ejemplo, pedido 30 %, real 24 % o 36 %).
- Tras Aplicar: las tiendas muestran el precio rebajado solo dentro del periodo, y el precio normal
  antes y después. El historial registra el descuento como una entrada propia.
- Referencia aprobada por humano: **pendiente**. Antes de `plan`, Manel aprueba un boceto de la
  pantalla y, para cada tienda, la petición de ejemplo que produce el modo Simular para un producto
  real (ver *Points to clarify*).

## What it must respect

- Constitución v1.0.0, en especial: 5–6 (tests sin red en core/domain/data), 7–8 (los clientes no
  tienen lógica de precios; la traducción descuento → tienda vive en domain), 9 (errores visibles),
  14 (ninguna escritura real sin OK que nombre producto y países; Simular construye las mismas
  peticiones que Aplicar), 15 (rutas de escritura always-human), 16 (APIs verificadas contra la doc
  oficial, con enlace), 17 (confirmación previa y teclado).
- Decisión registrada: escrituras a tiendas son tier 2 (`decisions.md`, 2026-11-29).
- **Comportamiento actual que no se puede romper sin decidirlo:** en Apple, la escritura de precios
  de un IAP sustituye todo su calendario; la lectura del precio actual ya ignora precios futuros y
  terminados. Durante un descuento activo, el "precio actual" que se lee es el rebajado.
- Apple: los cambios de precio programados exigen que el IAP esté aprobado; cada precio debe ser un
  punto de precio válido del territorio.
- Google: las ofertas solo existen en productos únicos de la API nueva, dentro de una opción de
  compra; el identificador de oferta solo admite minúsculas, números y guiones.

## How it proves it

- Tests sin red (`MockClient` + fixtures) para: el cálculo del precio rebajado por país, la elección
  del punto de Apple, la petición generada para cada tienda (comparada con un fixture aprobado), y la
  lectura de calendarios con precios temporales (programado, activo, terminado).
- El modo Simular muestra, para un producto real de Demo App o Demo Tiles, las peticiones de
  ambas tiendas; Manel las compara con la documentación enlazada.
- Primera escritura real solo con el OK de Manel nombrando producto, países y fechas (principio 14);
  evidencia: captura de cada consola mostrando el precio temporal y la entrada del historial.
- Revisión humana del diff en las rutas always-human.

## Behaviour

- **Main path:** Manel elige IAP → Nuevo descuento → 30 %, del 1 al 8 de diciembre → ve la tabla →
  Simular → Aplicar → confirma la lista → cada tienda queda con el descuento programado → el producto
  muestra el descuento como "programado".
- **Apple:** el precio rebajado de cada territorio es el punto de precio más cercano al precio normal
  × (1 − descuento). El precio normal sigue vigente fuera del periodo.
- **Google:** el descuento se publica como oferta nativa del producto, con el mismo periodo y el
  porcentaje pedido.
- **Edge cases:**
  - Inicio en el pasado o día de fin anterior al de inicio → no se puede aplicar (un descuento de un solo día es válido: los días son inclusivos).
  - Un país donde el redondeo al punto de Apple se aleja más de 5 puntos del descuento pedido →
    fila marcada; se puede aplicar igualmente.
  - Precio rebajado por debajo del mínimo de la tienda → se usa el mínimo y la fila se marca.
  - El producto ya tiene un descuento programado o activo → no se puede crear otro.
  - IAP de Apple no aprobado, o producto de Google sin soporte → la tienda aparece deshabilitada con
    el motivo.
  - Aplicar precios normales con un descuento programado o activo → la confirmación lo dice y el
    descuento se conserva con sus precios rebajados tal cual; no se recalcula sobre el nuevo precio
    normal. Si Manel quiere otra rebaja, retira el descuento y crea uno nuevo.
  - Una tienda acepta y la otra falla → el resultado muestra cada tienda por separado; no se deshace
    la que funcionó.
- **Error paths:** todo fallo de API se muestra con el mensaje de la tienda (principio 9). Ningún
  fallo deja el producto sin su precio normal.

## Acceptance criteria

- **CA-1** Given un IAP con precios cargados, When Manel introduce 30 % y un periodo válido, Then la
  tabla muestra por país el precio normal, el rebajado y el descuento real, y no se envía nada.
- **CA-1b** Given un descuento pedido del 30 %, When el descuento real de un país es menor que 25 % o
  mayor que 35 %, Then esa fila se marca, y las filas entre 25 % y 35 % no se marcan.
- **CA-2** Given un periodo con día de fin anterior al de inicio, o día de inicio anterior a hoy en
  la zona horaria mostrada, When intenta Simular o Aplicar, Then ambos botones están deshabilitados
  y se ve el motivo.
- **CA-2b** Given un producto con un descuento programado o activo, When abre Nuevo descuento, Then
  no puede crearlo y ve el descuento existente con la opción de retirarlo.
- **CA-3** Given un descuento válido en Apple, When pulsa Simular, Then se ve una única petición que
  conserva el precio normal de todos los territorios y añade el precio temporal con inicio y fin,
  idéntica a la que enviaría Aplicar.
- **CA-4** Given un descuento válido en Google, When pulsa Simular, Then se ve la petición que crea
  la oferta con el periodo y el porcentaje pedidos, idéntica a la que enviaría Aplicar.
- **CA-5** Given un calendario de Apple con un precio temporal, When se cargan los precios, Then el
  producto muestra el descuento con su estado (programado, activo o terminado) y su periodo.
- **CA-6** Given un descuento programado o activo, When Manel lo retira y confirma, Then la tienda
  vuelve a tener solo el precio normal y el historial lo registra.
- **CA-7** Given un IAP de Apple con un precio temporal programado o activo, When Manel aplica
  precios normales, Then la confirmación lo menciona y, tras aplicar, el precio temporal sigue en el
  calendario con los mismos puntos de precio y las mismas fechas que antes.
- **CA-8** Given un producto de Google con API antigua o un IAP de Apple no aprobado, When abre Nuevo
  descuento, Then esa tienda aparece deshabilitada con el motivo.
- **CA-9** Given una tienda que responde con error, When se aplica, Then se ve el mensaje de la tienda
  para esa tienda y el resultado de la otra se muestra aparte.
- **CA-10** `flutter analyze`, `dart format` y `flutter test` limpios; tests nuevos en domain/data sin
  red.

## Points to clarify

- **pregunta abierta** — ¿Qué zona horaria fija se usa para los días? *Recomendación:* la hora del
  Pacífico (America/Los_Angeles), que es la que usa App Store Connect para las fechas de precio;
  Google recibe el inicio y el fin convertidos a esa zona. Hay que confirmarlo en `plan` contra la
  doc de Apple (principio 16); si Apple usa otra, se usa la de Apple.
- **pregunta abierta** — Referencia aprobada por humano (ver *What result they get*): boceto de la
  pantalla y petición de ejemplo de cada tienda. *Recomendación:* el boceto se aprueba al inicio de
  `plan`; las peticiones de ejemplo, en la primera tarea de Simular, antes de cualquier código de
  escritura.
- **suposición tomada** — En Apple, el descuento se modela como precio manual con inicio y fin dentro
  del calendario del IAP, y la escritura debe reenviar el calendario completo. *Base:* el código
  actual ya sustituye el calendario entero y la lectura ya entiende `endDate`; referencia de Apple:
  [POST inAppPurchasePriceSchedules](https://developer.apple.com/documentation/appstoreconnectapi/post-v1-inapppurchasepriceschedules),
  [manualPrices](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-inapppurchasepriceschedules-_id_-manualprices).
  *Riesgo:* si Apple no acepta precios temporales en un territorio con precio automático, hay que
  fijar ese territorio a mano o excluirlo. Verificar en `plan` (principio 16).
- **suposición tomada** — En Google, el descuento es una oferta "discounted" de la opción de compra,
  con inicio, fin y descuento relativo por región. *Base:*
  [purchaseOptions.offers](https://developers.google.com/android-publisher/api-ref/rest/v3/monetization.onetimeproducts.purchaseOptions.offers),
  [ofertas en productos únicos](https://developer.android.com/google/play/billing/one-time-product-multi-purchase-options-offers).
  *Riesgo:* si la oferta hay que activarla aparte o exige un periodo mínimo, cambian CA-4 y CA-6.
- **suposición tomada** — "Precio normal" es el precio vigente en la tienda fuera del periodo, no el
  precio propuesto por poder adquisitivo. *Riesgo:* si Manel quiere aplicar la rebaja sobre el
  propuesto, la tabla de CA-1 cambia.
- **decisión diferida** — Descuentos en suscripciones (ofertas de introducción y promocionales).
- **decisión diferida** — Campañas multi-producto (mismo descuento a varios IAP de golpe).
- **área no formulable** — Cómo se ve en Store Desk un precio temporal creado a mano en la consola de
  Apple que no se creó como "descuento" (¿se adopta como descuento, se muestra aparte?).

## Decisiones de clarify (2026-11-29, Manel acepta las recomendaciones)

1. Un único porcentaje para todos los países.
2. El periodo va por días completos, en una zona horaria fija y visible.
3. Se marca una fila cuando el descuento real se aleja más de 5 puntos del pedido.
4. Un solo descuento programado o activo por producto.
5. Reaplicar precios normales conserva el descuento con sus precios rebajados; no se recalcula.

## Revisions

- 2026-11-29 — Borrador inicial.
- 2026-11-29 — Incorporadas las 5 decisiones de clarify: Non-goals, What the user can do, What
  result they get, Behaviour, CA-1b, CA-2, CA-2b y CA-7. Abiertas dos preguntas nuevas: zona
  horaria y referencia aprobada.
- 2026-11-29 — Aprobada por Manel («Apruebo la spec»).
- 2026-11-29 — Con la aprobación del plan se añaden dos errores de validación derivados de la doc de Apple: duración máxima de un año e inicio como muy tarde a final del año natural siguiente. El boceto del plan §6 queda como referencia aprobada de la UI.
- 2026-11-29 — Corrección de coherencia (revisión de T003): el caso límite decía "fin anterior o igual al inicio"; con días inclusivos (clarify, decisión 2) y CA-2, el mismo día es válido. Una fila llevada al mínimo de la tienda cuenta como marcada, como ya decía el caso límite. *review-after* para Manel.
- 2026-11-29 — Decisiones de Manel durante T007 (aprobadas por él): (1) en Apple solo se retiran los descuentos creados por Store Desk, gracias a un registro local; los creados en la consola se ven pero se retiran desde la consola. Afecta a CA-6 y CA-5. (2) Con App Store, el día de inicio es como pronto mañana en la zona mostrada. Afecta a CA-2.
