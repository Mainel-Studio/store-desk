---
type: plan
title: Plan — Store Desk centrado en las apps
description: Plan técnico de importar apps de las dos tiendas, unirlas y convertir la lista de apps en la pantalla principal.
tags: [sdd, plan, apps]
timestamp: 2026-11-30T09:00:00Z
topic: sdd
slug: apps-como-centro
branch: main
status: approved-autopilot
---

# Plan — Store Desk centrado en las apps

> Spec: [../specs/apps-como-centro.md](../specs/apps-como-centro.md) (clarified, autopiloto) ·
> Constitution: [../constitution.md](../constitution.md) v1.0.0 · Status: aprobado en autopiloto

## 0. Global Constraints

- **Capas:** `features → domain → data | core`. `data/` no importa `domain/` ni `features/`.
- **Solo lectura en tiendas:** importar no escribe. La lectura nueva de Google no pasa por `send`.
- **Tests sin red** para `data/` y `domain/` (`MockClient`, `test/fixtures/`).
- **Calidad:** `dart format --set-exit-if-changed lib test`, `flutter analyze` y `flutter test` en verde.
- **Tier 2:** `play_client.dart` es always-human: tres refuters y OK de Manel antes del commit.
- **Datos guardados:** el JSON local no cambia de forma; `LinkedApp` se reutiliza tal cual.

## 1. Context & constraints

- `LinkedApp` ya une Apple (`appleAppId`, `bundleId`) y Google (`googlePackage`).
- `basePrices` va por clave de producto, que empieza por la tienda (`apple:` / `google:`): unir y
  separar se reduce a repartir claves por prefijo.
- `AscClient.listApps()` ya existe y pagina con `links.next` (`_getAll`).
- Google: el servicio de publicación no lista apps. Se usa
  `GET https://playdeveloperreporting.googleapis.com/v1beta1/apps:search?pageSize=1000[&pageToken=]`
  → `{apps:[{name, packageName, displayName}], nextPageToken}`, permiso
  `https://www.googleapis.com/auth/playdeveloperreporting` (referencia oficial leída el 2026-11-30).
- Fase 4 recuerda `lastAppId` y `lastProductKey`; se conservan.

## 2. Architecture

```text
features/apps/apps_page.dart      lista ⇄ ficha de app (según selectedAppIdProvider)
features/apps/import_dialog.dart  recuperar, marcar, aceptar uniones, paquete a mano
features/apps/app_detail.dart     cabecera (tiendas, Editar, Unir, Separar, Quitar) + opciones
features/pricing/pricing_page.dart  PricingPage(app) sin desplegable de apps
domain/app_catalog.dart           funciones puras: candidatos, importar, unir, separar
data/google/play_client.dart      listApps() con token propio del servicio de informes
providers.dart                    googleAppsProvider; selectedAppProvider sin «primera app»
```

## 3. Interfaces & contracts

- `GoogleApp(packageName, displayName)` en `domain/models.dart`.
- `PlayClient.listApps() → Future<List<GoogleApp>>`: todas las páginas, orden por nombre. Token
  cacheado por permiso (`_bearer(scope)`); el de publicación no cambia. Errores como `ApiException`.
- `domain/app_catalog.dart`:
  - `ImportCandidate {AppleApp? apple; GoogleApp? google; LinkedApp? existing; bool suggested}` —
    `suggested` = la pareja se juntó por `bundleId == packageName`; `alreadyAdded` = `existing`
    ya tiene todas las tiendas del candidato.
  - `buildCandidates(registered, apple, google) → List<ImportCandidate>`.
  - `ImportChoice {candidate, bool selected, bool acceptMerge}`.
  - `applyImport(registered, choices, newId) → List<LinkedApp>`: no duplica, completa la existente.
  - `mergeApps(origin, other) → LinkedApp`; `splitApp(app, newId) → (LinkedApp, LinkedApp)`.
- Selección: `selectedAppProvider` devuelve null si la app recordada no existe (CA-15).

## 4. Data model & flow

Recuperar → `appleAppsProvider` + `googleAppsProvider` (cada uno con su error) → `buildCandidates`
→ diálogo → `applyImport` → `localDataProvider.mutate(apps: …)`. Unir/separar/quitar → funciones
puras → `mutate`. Sin cambios en el formato del archivo local.

## 5. Testing strategy

- `test/data/play_list_apps_test.dart`: dos páginas, vacía, 403 `SERVICE_DISABLED`, permiso pedido.
- `test/data/asc_client_test.dart`: `listApps` con dos páginas (CA-14).
- `test/domain/app_catalog_test.dart`: CA-2 a CA-8, CA-13, idempotencia.
- `test/domain/remember_selection_test.dart`: CA-15 (ajuste del caso «primera de la lista»).
- `test/features/apps_flow_test.dart`: lista → ficha → Precios (CA-11), vacío (CA-12).
- `test/app_smoke_test.dart`: pestañas Apps · Cuentas · Historial · Ajustes.

## 6. Sequencing & dependencies

T1 y T2 en paralelo; T3 tras T2; T4 tras T1–T3; T5 al final.

## 7. Risks & open decisions

- El servicio de informes puede no estar activado (DQ-5): el error se muestra con el texto de Google
  y la vía manual sigue (CA-9).
- Pedir los dos permisos en un token rompería la publicación si Google rechazara uno: por eso un
  token por permiso.

## Tasks

| Id | P | Tarea | Done-check | Dep | Criterios | Tier |
|----|---|-------|------------|-----|-----------|------|
| T1 | [P] | `PlayClient.listApps` + `GoogleApp` + `listApps` de Apple paginado | `flutter test test/data/play_list_apps_test.dart test/data/asc_client_test.dart` verde | — | CA-1, CA-9, CA-14 | 2 |
| T2 | [P] | `domain/app_catalog.dart` | `flutter test test/domain/app_catalog_test.dart` verde | — | CA-2–CA-8, CA-13 | 1 |
| T3 |  | Selección sin «primera app» + `googleAppsProvider` | `flutter test test/domain/remember_selection_test.dart` verde | T2 | CA-10, CA-15 | 1 |
| T4 |  | Pantallas: lista, importar, ficha, Precios por app, navegación | `flutter test test/features/ test/app_smoke_test.dart` verde | T1–T3 | CA-1–CA-13 | 1 |
| T5 |  | Verify de cierre + refuters de T1 + capturas | `dart format --set-exit-if-changed lib test && flutter analyze && flutter test` sale 0 | T4 | todos | 2 |

## Revisions

- 2026-11-30 — T5: las capturas salen del done-check y pasan a DQ-6 (las revisa Manel en la app real; los tests de widget no usan la fuente real).
