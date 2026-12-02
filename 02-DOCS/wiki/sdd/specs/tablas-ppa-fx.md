---
type: spec
title: Spec — Tablas de índices y tipos de cambio con versiones
description: WHAT y WHY de guardar varias tablas con nombre de índice de nivel de precios y tipos de cambio, con versiones fechadas, elegibles por app y anotadas en el historial.
tags: [sdd, spec, pricing, ppa, fx]
timestamp: 2026-12-02T12:00:00Z
topic: sdd
slug: tablas-ppa-fx
branch: feat/tablas-ppa-fx
status: approved-autopilot
---

# Spec — Tablas de índices y tipos de cambio con versiones

> Slug: `tablas-ppa-fx` · Status: approved-autopilot (Manel eligió piloto automático el 2026-12-02; no se aprobó punto por punto) · Created: 2026-12-02
> Inherits: [constitution](../constitution.md)

## Problem & why

Store Desk calcula el precio de cada país con dos datos: el índice de nivel de precios (cuánto más barato es el país que EE. UU.) y el tipo de cambio de su moneda. Hoy existe una sola copia de cada uno, en Ajustes. Editarla sobrescribe la anterior, vale para todas las apps a la vez y no deja rastro. Manel no puede tener una tabla prudente para una app y otra agresiva para otra, no puede actualizar los índices cada año sin perder los anteriores y no puede saber con qué valores se puso un precio que ya está en las tiendas.

## Cost of not building it

- Cada actualización de índices borra la anterior; volver atrás exige recordar o restaurar la copia de seguridad entera (que también pisa apps, historial y descuentos).
- Todas las apps comparten índices; para probar otra política en una app hay que cambiar la de todas.
- El historial dice qué precio se puso, pero no con qué índice ni qué tipo de cambio, así que un precio raro meses después no se puede explicar.
- Es una herramienta interna de una persona: el coste es tiempo y confianza en los precios, no dinero inmediato.

## The cheapest alternative

«Copiar copia de seguridad» ya guarda una foto de todo el estado, y bastaría con guardar una foto antes de cada cambio de índices. No basta porque: restaurar la foto pisa todo lo demás, no permite tablas distintas por app y no anota en el historial qué tabla se usó. La idea de Manel es explícitamente poder tener varias tablas y usarlas desde Precios.

**Objeción registrada (specify, 2026-12-02):** mientras «Usar los tipos de cambio de cada tienda» esté activo, el tipo de cambio de la tienda manda y el de la tabla solo cubre los huecos; versionar tipos de cambio aporta poco en ese modo. Manel eligió igualmente que cada tabla guarde índices **y** tipos de cambio (una sola cosa que versionar y elegir). Se sigue adelante con esa decisión.

## Goals

- Manel puede tener varias tablas con nombre, cada una con índices por país y tipos de cambio por moneda.
- Cada cambio en una tabla queda como una versión nueva con fecha; las anteriores siguen consultables.
- Ajustes define la tabla por defecto; cada app puede usar otra.
- Desde Precios se ve y se cambia la tabla de la app abierta, y la tabla de precios se recalcula al momento.
- El historial anota con qué tabla y versión se aplicó cada cambio de precios.
- Nada de lo que Manel ya tiene configurado se pierde al actualizar la app.

## Non-goals / out of scope

- Descargar índices o tipos de cambio de una fuente pública (Banco Mundial, BCE…): queda para otro ciclo.
- Elegir tabla por producto o por suscripción: la elección es por app.
- Fijar una app a una versión antigua concreta: una app usa siempre la última versión de su tabla.
- Cambiar la regla de qué tipo de cambio manda: el de la tienda sigue mandando cuando el interruptor está activo.
- Comparar dos tablas lado a lado o mostrar diferencias entre versiones.
- Cambiar cómo se calculan el factor, los puntos de precio o los redondeos.
- Exportar tablas a CSV, compartirlas entre equipos o sincronizarlas.
- Tocar descuentos temporales: se calculan desde los precios actuales, no desde los índices.

## Users & context

Manel, único usuario de Store Desk (uso interno de Mainel Studio), que gestiona los precios de varias apps en App Store y Google Play. Revisa índices de vez en cuando (por ejemplo, cuando salen datos anuales) y quiere probar políticas distintas por app sin tocar las demás.

## What the user can do

En Store Desk, con la app abierta en su Mac, Manel puede:

- Ver la lista de tablas en Ajustes, con la que está por defecto marcada. Siempre existe una tabla integrada («Por defecto», los valores de fábrica), que no se puede editar ni borrar.
- Crear una tabla nueva (partiendo de los valores de otra), darle nombre y origen.
- Editar los índices y tipos de cambio de una tabla, o importarlos desde un archivo CSV `CÓDIGO;valor`, y guardarlo como versión nueva.
- Consultar versiones anteriores de una tabla y guardar una de ellas como versión nueva (restaurar).
- Marcar una tabla como la de por defecto y borrar una tabla que no sea la integrada.
- En Precios, elegir para la app abierta «la de Ajustes» o una tabla concreta.

No hace falta cuenta de tienda para nada de esto: todo es local.

## What result they get

Referencia comprobable (escrita por el agente en piloto automático; Manel la revisa después):

- Ajustes tiene una sección «Tablas» junto a General y Cuentas. Al abrirla se ve la lista de tablas con nombre, origen, número de la última versión y fecha; la de por defecto lleva una marca.
- Al guardar cambios en una tabla, su número de versión sube en uno y la fecha es la de hoy.
- En Precios, junto al ajuste por poder adquisitivo, hay un selector con la tabla en uso y su versión. Cambiarlo recalcula la columna PPA y la columna Propuesto sin enviar nada a las tiendas.
- En Historial, cada entrada de precios aplicada muestra la tabla y la versión, por ejemplo «Tabla: Banco Mundial 2025 · v2».
- Con los mismos valores, una tabla da exactamente los mismos precios propuestos que hoy daban los valores de Ajustes.

## What it must respect

- **Principio 14 y simulacro igual que aplicar:** cambiar de tabla nunca escribe en las tiendas. Simular y Aplicar siguen construyendo las mismas peticiones a partir de la tabla en uso.
- **Precedencia de tipos de cambio** (`pricing_service`, decisión de la Fase 4): tienda (si el interruptor está activo y la da) → tabla → valores de fábrica → USD = 1. El aviso de «tipo de cambio de respaldo» sigue funcionando igual, ahora sobre la tabla en uso.
- **Valores de fábrica:** los índices y tipos de cambio integrados en el código siguen siendo la base; una tabla solo guarda lo que cambia, para que un país o moneda añadidos en el futuro tengan valor.
- **Datos existentes:** los índices y tipos de cambio que Manel ya editó en Ajustes no se pierden: pasan a una tabla «Personalizada», que queda como la de por defecto.
- **Simulación desde CLI y MCP** (spec `simulacion-precios-gui-cli-mcp`): calculan con la tabla de la app, igual que la ventana.
- **Principio 5:** la lógica nueva (tablas, versiones, resolución de valores, migración) llega con tests sin red.
- **Principio 17:** borrar una tabla pide confirmación diciendo qué apps la usan. Guardar una versión y restaurar otra no destruyen nada (las versiones solo se añaden), así que no piden confirmación; ninguna de las dos escribe en las tiendas.
- **Principio 7 (capas):** la lógica de tablas, versiones, resolución, lectura de CSV y migración es lógica pura del núcleo; las pantallas solo la usan. El lugar exacto lo decide el plan.
- **Principio 13:** las tablas no contienen secretos; van en `store_desk.json` como el resto.

## How it proves it

- Tests sin red en `test/` para: resolución de valores por tabla y versión, migración de los valores actuales a «Personalizada», recuperación cuando una app apunta a una tabla borrada, igualdad de precios entre la tabla y los valores antiguos, anotación de tabla y versión en el historial, lectura de CSV.
- Tests de widgets para la sección Tablas de Ajustes y el selector de Precios.
- La verificación de cierre (`verify`) deja su registro en `02-DOCS/wiki/sdd/verifications/` con la salida de `flutter test`, `dart analyze` y el formato.
- Capturas de referencia regeneradas y revisadas para Ajustes › Tablas.

## Behaviour

- Main path: Manel crea «Banco Mundial 2025» desde la por defecto, importa un CSV de índices, guarda (v1). En Precios de la app X elige esa tabla; la tabla de precios se recalcula. Aplica; el historial anota «Banco Mundial 2025 · v1».
- Actualizar: al editar y guardar otra vez, se crea v2 con fecha de hoy. La app X pasa a usar v2. Las entradas de historial antiguas siguen diciendo v1.
- Restaurar: Manel abre v1, la guarda como versión nueva (v3, igual que v1).
- Edge: una app sin tabla elegida usa la de por defecto de Ajustes. Si se cambia la de por defecto, esas apps cambian con ella; las que eligieron una tabla concreta, no.
- Edge: si se borra una tabla que usa alguna app, esas apps pasan a la de por defecto (la confirmación lo avisa).
- Edge: la tabla por defecto no se puede borrar; primero hay que marcar otra o volver a la integrada.
- Edge: importar un CSV mezcla sus valores sobre los que se están editando (los códigos del archivo sustituyen a los mismos códigos; el resto se queda). Nada se guarda hasta pulsar Guardar.
- Edge: una línea de CSV que no se entiende (código desconocido, valor no numérico o ≤ 0) no se importa, y se dice cuántas líneas se ignoraron.
- Edge: guardar sin cambios respecto a la última versión no crea versión nueva.
- Error: si no se puede guardar en disco, el error se ve y la tabla anterior sigue intacta.

## Acceptance criteria

- **CA-1** Given datos guardados con algún índice o tipo de cambio editado (un valor guardado distinto del de fábrica) en la versión anterior de Store Desk, When se abre la nueva versión, Then existe una tabla «Personalizada» con esos valores como versión 1, está marcada por defecto y los precios propuestos no cambian.
- **CA-2** Given datos sin ningún valor editado, When se abre la nueva versión, Then solo existe la tabla integrada «Por defecto» y es la de por defecto.
- **CA-3** Given una tabla con una versión, When Manel cambia un índice y guarda, Then la tabla tiene dos versiones, la nueva con fecha de hoy y número 2, y la 1 conserva sus valores.
- **CA-4** Given una tabla, When Manel guarda sin cambiar nada, Then no se crea versión nueva.
- **CA-5** Given la app X sin tabla elegida y la tabla por defecto T, When se calculan precios de X, Then se usan los índices y tipos de cambio de la última versión de T.
- **CA-6** Given la app X con la tabla U elegida, When Manel cambia la tabla por defecto, Then los precios de X siguen usando U.
- **CA-7** Given la app X con la tabla U elegida, When U se borra, Then X usa la tabla por defecto y la confirmación previa nombraba a X.
- **CA-8** Given la tabla integrada «Por defecto», When Manel intenta editarla o borrarla, Then no puede (no hay acción para ello).
- **CA-9** Given el mismo producto y los mismos valores, When se calculan precios con una tabla que contiene esos valores, Then las filas propuestas son idénticas a las que daban los valores de Ajustes antes de este cambio.
- **CA-10** Given Precios abierto para la app X, When Manel elige otra tabla en el selector, Then la columna PPA y los precios propuestos se recalculan, el ajuste queda guardado en X, y no se hace ninguna escritura en las tiendas.
- **CA-11** Given un cambio de precios aplicado con la tabla U en su versión n, When se mira el Historial, Then la entrada muestra el nombre que U tenía al aplicar y la versión n (se guardan como texto en la entrada, así que borrar o renombrar U después no los cambia). Las entradas anteriores a este cambio no muestran tabla.
- **CA-12** Given un CSV con líneas válidas e inválidas, When Manel lo importa en una tabla, Then solo las válidas se mezclan sobre los valores en edición y se informa de cuántas se ignoraron.
- **CA-13** Given la simulación desde CLI o MCP de un producto de la app X con la tabla U, When se calcula, Then usa los valores de U, igual que la ventana.

## Points to clarify

- **suposición tomada** — una app sigue siempre la última versión de su tabla. *Base:* «que se puedan ir actualizando con el tiempo y luego usarlos» apunta a usar lo más reciente; fijar versiones es otra feature. *Riesgo:* si Manel quiere congelar una app en una versión, hay que añadir la elección de versión.
- **suposición tomada** — una tabla guarda solo las diferencias con los valores de fábrica. *Base:* así funcionan hoy los valores de Ajustes, y los países o monedas nuevos en el código reciben valor sin tocar tablas. *Riesgo:* si se cambian los valores de fábrica en el código, todas las tablas cambian en lo que no sobrescriben.
- **suposición tomada** — el CSV usa el formato que ya usan los editores de Ajustes: `CÓDIGO;valor` por línea, un archivo para índices y otro para tipos de cambio. *Base:* es el formato que Manel ya conoce. *Riesgo:* si llegan CSV con comas o cabeceras de otras fuentes, habrá que admitirlos.
- **suposición tomada** — la sección Tablas vive en Ajustes, y General pierde los dos editores de texto. *Base:* el editor pasa a tener versiones y nombre; dejarlo en General duplicaría. *Riesgo:* ninguno funcional; cambia dónde está.
- **suposición tomada** — los valores migrados se llaman «Personalizada», origen «Ajustes anteriores». *Base:* describe de dónde salen. *Riesgo:* solo el nombre; se puede renombrar.
- **decisión diferida** — descarga automática de fuentes públicas.
- **decisión diferida** — elegir tabla por producto y fijar versiones.
- **área no formulable** — la constitución dice «Material 3» en el suelo de UX y la app ya sigue un estilo macOS tras el restyle del 2026-12-02; probablemente pide una enmienda, fuera de este ciclo.

## Revisions

- 2026-12-02 — Revisión en frío (agente nuevo): se aclaran confirmación de guardar/restaurar (principio 17), capas (principio 7), qué cuenta como «editado» en CA-1, el historial antiguo y borrado en CA-11, e importar CSV como mezcla en CA-12.
- 2026-12-02 — Creada en piloto automático tras las respuestas de Manel: índices y tipos de cambio en la misma tabla, elección por app, actualización editando o importando CSV.
