---
type: plan
title: Plan — Gestión de versiones, fase 1 (ver versiones)
description: Plan de estructura de la fase 1 de gestion-de-versiones — leer versiones de App Store y lanzamientos de Google Play, modelo común, pantalla «Versiones», CLI y MCP, todo de solo lectura.
tags: [sdd, plan]
timestamp: 2026-12-10T10:45:00Z
topic: sdd
slug: gestion-de-versiones
status: approved
---

# Plan — Gestión de versiones, fase 1 (ver versiones)

> Spec: [../specs/gestion-de-versiones.md](../specs/gestion-de-versiones.md) · Constitution:
> [../constitution.md](../constitution.md) · Status: approved (Manel aprobó la spec y el orden de
> fases el 2026-12-10; la fase 1 no escribe en las tiendas).
> Criterios de esta fase: CA-1, CA-2, CA-3 y CA-6 (solo etiquetas «de la versión» / «de toda la
> app» en lo que se muestra). CA-4, CA-5, CA-7 y CA-8 son de la fase 2.

## 0. Global Constraints

- **Solo lectura.** Ninguna petición de escritura. En Google, leer abre una edición temporal y la
  borra siempre, también si la lectura falla (mismo patrón que `readListings`).
- **Hosts:** solo `api.appstoreconnect.apple.com`, `androidpublisher.googleapis.com` y
  `oauth2.googleapis.com`. Sin dependencias nuevas.
- **CLI y MCP:** App Store en directo; Google de la última lectura de la app de escritorio, con su
  fecha; nunca abren una edición en Google (decisions.md, 2026-12-02).
- **Capas:** `core/` puro (modelo, estados, agrupación, JSON de la caché), `data/` HTTP y parseo,
  `domain/` carga y consultas, `features/` UI.
- **Errores:** un fallo de una tienda se muestra con su mensaje y no tapa la otra.
- **Datos guardados:** un archivo local sin la clave nueva carga igual; la caché nueva sigue a la
  app al quitarla, unirla o separarla, como la de textos.
- **Tests sin red** con `MockClient` y fixtures; `dart format` y `flutter analyze` limpios.

## 1. Hechos de API verificados (principio 16, 2026-12-10)

- App Store: `GET /v1/apps/{id}/appStoreVersions?include=build,appStoreVersionPhasedRelease`
  (atributos `platform`, `versionString`, `appVersionState`/`appStoreState`, `releaseType`,
  `earliestReleaseDate`, `createdDate`; build: `version`, `uploadedDate`, `processingState`;
  phased release: `phasedReleaseState` INACTIVE/ACTIVE/PAUSED/COMPLETE, `currentDayNumber`,
  `startDate`). https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-appstoreversions ·
  https://developer.apple.com/documentation/appstoreconnectapi/app-store-version-phased-releases
- Despliegue de Apple: 1, 2, 5, 10, 20, 50 y 100 % los días 1 a 7.
  https://developer.apple.com/help/app-store-connect/update-your-app/release-a-version-update-in-phases
- Google: `POST edits` → `GET edits/{id}/tracks` (lista de pistas con `releases`: `name`,
  `versionCodes`, `status` draft/inProgress/halted/completed, `userFraction`, `releaseNotes`) →
  `DELETE edits/{id}`. https://developers.google.com/android-publisher/api-ref/rest/v3/edits.tracks

## 2. Forma

- `core/releases.dart`: `AppleStoreVersion` (+ `AppleBuildRef`, `ApplePhasedRelease`),
  `GoogleTrackRelease`, `GoogleTracksSnapshot` (con JSON), `CachedGoogleTracks`, `ReleaseStatus`
  común, `appleReleaseStatus`, `googleReleaseStatus`, `rolloutPercent`, `VersionRow` y
  `buildVersionRows` (agrupa por número; Google saca el número de `name` «23 (2.3.0)» o del nombre
  tal cual), `kVersionScope` (qué es de la versión y qué de la app, para las etiquetas).
- `AscClient.listVersions(appId)` y `PlayClient.readTracks(pkg)`.
- `domain/release_queries.dart`: `loadReleaseSnapshots` (las dos tiendas a la vez, errores por
  tienda) y `withGoogleTracksCache`.
- `LocalData.googleTracksCache` con JSON, y en `deleteApp`, `mergeListingData` y
  `splitListingData`.
- `DeskQueries.listVersions(appId)`; CLI `versions list --app ID`; MCP `list_versions`.
- `features/versions/versions_page.dart`: tabla de versiones (número, plataforma, estado y build de
  App Store, estado, pista, versionCodes y % de Google), filtro de plataforma, Actualizar, y un
  panel fijo con la tabla «de la versión / de toda la app».

## 3. Tareas

| # | Tarea | CA | Tier | Done-check |
|---|-------|----|------|------------|
| T1 | Modelo y estados en core | CA-1, CA-2 | 0 | tests de `buildVersionRows`, estados y JSON en verde |
| T2 | `AscClient.listVersions` | CA-1, CA-2 | 2 | test con fixture: versiones, build, despliegue y paginación |
| T3 | `PlayClient.readTracks` | CA-1 | 2 | test: pistas leídas y edición borrada también si falla |
| T4 | Carga, caché y consulta | CA-1, CA-3 | 1 | tests de `loadReleaseSnapshots`, caché en `LocalData` y `listVersions` sin red a Google |
| T5 | CLI y MCP | CA-3 | 1 | tests de `versions list` y `list_versions` |
| T6 | Pantalla «Versiones» | CA-1, CA-2, CA-6 | 0 | `flutter analyze` limpio; prueba manual de Manel con sus apps |

---

# Fase 2 — Preparar la versión (sin enviar ni publicar)

> Manel, 2026-12-10: «Sí, solo preparar». Nada de esta fase envía a revisión ni publica: eso es la
> fase 3. Criterios: CA-4, CA-5, CA-7 y CA-8.

## 4. Hechos de API verificados (principio 16, 2026-12-10)

- Builds: `GET /v1/builds?filter[app]=&filter[preReleaseVersion.version]=&filter[preReleaseVersion.platform]=&filter[processingState]=VALID&filter[expired]=false&sort=-uploadedDate&limit=50`.
  https://developer.apple.com/documentation/appstoreconnectapi/get-v1-builds
- Enlazar build: `PATCH /v1/appStoreVersions/{id}/relationships/build` con
  `{"data":{"type":"builds","id":…}}` (204).
  https://developer.apple.com/documentation/appstoreconnectapi/patch-v1-appstoreversions-_id_-relationships-build
- Tipo de publicación: `PATCH /v1/appStoreVersions/{id}` con `releaseType` MANUAL / AFTER_APPROVAL /
  SCHEDULED y `earliestReleaseDate`.
  https://developer.apple.com/documentation/appstoreconnectapi/appstoreversionupdaterequest
- Despliegue en 7 días: `POST /v1/appStoreVersionPhasedReleases` (atributo opcional
  `phasedReleaseState`, relación obligatoria `appStoreVersion`); `DELETE` cancela uno que no ha
  empezado. No existe para la primera versión de una app.
- Google: `edits.bundles.list` da los versionCodes subidos. `PUT edits/{id}/tracks/{track}`: en una
  lectura `releases` son todos los lanzamientos activos; en una escritura, «los cambios deseados».
  Para no tocar nada más, el cuerpo lleva los lanzamientos no borrador tal como se leyeron (JSON
  original) más el borrador nuevo. Commit siempre con `ERROR_IF_IN_REVIEW`.
  https://developers.google.com/android-publisher/api-ref/rest/v3/edits.tracks

## 5. Forma

- **Borrador de versión** (`ReleaseDraft`, en `LocalData.releaseDrafts` por app): número,
  plataforma de App Store, build, tipo de publicación, fecha, despliegue en 7 días; versionCodes,
  nombre y notas de Google. Sigue a la app al quitarla, unirla y separarla.
- **Novedades de App Store y alta de la versión**: se reutiliza el motor de «Textos». «Nueva
  versión» pone `ListingDraft.pendingVersion` (lo mismo que «Preparar versión» de «Textos», CA-7) y
  las novedades de App Store son ediciones `appleWhatsNew` de ese borrador. Versiones aplica solo
  esa parte (alta de versión + novedades) con `previewListingPlan` y `applyListingChanges`; el resto
  del borrador de textos no se toca.
- **Pasos propios de App Store** (después de los de textos): tipo de publicación, build y
  despliegue. Si la versión se crea en el mismo Aplicar, su id es `{versión nueva}` y se resuelve
  releyendo las versiones; si no aparece, esos pasos se omiten con motivo.
- **Pasos de Google**: abrir edición, `PUT tracks/production`, commit. Al aplicar se lee la pista
  en la edición nueva; si los lanzamientos que no son borrador no son idénticos a los simulados, no
  se envía nada (conflicto) y la edición se borra. Un borrador anterior en producción se sustituye
  y la confirmación lo dice.
- **Pantalla**: en «Versiones», «Preparar versión» abre un panel con número, App Store (build,
  publicación, despliegue), Google (versionCodes, nombre) y una tabla de novedades por idioma con
  las dos tiendas (4000 / 500) y «copiar de App Store». Simular, Aplicar con confirmación y
  resultado por paso. Historial `versions`.

## 6. Tareas

| # | Tarea | CA | Tier | Done-check |
|---|-------|----|------|------------|
| T7 | `ReleaseDraft` y JSON en core; `LocalData.releaseDrafts` | CA-8 | 1 | tests de JSON, quitar, unir y separar |
| T8 | `listBuilds`, builders de peticiones de App Store y Google, `bundles` y JSON original en la lectura de pistas | CA-4 | 2 | tests con fixtures de cada petición |
| T9 | `planRelease`: pasos, límites (500 en Google), bloqueos | CA-4, CA-5 | 2 | tests de plan sin envío a revisión, límite y versión editable con otro número |
| T10 | `applyRelease`: textos, pasos de App Store con relectura, Google con comprobación de la pista | CA-4, CA-8 | 2 | tests de éxito, fallo parcial, conflicto en Google y edición borrada |
| T11 | Panel «Preparar versión», Simular, Aplicar, historial | CA-4, CA-5, CA-7 | 1 | test de widget del flujo; `flutter analyze` limpio |

# Fase 5 — Capturas

> Manel, 2026-12-10: elige la fase 5 después de fusionar la fase 2 (PR 22). La fase 3 (enviar y
> publicar) sigue sin hacerse. Estado: **aprobado por Manel el 2026-12-10 («Aprobar, solo imágenes»)**;
> T12–T18 hechas. Cambio de forma: «Capturas» es un panel propio en Versiones (botón junto a
> «Preparar versión»), no una sección dentro de «Preparar versión», porque las capturas de Google
> son de toda la ficha y no de una versión.

## 7. Hechos de API verificados (principio 16, 2026-12-10)

**App Store: App Asset Library** (los sets `appScreenshotSets` están obsoletos desde la API 4.5.1).
Documentación: https://developer.apple.com/documentation/appstoreconnectapi/app-asset-library
(artículos «Understanding…», «Uploading and managing image assets», «Placing assets…»,
«Discovering asset specifications», «Migrating…»).

- Biblioteca: `GET /v1/apps/{id}/assetLibrary` → id estable (una por app).
- Especificaciones: `GET /v1/appAssetLibraryRefData` (un solo recurso con `features`,
  `placementProfileGroups`, `imageSpecs`, `videoSpecs`, `placementTypes`, `displayClasses`). Los
  grupos (`IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE`, `MAC_PROFILE`…) **no son un enum**: se leen en cada
  sesión. Dimensiones exactas por especificación; límite por grupo en
  `features[APP_STORE_VERSIONS].placementPolicies[].groupLimits[].maxCount` (hoy 10 capturas).
- Subir: `POST /v1/appAssetLibraryImages` (fileName, fileSize, category
  `APP_SCREENSHOTS_AND_PREVIEWS`, relación `assetLibrary`) → `uploadOperations`; `PUT` de los
  bytes a esas URL (sin token); commit `PATCH …/{id}` con `uploaded: true` (sin checksum). Estados:
  `AWAITING_UPLOAD` → `UPLOAD_COMPLETE` → `PREPARE_FOR_SUBMISSION` (lista para colocar) o `FAILED`.
  El binario no cambia después: otra imagen es otro asset.
- Colocar: `POST /v1/appAssetLibraryPlacements` (placementType `APP_SCREENSHOT`, placementGroup,
  relación `image` y `appStoreVersionLocalization`). Solo con la versión **editable** (409 si no).
  Una colocación no se modifica: se borra (`DELETE …/{id}`, 204) y se crea otra.
- Orden: `POST /v1/appAssetLibraryPlacementOrderingRequests` (placementGroup, `orderedPlacements`,
  relación `appStoreVersionLocalization`), un grupo cada vez.
- Leer: `GET /v1/appStoreVersionLocalizations/{id}/placements?sort=placementGroupPosition&include=image`;
  la miniatura sale de `imageAsset.templateUrl` ({w}x{h}bb.{f}).
- Borrar un asset con colocaciones da 409 `STATE_ERROR.ASSET_HAS_PLACEMENTS`: primero las colocaciones.

**Google Play: `edits.images`** (de la app, no de una versión; salen al aprobarse la edición).
https://developers.google.com/android-publisher/api-ref/rest/v3/edits.images y el documento de
descubrimiento (`$discovery/rest?version=v3`).

- `GET …/edits/{editId}/listings/{language}/{imageType}` → `images[{id, url, sha1, sha256}]`.
- `POST https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{pkg}/edits/{editId}/listings/{language}/{imageType}`
  (subida simple, `image/*`, máx. 15 MB) → `{image}`.
- `DELETE …/{imageType}/{imageId}` y `DELETE …/{imageType}` (deleteall).
- `imageType`: `phoneScreenshots`, `sevenInchScreenshots`, `tenInchScreenshots`, `tvScreenshots`,
  `wearScreenshots` (y `icon`, `featureGraphic`, `tvBanner`, fuera de esta fase).
- No hay petición de orden: el orden es el de subida. Para reordenar se borra el tipo y se sube
  todo otra vez, dentro de la misma edición.

## 8. Alcance de la fase 5

- **Sí:** capturas (imágenes) de App Store en la versión en preparación, por idioma y grupo de
  dispositivo; capturas de Google por idioma y tipo (teléfono, tablet 7", tablet 10", TV, Wear).
- **No (más adelante):** vídeos y app previews, icono, gráfico destacado, banners, páginas de
  producto personalizadas, eventos. Ni enviar a revisión ni publicar (fase 3).

## 9. Forma

- **Biblioteca local de la app.** Manel elige PNG/JPEG en el Mac (`file_selector`, ya tiene el
  permiso de ficheros elegidos por el usuario: **no cambian los entitlements**). Store Desk copia
  cada fichero a su carpeta de soporte (no depende de que el original siga ahí) y guarda en
  `LocalData` id, nombre, ancho, alto, tamaño y sha256. La misma imagen se puede usar en varias
  tiendas, idiomas y dispositivos.
- **Borrador de capturas** por app: (tienda, idioma, ranura) → lista ordenada de imágenes de la
  biblioteca. Ranura = grupo de Apple (de la ref data) o `imageType` de Google. Sigue a la app al
  quitarla, unirla y separarla, como los demás borradores.
- **Comprobación local antes de simular:** cada imagen contra las especificaciones de su ranura
  (Apple: dimensiones exactas de la ref data, sin alfa; Google: lado entre 320 y 3840 px, lado
  largo ≤ 2× el corto, ≤ 15 MB, 2–8 por tipo de teléfono si se toca). Lo que no cumple bloquea esa
  ranura con el motivo.
- **Pantalla:** en el panel de «Preparar versión», sección «Capturas»: pestañas por tienda,
  selector de idioma y de dispositivo, rejilla con lo que hay ahora en la tienda (miniaturas) y lo
  del borrador; añadir de la biblioteca, quitar, mover, «copiar de otro idioma» y «usar las de
  App Store en Google» cuando las medidas valen. Aviso fijo en Google: «son de la ficha de toda la
  app: las verán todos en cuanto Google apruebe la edición».
- **Plan (Simular):** por ranura cambiada, lo que se sube, se coloca, se quita y el orden final.
  Apple: subir solo las imágenes que aún no tienen asset (Store Desk recuerda local→asset por app);
  esperar a `PREPARE_FOR_SUBMISSION` (sondeo con espera creciente, tope 2 min, y si no, se para con
  motivo); borrar las colocaciones viejas del grupo, crear las nuevas, ordenar. Google: una edición;
  por tipo cambiado, `deleteall` y subir en orden; commit con `ERROR_IF_IN_REVIEW`.
- **Aplicar:** relee lo actual; si cambió desde la simulación, no envía esa ranura (conflicto). En
  Google cualquier fallo borra la edición (nada a medias). En Apple un fallo deja la ranura como
  estaba si aún no se borró nada; si falla tras borrar, se informa qué quedó y se puede repetir
  (los assets ya subidos se reutilizan). Historial `screenshots`.
- **CLI/MCP:** solo leer (`screenshots list`), como en la fase 1. Nada de subir desde la CLI.

## 10. Tareas

| # | Tarea | CA | Tier | Done-check |
|---|-------|----|------|------------|
| T12 | Modelo: biblioteca local, borrador de capturas y JSON en `LocalData` (quitar, unir, separar) | CA-8 | 1 | tests de JSON y de mover borradores |
| T13 | Lectura: ref data de Apple, colocaciones de una localización, imágenes de Google por idioma y tipo | CA-1 | 1 | tests con fixtures; solo GET (y edición de Google borrada) |
| T14 | Comprobación local de medidas y límites contra la ref data y las reglas de Google | CA-5 | 1 | tests con imágenes de prueba de cada caso |
| T15 | Peticiones y subida: reserva/PUT/commit de Apple, sondeo, colocaciones y orden; subida de Google | CA-4 | 2 | tests de cada petición con fixtures; la subida de bytes con cliente falso |
| T16 | `planScreenshots` / `applyScreenshots` con conflictos y fallos parciales | CA-4, CA-5 | 2 | tests de éxito, conflicto, fallo antes y después de borrar, edición de Google borrada |
| T17 | Pantalla: biblioteca, rejilla por idioma y dispositivo, Simular, Aplicar, historial | CA-4, CA-7 | 1 | test de widget del flujo; `flutter analyze` limpio |
| T18 | CLI/MCP `screenshots list` | CA-3 | 1 | test de proceso |

Riesgo: tier 2 (escribe en las tiendas y sube ficheros). Prueba real en el Mac de Manel antes de
fusionar, empezando por una app y un idioma que no importen.

# Fase 5b — Imágenes promocionales

> Manel, 2026-12-10: pide gestionar también las imágenes promocionales de Android y las de cabecera
> y búsqueda de Apple en «Capturas» («Si», tras fusionar la fase 5 en el PR 24). Estado:
> **aprobado por Manel el 2026-12-10 («Aprobar, solo imágenes»)**; T19–T23 hechas. Medidas de Google
> confirmadas en https://support.google.com/googleplay/android-developer/answer/9866151 (icono PNG
> 512×512 con alfa hasta 1 MB; gráfico destacado 1024×500 y banner 1280×720, JPEG o PNG sin alfa).

## 11. Hechos de API (principio 16, 2026-12-10)

**App Store** (App Asset Library, OpenAPI 4.6.1 y artículos citados en §7):

- Tipos de colocación `PRODUCT_PAGE_HEADER_ASSET` (cabecera de la página del producto) y
  `APP_STORE_SEARCH_RESULTS_ASSET` (resultado de búsqueda). Aceptan assets de categoría
  `CREATIVE_ASSETS` (no `APP_SCREENSHOTS_AND_PREVIEWS`): la categoría se fija al reservar y no
  cambia, así que una captura subida no sirve como cabecera aunque mida lo mismo.
- Se colocan en la localización de la versión (`appStoreVersionLocalization`), con su grupo de
  dispositivo de la ref data, como las capturas. Límite: 1 cabecera por grupo en
  `APP_STORE_VERSIONS` (se lee de `groupLimits`).
- Medidas (resumen de terceros, se confirman en la ref data al implementar): cabecera 21:9
  (3840×1646) o 16:9 (5244×2950); búsqueda 3:2 (de 1920×1280 a 3840×2560) o 16:9 (5244×2950).
  Sin transparencia. Solo se ven en iOS/iPadOS 27 o posterior.
  Fuentes: https://adapty.io/blog/app-store-asset-library/ · https://aso.dev/app-store-connect/placements/
- App Store Connect permite enviarlas a revisión **sin versión nueva**. Eso es enviar a revisión y
  queda fuera (como la fase 3): Store Desk solo las deja colocadas en la versión en preparación.

**Google Play** (`edits.images`, `AppImageType`):
https://developers.google.com/android-publisher/api-ref/rest/v3/AppImageType

- `featureGraphic` (gráfico destacado, 1024×500, sin transparencia), `icon` (512×512 PNG de 32 bits)
  y `tvBanner` (1280×720). Una imagen por tipo e idioma; son de la ficha (se ven al confirmar la
  edición), como las capturas de Google. Las medidas exactas se confirman con la ayuda de Play
  Console al implementar.

## 12. Alcance

- **Sí:** cabecera y búsqueda de App Store (imagen, en la versión en preparación, por idioma y
  grupo); gráfico destacado, icono y banner de TV de Google (por idioma).
- **No:** vídeos de cabecera o búsqueda, enviarlas a revisión sin versión, páginas de producto
  personalizadas, pruebas A/B (PPO), eventos y Apple Ads.

## 13. Forma

- En «Capturas», un selector «Tipo» encima de «Dispositivo»: Capturas · Cabecera · Búsqueda (Apple);
  Capturas · Gráfico destacado · Icono · Banner de TV (Google). El resto (biblioteca, borrador,
  Simular, Aplicar, historial) es el mismo.
- La ranura del borrador pasa a llevar el tipo (`apple|es-ES|HEADER:IPHONE_…`); los borradores ya
  guardados se leen como capturas.
- Apple: se recuerda local→asset por categoría (una imagen puede tener un asset de capturas y otro
  creativo). Google: los tipos de una imagen se aplican con `deleteall` + subida, en la misma edición.
- Opción «Usar la cabecera también en búsqueda» cuando la imagen es 16:9.

## 14. Tareas

| # | Tarea | Tier | Done-check |
|---|-------|------|------------|
| T19 | Ranura con tipo, compatibilidad con borradores viejos, categoría por asset | 1 | tests de JSON y de borradores viejos |
| T20 | Lectura: grupos y medidas de cabecera y búsqueda en la ref data; colocaciones por tipo; imágenes de Google de los tres tipos | 1 | tests con fixtures |
| T21 | Plan y aplicación con categoría `CREATIVE_ASSETS`, límite 1, reglas de Google por tipo | 2 | tests de éxito, medida mala, conflicto |
| T22 | Pantalla: selector de tipo, «usar también en búsqueda» | 1 | test de widget |
| T23 | CLI/MCP: `screenshots list` incluye los tipos nuevos | 1 | test de proceso |

Riesgo: tier 2 (escribe en las tiendas). Prueba real en el Mac de Manel antes de fusionar.

---

# Fase 5c — Envíos por lotes, reintentos y avance real (2026-12-10)

Pedido de Manel: «Si se envían fichas con muchas imágenes da error 503. El proceso debería ir por
batches por idioma y dispositivo. Mostrando una barra de progreso que sirva como indicador del
progreso real […] en un % y un tiempo estimado del restante y el tiempo transcurrido.» Y: «lo mismo
para cualquier tipo de envío que se hace hasta las tiendas».

## 15. Cómo se enviaba antes

- App Store: primero se subían **todas** las imágenes de todas las ranuras seguidas, luego se esperaba
  a todas y al final se colocaban ranura a ranura.
- Google: **una sola edición** con todas las ranuras (borrar, subir…) y un único commit al final.
- Ningún cliente repetía un 503: solo el 429. La subida de bytes a Apple no repetía nada.
- Un diálogo con un círculo que gira, sin avance.

## 16. Forma

- **Lotes** (`applyScreenshots`): un lote por ranura (tienda × idioma × dispositivo o tipo), uno detrás
  de otro. App Store: releer, subir lo que falta, esperar a que se procese, colocar y ordenar; una
  imagen subida en un lote se reutiliza en los siguientes (y si aún se procesa, se espera). Google: una
  edición por lote, que comprueba antes del commit que quedaron todas las imágenes; si algo falla se
  borra solo esa edición. Un lote que falla no detiene los siguientes.
- **Reintentos** (`retry_policy.dart`, en `AscClient` y `PlayClient`, para todo lo que se envía y lee):
  429 y 503 siempre; 500/502/504 y fallos de red solo si no es POST (repetirlo podría duplicar). El
  commit de una edición de Google solo se repite con 429 (con un 5xx el resultado queda «no se sabe»).
  Esperas de 2, 5, 15 y 30 s, o la que pida `Retry-After` (tope 60 s).
- **Avance** (`WriteProgress`, `WriteProgressMeter`): capturas cuentan imágenes (App Store: subida y
  colocación; Google: subida y commit); precios, países; textos, versiones y descuentos, envíos. Cada
  aviso lleva tienda, idioma, ranura o país y lote.
- **Diálogo** (`WriteProgressView`): barra con valor, %, «x de y imágenes», lote, qué se envía,
  tiempo transcurrido y tiempo restante (transcurrido / fracción − transcurrido). En precios va encima
  del registro que ya había.

## 17. Tareas

| # | Tarea | Tier | Done-check |
|---|-------|------|------------|
| T24 | Política de reintentos en los dos clientes | 2 | `test/data/retry_policy_test.dart` |
| T25 | Capturas por lotes | 2 | `test/domain/shot_batches_test.dart`, `screenshot_service_test.dart` |
| T26 | Avance en capturas, precios, textos, versiones y descuentos | 1 | `shot_batches_test.dart` (avance) |
| T27 | Diálogo de avance con tiempos | 1 | `test/features/write_progress_view_test.dart` |

Riesgo: tier 2 (cambia cómo se escribe en las tiendas). Prueba real en el Mac de Manel.

## 18. Google: aplicar sin enviar a revisión (2026-12-10)

Manel: «al subir cambios para Google Play no pasen directamente a producción, sino que se queden
pendientes de enviar a revisión […] y que se envíen a revisión manualmente desde la consola, no desde
nuestra app».

- Todo commit de una edición (textos, versiones, capturas) lleva `changesNotSentForReview=true`
  además de `changesInReviewBehavior=ERROR_IF_IN_REVIEW`
  ([edits.commit](https://developers.google.com/android-publisher/api-ref/rest/v3/edits/commit)).
  Los cambios quedan en Play Console › Resumen de publicación, pendientes de «Enviar a revisión».
- Si Google contesta que esa app envía a revisión sola («changesNotSentForReview must not be set»),
  no se reintenta sin el parámetro: no se aplica nada y se muestra un aviso traducido
  (`CoreCode.googleAutoReview`).
- Los precios de Google (API de monetización) no pasan por ediciones ni por revisión: no cambian.
- Textos de la app que decían «se ve en cuanto se aplica» ahora dicen «pendiente de enviar a revisión».

## 19. Google: vuelve a enviar a revisión (2026-12-11)

Prueba real con Sudokuly: Google rechaza `changesNotSentForReview=true` con 400 «Changes are sent
for review automatically. The query parameter changesNotSentForReview must not be set». Ningún lote
de capturas se aplicó. La API no tiene otro modo de dejar la ficha como borrador en Play Console.

Manel: «prefiero que lo dejes como estaba antes, que envíe a revisión los cambios […] Mostramos el
aviso correspondiente […] luego cada usuario puede modificar la publicación gestionada por sí mismo».

- El commit vuelve a llevar solo `changesInReviewBehavior=ERROR_IF_IN_REVIEW`: los cambios se envían
  a revisión y nunca se cancela un envío que ya está en revisión.
- Si Google contesta que esa edición no se puede enviar a revisión y pide
  `changesNotSentForReview=true` (por ejemplo, tras un rechazo), el commit se repite una vez con el
  parámetro y los cambios quedan pendientes en Play Console (`PlayClient.send`).
- Los avisos de textos, versiones y capturas dicen que se envía a revisión y que la publicación
  gestionada (Play Console › Resumen de publicación) evita que se publique sin pulsar «Publicar».
- Sustituye la sección 18.
