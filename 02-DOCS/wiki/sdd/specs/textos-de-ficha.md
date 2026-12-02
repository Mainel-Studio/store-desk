---
type: spec
title: Spec — Textos de ficha
description: WHAT y WHY de ver, editar, simular y aplicar los textos de la ficha de cada app (nombre, subtítulo, descripción, keywords, texto promocional, novedades) en App Store y Google Play, por idioma, sin herramientas de terceros.
tags: [sdd, spec]
timestamp: 2026-12-02T12:30:00Z
topic: sdd
slug: textos-de-ficha
branch: main
status: draft
---

# Spec — Textos de ficha

> Slug: `textos-de-ficha` · Status: draft · aprobada en autopiloto, no punto por punto · Created: 2026-12-02
> Inherits: [constitution](../constitution.md)
> Decisiones de Manel (2026-12-02): alcance completo (ver, editar, simular, aplicar, CLI/MCP de
> lectura) · si Apple no tiene versión editable, Store Desk la crea · editar y añadir idiomas, no
> quitar · sin recursos externos ni herramientas de terceros · cadena en autopiloto.

## Problem & why

Los textos con los que una app se presenta en la tienda (nombre, subtítulo, descripción, keywords,
texto promocional y novedades) se cambian hoy en dos consolas distintas, idioma a idioma. No hay una
vista de todos los idiomas a la vez, ni nada que avise de que unas keywords repiten palabras del
nombre o se pasan del límite, ni un registro de qué se cambió y cuándo. Store Desk ya está organizado
por apps y ya tiene la mecánica de Simular, Aplicar e Historial para precios; la spec
`apps-como-centro` dejó preparado el sitio para opciones nuevas por app. «Textos» es la segunda.

## Cost of not building it

Bajo y honesto: Manel tiene pocas apps y las consolas funcionan. El coste es tiempo y errores
pequeños: recorrer cada idioma en cada consola, contar caracteres a ojo, keywords desaprovechadas
(palabras repetidas del nombre, espacios que gastan caracteres) y ningún historial de cambios de
textos. Crece con cada idioma y cada app que se añada.

## The cheapest alternative

Seguir con App Store Connect y Play Console, con una hoja de cálculo local para preparar los textos
y contar caracteres. Resuelve la edición, pero no la vista conjunta de las dos tiendas, ni la
validación contra lo que ya hay en la tienda, ni Simular antes de enviar, ni el historial. Tampoco
resuelve tener que copiar a mano cada campo de cada idioma.

**Objeción registrada (2026-12-02).** En App Store la descripción, las keywords y las novedades solo
se editan mientras hay una versión preparada; con pocas apps el ahorro frente a las consolas es
pequeño. Manel decide seguir y que Store Desk pueda crear esa versión. Motivo: tener textos de las
dos tiendas en un solo sitio, con validación e historial.

## Goals

- Manel ve en una sola pantalla todos los textos de ficha de una app, por tienda e idioma, tal como
  están en la tienda.
- Manel prepara cambios en esos textos sin que salgan de su Mac hasta que él lo decide, y los
  conserva entre aperturas de Store Desk.
- Store Desk le avisa antes de enviar de todo lo que la tienda rechazaría o que desaprovecha espacio.
- Manel simula y aplica los cambios con el mismo flujo que los precios: lista de cambios,
  confirmación, resultado por cambio e historial.
- Manel puede añadir un idioma nuevo a la ficha y, en App Store, preparar una versión nueva cuando no
  hay ninguna editable.
- Los textos se pueden consultar y simular también desde la línea de comandos y el servidor MCP, sin
  escribir en las tiendas.

## Non-goals / out of scope

- **Cualquier herramienta o recurso de terceros**: investigación de keywords, puntuaciones ASO,
  traducción automática, sugerencias generadas por servicios externos. Solo las APIs oficiales de las
  tiendas (decisions.md, 2026-12-02).
- Capturas, vídeos de vista previa e iconos de la ficha.
- URLs de la ficha (soporte, marketing, política de privacidad), datos de contacto, categoría y
  clasificación por edades.
- Notas de la versión de Google Play (pertenecen a los lanzamientos, no a la ficha).
- Quitar idiomas de una ficha.
- En App Store: elegir build, enviar a revisión, publicar, retirar o borrar una versión. Store Desk
  solo crea la versión y edita sus textos; lo demás sigue en la consola.
- Nombres y descripciones localizados de compras integradas y suscripciones.
- Escribir en las tiendas desde la línea de comandos o desde MCP.
- Sincronización automática o en segundo plano: los textos se leen cuando Manel abre o recarga.
- Copiar textos de una app a otra, plantillas de textos o variables.
- Experimentos de ficha (pruebas A/B de Google, páginas de producto personalizadas de Apple).

## Users & context

Manel, único usuario (uso interno de Mainel Studio), en su Mac, con las cuentas de las tiendas ya
configuradas en «Cuentas» y sus apps en la lista de Store Desk. Prepara textos antes de una versión,
ajusta keywords o cambia el texto promocional en cualquier momento.

## What the user can do

- **Abrir «Textos»** desde la ficha de una app de Store Desk que esté al menos en una tienda
  conectada.
- **Ver** los textos actuales de cada tienda y cada idioma de la ficha, y recargarlos.
- **Editar** cualquier campo editable de cualquier idioma. Los cambios quedan como borrador local.
- **Descartar** el borrador de un campo, de un idioma o de toda la app.
- **Añadir un idioma** que la tienda admite y la ficha aún no tiene, vacío o copiando los textos de
  otro idioma de la misma tienda.
- **Preparar una versión nueva en App Store** cuando la app no tiene ninguna editable, indicando su
  número de versión.
- **Simular** los cambios del borrador: ver la lista exacta de cambios sin enviar nada.
- **Aplicar** los cambios tras confirmar la lista.
- **Consultar y simular desde la CLI y MCP** los textos de una app y su borrador, sin enviar nada.

Nadie más usa Store Desk. Ninguna escritura llega a una tienda sin el OK explícito de Manel en la
confirmación (constitución, principio 14).

## What result they get

- Una tabla por tienda con una fila por idioma y una columna por campo de esa tienda. Cada celda
  muestra el texto, un contador «usados / límite» y si difiere de la tienda (borrador).
- En App Store, encima de la tabla, la versión cuyos textos se muestran, su número y su estado, y si
  es editable. Sin versión editable, los campos que dependen de ella se ven en solo lectura con el
  motivo y la acción «Preparar versión».
- Avisos por celda: límite superado (bloquea), keywords repetidas, keywords que ya están en el nombre
  o el subtítulo, espacios que gastan caracteres en las keywords (no bloquean).
- Simular y Aplicar muestran una lista: tienda · idioma · campo · antes → después; las versiones y los
  idiomas nuevos aparecen como altas.
- El resultado de Aplicar dice, por cambio, si se aplicó o el mensaje de la tienda; el historial
  global gana una entrada de tipo «textos».
- Referencia aprobada: ninguna visual todavía. Se acepta contra los criterios de abajo; la primera
  captura de la pantalla «Textos» queda como `review-after` en la cola de decisiones de
  `02-DOCS/wiki/sdd/progress/textos-de-ficha.md` para que Manel la confirme.

## What it must respect

- **Sin terceros** (decisions.md, 2026-12-02): ninguna dependencia ni petición a servicios que no
  sean las APIs oficiales de App Store Connect y Google Play.
- **Simular = Aplicar** (principio 14 y decisiones de Fase 3): la lista simulada es exactamente lo que
  se envía; un envío solo va a URLs de la propia tienda.
- **Tier 2** (principio 15): las rutas que escriben textos o crean versiones son always-human y se
  añaden a `REVIEW.md`.
- **Errores visibles** (principio 9 y 17): todo fallo de la tienda se ve con su mensaje; nunca se
  traga ni se sustituye por un valor por defecto.
- **Confirmación previa** con la lista de cambios para toda escritura (principio 17); uso con teclado.
- **Documentación oficial** (principio 16): campos, límites, estados editables y forma de las
  peticiones se contrastan con la documentación vigente de cada tienda y el enlace queda registrado.
- **Datos locales**: los borradores viven en el archivo local de Store Desk, nunca en el llavero ni
  en logs; los datos guardados antes de este cambio siguen cargando igual.
- **Precios intactos**: «Precios», descuentos, simulación de precios, historial existente, CLI y MCP
  actuales se comportan igual que antes.
- **El historial no oculta el resultado de una tienda** (decisions.md, T012 r1): si no se puede
  guardar la entrada, se avisa y se muestra igualmente el resultado.

## How it proves it

- Tests sin red, con respuestas de ejemplo de cada tienda, de: leer los textos (con y sin versión
  editable, idioma vacío, sin permiso), validar cada campo y cada aviso de keywords, construir la
  lista de cambios a partir de un borrador, crear una versión, añadir un idioma, aplicar con éxito
  total, parcial y con fallo, y detectar un cambio hecho en la consola entre la lectura y el envío.
- Un test comprueba que Simular y Aplicar producen la misma lista de peticiones.
- Un test de widget recorre: app → «Textos» → editar un campo → Simular → ver el cambio en la lista.
- Tests de la CLI y del MCP para listar textos y simular un borrador.
- `dart format`, `flutter analyze` y `flutter test` en verde; la salida queda en
  `02-DOCS/wiki/sdd/verifications/textos-de-ficha-<fecha>.md`.
- Una captura de «Textos» como `review-after` para Manel.

## Behaviour

- **Main path.** Manel entra en una app y abre «Textos». Store Desk lee los textos de cada tienda
  conectada en la que está la app y muestra sus tablas. Manel cambia las keywords de dos idiomas y el
  texto promocional de otro. Las celdas cambiadas se marcan como borrador y se validan al escribir.
  Pulsa Simular y ve tres cambios con su antes y después. Pulsa Aplicar, confirma la lista, y ve el
  resultado de cada cambio. Los aplicados dejan de ser borrador; el historial gana una entrada.
- **Borrador persistente.** Si cierra Store Desk con cambios sin aplicar, al volver a abrir «Textos»
  de esa app los encuentra igual, marcados como borrador.
- **Sin versión editable en App Store.** Los campos que dependen de la versión se muestran de la
  versión publicada, en solo lectura, con el motivo. El texto promocional sigue editable. «Preparar
  versión» pide un número de versión (propone el siguiente al publicado) y lo trata como un cambio
  más: aparece en Simular y en la confirmación como alta, y al aplicarse la versión nueva queda
  editable con los textos que la tienda le asigne al crearla.
- **Varias plataformas en App Store.** Si la app tiene versiones de más de una plataforma, Manel
  elige de cuál ve y edita los textos de versión.
- **Añadir idioma.** Elige un idioma admitido por la tienda que la ficha no tenga. La fila aparece
  vacía o con los textos copiados del idioma que elija, marcada como alta. No se puede aplicar mientras
  falte un campo que la tienda exige para un idioma nuevo.
- **Límite superado.** La celda se marca en error y Simular/Aplicar no incluyen ese cambio hasta
  corregirlo; se dice cuál y por qué.
- **Keywords.** Avisos que no bloquean: palabra repetida dentro del campo, palabra que ya está en el
  nombre o el subtítulo del mismo idioma, espacios junto a las comas.
- **Cambio en la consola mientras tanto.** Antes de enviar, Store Desk vuelve a leer lo que va a
  cambiar. Si un campo ya no coincide con el valor del que partió el borrador, ese cambio no se envía
  y se muestra como conflicto (valor de la tienda, valor del borrador) para que Manel decida.
- **Aplicación parcial.** Si unos cambios entran y otros fallan, los aplicados dejan de ser borrador,
  los fallidos siguen como borrador con el mensaje de la tienda, y el historial registra ambos.
- **Google Play.** Todos los cambios de Google de un mismo Aplicar entran juntos o no entra ninguno;
  si la tienda rechaza el conjunto, se muestra su mensaje y todo sigue como borrador.
- **Tienda no conectada o app solo en una tienda.** Solo se muestra la tabla de la tienda que aplica;
  la otra se indica como no conectada o no vinculada.
- **Fallo al leer.** Se muestra el mensaje de la tienda en la tabla de esa tienda; la otra tienda
  sigue funcionando.
- **Sin cambios.** Simular y Aplicar quedan desactivados y lo dicen.
- **CLI y MCP.** Listan los textos de una app por tienda e idioma y simulan el borrador local como
  lista de cambios. No escriben en las tiendas.

## Acceptance criteria

- **CA-1.** Given una app vinculada a App Store y Google Play con ambas cuentas conectadas, When Manel
  abre «Textos», Then ve una tabla por tienda con una fila por idioma de la ficha y los textos que
  devuelve cada tienda.
- **CA-2.** Given un campo editado y no aplicado, When Manel cierra y vuelve a abrir Store Desk, Then
  el campo muestra el valor del borrador marcado como borrador.
- **CA-3.** Given un texto que supera el límite de su campo, When Manel simula, Then ese cambio no
  aparece en la lista y la celda indica el límite superado.
- **CA-4.** Given unas keywords con una palabra repetida, una palabra del nombre del mismo idioma o un
  espacio junto a una coma, When Manel las escribe, Then la celda muestra el aviso correspondiente y
  el cambio se puede simular igualmente.
- **CA-5.** Given un borrador con cambios, When Manel simula y luego aplica, Then la lista de cambios
  confirmada es idéntica a la simulada y es lo único que se envía.
- **CA-6.** Given una app de App Store sin versión editable, When Manel abre «Textos», Then la
  descripción, las keywords y las novedades aparecen en solo lectura con el motivo, el texto
  promocional es editable y se ofrece «Preparar versión».
- **CA-7.** Given «Preparar versión» con un número de versión, When Manel aplica, Then la confirmación
  incluye la creación de la versión y, si la tienda la acepta, sus campos de versión pasan a ser
  editables.
- **CA-8.** Given un idioma nuevo al que le falta un campo obligatorio para la tienda, When Manel
  simula, Then el alta de ese idioma no se incluye y se indica qué falta.
- **CA-9.** Given un campo cambiado en la consola después de leerlo, When Manel aplica, Then ese
  cambio no se envía y se muestra como conflicto con ambos valores.
- **CA-10.** Given un Aplicar donde la tienda rechaza un cambio, When termina, Then el resultado
  muestra el mensaje de la tienda para ese cambio, ese campo sigue como borrador y el historial
  registra aplicados y fallidos.
- **CA-11.** Given cambios en Google Play y la tienda rechaza el conjunto, When termina Aplicar, Then
  ningún texto de Google ha cambiado en la tienda y todos siguen como borrador.
- **CA-12.** Given un borrador local, When se ejecuta la simulación de textos desde la CLI o el MCP,
  Then devuelve la misma lista de cambios que la GUI y no envía nada.
- **CA-13.** Given los datos locales guardados antes de este cambio, When Store Desk arranca, Then
  carga sin errores y «Precios» se comporta como antes.
- **CA-14.** Given el código de la feature, When se revisan sus dependencias y peticiones, Then solo
  se dirigen a los dominios de App Store Connect y Google Play.

## Points to clarify

- **suposición tomada** — límites por campo: App Store nombre 30, subtítulo 30, descripción 4000,
  keywords 100, texto promocional 170, novedades 4000; Google Play título 30, descripción corta 80,
  descripción completa 4000. *Base:* documentación de las tiendas conocida a 2026. *Riesgo:* si
  cambian, cambian CA-3 y los contadores; se verifican en la fase de plan (principio 16).
- **suposición tomada** — en App Store, nombre y subtítulo dependen de la información de la app en
  estado editable, y descripción, keywords y novedades de la versión editable; el texto promocional
  se edita siempre. *Base:* comportamiento conocido de App Store Connect. *Riesgo:* si el nombre y el
  subtítulo no se pueden editar sin versión nueva, CA-6 se amplía a ellos.
- **suposición tomada** — número de versión: Store Desk propone el siguiente al publicado
  (incrementando el último componente) y Manel lo puede cambiar antes de confirmar. *Base:* Manel
  eligió que Store Desk cree la versión; la tienda exige un número. *Riesgo:* bajo; si prefiere
  escribirlo siempre a mano, solo cambia la propuesta.
- **suposición tomada** — los textos de una versión recién creada son los que la tienda le asigne al
  crearla; Store Desk no los copia por su cuenta. *Base:* App Store copia los metadatos de la versión
  anterior al crear una. *Riesgo:* si llega vacía, el borrador del usuario debe poder aplicarse
  encima en el mismo flujo; se verifica en el plan.
- **suposición tomada** — novedades: solo las de App Store; las de Google Play quedan fuera.
  *Base:* recomendación aceptada (son parte de los lanzamientos). *Riesgo:* bajo.
- **suposición tomada** — los avisos de keywords no bloquean; solo bloquea superar el límite o faltar
  un campo obligatorio. *Base:* el usuario puede repetir palabras a propósito. *Riesgo:* bajo.
- **decisión diferida** — URLs de la ficha, nombres localizados de compras integradas y suscripciones,
  y notas de la versión de Google Play: misma maquinaria, otro ciclo.
- **decisión diferida** — un módulo de versiones completo (build, envío a revisión, publicación).
  Este ciclo solo crea la versión para poder editar textos.
- **área no formulable** — cómo convivirá «Preparar versión» con el futuro módulo de versiones; habrá
  una pregunta cuando ese módulo tenga spec.

## Revisions

- 2026-12-02 — borrador inicial en autopiloto con las respuestas de Manel.
