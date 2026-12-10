---
type: spec
title: Spec — Anuncios en los widgets de iOS y macOS
description: QUÉ y POR QUÉ de añadir los ingresos por anuncios de AdMob al widget de iOS y macOS (Descargas | Ventas | Anuncios), y de que iOS descargue AdMob por sí mismo.
tags: [sdd, spec, admob, widgets]
timestamp: 2026-12-10T23:00:00Z
topic: sdd
slug: widgets-anuncios
branch: feature/widget-anuncios
status: approved-autopilot (Manel eligió «Hasta el final yo solo» el 2026-12-10, con las cuatro decisiones del bloque «Decisiones de Manel»; aprobada en autopilot, no punto por punto)
---

# Spec — Anuncios en los widgets de iOS y macOS

> Slug: `widgets-anuncios` · Estado: aprobada en autopilot · Creada: 2026-12-10
> Hereda: [constitución](../constitution.md) · Se apoya en [widgets-metricas](widgets-metricas.md) (el widget
> actual) y [admob-ciclo2](admob-ciclo2.md) (los anuncios en la app).

## Problem & why

Manel ya ve los anuncios de AdMob dentro de la app: en las tarjetas de cada tienda, en el Resumen de todas las
apps y en su total. El widget del escritorio del Mac y de la pantalla de inicio del iPhone solo enseña descargas
y ventas. Para ver cuánto ganan sus apps de un vistazo, sin abrir Store Desk, le faltan los anuncios. Lo ha
pedido dos veces (10 dic 2026).

Además, en el iPhone hoy no hay datos de AdMob: la app de iOS solo trae la credencial del Mac, y el histórico de
anuncios se descarga únicamente en el Mac y en Windows.

## Cost of not building it

Para ver los anuncios hay que abrir la app. Es poco coste por consulta, pero es justo lo que el widget existe para
evitar, y en el iPhone ni abriendo la app se ven anuncios.

## The cheapest alternative

Añadir los anuncios solo al widget del Mac, que ya tiene el histórico. Resuelve el escritorio pero deja el iPhone
sin anuncios ni en el widget ni en la app, y Manel eligió que iOS los descargue (decisión 1).

## Goals

- El widget enseña tres cifras del portafolio en el periodo elegido: **Descargas | Ventas | Anuncios**.
- La cifra de anuncios cuadra con la del total del Resumen de todas las apps para la misma ventana.
- En iOS, la app descarga los anuncios de AdMob por sí misma con la credencial importada, y por eso el widget
  de iOS (y el Resumen de iOS) también los enseñan.

## Non-goals / out of scope

- Desglose de anuncios por app o por plataforma dentro del widget.
- Una cifra «Ventas + anuncios» en el widget (sustituida por las tres cifras; decisiones del 10 dic).
- Un widget nuevo o un tamaño nuevo (grande, pantalla de bloqueo).
- Refresco con la app cerrada en macOS (sigue fuera, como en `widgets-metricas`).
- Que el iPhone enlace AdMob por su cuenta (sigue: «Importar desde el Mac»).
- Windows: no tiene widget.
- Marca «estimado» en el widget (ver *Points to clarify*).

## Users & context

Manel, con varias apps con anuncios, mirando el escritorio del Mac o la pantalla de inicio del iPhone para saber
cómo van, sin abrir la app.

## What the user can do

- Con AdMob conectado (enlazado en el Mac, o importado en el iPhone), ver en el widget pequeño o mediano las
  descargas, las ventas y los anuncios del periodo elegido en «Editar widget» (hoy, 7, 30, 90 días o este mes).
- En el iPhone, tras importar la credencial de AdMob, ver los anuncios también en la app, como en el Mac.

## What result they get

Referencia comprobable (aprobada en autopilot; queda como `review-after` para que Manel la confirme):

- **Mediano:** una fila con tres columnas, «Downloads | Revenue | Ads» (en español, «Descargas | Ventas |
  Anuncios»), cada una con su cifra y su cambio frente al periodo anterior, con el mismo estilo que hoy.
- **Pequeño:** las tres cifras apiladas, más compactas, cada una con su cambio.
- **Sin AdMob conectado:** el widget queda exactamente como hoy (dos cifras).
- **AdMob conectado sin anuncios en el periodo:** «—» en Anuncios, nunca 0.
- Los anuncios van en US$, convertidos con la tabla de cambio predeterminada, igual que las ventas del widget.

## What it must respect

- El widget no llama a la red ni lee el Llavero: solo lee el resumen que deja la app (principio 13;
  `widgets-metricas`).
- Las cifras del widget usan las mismas ventanas que el Resumen; los anuncios, las mismas reglas que en la app:
  solo apps de AdMob asociadas, nunca las ignoradas ni las sin asignar, solo plataformas iOS y Android
  (decisiones del 2026-12-10).
- Conversión a US$ con la tabla predeterminada, como las ventas; una moneda sin tipo no suma (decisión del
  2026-12-10, «Anuncios convertidos a US$»).
- Un resumen escrito por la versión anterior (sin anuncios) se sigue leyendo: el widget enseña dos cifras.
- El modo demo no escribe en el widget.
- iOS en segundo plano: dentro del mismo presupuesto de 25 s; con el dispositivo bloqueado (Llavero cerrado)
  no se descarga nada y el widget sigue con lo último.
- Una sola petición a AdMob a la vez por cuenta (decisión del PR #17).
- App Groups y entitlements son *always-human* (principio 15): si hiciera falta cambiarlos, se para y lo firma
  Manel.

## How it proves it

- Tests de Dart del resumen del widget: suma de anuncios por día, misma cifra que el total del Resumen de todas
  las apps para la misma ventana, ignoradas fuera, conversión, moneda sin tipo, sin AdMob sin campo, lectura de
  un resumen antiguo.
- Tests de la descarga de AdMob en iOS: se descarga al abrir si toca, cada 3 horas y en el refresco en segundo
  plano; con la credencial importada; sin credencial no pide nada.
- Compilación del widget (Swift) en macOS y en iOS sin errores.
- Prueba manual de Manel en el Mac y en el iPhone: widget pequeño y mediano, con y sin AdMob; queda anotada en
  la verificación.

## Behaviour

- **Principal:** la app guarda en el resumen del widget, junto a descargas y ventas, los anuncios del portafolio
  por día. El widget suma los del periodo y los del periodo anterior y enseña la cifra con su cambio.
- **iOS:** con la credencial importada, la app descarga AdMob igual que el Mac (al abrir si lo guardado tiene más
  de una hora, cada 3 horas con la app abierta, y en el refresco en segundo plano) y lo guarda en su propio
  histórico.
- **Borde:** sin AdMob, el resumen no lleva anuncios y el widget enseña dos cifras. Con AdMob y sin datos en el
  periodo, «—».
- **Error:** si la descarga de AdMob falla, el widget sigue con los últimos anuncios guardados; las descargas y
  ventas no se ven afectadas.

## Acceptance criteria

- **CA1** Dado AdMob conectado con anuncios de iOS y Android de apps asociadas, cuando se escribe el resumen del
  widget, entonces la suma de anuncios de un periodo es igual a la cifra «Anuncios» del total del Resumen de todas
  las apps para la misma ventana.
- **CA2** Dada una app de AdMob ignorada o sin asignar, cuando se escribe el resumen, entonces sus anuncios no
  cuentan.
- **CA3** Dados anuncios en EUR y una tabla predeterminada con tipo para EUR, cuando se escribe el resumen,
  entonces van convertidos a US$; una moneda sin tipo no suma.
- **CA4** Dado AdMob sin conectar, cuando se escribe el resumen, entonces no lleva anuncios y el widget enseña
  Descargas y Ventas como hoy.
- **CA5** Dado un resumen escrito por la versión anterior, cuando el widget lo lee, entonces enseña dos cifras sin
  fallar.
- **CA6** Dado AdMob conectado sin anuncios en el periodo, cuando el widget lo enseña, entonces Anuncios es «—».
- **CA7** Dado el widget mediano con anuncios, entonces enseña tres columnas Descargas | Ventas | Anuncios con su
  cambio; dado el pequeño, las tres apiladas.
- **CA8** Dado un iPhone con la credencial de AdMob importada, cuando la app se abre y lo guardado tiene más de una
  hora (o pasa el refresco en segundo plano), entonces descarga AdMob y el widget y el Resumen de iOS enseñan
  anuncios.
- **CA9** Dado el modo demo, entonces no se escribe nada en el widget.

## Points to clarify

- **suposición tomada** — el widget no lleva la marca «estimado» de los últimos 3 días. *Base:* falta espacio en
  el pequeño y ya enseña «Actualizado hace X». *Riesgo:* si Manel la quiere, se añade como nota al pie.
  (`review-after`)
- **suposición tomada** — si alguna cantidad de anuncios queda sin convertir, el widget reutiliza el aviso que ya
  tiene para ventas sin convertir. *Base:* mismo comportamiento que las ventas del widget.
- **suposición tomada** — en iOS la descarga de AdMob reutiliza la credencial importada tal cual (cliente OAuth de
  la compilación de iOS). *Base:* la compilación de iOS ya admite las variables del cliente OAuth (PR #15).
  *Riesgo:* si la compilación de iOS no las lleva, la descarga falla y el widget de iOS no enseña anuncios; se
  avisa en la tarjeta de AdMob como cualquier fallo.
- **decisión diferida** — refresco con la app cerrada en macOS.

## Decisiones de Manel (2026-12-10)

1. iOS descarga AdMob por sí mismo con la credencial importada.
2. Widget pequeño: las tres cifras en columna; mediano: en fila.
3. Sin AdMob: el widget no enseña la cifra de anuncios.
4. Autopilot: «Hasta el final yo solo».
5. Cifras del widget: Descargas | Ventas | Anuncios (sustituye «Anuncios» y «Ventas + anuncios»).

## Revisions

- 2026-12-10 — creada.
