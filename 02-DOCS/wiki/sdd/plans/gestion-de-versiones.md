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
