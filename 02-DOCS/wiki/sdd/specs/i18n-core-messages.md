---
type: spec
title: Spec — Mensajes del núcleo en el idioma de la app
description: WHAT y WHY de que los mensajes que genera store_desk_core sigan el idioma de la app (español/inglés) sin cambiar la salida de la CLI ni del MCP.
tags: [sdd, spec, i18n, core]
timestamp: 2026-12-01T18:00:00Z
topic: sdd
slug: i18n-core-messages
branch: claude/eager-kepler-f75ee9
status: approved
---

# Spec — Mensajes del núcleo en el idioma de la app

> Slug: `i18n-core-messages` · Status: aprobada para integrar (Manel, 2026-12-01: «Yes, merge it»). Promovida desde la FTD
> [i18n-core-messages](../../ftd/i18n-core-messages.md) para la revisión tier 2. El alcance sale del
> encargo de la sesión «Internacionalización inglés y español»; la aprobación humana sigue pendiente.
> Created: 2026-12-01 · Inherits: [constitution](../constitution.md)

## Problem & why

La interfaz de la app ya está en español y en inglés ([i18n-es-en](../../ftd/i18n-es-en.md)). Pero
los textos que escribe `packages/store_desk_core` siguen en español aunque la app esté en inglés:
motivos de los descuentos, avisos de la lista de productos, errores de API y el registro de Aplicar.
Una persona que use la app en inglés ve frases en español justo donde algo falla.

## Cost of not building it

Medio. Los mensajes afectados son los de error y bloqueo: los que la persona necesita entender para
decidir qué hacer. Con la app en inglés, esos mensajes no se entienden si no se lee español.

## The cheapest alternative

Traducir solo en la app con un diccionario de frases españolas → inglesas. Se descarta: los mensajes
llevan argumentos (territorios, tiendas, errores anidados) y cualquier cambio de redacción en el
núcleo rompería la traducción sin avisar. Un código por mensaje lo convierte en error de compilación.

## Goals

- Los mensajes del núcleo que muestran las pantallas de precios, descuentos y cuentas siguen el idioma
  de la app.
- La CLI y el MCP imprimen exactamente lo mismo que antes.

## Non-goals / out of scope

- Guardas de validación que solo saltan por un fallo de Store Desk (`ArgumentError.value` de
  `play_client`, guardas de URL, unir/separar apps en `app_catalog`).
- Mensajes que solo ven la CLI y el MCP (`desk_queries` `invalid_input`, `catalog_unreadable`, …;
  `catalog_reader`).
- Entradas del historial: el texto guardado queda en el idioma en que se escribió.
- Cuerpos de error de las tiendas: se muestran tal como llegan.

## Users & context

Manel y quien use Store Desk con la app en inglés. La CLI y el MCP los usan agentes y scripts que
leen la salida en español.

## What the user can do

Usar las pantallas de precios, descuentos y cuentas en inglés y entender cada aviso y error.

## What result they get

Cada mensaje del núcleo aparece en el idioma elegido, con sus datos (tienda, territorios, país,
error de la tienda) dentro.

## What it must respect

- Salida de la CLI y del MCP sin cambios.
- Las peticiones que se envían a las tiendas no cambian (Simular = Aplicar).
- Los errores de la tienda no se traducen ni se tragan.
- Constitución: `data/` no importa `features/` ni `domain/`.

## How it proves it

Tests: cada código del núcleo se compara en español con el texto de la CLI y en inglés se comprueba
que no queda español; un test de pantalla en inglés; los tests de CLI/MCP de `store_desk_tools`.

## Behaviour

- El núcleo describe cada mensaje con un código y sus argumentos; su texto en español es el de siempre.
- La app traduce el código con sus propios textos (ARB), en el momento de pintarlo, así que un cambio
  de idioma también cambia los mensajes ya en pantalla.
- Un error que trae un mensaje de la tienda conserva ese mensaje; solo se traduce lo que escribe Store
  Desk alrededor (prefijos, avisos).

## Acceptance criteria

- **CA-1** Given la app en español, When se muestra cualquier mensaje del núcleo, Then su texto es
  idéntico al que imprime la CLI (`CoreText.es`).
- **CA-2** Given la app en inglés, When se muestra cualquier mensaje del núcleo, Then no contiene
  español.
- **CA-3** Given la app en inglés y una tienda que no responde o sin credenciales, When se abre
  Precios, Then los avisos de la lista y el error de carga están en inglés.
- **CA-4** Given un error que devuelve la tienda, When se muestra, Then su texto aparece tal cual en
  los dos idiomas.
- **CA-5** Given la CLI o el MCP, When se ejecutan, Then su salida es la de antes (`dart test` en
  `store_desk_tools` en verde).
- **CA-6** Given un código nuevo en el núcleo, When se compila la app sin su traducción, Then falla.

## Points to clarify

Ninguno abierto. Decisión tomada en la FTD: las entradas del historial no se traducen (datos).

## Revisions

- 2026-12-01: promovida desde la FTD para la puerta tier 2.
- 2026-12-01: revisión tier 2 hecha ([review](../reviews/i18n-core-messages.md)); el estado sigue en borrador hasta la aprobación humana.
- 2026-12-01: aprobación humana para integrar en main (Manel: «Yes, merge it»).
