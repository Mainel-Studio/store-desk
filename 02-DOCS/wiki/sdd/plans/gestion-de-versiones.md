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
