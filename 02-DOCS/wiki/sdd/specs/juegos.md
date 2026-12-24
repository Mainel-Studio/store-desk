---
slug: juegos
title: Logros y leaderboards de Game Center y Play Games
status: approved-autopilot (Manel, 2026-12-23: «Me parece bien el plan, vamos con todo. Usa los patrones de desarrollo existentes»; spec escrita a partir de la propuesta aprobada)
date: 2026-12-23
branch: claude/project-thread-nmodlv
---

# Logros y leaderboards de Game Center y Play Games

Propuesta aprobada (Claude Doc): https://claude.ai/artifact/AJciQ6MNgu1y3Prwq1gtoF

## Problema y por qué

Un juego con los mismos logros en App Store y Google Play se mantiene hoy dos veces, idioma a
idioma, en dos webs distintas. Manel quiere verlos juntos, saber qué falta en cada tienda y
cambiarlos desde Store Desk.

## Lo que puede hacer la persona

1. Abrir la sección «Juegos» de una app. Se ve si la app usa Game Center (dato público del App
   Store), si tiene ID de proyecto de Play Games o si se marca como juego en el editor de la app.
2. Ver los logros y los leaderboards de las dos tiendas en una lista, emparejados: por la pareja
   que haya elegido la persona o, si no, por el nombre. Cada fila enseña estado, idiomas que
   faltan y diferencias (puntos, oculto, orden). Los archivados de Apple se ven aparte.
3. Crear y editar logros y leaderboards en una tienda o en las dos: datos y textos por idioma, con
   los límites comprobados antes de enviar. Todo queda en un borrador local hasta Aplicar.
4. Poner el icono de cada idioma en Apple, y descargar un ZIP con los logros nuevos (textos e
   iconos) para importarlo en Play Console, porque la API de Google no admite iconos.
5. Solo en Apple: cambiar el orden, archivar y recuperar, crear leaderboards periódicos y crear
   grupos de leaderboards con sus miembros.
6. Crear o completar muchos logros de App Store a la vez desde un CSV (una fila por logro e idioma)
   con sus iconos, o un ZIP con todo (Manel, 2026-12-23). Se ve antes qué entra y qué no, y todo queda
   en el borrador. En los que ya existen solo entra lo que cambia, para poder importar otra vez el
   mismo archivo (Manel, 2026-12-24). Para Google se usa la importación de Play Console.

7. Solo en Apple: añadir de una vez los elementos preparados a un borrador de envío de App Store
   Connect, sin enviarlo (Manel, 2026-12-24). Se elige qué va y a qué borrador, se ven las peticiones
   y lo incompleto dice por qué no entra. El envío lo hace la persona en App Store Connect.

## Qué resultado obtiene

- Simular enseña las peticiones exactas. Aplicar enseña la lista de cambios, pide confirmar,
  vuelve a leer las tiendas y solo envía si nada ha cambiado.
- En Apple los textos e iconos quedan en una versión `PREPARE_FOR_SUBMISSION`; en Google, en el
  borrador (`draft`). El resultado dice qué falta por hacer a mano y dónde.
- Lo que falla se queda en el borrador y se ve con el mensaje de la tienda. El envío queda en el
  historial.

## Lo que debe respetar

- Store Desk no envía a revisión ni publica. Solo crea borradores de envío (`POST reviewSubmissions`)
  y les añade elementos (`POST reviewSubmissionItems`): no hay ninguna petición con `submitted` ni de
  publicación de Play Games.
- Capas de la constitución: modelos en `core/`, reglas en `domain/`, contratos en `ports/`,
  peticiones en `adapters/` y `data/`. Simular y Aplicar pasan por el mismo código.
- Las credenciales son las que ya hay: la clave de App Store Connect y la cuenta de servicio de
  Google con el permiso `androidpublisher`.
- El token de Google solo viaja a `androidpublisher.googleapis.com` y, para esto, a
  `gamesconfiguration.googleapis.com`.
- Los datos que Apple no guarda en la versión (puntos, oculto, repetible, archivado) pueden
  aplicarse sin revisión: se avisa en la confirmación.
- Ampliar o estrechar el rango de puntuaciones borra puntuaciones de fuera del rango: se avisa.

## Pantalla (elegida por Manel el 2026-12-23)

«Lista y ficha juntas»: https://claude.ai/artifact/HhxfhfzmeyqWuyWKijW2BU. La lista va a la izquierda
y la ficha a la derecha; en estrecho, una detrás de otra. En la ficha, primero los textos con su
icono, el idioma en un desplegable, los datos en un resumen y lo ocasional en «⋯».

## Fuera de alcance

- Retos, actividades, partidas y multijugador. Moderar puntuaciones o jugadores y reiniciar datos.
- Borrar elementos en las tiendas, activar Game Center y crear el proyecto de Play Games.
- Quitar un idioma de un elemento. CLI y MCP.

## Cómo se comprueba

- Tests sin red: lectura de las dos APIs con páginas, reglas y límites, plan, envío con un fallo a
  mitad, versión nueva con y sin textos copiados, iconos, orden, miembros, ZIP (`unzip -t`).
- Tests de pantalla: lista, edición, simular, confirmar y resultado, con escrituras falsas.
- Modo demo con datos de ejemplo. Prueba real en el Mac de Manel con sus cuentas (pendiente).

## API (verificada el 2026-12-23)

- Apple, OpenAPI 4.6.1: `/v2/gameCenterAchievements`, `/v2/gameCenterLeaderboards`,
  `/v2/gameCenterLeaderboardSets` y sus `…Versions`, `…Localizations` e `…Images`. Las `v1` y los
  `…Releases` están obsoletos. Imagen: `POST` (reserva) → subida → `PATCH uploaded: true`.
  https://developer.apple.com/documentation/appstoreconnectapi/game-center
- Límites de Apple: 100 logros, 100 puntos por logro y 1000 en total; imagen de 1024×1024 PNG o
  JPEG RGB; https://developer.apple.com/help/app-store-connect/reference/leaderboards/
- Borrador de envío, OpenAPI 4.6.1 (2026-12-24): `GET` y `POST /v1/reviewSubmissions`,
  `POST /v1/reviewSubmissionItems` con `gameCenterAchievementVersion`, `gameCenterLeaderboardVersion` o
  `gameCenterLeaderboardSetVersion`. Hasta 200 elementos; los primeros de una app van con una versión.
  https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-game-center-components
- Google, descubrimiento de `gamesconfiguration` v1configuration (rev. 20261216): `list`, `get`,
  `insert`, `update` y `delete` de logros y leaderboards.
  https://developers.google.com/games/services/publishing/api
- ZIP de Play Console: https://support.google.com/googleplay/android-developer/answer/2990418

Sin confirmar hasta probar con una cuenta real: si una versión nueva de Apple copia textos e
imágenes (se vuelve a leer y se completa lo que falte), si los puntos cambian sin revisión, el
permiso exacto de la cuenta de servicio y el formato de `recurrenceRule` (se envía
`FREQ=DAILY;INTERVAL=1`, el que usan otros desarrolladores).
