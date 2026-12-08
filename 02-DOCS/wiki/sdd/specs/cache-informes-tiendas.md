---
type: spec
title: Spec — Copia local de informes de las tiendas
description: QUÉ y POR QUÉ de guardar en el dispositivo los informes ya descargados de App Store y Google Play y pedir solo los huecos.
tags: [sdd, spec]
timestamp: 2026-12-08T09:00:00Z
topic: sdd
slug: cache-informes-tiendas
branch: feature/ios-target
status: approved
---

# Spec — Copia local de informes de las tiendas

> Slug: `cache-informes-tiendas` · Estado: aprobada · Creada: 2026-12-08
> Hereda: [constitución](../constitution.md) · Relacionadas: [portfolio-overview](portfolio-overview.md), [overview-de-app](overview-de-app.md)

## Problem & why
Con el filtro de fechas del Overview de todas las apps, las descargas salen mucho más bajas que antes, y en algunas apps a 0. La revisión del 8 de diciembre de 2026 encontró la causa probable:

- Al abrir la página, cada app vuelve a descargar los mismos 30 informes diarios de la cuenta de Apple, y el filtro descarga otros 31.
- Con varias apps son cientos de peticiones de golpe, y la tienda puede rechazar parte de ellas.
- El filtro descarta esos días sin avisar bien y suma el resto.

Una prueba con datos falsos lo reproduce: una app con 300 descargas pasa a 170, y otra con 150 pasa a 0, solo con la nota «parcial». Además, cada vez que se abre la app se vuelven a pedir informes que ya no van a cambiar.

## Cost of not building it
- Las cifras del filtro de fechas no son fiables. Un 0 o una cifra baja se confunden con una caída real de ventas.
- Cada apertura de la página repite cientos de peticiones a App Store Connect, con riesgo de agotar el límite de la clave también para otras pantallas.
- Apple solo conserva 365 días de informes diarios. Lo que no se guarde se pierde para el periodo «Todo».

## The cheapest alternative
Compartir en memoria, durante la sesión, una sola descarga por día para todas las apps y el filtro, y reintentar los días fallidos. Eso quita casi todas las peticiones repetidas sin guardar nada.

**Descartada por Manel el 8 de diciembre de 2026.** Al reabrir la app se vuelve a descargar todo, y el historial de Apple de más de 365 días se sigue perdiendo. Manel pidió expresamente que lo ya consultado quede en el dispositivo y que solo se rellenen los huecos.

## Goals
- Un informe de un día ya publicado y estable se descarga una sola vez por cuenta y se reutiliza en sesiones posteriores.
- El resumen de cada app y el filtro de fechas usan los mismos datos del mismo día.
- Un día que falla nunca cuenta como 0 ni baja la cifra en silencio.
- Los días todavía no publicados no se presentan como un fallo.

## Non-goals / out of scope
- Cambiar la ventana del filtro: 7, 30 y 90 días siguen terminando **hoy** (decisión de Manel del 8 de diciembre de 2026).
- Cambiar la ventana del resumen de cada app, que sigue siendo los 30 días que terminan en el último día con informe.
- Valoraciones, reseñas, precios, textos y cualquier escritura en las tiendas.
- Sincronizar la copia entre dispositivos o con servidores de Mainel Studio.
- Usar la copia desde la CLI o el MCP.
- Informes financieros de Apple, informes de Google distintos de instalaciones y ventas, y análisis nuevos (por país, por versión).
- Exportar o importar la copia.
- Rellenar en segundo plano días que nadie ha pedido.

## Users & context
Manel, y quien use Store Desk para varias apps en App Store y Google Play, en macOS, Windows, iPhone o iPad. Abre el Overview de todas las apps varias veces al día, cambia de periodo y espera que «30 días» y el resumen de cada app cuadren con la misma fuente.

## What the user can do
- Con credenciales de App Store Connect y número de vendedor, o con cuenta de servicio de Google y bucket de informes, abrir el Overview de una app o de todas y elegir periodo, como hoy.
- Pulsar en Ajustes un botón para borrar la copia local de informes de una cuenta. Después, la app vuelve a descargarlos al pedirlos.
- En modo demo no hay copia local: ni se lee ni se escribe.

## What result they get
- Elegir un periodo cuyos días ya están en la copia muestra las cifras sin volver a pedir esos días a la tienda.
- Si los días más recientes de la ventana aún no están publicados, la cifra de esa tienda muestra «Datos hasta el X», donde X es el último día con datos. No muestra «parcial».
- «Parcial» aparece solo si algún día que debería tener informe falló al descargarse. Ese día no suma nada y se vuelve a pedir en la siguiente apertura.
- Con los mismos informes, el resumen de una app y el filtro de 30 días dan la misma suma para los días que comparten.

Referencia mecánica (aprobación en autopiloto, se revisa después): con los datos falsos de la revisión del 8 de diciembre, la app A suma 290 y la app B suma 150 en la ventana del 8 nov al 8 dic. En ningún caso sale 170 ni 0, aunque la primera descarga de los días 9 a 20 de noviembre falle y el reintento funcione.

## What it must respect
- **portfolio-overview:** una sola ventana para los totales y para cada app; la ausencia de datos nunca se presenta como cero; las monedas no convertibles se muestran aparte; «Todo» es el historial disponible.
- **overview-de-app:** la foto guardada se pinta al instante; los fallos quedan aislados por cifra; las devoluciones (unidades negativas) no se suman. El registro del 2026-12-03 establece que un 5xx de App Store Connect por un día reciente significa «aún no publicado».
- **Constitución, principios 5 y 6:** pruebas sin red ni claves reales. **Principio 13:** ningún secreto en la copia, en logs ni en JSON. El número de vendedor no se registra.
- **Datos locales:** un archivo dañado no rompe la app ni borra los datos de trabajo (FTD `local-data-survives-damage`). Una copia ilegible cuenta como vacía y se vuelve a descargar.
- **Separación por cuenta:** los informes de una cuenta de Apple o de un bucket de Google nunca se suman a otra cuenta.
- **El modo demo** no mezcla datos reales.
- **La política de privacidad** (FTD `store-desk-privacidad`) debe mencionar que la app guarda en el dispositivo copias de los informes de ventas e instalaciones.
- **iOS:** la copia no entra en la copia de seguridad de iCloud (decisión de Manel del 8 de diciembre de 2026).

## How it proves it
Pruebas automáticas sin red, con tiendas falsas que cuentan las peticiones, una por criterio de aceptación. Las salidas de `flutter test` y de la verificación del proyecto quedan en el registro de verificación de este slug. La exclusión de iCloud se comprueba en un simulador iOS existente, y el resultado se anota en el registro, también si no pudo comprobarse.

## Behaviour
- **Camino principal:** al pedir un periodo, la app usa los días de la copia y pide a la tienda solo los que faltan, los provisionales y los fallidos. Lo que llega se guarda y se suma.
- **Estado de cada día por cuenta:** definitivo, provisional, sin publicar o fallido.
  - Los **definitivos** no se vuelven a pedir.
  - Los **provisionales** se renuevan cuando se piden de nuevo, después de un tiempo mínimo.
  - Los **sin publicar** y los **fallidos** se piden de nuevo en la siguiente consulta que los incluya.
- **App Store:** un informe diario publicado es definitivo. Si un día reciente no tiene informe (404 o 5xx), queda sin publicar. Si un día antiguo no tiene informe, cuenta como «sin ventas» de forma definitiva.
- **Google Play:** los días del mes en curso y de los últimos días del mes anterior son provisionales, porque Google rehace esos informes. Los meses cerrados pasan a definitivos.
- **Peticiones simultáneas:** si el resumen de una app y el filtro piden el mismo día a la vez, la tienda recibe una sola petición.
- **Casos límite:**
  - Copia vacía la primera vez: se descarga todo lo necesario.
  - Cambio de vendedor o de bucket, o se vacía el campo: la copia de la cuenta anterior se borra. Guardar el mismo valor la conserva.
  - Borrar la copia: la siguiente consulta descarga de nuevo.
  - Reloj o zona horaria distintos: los días son las fechas de calendario de los informes.
- **Errores:**
  - Fallos de permiso (401/403): no se reintentan en bucle y se muestran como hoy.
  - Límite de peticiones (429): el día queda fallido y se reintenta más tarde.
  - Un error de lectura o escritura de la copia no impide mostrar lo que llegó de la tienda.
  - Ningún mensaje muestra el contenido de un informe ni credenciales.

## Acceptance criteria
- **CA1:** Given una cuenta de Apple con los informes del periodo ya en la copia como definitivos, When se abre de nuevo el filtro de 30 días, Then la tienda falsa no recibe peticiones por esos días.
- **CA2:** Given la copia vacía y varias apps de la misma cuenta, When se abre el Overview de todas las apps y se refrescan sus resúmenes, Then cada día de la cuenta se pide a Apple como máximo una vez en esa apertura.
- **CA3:** Given un día que falla al descargarse, When se calcula el periodo, Then ese día no suma, la cifra lleva «parcial», el día no se guarda como definitivo y la siguiente consulta lo vuelve a pedir.
- **CA4:** Given que hoy y ayer no tienen informe publicado (404 o 5xx) y el resto sí, When se muestra el periodo, Then la cifra no lleva «parcial» y muestra «Datos hasta el» con el último día con datos.
- **CA5:** Given los datos falsos de la revisión del 8 de diciembre (A: 10 al día; B: 150 entre el 10 y el 12 de noviembre) y fallos en la primera descarga de los días 9 a 20 de noviembre, When el reintento funciona, Then A suma 290 y B suma 150 en la ventana del 8 nov al 8 dic.
- **CA6:** Given el mismo conjunto de informes, When se calculan el resumen de 30 días de una app y el filtro de 30 días, Then las sumas coinciden para los días comunes.
- **CA7:** Given un informe de Google de un día provisional ya guardado, When pasa el tiempo mínimo de renovación y se pide de nuevo, Then se descarga otra vez y la cifra usa la versión nueva. Given un mes cerrado y definitivo, Then no se vuelve a pedir.
- **CA8:** Given copias de dos números de vendedor (o dos buckets), When se consulta con uno de ellos, Then las cifras solo incluyen informes de esa cuenta.
- **CA9:** Given una copia guardada, When se pulsa «Borrar» en Ajustes para esa cuenta, Then la copia de esa cuenta desaparece, la de otras cuentas se conserva y la siguiente consulta descarga de nuevo.
- **CA10:** Given que se quitan las credenciales de una tienda, When se vuelven a añadir las de la misma cuenta, Then la copia sigue disponible.
- **CA11:** Given una copia dañada o ilegible, When se abre el Overview, Then la app no falla, trata la copia como vacía y descarga de nuevo.
- **CA12:** Given el modo demo, When se usa el Overview, Then no se lee ni se escribe ninguna copia de informes.
- **CA13:** Given la app en iOS, When se guarda la copia, Then sus archivos están marcados para no entrar en la copia de seguridad de iCloud.
- **CA14:** Given cualquier copia guardada, When se inspecciona su contenido, Then no contiene credenciales, tokens ni claves.
- **CA15:** Given una copia guardada de una cuenta, When se guarda en Ajustes otro número de vendedor o bucket (o se vacía el campo), Then la copia de la cuenta anterior desaparece; guardar el mismo valor la conserva.

## Points to clarify
- **suposición tomada** — Apple no corrige un informe diario de ventas ya publicado. *Base:* el informe resumen diario de App Store Connect se publica una vez por día. *Riesgo:* si Apple lo rehace, los días recientes deberían ser provisionales unos días. El plan debe contrastarlo con la documentación oficial antes de fijarlo.
- **suposición tomada** — Google rehace los informes de instalaciones y la estimación de ventas del mes en curso y de los primeros días del mes siguiente. *Base:* los informes de Play Console se publican con retraso y se actualizan dentro del mes. *Riesgo:* si la corrección llega más tarde, la ventana provisional debe crecer. El plan fija los días exactos con fuente.
- **suposición tomada** — Un día antiguo de Apple sin informe (404) significa «sin ventas». *Base:* Apple no publica informe si no hubo actividad. *Riesgo:* un 404 por otro motivo se guardaría como cero definitivo. El plan define a partir de cuántos días un 404 pasa a definitivo.
- **suposición tomada** — El tiempo mínimo para renovar un día provisional es del orden de horas, alineado con la regla de 60 minutos del resumen de cada app. *Base:* `overview-de-app`. *Riesgo:* si es demasiado corto, vuelven las peticiones repetidas. Lo fija el plan.
- **decisión diferida** — Usar la copia desde la CLI y el MCP. Fuera de este ciclo.
- **decisión diferida** — Rellenar en segundo plano los días de «Todo» que nadie ha pedido. Fuera de este ciclo.
- **área no formulable** — Tamaño máximo de la copia en cuentas con muchísimas apps y años de historial. No se ha medido, y aún no está claro qué límite tendría sentido.

## Revisions
- 2026-12-08 — Borrador inicial. Decisiones de Manel: autopiloto tras aprobar la especificación; excluir de iCloud; la copia se conserva por cuenta y tiene botón de borrar; «Datos hasta el X» en lugar de «parcial» para días sin publicar; la ventana del filtro sigue terminando hoy; se descarta la alternativa solo en memoria.
- 2026-12-08 — Manel aprueba la especificación tal como está («Sí, apruebo»). Las fases siguientes (plan, tareas, código, verificación) avanzan en autopiloto: aprobadas en bloque, no una a una.
- 2026-12-08 — Tras la revisión adversarial, Manel decide: «La copia antigua se borra al cambiar de cuenta». Cambia la regla de cambio de vendedor o bucket y se añade CA15. Quitar y volver a poner las claves de la misma cuenta (CA10) sigue conservando la copia.
