---
type: spec
title: Spec — Ingresos de AdMob por app y día
description: QUÉ y POR QUÉ de ver los ingresos por publicidad (AdMob) de cada app, día a día, junto a las ventas de las tiendas.
tags: [sdd, spec, admob]
timestamp: 2026-12-09T13:30:00Z
topic: sdd
slug: ingresos-admob
branch: spec/ingresos-admob
status: clarified (aprobada en autopiloto, no punto por punto)
---

# Spec — Ingresos de AdMob por app y día

> Slug: `ingresos-admob` · Estado: aclarada, aprobada en autopiloto (petición de Manel, 9 dic 2026) · Creada: 2026-12-09
> Hereda: [constitución](../constitution.md) · Se apoya en [historico-local-metricas](historico-local-metricas.md), [overview-de-app](overview-de-app.md), [widgets-metricas](widgets-metricas.md)

## Problem & why

Store Desk enseña descargas e ingresos por ventas de App Store y Google Play. Algunas apps de Manel
ganan dinero con anuncios de AdMob, y esos ingresos no aparecen. Para saber cuánto gana de verdad una
app, Manel tiene que abrir la consola de AdMob aparte y sumar a mano.

## Cost of not building it

Los ingresos de las apps con anuncios salen más bajos de lo que son. Las comparaciones entre apps y
con el periodo anterior engañan. Cada consulta completa cuesta abrir otra consola y cruzar fechas a mano.

## The cheapest alternative

Mirar la consola web de AdMob, o exportar su CSV de vez en cuando. Resuelve la consulta puntual, pero
no deja ver ventas y anuncios juntos por app, ni el histórico guardado sin red, ni el cambio frente al
periodo anterior, ni los widgets.

## Objetivos

- Ver, para cada app, los ingresos por anuncios de cada día dentro del periodo elegido.
- Ver esos ingresos junto a las ventas, por separado y en un total.
- Guardar el histórico en local, como el resto de cifras, para filtrar sin red.

## Fuera de alcance

- Mediación y redes de anuncios que no sean AdMob (Unity, AppLovin…).
- Desglose por bloque de anuncios, formato, país o eCPM en pantalla. Solo ingresos por app y día.
- Cambiar la configuración de AdMob (crear bloques, cambiar pagos). Solo lectura.
- Conciliar con los pagos reales que hace Google a final de mes.
- Alertas o notificaciones de caída de ingresos.

## Usuarios y contexto

Manel, dueño de las apps y de la cuenta de AdMob. Usa Store Desk en macOS e iOS para seguir su
portafolio.

## Qué podrá hacer el usuario

- Enlazar su cuenta de AdMob desde Ajustes, una sola vez, y desenlazarla.
- Con la cuenta enlazada, elegir un periodo (los mismos de siempre) y ver los ingresos por anuncios de
  cada app y de todo el portafolio.
- Ver qué apps de AdMob no se han podido asociar a una app de las tiendas, y asociarlas a mano.
- Pedir esas cifras también desde la CLI y el servidor MCP.

## Qué resultado obtiene

- En el overview de cada app: «Anuncios» con el importe del periodo y su cambio frente al periodo
  anterior, junto a «Ventas»; y un total «Ventas + anuncios».
- En el overview del portafolio: el mismo desglose sumado.
- Un día sin datos enseña «—», nunca 0. Los días recientes llevan la marca «estimado».
- Los widgets pueden sumar anuncios al total de ingresos.
- Referencia visual: pendiente de aprobar por Manel (ver Puntos a aclarar).

## Qué debe respetar

- El histórico local por día y el «filtrar sin red» de [historico-local-metricas](historico-local-metricas.md).
- Las credenciales se guardan en el Llavero; su política de acceso no se cambia (decisión *always-human*
  en `widgets-metricas`).
- La moneda de presentación y las reglas de conversión que ya usan las ventas.
- Sin la cuenta de AdMob enlazada, todo se ve y funciona igual que hoy.
- El modo demo enseña datos simulados de anuncios, sin red.

## Cómo lo demuestra

- Tests automáticos con respuestas grabadas de AdMob: importes por app y día, asociación de apps,
  días estimados y errores.
- Una comparación manual: el total de una app en un mes de Store Desk frente al de la consola de AdMob
  para el mismo mes; captura de las dos cifras en el fichero de verificación.

## Comportamiento

- Camino principal: al enlazar, se trae el histórico disponible de AdMob y se guarda por app y día.
  Actualizar trae los días nuevos y vuelve a traer los últimos días, que todavía pueden cambiar.
- Casos límite: una app de AdMob sin app de tienda asociada se muestra como «sin asignar»; una app de
  tienda sin anuncios no enseña la fila «Anuncios»; el periodo «hoy» puede salir vacío o muy parcial.
- Errores: credencial caducada o revocada → aviso «Vuelve a enlazar AdMob» y se mantiene lo guardado;
  fallo de red → se mantiene lo guardado y se marca qué días faltan. Nunca se enseñan tokens.

## Criterios de aceptación

- CA1 — Dada una cuenta de AdMob enlazada con una app asociada, cuando elijo «30 días», entonces veo los
  ingresos por anuncios de esa app en esos 30 días y coinciden (±0,01 en la moneda de AdMob) con la
  suma por días del informe de AdMob.
- CA2 — Dada una app con ventas y anuncios, cuando abro su overview, entonces veo «Ventas», «Anuncios» y
  «Ventas + anuncios», cada uno con su cambio frente al periodo anterior.
- CA3 — Dado un histórico guardado, cuando cambio el periodo sin red, entonces las cifras de anuncios se
  muestran sin ninguna petición de red.
- CA4 — Dado un día dentro del margen de días que aún pueden cambiar, cuando lo veo, entonces lleva la
  marca «estimado»; y una actualización posterior sustituye su importe.
- CA5 — Dada una app de AdMob sin app de tienda asociada, cuando abro el portafolio, entonces aparece como
  «sin asignar» y puedo asociarla a mano; la asociación se recuerda.
- CA6 — Dada una credencial revocada, cuando actualizo, entonces veo «Vuelve a enlazar AdMob» y las cifras
  guardadas siguen visibles.
- CA7 — Sin cuenta de AdMob enlazada, cuando uso la app, entonces no aparece ninguna fila ni aviso de anuncios.
- CA8 — Cuando pido a la CLI o al MCP los ingresos por anuncios de una app y un periodo, entonces recibo
  los mismos importes por día que enseña la interfaz.

## Points to clarify

- **suposición tomada** (clarify) — Se guarda el importe en la moneda que da AdMob y se convierte al
  filtrar, igual que las ventas. *Base:* el histórico ya guarda importes por moneda sin convertir.
  *Riesgo:* si se quiere fijar la moneda en AdMob, solo cambia la petición.
- **suposición tomada** (clarify) — Cuenta el día de la zona horaria de la cuenta de AdMob; se acepta el
  desfase de horas con los días UTC de las tiendas. *Base:* AdMob no da informes en otra zona.
  *Riesgo:* totales diarios que no cuadran a la hora con las ventas.
- **decisión diferida** (clarify) — Widgets: no suman anuncios en este ciclo. Fuera de esta entrega.
- **suposición tomada** (clarify) — Referencia de resultado escrita por el agente: la salida JSON de la CLI
  para una respuesta grabada de AdMob (tests). La fila «Anuncios» de la interfaz queda sin boceto aprobado.
  *Riesgo:* la interfaz se hace en un ciclo aparte con boceto de Manel.
- **decisión diferida** (clarify) — Interfaz (overview de app y portafolio, Ajustes, enlace en iOS) en un
  segundo ciclo: necesita boceto aprobado. Este ciclo entrega el núcleo, la CLI y el MCP (CA1, CA3, CA4,
  CA5, CA6, CA8 a nivel de núcleo/CLI); CA2 y CA7 quedan para la interfaz.
- **suposición tomada** — Solo hay una cuenta de AdMob. *Base:* Manel publica todo con Mainel Studio.
  *Riesgo:* con varias cuentas, Ajustes y el histórico necesitan elegir cuenta.
- **suposición tomada** — Las apps se asocian solas por el identificador de tienda que AdMob guarda de cada
  app. *Base:* las apps de AdMob enlazadas a una tienda lo traen. *Riesgo:* apps no enlazadas en AdMob
  quedan todas «sin asignar» hasta asociarlas a mano.
- **suposición tomada** — El enlace lo hace Manel con su cuenta de Google, en el navegador; AdMob no admite
  la cuenta de servicio que ya usa Google Play. *Base:* documentación de la API de AdMob. *Riesgo:* en iOS
  el enlace puede necesitar otro camino (importar la credencial desde el Mac).
- **decisión diferida** — Métricas extra (impresiones, eCPM, tasa de relleno) en pantalla.
- **área no formulable** — Cómo encajan los anuncios en la simulación de precios y descuentos; seguramente
  hay una pregunta, todavía no sé enunciarla.

## Revisiones

- 2026-12-09 — Clarify en autopiloto: moneda, zona horaria, widgets y referencia decididos como suposiciones o diferidos; alcance del ciclo 1 = núcleo + CLI + MCP.

- 2026-12-09 — Borrador inicial a partir del plan comentado en la conversación.
