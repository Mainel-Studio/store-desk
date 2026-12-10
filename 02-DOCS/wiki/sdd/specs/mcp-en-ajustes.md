---
type: spec
title: Spec — Servidor MCP que se enciende desde Ajustes
description: QUÉ y POR QUÉ de que la app de escritorio (macOS y Windows) sirva el MCP a los agentes de IA, con un interruptor y las instrucciones de conexión en Ajustes, y su estado en la barra lateral junto a las cuentas.
tags: [sdd, spec, mcp, ajustes, agentes]
timestamp: 2026-12-10T18:00:00Z
topic: sdd
slug: mcp-en-ajustes
branch: feature/mcp-en-ajustes
status: approved-autopilot (Manel eligió «La app sirve el MCP» y «Hasta el final yo solo» el 2026-12-10; aprobada en autopilot, no punto por punto)
---

# Spec — Servidor MCP que se enciende desde Ajustes

> Slug: `mcp-en-ajustes` · Estado: aprobada en autopilot · Creada: 2026-12-10
> Hereda: [constitución](../constitution.md) · Se apoya en
> [simulacion-precios-gui-cli-mcp](simulacion-precios-gui-cli-mcp.md) (el MCP actual) e
> [ingresos-admob](ingresos-admob.md) (la herramienta de anuncios).

## Problem & why

Hoy el MCP de Store Desk es un programa aparte. Cada agente de IA lo lanza por su cuenta, y hay que
compilarlo y escribir a mano su ruta en la configuración del agente. La app no sabe si hay algún agente
conectado, ni deja apagarlo. Además, en el Mac ese programa va fuera del sandbox de la app: para leer los
datos necesita que macOS le dé permiso para «acceder a datos de otras apps» (FTD `admob-historico-cli`).

Manel quiere controlarlo desde la app: encenderlo y apagarlo en Ajustes, ver ahí cómo conectar un agente,
y ver en la barra lateral, con las cuentas, si está encendido (10 dic 2026).

## Cost of not building it

Conectar un agente sigue pidiendo compilar un programa y editar ficheros de configuración a mano. Con el
programa aparte, el agente puede leer un catálogo viejo o quedarse sin acceso por el permiso de macOS, sin
que la app lo muestre. No hay forma visible de cortar el acceso de los agentes.

## The cheapest alternative

Dejar el MCP aparte y poner en Ajustes solo un texto con la configuración para copiar. Es barato, pero no
apaga nada, sigue necesitando compilar el programa y el permiso de macOS, y la barra lateral no tendría un
estado real que enseñar. Manel eligió que la app sirva el MCP (decisión 1).

## Goals

- Con el interruptor encendido, la app de escritorio (macOS y Windows) atiende a los agentes de IA de ese
  mismo ordenador mientras está abierta. Apagado, ninguno conecta.
- Ajustes explica cómo conectar un agente, con lo necesario para copiar y pegar.
- La barra lateral enseña el MCP en el grupo de cuentas cuando está encendido, con el mismo código de
  colores: verde si atiende, rojo si está encendido pero no puede atender.
- Los agentes reciben las mismas herramientas y las mismas respuestas que con el MCP actual, con los datos
  que ve la app.

## Non-goals / out of scope

- Herramientas nuevas, o herramientas que escriban en las tiendas o en AdMob. El MCP sigue siendo de solo
  lectura y simulación.
- Acceso desde otro ordenador o desde Internet. Solo agentes de este mismo Mac.
- Atender con la app cerrada, o arrancar la app al pedirlo un agente.
- iOS: el MCP y la CLI solo existen en escritorio (decisión 3).
- La CLI y el MCP aparte en Windows (siguen siendo solo de macOS; ver *Points to clarify*).
- Quitar el programa MCP aparte o la CLI: siguen funcionando como hoy.
- Un registro de qué agente pidió qué, contadores de peticiones o avisos por cada conexión.
- Varias claves, una por agente, o permisos por herramienta.
- Configurar el agente automáticamente (escribir en sus ficheros).

## Users & context

Manel, en su Mac, con Store Desk abierto y un agente de IA (Claude Code, Claude Desktop, Cursor u otro
cliente MCP) al que quiere preguntar por sus apps, productos, precios, textos o anuncios.

## What the user can do

- En Ajustes (solo en macOS y Windows), encender y apagar el servidor MCP. Por defecto está apagado.
- Ver la dirección del servidor y la clave de acceso, copiarlas, y generar una clave nueva (la anterior deja
  de valer).
- Copiar la configuración para conectar un agente: una orden para Claude Code y un bloque para clientes que
  aceptan una dirección y cabeceras.
- Ver en la barra lateral, dentro del grupo de cuentas, si el MCP está encendido y atendiendo.

## What result they get

Referencia escrita por el agente en autopilot (revisión después, Q1 en la cola de decisiones):

- Ajustes tiene una tarjeta «Servidor MCP» con el mismo aspecto que las tarjetas de cuentas: cabecera con
  nombre y estado, un interruptor, y debajo, si está encendido, la dirección, la clave (oculta, con mostrar y
  copiar), «Nueva clave» y las instrucciones para conectar.
- Encendido y atendiendo: la barra lateral enseña «MCP» en verde en el grupo de cuentas.
- Encendido sin poder atender (por ejemplo, la dirección está ocupada): la tarjeta dice por qué y la barra
  lateral enseña «MCP» en rojo.
- Apagado: no aparece en la barra lateral.
- Un agente conectado con la clave recibe, para `list_apps` y el resto de herramientas, el mismo resultado
  que da hoy el MCP aparte con los mismos datos.

## What it must respect

- Constitución §5.13: la clave de acceso es un secreto. Vive en el llavero, nunca en `store_desk.json`, logs
  ni `print`, y no sale en ningún mensaje de error.
- Decisión 2026-11-30 (simulación GUI/CLI/MCP): el MCP es de solo lectura y simulación. Se mantiene.
- Decisión 2026-12-02 (`textos-de-ficha`): el MCP nunca abre una edición en Google Play.
- Spec `simulacion-precios-gui-cli-mcp`: «MCP no abre un puerto». **Esta spec cambia esa decisión** solo para
  el servidor que se enciende en la app: escucha solo en este Mac y pide clave. El MCP aparte sigue sin puerto.
- El modo demo no toca datos reales (spec `modo-demo`).
- Las tarjetas de Ajustes y el grupo de cuentas de la barra lateral siguen el sistema de diseño (spec
  `store-desk-design-system`, y la regla de AdMob: verde si funciona, rojo solo si está configurado y falla,
  ausente si no).
- Constitución §6.17: se usa con teclado.
- Entitlements: el Mac ya puede escuchar conexiones locales (`network.server`, para el enlace de AdMob). Si
  hiciera falta otro entitlement, se para y se pregunta a Manel.

## How it proves it

- Tests de la app: la tarjeta (encender, apagar, copiar, clave nueva), la regla de la barra lateral, que el
  estado se recuerda al reabrir y que la demo no sirve datos reales.
- Tests del servidor: sin clave o con una clave mala, se rechaza; con la clave, `initialize`, `tools/list` y
  `tools/call` dan el mismo resultado que el MCP aparte con los mismos datos; solo acepta conexiones de este
  Mac.
- Prueba real: la app encendida y Claude Code conectado con la orden copiada de Ajustes, llamando a
  `list_apps`. La salida queda en el fichero de verificación.

## Behaviour

- **Encender**: la app empieza a atender en una dirección local fija y la tarjeta pasa a «Encendido». La
  primera vez se genera una clave.
- **Apagar**: la app deja de atender. Las conexiones abiertas se cierran y la barra lateral deja de enseñarlo.
- **Reabrir la app**: si estaba encendido, vuelve a atender sin tocar nada.
- **Sin clave o clave mala**: el agente recibe un rechazo sin datos.
- **Clave nueva**: la anterior deja de valer al momento; los agentes con la anterior tienen que actualizarla.
- **Dirección ocupada** (otro programa la usa): la tarjeta lo dice, la barra lateral lo enseña en rojo y el
  interruptor sigue encendido. Se reintenta al volver a encender o al reabrir.
- **Modo demo**: el servidor no atiende mientras la demo está activa; la tarjeta lo explica.
- **App cerrada**: el agente no puede conectar. La tarjeta lo dice en sus instrucciones.

## Acceptance criteria

- CA1. Dado macOS y el servidor apagado, cuando Manel abre Ajustes, entonces ve la tarjeta «Servidor MCP»
  con el interruptor apagado, y la barra lateral no enseña «MCP».
- CA2. Dado el servidor apagado, cuando Manel lo enciende, entonces un agente con la clave correcta puede
  iniciar sesión y listar las herramientas, y la barra lateral enseña «MCP» en verde.
- CA3. Dado el servidor encendido, cuando un agente llama sin clave o con una clave mala, entonces recibe un
  rechazo y ningún dato.
- CA4. Dado el servidor encendido, cuando Manel lo apaga, entonces una nueva conexión falla y «MCP»
  desaparece de la barra lateral.
- CA5. Dado el servidor encendido, cuando Manel pulsa «Nueva clave» y confirma, entonces la clave anterior
  es rechazada y la nueva vale.
- CA6. Dado el servidor encendido, cuando se cierra y se vuelve a abrir la app, entonces vuelve a atender sin
  tocar nada.
- CA7. Dado que la dirección está ocupada, cuando Manel enciende el servidor, entonces la tarjeta explica el
  fallo y la barra lateral enseña «MCP» en rojo.
- CA8. Dado el servidor encendido, cuando un agente llama a cada herramienta con los mismos datos, entonces el
  resultado es igual al del MCP aparte.
- CA9. Dado el modo demo activo, cuando un agente conecta, entonces no recibe datos reales.
- CA10. La clave no aparece en `store_desk.json`, en los logs ni en los mensajes de error.
- CA11. En iOS, Ajustes no enseña la tarjeta. En macOS y Windows, sí.
- CA12. Las instrucciones de la tarjeta incluyen, listas para copiar, una orden de Claude Code y un bloque
  para clientes con dirección y cabeceras, ambos con la dirección y la clave actuales.

## Points to clarify

- **suposición tomada** — macOS y Windows, y nunca iOS. *Base:* decisión 3 de Manel (sustituye a «solo
  macOS»). *Riesgo:* Windows solo se prueba con tests; nadie lo ha probado en una máquina Windows.
- **suposición tomada** — Dirección local fija (mismo puerto siempre), para que la configuración del agente
  no cambie. *Base:* las instrucciones se copian una vez. *Riesgo:* si el puerto está ocupado, falla (CA7).
- **suposición tomada** — Una sola clave, guardada en el llavero, que se puede renovar. *Base:* un servidor
  local que cualquier programa del Mac puede alcanzar necesita algo que distinga al agente de Manel.
  *Riesgo:* menor comodidad al conectar.
- **suposición tomada** — En modo demo no se atiende. *Base:* la demo no toca datos reales. *Riesgo:* Manel
  podría preferir que sirva los datos de la demo.
- **suposición tomada** — Las instrucciones cubren Claude Code y clientes con dirección y cabeceras (Cursor,
  etc.). Para Claude Desktop, el texto indica cómo conectarlo a un servidor local. *Base:* son los clientes
  que Manel usa. *Riesgo:* algún cliente pide otro formato.
- **decisión diferida** — La CLI y el MCP aparte (stdio) en Windows: leer los datos y las credenciales
  cifradas de la app de Windows desde fuera de ella.
- **área no formulable** — Avisar cuando un agente conecta por primera vez.

## Decisiones de Manel (2026-12-10)

1. El interruptor enciende un servidor dentro de la app (frente a solo permitir o bloquear el MCP aparte).
2. Cadena en autopilot: spec → plan → código → verificación; la fusión del PR sigue pidiendo su sí.
3. «El MCP y la CLI solo estarán disponibles en las versiones de escritorio (macOS y Windows por ahora)»
   (10 dic 2026, durante la construcción). El servidor de la app usa los datos y las credenciales de la
   propia app, así funciona igual en los dos.

## Revisions

- 2026-12-10 — Creada en autopilot.
- 2026-12-10 — Windows entra en el alcance (decisión 3); CA11 pasa a ser solo iOS.
- 2026-12-10 — Revisión del panel: la clave solo se crea si no existe (un fallo al leer el llavero ya no
  la cambia), y los arranques y paradas van en fila.
