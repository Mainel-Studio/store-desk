---
type: spec
title: Spec — Textos de ficha
description: WHAT y WHY de ver, editar, simular y aplicar los textos de la ficha de cada app (nombre, subtítulo, descripción, keywords, texto promocional, novedades) en App Store y Google Play, por idioma, sin herramientas de terceros.
tags: [sdd, spec]
timestamp: 2026-12-02T12:30:00Z
topic: sdd
slug: textos-de-ficha
branch: main
status: clarified
---

# Spec — Textos de ficha

> Slug: `textos-de-ficha` · Status: clarified · aprobada en autopiloto, no punto por punto · Created: 2026-12-02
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
  Para textos, el equivalente de «producto y países» del principio 14 es: la confirmación nombra la
  app, la tienda, los idiomas y los campos que cambian, y las versiones o idiomas que se crean.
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
  más: aparece en Simular y en la confirmación como alta. En cuanto hay una versión pendiente de
  crear, la descripción, las keywords y las novedades se desbloquean en el borrador, tomando como
  punto de partida los textos de la versión publicada. Al aplicar, primero se crea la versión;
  después Store Desk lee los textos que la tienda le asignó y envía los cambios del borrador en el
  mismo Aplicar. Si un campo de la versión nueva no coincide con el punto de partida del borrador,
  ese cambio se trata como conflicto (ver abajo). Si la creación falla, no se envía ningún texto de
  versión y todo sigue como borrador.
- **Varias plataformas en App Store.** Si la app tiene versiones de más de una plataforma, Manel
  elige de cuál ve y edita los textos de versión.
- **Añadir idioma.** Elige un idioma admitido por la tienda que la ficha no tenga. La fila aparece
  vacía o con los textos copiados del idioma que elija, marcada como alta. No se puede aplicar mientras
  falte un campo que la tienda exige para un idioma nuevo. En App Store un idioma nuevo se añade a
  la vez a la información de la app y a la versión editable, porque la tienda rechaza el envío a
  revisión si no tienen los mismos idiomas; por eso añadir un idioma en App Store requiere una
  versión editable o una pendiente de crear en el mismo Aplicar.
- **Límite superado.** La celda se marca en error y Simular/Aplicar no incluyen ese cambio hasta
  corregirlo; se dice cuál y por qué.
- **Keywords.** Avisos que no bloquean: palabra repetida dentro del campo, palabra que ya está en el
  nombre o el subtítulo del mismo idioma, espacios junto a las comas.
- **Cambio en la consola mientras tanto.** Al simular y otra vez antes de mostrar la confirmación,
  Store Desk vuelve a leer lo que va a cambiar. Si un campo ya no coincide con el valor del que partió
  el borrador, ese cambio sale de la lista y se muestra como conflicto (valor de la tienda, valor del
  borrador) para que Manel decida. Si al enviar se detecta un conflicto nuevo, ese cambio tampoco se
  envía: lo enviado es siempre la lista confirmada o una parte de ella, nunca algo de fuera.
- **Aplicación parcial (App Store).** Si unos cambios entran y otros fallan, los aplicados dejan de ser borrador,
  los fallidos siguen como borrador con el mensaje de la tienda, y el historial registra ambos.
- **Google Play.** Todos los cambios de Google de un mismo Aplicar entran juntos o no entra ninguno;
  si la tienda rechaza el conjunto, se muestra su mensaje y todo sigue como borrador.
- **Google Play con cambios en revisión.** Aplicar textos nunca cancela lo que ya está en revisión
  en Google Play. Si hay algo en revisión, la tienda rechaza el envío, se muestra el motivo y todo
  sigue como borrador.
- **Nombre y subtítulo en App Store.** Siguen la misma regla que los campos de versión: si la app no
  tiene información editable, se ven en solo lectura con el motivo, y se desbloquean al preparar
  una versión nueva.
- **Tienda no conectada o app solo en una tienda.** Solo se muestra la tabla de la tienda que aplica;
  la otra se indica como no conectada o no vinculada.
- **Fallo al leer.** Se muestra el mensaje de la tienda en la tabla de esa tienda; la otra tienda
  sigue funcionando.
- **Sin cambios.** Simular y Aplicar quedan desactivados y lo dicen.
- **CLI y MCP.** Listan los textos de una app por tienda e idioma y simulan el borrador local como
  lista de cambios. No escriben en las tiendas. App Store se lee en directo. Google Play se lee de la
  última lectura que hizo la app de escritorio, y la respuesta dice de cuándo es; si la app nunca
  la leyó, lo dice y no consulta a Google. Así un agente nunca abre una edición en Google.

## Acceptance criteria

- **CA-1.** Given una app vinculada a App Store y Google Play con ambas cuentas conectadas, When Manel
  abre «Textos», Then elige la tienda en un menú lateral y ve un panel por idioma de la ficha con el
  idioma y el nombre de la app; al abrir el panel ve los textos que devuelve la tienda. *(Antes: «una
  tabla por tienda con una fila por idioma»; cambiado a petición de Manel el 2026-12-03, ver
  [FTD](../../ftd/textos-menu-y-acordeones.md).)*
- **CA-2.** Given un campo editado y no aplicado, When Manel cierra y vuelve a abrir Store Desk, Then
  el campo muestra el valor del borrador marcado como borrador.
- **CA-3.** Given un texto que supera el límite de su campo, When Manel simula, Then ese cambio no
  aparece en la lista y la celda indica el límite superado.
- **CA-4.** Given unas keywords con una palabra repetida, una palabra del nombre del mismo idioma o un
  espacio junto a una coma, When Manel las escribe, Then la celda muestra el aviso correspondiente y
  el cambio se puede simular igualmente.
- **CA-5.** Given un borrador con cambios y sin cambios en la tienda entre medias, When Manel simula
  y luego aplica, Then la lista confirmada es idéntica a la simulada y lo enviado es exactamente esa
  lista; en cualquier caso, nunca se envía nada que no esté en la lista confirmada.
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
- **CA-10.** Given un Aplicar donde App Store rechaza un cambio y acepta otros, When termina, Then el resultado
  muestra el mensaje de la tienda para ese cambio, ese campo sigue como borrador y el historial
  registra aplicados y fallidos.
- **CA-11.** Given cambios en Google Play y la tienda rechaza el conjunto, When termina Aplicar, Then
  ningún texto de Google ha cambiado en la tienda y todos siguen como borrador.
- **CA-12.** Given un borrador local, When se ejecuta la simulación de textos desde la CLI o el MCP,
  Then devuelve la misma lista de cambios que la GUI y no envía nada.
- **CA-13.** Given los datos locales guardados antes de este cambio, When Store Desk arranca, Then
  carga sin errores y «Precios» se comporta como antes.
- **CA-14.** Given el código de la feature, When se revisan sus peticiones, Then solo van a
  `api.appstoreconnect.apple.com`, `androidpublisher.googleapis.com` y `oauth2.googleapis.com`
  (autenticación de Google), y la feature no añade ninguna dependencia nueva que contacte con otro
  servicio; toda dependencia nueva queda registrada en `decisions.md` (principio 2).
- **CA-15.** Given una app de App Store sin versión editable, «Preparar versión» pendiente y cambios
  en la descripción, When Manel aplica, Then la confirmación muestra primero el alta de la versión y
  después el cambio de descripción, y si la tienda acepta ambos, la versión nueva tiene la
  descripción del borrador.
- **CA-17.** Given cambios en Google Play y un envío de la app en revisión en Google Play, When Manel
  aplica, Then el envío en revisión no se cancela, no cambia ningún texto de Google y se muestra el
  mensaje de la tienda.
- **CA-18.** Given una app de App Store sin información de app editable, When Manel abre «Textos»,
  Then nombre y subtítulo aparecen en solo lectura con el motivo, y al preparar una versión pasan a
  editables en el borrador.
- **CA-19.** Given una app con Google Play, When se listan o simulan sus textos desde la CLI o el
  MCP, Then no se hace ninguna petición a Google Play, los textos de Google son los de la última
  lectura de la app de escritorio y la respuesta incluye su fecha (o dice que no hay lectura).
- **CA-16.** Given un idioma nuevo añadido en App Store, When se aplica con éxito, Then ese idioma
  existe tanto en la información de la app como en la versión editable.

## Points to clarify

- **suposición tomada** — límites por campo en App Store: nombre 30, subtítulo 30, descripción
  4000, keywords 100, texto promocional 170, novedades 4000. *Base:* ayuda de App Store Connect
  conocida a 2026; la referencia de la API no publica límites (comprobado 2026-12-02). *Riesgo:* si
  cambian, cambian CA-3 y los contadores; un exceso no detectado lo rechaza la tienda con su mensaje
  (principio 9), así que el daño es solo un aviso tardío.
- **suposición tomada** — límites en Google Play: título 30, descripción corta 80, descripción
  completa 4000. *Base:* verificado el 2026-12-02 en
  https://support.google.com/googleplay/android-developer/answer/9859152. *Riesgo:* bajo.
- **suposición tomada** — campos obligatorios de un idioma nuevo: App Store, nombre (información de
  la app) y descripción (versión); Google Play, título, descripción corta y descripción completa.
  *Base:* los ejemplos de alta de la documentación de cada tienda. *Riesgo:* si la tienda exige
  otros, CA-8 se amplía; se confirma en el plan.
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
- **suposición tomada** — si la app tiene a la vez información publicada y editable en App Store,
  «Textos» muestra y edita la editable; la publicada solo se usa como punto de partida. *Base:* la
  documentación dice que una app puede tener dos y se distinguen por su estado. *Riesgo:* bajo.
- **suposición tomada** — los borradores pertenecen a la app de Store Desk: si se quita la app, se
  borran con ella; si se separa, cada parte se queda con los de su tienda. *Base:* coherente con
  `apps-como-centro`. *Riesgo:* bajo.
- **suposición tomada** — la entrada de historial de «textos» guarda, por cambio, tienda, idioma,
  campo, valor anterior, valor nuevo y resultado. *Base:* sin el antes y el después el historial no
  sirve para deshacer a mano. *Riesgo:* el archivo local crece con descripciones largas; aceptable
  para un solo usuario.
- **suposición tomada** — en Google Play, aplicar abre una edición propia; si la misma cuenta de
  servicio tenía otra edición abierta (otra herramienta), esa queda invalidada, como documenta Google.
  *Base:* https://developers.google.com/android-publisher/edits. *Riesgo:* si Manel usa la misma
  cuenta en CI, un Aplicar puede romper una subida en curso; se avisa en la confirmación.
- **decisión diferida** — URLs de la ficha, nombres localizados de compras integradas y suscripciones,
  y notas de la versión de Google Play: misma maquinaria, otro ciclo.
- **decisión diferida** — un módulo de versiones completo (build, envío a revisión, publicación).
  Este ciclo solo crea la versión para poder editar textos.
- **área no formulable** — cómo convivirá «Preparar versión» con el futuro módulo de versiones; habrá
  una pregunta cuando ese módulo tenga spec.

## Clarifications

Clarify en autopiloto (2026-12-02). Sin nadie a quien preguntar: cada pregunta queda como
suposición tomada y como `review-after` en la cola de decisiones de
`02-DOCS/wiki/sdd/progress/textos-de-ficha.md`.

- ¿Aplicar en Google puede cancelar un envío en revisión? → No: se rechaza y se avisa (CA-17) →
  el comportamiento por defecto de Google cancela lo que esté en revisión, y eso es una escritura que
  Manel no ha pedido (principio 14).
- ¿Nombre y subtítulo de App Store se bloquean como los de versión? → Sí, con la misma regla y el
  mismo desbloqueo al preparar versión (CA-18) → la documentación separa la información de la app
  por estado, igual que las versiones.
- ¿Qué información de la app se muestra si hay dos? → la editable → documentación de App Store.
- ¿Qué pasa con los borradores al quitar o separar una app? → siguen a su app y su tienda.
- ¿Qué guarda el historial? → antes, después y resultado por cambio.
- ¿Otra edición abierta en Google con la misma cuenta? → se invalida; aviso en la confirmación.
- (analyze, hallazgo 1, 2026-12-02) ¿Cómo leen Google la CLI y el MCP, si leer abre una edición? →
  de la última lectura de la app de escritorio, con su fecha (CA-19) → decisión de Manel; mantiene
  el MCP de solo lectura también en el efecto (decisions.md 2026-11-30).

Resultado de cada punto del traspaso: límites de App Store → validado (se mantiene; la API no
publica límites). Límites de Google → validado con la documentación. Estado editable de App Store →
validado y ampliado a nombre y subtítulo. Número de versión → validado. Textos de la versión nueva →
validado; CA-15 cubre el caso. Novedades → validado. Avisos de keywords → validado. Campos
obligatorios → validado, pendiente de confirmar en el plan. Diferidas → se dejan. Área no
formulable (módulo de versiones) → sigue sin formular.

## Revisions

- 2026-12-02 — borrador inicial en autopiloto con las respuestas de Manel.
- 2026-12-02 — revisión con ojos frescos: se arreglan CA-5 frente a CA-9 (relectura antes de
  confirmar; lo enviado nunca sale de la lista confirmada), CA-10 limitado a App Store, versión
  pendiente con textos en el mismo Aplicar (CA-15), campos obligatorios de un idioma nuevo, CA-14
  con hosts concretos, y confirmación que nombra app, tienda, idiomas y campos. De la documentación
  de Apple: un idioma nuevo va a la información de la app y a la versión a la vez (CA-16).
