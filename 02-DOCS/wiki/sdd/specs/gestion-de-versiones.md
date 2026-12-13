---
type: spec
title: Spec — Gestión de versiones
description: WHAT y WHY de preparar, enviar a revisión y publicar versiones nuevas de una app en App Store y Google Play desde Store Desk, con un modelo común que respeta lo que en cada tienda es de la versión y lo que es de la app.
tags: [sdd, spec]
timestamp: 2026-12-10T10:30:00Z
topic: sdd
slug: gestion-de-versiones
branch: claude/project-thread-32wwgh
status: approved
---

# Spec — Gestión de versiones

> Slug: `gestion-de-versiones` · Status: approved (Manel, 2026-12-10: «Aprobar, orden propuesto») · Created: 2026-12-10
> Inherits: [constitution](../constitution.md) · Relacionada: [textos-de-ficha](textos-de-ficha.md)
> (deja como «decisión diferida» el módulo de versiones y como «área no formulable» cómo convive con
> «Preparar versión»; esta spec responde a las dos).
> Petición de Manel (2026-12-10): «Ahora que quiero sacar alguna versión nueva de una app me surge la
> necesidad de gestionarlo desde Store Desk. Cambia mucho entre Google y Apple. Hay mucha información
> que en Apple depende de la versión y otra que no, por ejemplo las capturas de pantalla.»

## Problem & why

Sacar una versión nueva obliga hoy a recorrer dos consolas que piensan distinto. En App Store la
unidad es la **versión** (`2.3.0`): lleva su build, sus textos por idioma, sus capturas, sus datos
para revisión y su forma de publicarse. En Google Play la unidad es el **lanzamiento en una pista**
(producción, pruebas…): lleva uno o varios `versionCode` y sus notas por idioma; la ficha y las
capturas no son de ninguna versión, son de la app y cambian en cuanto se publican. Store Desk ya
lee y edita los textos de ficha (spec `textos-de-ficha`) y sabe crear una versión de App Store solo
para poder editarlos, pero no elige build, no envía a revisión, no publica y no sabe nada de los
lanzamientos de Google. Manel quiere preparar y seguir una versión nueva en un solo sitio, sin
perder de vista qué cambia solo en la versión y qué cambia para toda la app.

## Cost of not building it

Medio. Cada versión son dos recorridos de consola con pasos que se olvidan fácilmente (elegir build,
novedades en todos los idiomas, cumplimiento de cifrado, % de despliegue, pausar un despliegue
malo). El riesgo más caro es el de las capturas y la ficha de Google: se cambian «para la versión
nueva» y en realidad salen en cuanto se aprueba el envío, antes o después de que la versión llegue
a los usuarios. Crece con cada app y cada versión.

## The cheapest alternative

Seguir con las consolas y usar Store Desk solo para los textos (ya funciona). Resuelve los textos
de App Store, pero no las notas de Google, ni la build, ni el envío, ni el seguimiento del
despliegue, ni el aviso de qué es global y qué es de la versión. Objeción registrada: con pocas apps
y pocas versiones al año el ahorro de tiempo es moderado; el valor real está en no equivocarse
(capturas globales de Google, despliegue sin pausar) y en tener el historial de cada versión.

## Lo que es de la versión y lo que es de la app (verificado 2026-12-10)

Esta tabla es la base del diseño. «Versión» quiere decir que el dato viaja con una versión concreta
y entra en vigor cuando esa versión se publica. «App» quiere decir que es único para la app y cambia
para todos en cuanto la tienda lo acepta.

| Dato | App Store | Google Play |
|------|-----------|-------------|
| Binario | **Versión**: una build (`builds`) enlazada a la versión. Se sube con Xcode/Xcode Cloud/Transporter (o la API `buildUploads`). | **Lanzamiento**: uno o varios `versionCodes` (AAB) en el lanzamiento de una pista. Se suben con `edits.bundles` o desde Play Console/CI. |
| Número de versión | **Versión**: `versionString` (lo elige Manel). | Va dentro del AAB (`versionName`/`versionCode`); el lanzamiento solo tiene un `name` visible. |
| Novedades | **Versión**: `whatsNew` por idioma (hasta 4000). | **Lanzamiento**: `releaseNotes` por idioma (hasta 500). |
| Descripción, keywords | **Versión** (`appStoreVersionLocalizations`). | Descripción: **app** (ficha). Keywords: no existen. |
| Texto promocional | En la versión, pero editable siempre sin revisión. | No existe (la descripción corta es de la ficha, **app**). |
| Nombre, subtítulo | **App** (`appInfos`), pero solo editable con una versión en preparación. | Título: **app** (ficha). |
| URLs de soporte y marketing | **Versión**. | Datos de contacto: **app**. |
| Capturas y vídeos | **Versión**: se colocan en cada idioma de la versión. Desde 2026 se suben una vez a la *App Asset Library* de la app y se «colocan» (`placements`) en la versión; los sets antiguos (`appScreenshotSets`) están obsoletos. Solo se colocan con la versión editable. Viajan a revisión con la versión. | **App**: `edits.images` por idioma y tipo (teléfono, tablet 7", tablet 10", TV, Wear), 2 a 8 por tipo, más icono y gráfico destacado. Se publican al aprobarse el envío, sin esperar a ninguna versión. Vídeo: URL de YouTube en la ficha. |
| Datos para revisión (contacto, cuenta demo, notas) | **Versión** (`appStoreReviewDetails`). | No existen por versión. |
| Cumplimiento de cifrado | **Build** (`usesNonExemptEncryption`). | No aplica (es de la app, en Play Console). |
| Categoría, clasificación por edad, privacidad | **App** (`appInfos`, editable con versión en preparación). | **App** (Play Console; fuera de la API de ediciones en buena parte). |
| Precio y disponibilidad por país | **App**, cuando quieras (Store Desk ya lo gestiona). | **App**; además un lanzamiento de producción puede limitarse a países (`countryTargeting`). |
| Envío a revisión | **Versión**: `reviewSubmissions` + `reviewSubmissionItems` + `submitted: true` (`appStoreVersionSubmissions` está obsoleto). | **Edición**: todo lo que va en un `commit` se revisa junto (lanzamiento + ficha + imágenes). Con publicación gestionada, lo aprobado espera a que se publique a mano. |
| Cuándo se publica | **Versión**: `releaseType` manual, tras la aprobación o programada (`earliestReleaseDate`); la manual se lanza con `appStoreVersionReleaseRequests`. | **Lanzamiento**: al aprobarse (o al publicar, con publicación gestionada). |
| Despliegue gradual | **Versión** (no la primera): `appStoreVersionPhasedReleases`, 7 días fijos 1-2-5-10-20-50-100 %, pausa hasta 30 días en total, «publicar a todos». Solo afecta a las actualizaciones automáticas. | **Lanzamiento**: `status: inProgress` + `userFraction` libre (0-1), se sube cuando quieras, `halted` lo detiene, `completed` lo da al 100 %. |
| Estados | Versión: `PREPARE_FOR_SUBMISSION`, `WAITING_FOR_REVIEW`, `IN_REVIEW`, `REJECTED`, `PENDING_DEVELOPER_RELEASE`, `READY_FOR_DISTRIBUTION`… | Lanzamiento: `draft`, `inProgress`, `halted`, `completed`; el estado de revisión es de la app, no del lanzamiento. |

Fuentes:
[builds y buildUploads](https://developer.apple.com/documentation/appstoreconnectapi/build-uploads),
[envío con reviewSubmissions](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/overview-of-submitting-for-review),
[App Asset Library](https://developer.apple.com/documentation/appstoreconnectapi/understanding-the-app-asset-library),
[migración desde los sets](https://developer.apple.com/documentation/appstoreconnectapi/migrating-to-the-app-asset-library),
[phased release (API)](https://developer.apple.com/documentation/appstoreconnectapi/app-store-version-phased-releases),
[phased release (ayuda)](https://developer.apple.com/help/app-store-connect/update-your-app/release-a-version-update-in-phases),
[edits.tracks](https://developers.google.com/android-publisher/api-ref/rest/v3/edits.tracks),
[ediciones de Google](https://developers.google.com/android-publisher/edits),
[límite de 500 en notas de Google](https://support.google.com/googleplay/android-developer/answer/13393723).
Todo se vuelve a contrastar en el plan de cada fase (principio 16).

**Consecuencia para el diseño.** Las capturas parecen «de la versión» en Apple y «de la app» en
Google, pero en ambas tiendas lo práctico es lo mismo: una **biblioteca de imágenes de la app** y,
aparte, **dónde se usa cada imagen**. Apple ya lo modela así (biblioteca + colocaciones en la
versión). En Google la «colocación» es la ficha; para que cambie a la vez que la versión, Store Desk
la manda en la misma edición que el lanzamiento.

## Modelo común en Store Desk

- **Versión de Store Desk** (lo que Manel llama «sacar la 2.3.0»): pertenece a una app de Store
  Desk y tiene un número visible. Tiene hasta dos **lados**, uno por tienda; cada lado puede no
  existir (app solo en una tienda, o Manel saca la versión solo en una).
- **Lado App Store**: la `appStoreVersion` (una por plataforma si la app tiene varias), su build,
  sus novedades, su forma de publicarse (manual / al aprobar / programada) y si usa despliegue en
  7 días. Los textos de versión y las capturas se editan en el contexto de esta versión.
- **Lado Google Play**: un lanzamiento en la pista elegida (producción por defecto), sus
  `versionCodes`, sus notas, el % inicial y, opcionalmente, los cambios de ficha y capturas que
  deben salir con él.
- **Biblioteca de imágenes de la app**: las capturas y vídeos que Manel prepara en su Mac para esa
  app. Cada imagen se asigna a (tienda, idioma, tipo de dispositivo, posición). En Apple una
  asignación es una colocación en la versión; en Google, una imagen de la ficha.
- **Estado** de cada lado: se lee siempre de la tienda; Store Desk no inventa estados. Se muestra
  con un vocabulario común: Borrador · En revisión · Rechazada · Lista para publicar · Publicando
  (con %) · Pausada/Detenida · Publicada.
- **Borrador local**: como en «Textos», lo preparado vive en el archivo local hasta Aplicar, y
  Simular enseña la lista exacta de peticiones.

## UI propuesta

En la ficha de cada app aparece una opción nueva, **«Versiones»**, junto a «Overview», «Precios» y
«Textos».

1. **Lista de versiones.** Una fila por versión con las dos tiendas en columnas: número, estado de
   cada lado, build / versionCode y % de despliegue. Arriba, la versión publicada; debajo, la que
   está en marcha y las anteriores. Botón **«Nueva versión»**.
2. **Nueva versión.** Pide el número (propone el siguiente), las tiendas y, en App Store, la
   plataforma. Es la misma acción que «Preparar versión» de «Textos»: a partir de esta spec
   «Textos» enlaza aquí en vez de tener su propio formulario, y crear la versión es el primer paso
   de la lista de cambios.
3. **Detalle de versión**, en pestañas por tienda (o lado a lado en pantalla ancha), con secciones
   en el orden en que se trabaja:
   - **Build.** App Store: lista de builds procesadas de ese número, con fecha y estado; avisa si la
     build pide el cumplimiento de cifrado. Google: `versionCodes` ya subidos (p. ej. a la pista
     interna) que se pueden llevar a producción.
   - **Novedades.** Una tabla por idioma con las dos tiendas en columnas, contador de caracteres con
     el límite de cada una (4000 / 500) y «copiar de App Store a Google» recortando a 500 con aviso.
   - **Textos de la versión.** Lo que ya hace «Textos», pero fijado a esta versión. Cada campo
     lleva una etiqueta «de la versión» o «de toda la app».
   - **Capturas.** Rejilla por idioma y tipo de dispositivo, con imágenes de la biblioteca. En App
     Store: «se verán cuando se publique esta versión». En Google: aviso fijo «en Google las
     capturas son de la ficha: saldrán al aprobarse el envío de esta versión y las verán todos»,
     con la opción de mandarlas junto con el lanzamiento (por defecto) o aparte.
   - **Revisión.** Solo App Store: contacto, cuenta demo y notas para el revisor (se copian de la
     versión anterior).
   - **Publicación.** App Store: manual / al aprobar / fecha; despliegue en 7 días sí o no. Google:
     pista, % inicial (por defecto 100 %, o p. ej. 10 %) y países si aplica.
   - **Comprobación.** Lista de lo que falta para poder enviar (sin build, idioma sin novedades,
     capturas que no cumplen el tamaño, notas de Google de más de 500…). Bloquea solo lo que la
     tienda rechazaría.
4. **Simular / Aplicar** con el flujo de siempre: lista de cambios por tienda, confirmación que
   nombra app, versión, tiendas y lo que se crea o envía, resultado por paso e historial
   («versiones»).
5. **Enviar a revisión** es un paso aparte de Aplicar, con su propia confirmación: «Se envía la
   2.3.0 de App Store a revisión» / «Se envía la edición de Google con el lanzamiento 2.3.0 (y la
   ficha) a revisión».
6. **Seguimiento del despliegue.** En la versión publicándose: % actual, día del despliegue de
   Apple, y acciones **Pausar / Reanudar / Publicar a todos** (Apple) y **Subir % / Detener /
   Completar** (Google). Cada acción, con confirmación.

## Fases propuestas

Cada fase es un ciclo ASDD propio (spec corta derivada de esta, plan, tareas, verificación).

| Fase | Qué puede hacer Manel | Escribe en tiendas | Riesgo |
|------|-----------------------|--------------------|--------|
| **1. Ver versiones** | Lista y detalle de solo lectura: versiones de App Store con estado, build y despliegue; pistas y lanzamientos de Google con versionCodes, notas y %. También en CLI y MCP. | No | Bajo |
| **2. Preparar la versión** | Nueva versión (reutiliza «Preparar versión»), elegir build y versionCodes, novedades de las dos tiendas, forma de publicación. En Google el lanzamiento queda como `draft` sin enviar a revisión. | Sí, sin enviar a revisión | Medio (tier 2) |
| **3. Enviar y publicar** | Datos para revisión y cifrado (Apple), comprobación previa, enviar a revisión, publicar manualmente lo aprobado. | Sí | Alto (tier 2) |
| **4. Despliegue gradual** | Pausar, reanudar, subir %, detener y completar. | Sí | Alto (tier 2) |
| **5. Capturas** | Biblioteca de imágenes de la app, asignación por tienda/idioma/dispositivo, subida a la Asset Library de Apple y a la ficha de Google, ligadas a la versión. | Sí | Medio (tier 2) |

Capturas va al final porque es la fase más grande (subida de ficheros, tamaños por dispositivo,
nueva API de Apple) y porque las versiones se pueden sacar mientras tanto reutilizando las capturas
actuales (Apple las copia de la versión anterior al crear la nueva). Si Manel la necesita antes,
puede ir justo después de la fase 2.

## Goals

- Manel ve en un solo sitio el estado de cada versión en las dos tiendas, incluido el % de
  despliegue.
- Prepara una versión nueva (número, build, novedades, forma de publicación) sin entrar en las
  consolas.
- Sabe siempre, para cada dato que toca, si cambia solo con esta versión o para toda la app.
- Envía a revisión, publica y controla el despliegue con confirmación previa y resultado visible.
- Gestiona las capturas como una biblioteca de la app y decide dónde se usan.

## Non-goals / out of scope

- **Subir binarios de App Store** (IPA). Store Desk usa las builds que ya están en App Store Connect
  (subidas por Xcode Cloud, Xcode, Transporter o CI). Ver punto a aclarar 1. El AAB de Google Play
  sí se sube desde 2026-12-13: ver «Subir .aab a Google Play».
- TestFlight.

## Subir .aab a Google Play (añadido 2026-12-13)

Manel lo pidió el 2026-12-13: subir el .aab desde «Preparar versión» y elegir el carril.

- **CA-B1.** Given «Preparar en Google Play», When Manel elige carril (prueba interna, cerrada,
  abierta, producción o una pista cerrada propia), Then el lanzamiento se prepara en ese carril.
- **CA-B2.** When Manel elige un .aab, Then Store Desk lee en el Mac su paquete y versionCode, y el
  versionCode entra en la versión. Elegir no sube nada.
- **CA-B3.** Simular enseña la subida (archivo, versionCode) y el borrador en el carril, sin enviar nada.
- **CA-B4.** Un .aab de otra app, con un versionCode ya subido o sin marcar en la versión, bloquea.
- **CA-B5.** Aplicar abre una edición, sube el .aab por trozos (subida reanudable), pone el
  lanzamiento **en borrador** en el carril y confirma. Si el archivo cambió desde que se eligió, o
  Google lee otro versionCode, no se cambia nada y la edición se borra.
- **CA-B6.** Store Desk nunca lanza la versión: siempre queda en borrador; se lanza desde Play Console.
- Primera publicación de una app nueva (alta de la app, clasificación por edad, privacidad, datos de
  seguridad de Google).
- Páginas de producto personalizadas, experimentos de ficha y eventos dentro de la app.
- Compras integradas y suscripciones dentro de la revisión de la versión (siguen en «Precios»).
- Responder a rechazos de App Review o al Resolution Center.
- Retirar o borrar versiones publicadas.
- Escribir en las tiendas desde la CLI o el MCP (siguen siendo de solo lectura y simulación).
- Herramientas o servicios de terceros (decisions.md, 2026-12-02).

## Users & context

Manel, único usuario, en su Mac con las cuentas ya conectadas. Saca una versión de una app de vez en
cuando; casi siempre la misma versión en las dos tiendas, a veces solo en una.

## What it must respect

- **Escrituras desde la app del Mac** con las claves del llavero (principio 13). La CLI y el MCP no
  escriben.
- **Ninguna escritura sin OK explícito** (principio 14): para versiones, la confirmación nombra app,
  número de versión, tiendas, pasos que crean algo y si algo se envía a revisión o se publica.
  Enviar a revisión, publicar y cambiar un despliegue tienen confirmación propia, nunca van dentro
  de otro Aplicar.
- **Simular = Aplicar** y **lo confirmado = lo enviado**, como en «Textos» (CA-5 de
  `textos-de-ficha`).
- **Tier 2** para todo lo que escribe (principio 15); se añade a `REVIEW.md`.
- **Google**: nunca se cancela lo que está en revisión (`changesInReviewBehavior` =
  `ERROR_IF_IN_REVIEW`, como en «Textos»); leer no deja ediciones abiertas que invaliden otras; la
  CLI y el MCP leen Google de la última lectura de la app de escritorio.
- **Errores visibles** con el mensaje de la tienda (principios 9 y 17).
- **«Textos», «Precios» y el historial actuales** se comportan igual.

## How it proves it

Por fase: tests sin red con respuestas de ejemplo de cada tienda (lectura con y sin versión en
curso, varias plataformas, pistas vacías, despliegue a medias), construcción de la lista de cambios,
Simular = Aplicar, conflictos con cambios hechos en la consola, aplicación parcial (Apple) y atómica
(Google). Un test de widget por flujo principal. Verificación en
`02-DOCS/wiki/sdd/verifications/gestion-de-versiones-<fase>-<fecha>.md`. La primera escritura real
de cada fase la hace Manel desde su Mac con una app y una versión que él elija.

## Acceptance criteria (fases 1 y 2; las demás se detallan en su ciclo)

- **CA-1.** Given una app en las dos tiendas, When Manel abre «Versiones», Then ve la versión
  publicada y la que esté en curso con el estado de cada tienda, la build o versionCodes y el % de
  despliegue, leídos de la tienda.
- **CA-2.** Given una app de App Store con varias plataformas, When abre «Versiones», Then cada
  versión indica su plataforma y se puede filtrar.
- **CA-3.** Given la CLI o el MCP, When se listan las versiones de una app, Then devuelven lo mismo
  que la GUI, Google sale de la última lectura de la app de escritorio con su fecha y no se hace
  ninguna petición de escritura ni se abre una edición en Google.
- **CA-4.** Given «Nueva versión» con número 2.3.0 en las dos tiendas, When Manel simula, Then la
  lista incluye el alta de la versión de App Store, el enlace de la build elegida, las novedades por
  idioma y el lanzamiento `draft` de Google con sus versionCodes y notas, y no incluye ningún envío
  a revisión.
- **CA-5.** Given unas notas de Google de más de 500 caracteres en un idioma, When Manel simula,
  Then ese cambio no entra en la lista y la celda indica el límite.
- **CA-6.** Given cualquier campo del detalle de versión, When Manel lo ve, Then lleva la etiqueta
  «de la versión» o «de toda la app» según la tabla de esta spec.
- **CA-7.** Given «Preparar versión» en «Textos», When Manel lo pulsa, Then llega a «Nueva versión»
  y el resultado es el mismo que antes para los textos (los criterios de `textos-de-ficha` siguen en
  verde).
- **CA-8.** Given un Aplicar de la fase 2, When termina, Then el historial tiene una entrada
  «versiones» con cada paso y su resultado, y ninguna versión ha cambiado de estado de revisión.

## Points to clarify

1. **resuelto (Manel, 2026-12-10): no** — ¿Store Desk sube binarios? *Recomendación:* no; usa lo que ya subió
   Xcode Cloud/CI. Subir AAB a Google es viable (`edits.bundles`) y Apple ya tiene `buildUploads`,
   pero añade ficheros grandes, firma y otra superficie de error. Se puede añadir como fase 6.
2. **resuelto (Manel, 2026-12-10): el propuesto** — orden de las fases, sobre todo si «Capturas» va antes que «Enviar y
   publicar».
3. **suposición tomada** — en Google, la pista por defecto es producción y los versionCodes se
   eligen entre los ya subidos a cualquier pista (normalmente la interna). *Riesgo:* si Manel usa
   otra pista como origen, solo cambia la lista.
4. **suposición tomada** — en Google, los cambios de ficha y capturas preparados en una versión se
   envían por defecto en la misma edición que su lanzamiento, para que salgan a la vez. *Riesgo:*
   si Manel cambia la ficha desde «Textos» mientras tanto, esos cambios también viajan en esa
   edición si están en el borrador; la confirmación lo dice.
5. **suposición tomada** — % inicial de Google por defecto 100 %; despliegue en 7 días de Apple
   apagado por defecto. *Riesgo:* bajo; Manel lo cambia en cada versión.
6. **suposición tomada** — los datos para revisión de Apple se copian de la versión anterior y se
   pueden editar. *Riesgo:* bajo.
7. **suposición tomada** — el número de versión de Google es informativo: Store Desk compara el
   `versionName` de los versionCodes elegidos con el número de la versión y avisa si no coincide,
   sin bloquear.
8. **a comprobar en el plan de la fase 5** — límites de colocaciones y grupos de dispositivos de la
   Asset Library (se leen de `appAssetLibraryRefData`, no se fijan en código, como pide Apple).
9. **a comprobar en el plan de la fase 3** — qué pasa con una versión de Apple «Lista para
   publicar» cuando Google aún está en revisión: cada tienda se publica por su lado; Store Desk no
   intenta sincronizarlas en esta spec.

## Revisions

- 2026-12-10 — borrador inicial a partir de la petición de Manel, para aprobar antes de implementar.
- 2026-12-10 — Manel la aprueba con el orden de fases propuesto: capturas en la fase 5 y Store Desk
  no sube binarios (puntos 1 y 2 resueltos con la recomendación).
- 2026-12-13 — Manel pide subir el .aab a Google Play eligiendo el carril. Se añade «Subir .aab a
  Google Play» (CA-B1 a CA-B6); los IPA de App Store siguen fuera.
