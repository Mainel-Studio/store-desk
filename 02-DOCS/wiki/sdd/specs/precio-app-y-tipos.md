---
type: spec
title: Spec — Precio de la app y tipos de producto separados
description: WHAT y WHY de gestionar el precio de una app de pago de App Store y de separar la lista de precios en App, Productos y Suscripciones.
tags: [sdd, spec, pricing, app-price]
timestamp: 2026-12-01T12:00:00Z
topic: sdd
slug: precio-app-y-tipos
branch: feat/precio-app
status: approved-autopilot
---

# Spec — Precio de la app y tipos de producto separados

> Slug: `precio-app-y-tipos` · Status: aprobada en autopiloto, no punto por punto (Manel, 2026-12-01:
> eligió «Autopiloto» y las cuatro opciones recomendadas) · Created: 2026-12-01
> Inherits: [constitution](../constitution.md)

## Problem & why

La pantalla de precios solo trata productos dentro de la app: compras (IAP) y suscripciones. El
precio de la propia app, cuando es de pago, no aparece. Manel tiene que ir a App Store Connect para
verlo y cambiarlo, y no puede aplicarle el mismo ajuste por poder adquisitivo que al resto.

Además, la lista mezcla tienda y tipo en un mismo título («App Store · Compras», «Google Play ·
Productos»). Con varios grupos, cuesta ver de un vistazo qué es compra y qué es suscripción. Google
llama «Productos» a lo que Apple llama «Compras».

## Cost of not building it

Bajo. El precio de una app de pago cambia pocas veces. Cada cambio cuesta unos minutos en App Store
Connect y el ajuste por país se hace a mano o no se hace. La mezcla de títulos es una molestia de
lectura, no un error.

## The cheapest alternative

Mostrar solo el precio actual de la app y un enlace a App Store Connect. Evita una nueva escritura en
la tienda. No basta porque Manel quiere el mismo flujo que en las compras: precio base, ajuste por
poder adquisitivo, Simular y Aplicar. La objeción se planteó (2026-12-01) y Manel eligió leer,
simular y aplicar.

## Goals

- La lista de precios tiene tres bloques por tipo: **App**, **Productos** y **Suscripciones**. Cada
  producto lleva la tienda a la que pertenece.
- Una app de pago de App Store se puede ver, simular y aplicar como una compra.
- Una app gratuita de App Store aparece como «Gratis», sin edición.
- Google Play deja claro que el precio de la app no se gestiona desde Store Desk.

## Non-goals / out of scope

- Pasar una app gratuita a de pago, o de pago a gratuita.
- Descuentos temporales sobre el precio de la app.
- Leer o cambiar el precio de una app de Google Play. Su API no lo permite (comprobado el
  2026-12-01 en la referencia de Android Publisher v3: no hay recurso de precio de app).
- Descuentos u ofertas en suscripciones (sigue siendo decisión diferida de `descuentos-temporales`).
- Cambiar cómo se calcula o se aplica el precio de compras y suscripciones.
- Disponibilidad por países, preventa o cualquier otro dato de la ficha de la app.
- Nuevos comandos de CLI o MCP. Si el catálogo compartido lista el precio de la app, la CLI lo muestra
  como un producto más, sin trabajo extra.

## Users & context

Manel, único usuario, en macOS. Gestiona sus apps (Demo App, Demo Tiles) desde Store Desk, con
credenciales de App Store Connect y Google Play ya guardadas en el Llavero.

## What the user can do

- Con una app vinculada a App Store, abrir **Precios** y ver el bloque **App** con una entrada para
  el precio de la app.
- Si la app es de pago: elegir esa entrada, fijar el precio base en USD, ajustar el poder adquisitivo,
  revisar la tabla por país, **Simular** y **Aplicar**, igual que con una compra.
- Si la app es gratuita: ver la entrada con «Gratis». No hay controles de edición.
- Con una app vinculada a Google Play: ver en el bloque **App** un aviso de que el precio de la app se
  gestiona en Play Console.
- Aplicar sigue exigiendo la confirmación explícita de siempre (constitución, punto 14).

## What result they get

- La columna de la lista se titula **Precios**, para que el bloque App no quede bajo «Productos».
- La lista muestra, en este orden, los títulos **App**, **Productos** y **Suscripciones**.
- Cada título es una cabecera con icono, número de entradas y flecha. Los grupos empiezan
  colapsados; al pulsar uno se despliega y se cierra el que estuviera abierto. Si ya hay un producto
  elegido, su grupo empieza abierto.
  Un bloque sin entradas no aparece. Cada entrada muestra una etiqueta con su tienda.
- La cabecera de un producto dice «App», «Producto» o «Suscripción».
- La pantalla del precio de la app es la misma que la de una compra de App Store: cabecera con
  «App Store · App», tabla regional, Simular y Aplicar.
- Simular muestra la petición exacta que se enviaría. Aplicar envía esa misma petición.
- *Referencia:* las capturas de prueba (goldens) de la lista con los tres bloques, escritas en esta
  entrega. Manel no las ha visto todavía; queda como `review-after` en la cola de decisiones.

## What it must respect

- Simular y Aplicar usan el mismo plan de escritura (decisión de la Fase 3).
- En Apple, escribir el calendario de precios lo sustituye entero. Los precios manuales no
  seleccionados se conservan, los automáticos no se envían y un territorio con un precio con fecha
  se reenvía tal cual y no se toca (mismas reglas que los IAP, `descuentos-temporales` CA-7).
- Antes de enviar, se comprueba que el calendario no ha cambiado desde que se leyó.
- Ninguna escritura real en la tienda sin el OK explícito de Manel (constitución 14). Las rutas que
  escriben en la tienda son *always-human* (constitución 15).
- El comportamiento de la API de Apple sale de su documentación, no de la memoria (constitución 16).
- Compras y suscripciones se comportan exactamente igual que antes.
- El historial registra los cambios del precio de la app como los de cualquier producto.

## How it proves it

- Tests de datos con respuestas grabadas de Apple: lectura del calendario de la app, puntos de
  precio, territorio base, app gratuita y la petición de escritura construida.
- Tests de dominio: el plan de escritura del precio de la app conserva manuales y fechas como en los
  IAP, y Simular coincide con Aplicar.
- Tests de interfaz y goldens: la lista con los tres bloques, la etiqueta de tienda, la entrada
  «Gratis» y el aviso de Google Play.
- `dart format`, `flutter analyze` y `flutter test` en verde, con su salida en el fichero de
  verificación.
- Sin escrituras reales: la prueba contra la tienda real queda para Manel.

## Behaviour

- Main path: al abrir Precios se cargan, por tienda, la app, las compras y las suscripciones. La
  lista los agrupa por tipo. Al elegir la app de pago se ve su tabla regional y se puede simular y
  aplicar.
- Edge cases:
  - App sin calendario de precios todavía: la entrada aparece como «Sin precio» y no es editable.
  - App con precios con fecha programados: esos territorios se conservan y se omiten, con el mismo
    aviso que en las compras.
  - App vinculada solo a Google Play: el bloque App solo tiene el aviso.
  - App vinculada a las dos tiendas: una entrada de App Store y el aviso de Google Play.
  - Cargar los puntos de precio de la app puede tardar más que en una compra. La pantalla muestra
    que está cargando.
- Error paths: si Apple falla al leer el precio de la app, el error aparece en la lista como los
  demás errores de tienda, y compras y suscripciones se siguen mostrando.

## Acceptance criteria

- **CA-1** Given una app con compras y suscripciones en las dos tiendas, When se abre Precios, Then
  la lista muestra los títulos App, Productos y Suscripciones en ese orden, bajo una columna titulada Precios, y cada entrada lleva su
  etiqueta de tienda.
- **CA-11** Given la lista sin producto elegido, When se abre Precios, Then los tres grupos están
  colapsados y muestran su número de entradas; When se pulsa uno, Then se despliega y cualquier
  otro se cierra; When se pulsa el abierto, Then se cierra. Given un producto elegido, Then su grupo
  empieza abierto.
- **CA-2** Given un tipo sin entradas, When se abre Precios, Then su título no aparece.
- **CA-3** Given una app de pago en App Store, When se elige la entrada App, Then se ven su precio
  actual por territorio, la tabla propuesta y los botones Simular y Aplicar.
- **CA-4** Given una app gratuita en App Store, When se abre Precios, Then la entrada App muestra
  «Gratis» y al elegirla no hay controles de edición.
- **CA-5** Given una app vinculada a Google Play, When se abre Precios, Then el bloque App muestra
  que el precio de la app se gestiona en Play Console, y ese aviso no es una entrada editable.
- **CA-6** Given cambios propuestos en el precio de la app, When se pulsa Simular, Then se muestra
  una petición que sustituye el calendario de precios de la app con el territorio base, conserva los
  precios manuales no seleccionados y no envía los automáticos.
- **CA-7** Given un territorio con un precio con fecha, When se simula o aplica, Then ese territorio
  se reenvía tal cual y su fila se marca como omitida.
- **CA-8** Given que el calendario de la app cambió desde que se leyó, When se pulsa Aplicar, Then no
  se envía nada y se avisa de recargar.
- **CA-9** Given la entrada App de App Store, When se abre el panel de descuentos, Then indica que el
  precio de la app no admite descuentos en esta versión.
- **CA-10** Given compras y suscripciones existentes, When se usan como antes, Then todos los tests
  previos siguen en verde.

## Points to clarify

- **suposición tomada** — una app es gratuita cuando su precio vigente en el territorio base es 0.
  *Base:* Apple representa «gratis» como un punto de precio de 0. *Riesgo:* si una app tiene precio 0
  en el territorio base pero no en otros, se vería como gratuita.
- **suposición tomada** — la etiqueta de tienda sustituye al nombre de tienda en el título del
  bloque. *Base:* Manel eligió «por tipo, luego tienda».
  *Riesgo:* bajo; solo es texto.
- **suposición tomada** — el aviso de Google Play se muestra aunque la app de Google sea gratuita,
  porque Store Desk no puede saberlo. *Base:* la API de Google no expone el precio de la app.
- **suposición tomada** — cargar todos los puntos de precio de la app requiere muchas más lecturas
  que en una compra (Apple limita la página a 200). Se acepta una espera mayor, con indicador de
  carga. *Riesgo:* si tarda demasiado, haría falta caché local (`plan`).
- **decisión diferida** — descuentos temporales sobre el precio de la app.

## Revisions

- 2026-12-01 — primera versión, en autopiloto, con las opciones recomendadas elegidas por Manel.
- 2026-12-01 — Manel, al ver las capturas: «El precio de la App no debería entrar en la parte de
  Productos. Sería App, Productos, Suscripciones». El bloque «Compras» pasa a «Productos», la
  cabecera de un IAP dice «Producto», y la columna que antes se titulaba «Productos» pasa a
  «Precios» para que la app no quede dentro de ella.
- 2026-12-01 — Manel: «No hay suficiente peso o diferencia visual entre ambas opciones, deberían
  estar colapsadas hasta que una se seleccione». Los grupos pasan a ser cabeceras con icono, número
  y flecha, colapsadas por defecto y con un solo grupo abierto a la vez (CA-11).
