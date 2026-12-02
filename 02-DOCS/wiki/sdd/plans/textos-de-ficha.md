---
type: plan
title: Plan — Textos de ficha
description: Plan de estructura para ver, editar, simular y aplicar los textos de ficha de App Store y Google Play — contratos, formas y flujos.
tags: [sdd, plan]
timestamp: 2026-12-02T13:30:00Z
topic: sdd
slug: textos-de-ficha
status: approved
---

# Plan — Textos de ficha

> Spec: [../specs/textos-de-ficha.md](../specs/textos-de-ficha.md) · Constitution: [../constitution.md](../constitution.md) · Status: approved (autopiloto)
> Last updated: 2026-12-02 · tras analyze: `isEditable` pasa a core; T011 y T012 amplían done-checks (hallazgos 2–5, 7, 8)

## 0. Global Constraints

- **Sin terceros:** las peticiones nuevas solo van a `https://api.appstoreconnect.apple.com`,
  `https://androidpublisher.googleapis.com` y `https://oauth2.googleapis.com`. Ninguna dependencia
  nueva de `pub` que contacte otro servicio; toda dependencia nueva va a `decisions.md`.
- **Simular = Aplicar:** Simular y Aplicar salen del mismo `ListingPlan`. Los clientes construyen
  `WriteRequest` (sin cabeceras) y solo `send` los envía; `send` rechaza URLs de otra tienda.
  Lo enviado nunca incluye un paso que no esté en el plan confirmado.
- **Marcadores:** un id que solo existe tras un paso anterior se escribe en el plan como
  `{versión nueva}` (App Store) o `{edición}` (Google) y se sustituye al enviar. Simular los muestra
  tal cual.
- **Google commit:** siempre con `changesInReviewBehavior=ERROR_IF_IN_REVIEW`. Nunca el valor por
  defecto (cancela lo que está en revisión).
- **Errores:** todo fallo de tienda es `ApiException` con tienda, estado HTTP y mensaje; se muestra
  tal cual. Nunca se traga ni se sustituye por un valor por defecto (principio 9).
- **Capas:** `features → domain → data | core`; `data/` es la única capa con HTTP; `core/` es puro.
- **Tests:** todo cambio en `core/`, `domain/`, `data/` con tests sin red (`MockClient`, fixtures en
  `test/fixtures/`). `dart format --set-exit-if-changed lib test` y `flutter analyze` limpios.
- **Tier 2:** `packages/store_desk_core/lib/src/data/(apple|google)/` y
  `packages/store_desk_core/lib/src/domain/listing_service.dart` son always-human.
- **Commits:** gitmoji + Conventional Commits; autoría de Manel, sin `Co-Authored-By` de una IA.
- **Datos guardados:** un archivo local sin las claves nuevas carga igual que hoy.
- **Texto de UI:** español e inglés en los `.arb`; la confirmación nombra app, tienda, idiomas,
  campos y altas.

## 1. Context & constraints

- Criterios que fijan el diseño: CA-5 (lista confirmada = lo enviado), CA-9 (conflictos), CA-11
  (Google todo o nada), CA-15 (versión nueva + textos en un Aplicar), CA-16 (idioma en info y
  versión), CA-17 (no cancelar revisión).
- Constitución: principios 7–9 (capas, clientes sin lógica, errores), 14–16 (OK explícito, tier 2,
  documentación), 17 (teclado, confirmación).
- Decisiones previas que se reutilizan: `WriteRequest` + `send` (Fase 3), historial que no oculta
  el resultado (T012 r1), opciones por app (`apps-como-centro`).
- Fuera de alcance que el diseño no debe tocar: capturas, URLs, notas de Google, quitar idiomas,
  build/revisión/publicación, escrituras desde CLI/MCP.

### Hechos de API verificados (principio 16, 2026-12-02)

App Store Connect (JSON de https://developer.apple.com/tutorials/data/documentation/appstoreconnectapi/):

- `GET /v1/apps/{id}/appInfos` — puede haber dos; se distinguen por estado.
- `GET /v1/appInfos/{id}/appInfoLocalizations` (`limit` ≤ 200).
- `POST /v1/appInfoLocalizations` (`locale`, `name`, `subtitle`…, rel `appInfo`); `PATCH /v1/appInfoLocalizations/{id}`.
- `GET /v1/apps/{id}/appStoreVersions` con `filter[platform]` (IOS, MAC_OS, TV_OS, VISION_OS) y
  `filter[appVersionState]` (`filter[appStoreState]` está obsoleto).
- `GET /v1/appStoreVersions/{id}/appStoreVersionLocalizations` (`limit` ≤ 200).
- `POST /v1/appStoreVersionLocalizations` (`locale`, `description`, `keywords`, `promotionalText`,
  `whatsNew`…, rel `appStoreVersion`); `PATCH /v1/appStoreVersionLocalizations/{id}`.
- `POST /v1/appStoreVersions`: `platform` y `versionString` obligatorios, rel `app` obligatoria.
  Respuestas 201, 400, 401, 403, 409, 422, 429.
- `AppVersionState`: ACCEPTED, DEVELOPER_REJECTED, IN_REVIEW, INVALID_BINARY, METADATA_REJECTED,
  PENDING_APPLE_RELEASE, PENDING_DEVELOPER_RELEASE, PREPARE_FOR_SUBMISSION,
  PROCESSING_FOR_DISTRIBUTION, READY_FOR_DISTRIBUTION, READY_FOR_REVIEW, REJECTED,
  REPLACED_WITH_NEW_VERSION, WAITING_FOR_EXPORT_COMPLIANCE, WAITING_FOR_REVIEW.
- La versión y la información de la app deben tener los mismos idiomas para poder enviar a revisión.

Google Play (https://developers.google.com/android-publisher/api-ref/rest/v3/):

- `POST …/edits` · `GET …/edits/{e}/listings` · `PUT …/listings/{lang}` (crea o reemplaza) ·
  `PATCH …/listings/{lang}` · `POST …/edits/{e}:validate` · `POST …/edits/{e}:commit` ·
  `DELETE …/edits/{e}`.
- Abrir una edición invalida otra edición abierta del mismo usuario; un cambio en la consola descarta
  la edición; un commit inválido «no tiene efecto».
- Límites (Play Console): título 30, descripción corta 80, descripción completa 4000.

Sin verificar en la documentación (la referencia no los publica): límites de App Store y qué estados
dejan editar la información de la app. Se toman de la spec y se tratan en §7.

## 2. Architecture

```text
features/listing (UI «Textos»)          store_desk_tools (CLI · MCP, solo lectura)
        │                                         │
        ▼                                         ▼
domain/listing_queries ── lee ──► data/apple AscClient · data/google PlayClient ──► tiendas
        │                                 ▲   (lectura + constructores de WriteRequest + send)
        ▼                                 │
domain/listing_service (tier 2) ── planListingChanges / applyListingChanges
        │
        ▼
core/listing_text (modelos, límites, validación — puro)
core/local_data (borradores por app, historial con kind)
```

- **core/listing_text** (interno) — campos, límites, instantánea de una ficha, borrador y
  validación. Puro, sin E/S.
- **data AscClient / PlayClient** (interno, tier 2) — leen la ficha y construyen las peticiones de
  escritura. Sin lógica de negocio (principio 8).
- **domain/listing_queries** (interno) — carga las instantáneas de las tiendas de una app para la UI
  y las herramientas.
- **domain/listing_service** (interno, tier 2) — convierte borrador + instantánea en un plan
  ordenado con pasos omitidos y motivos, y lo ejecuta con relecturas y marcadores.
- **core/local_data** (interno) — guarda los borradores y la entrada de historial «textos».
- **features/listing** (interno) — opción «Textos» de la app: tablas, edición, idiomas, versión,
  Simular, Aplicar, conflictos y resultado.
- **store_desk_tools** (interno) — `texts list` / `texts preview` y `list_texts` / `preview_texts`.
- **App Store Connect, Google Play** (externos).

**Decisión principal:** un único plan ordenado con marcadores. Simular enseña los pasos con
`{versión nueva}` / `{edición}` y Aplicar ejecuta esos mismos pasos, sustituyendo el marcador por el
id que devuelve el paso anterior. Alternativa descartada: dos Aplicar separados (crear versión y
luego textos). Es más simple, pero incumple CA-15 y obliga a Manel a volver a confirmar.

## 3. Interfaces & contracts

```text
core:
ListingField = apple{name, subtitle, description, keywords, promotionalText, whatsNew}
             | google{title, shortDescription, fullDescription}
  - limit(field) -> int ; scope(field) -> appInfo | version | always | google
  - promotionalText: scope always (se edita también en la versión publicada)

ListingSnapshot (por tienda, inmutable)
  apple: appInfo{id, state}, version{id, platform, versionString, state}?,
         locales{locale -> {field -> value, infoLocId?, versionLocId?}}, platforms[]
  google: locales{lang -> {field -> value}}, defaultLanguage

ListingDraft (por app de Store Desk)
  edits{(store, platform?, locale, field) -> {base, value}}
  newLocales{(store, locale) -> copiedFrom?}
  pendingVersion{platform, versionString}?
  - base = valor de la tienda cuando se empezó a editar (para conflictos)

validate(snapshot, draft) -> {cell -> [Error(overLimit|missingRequired)|Warning(dupKeyword|
                                        keywordInNameOrSubtitle|spaceAfterComma)]}
  - cuenta caracteres Unicode (runas), no bytes
  - required nuevo idioma: apple {name, description}; google {title, shortDescription, fullDescription}
isEditable(appInfoState | appVersionState) -> bool   (core; los clientes solo devuelven el estado, principio 8)

data (constructores puros, devuelven WriteRequest):
asc.readListing(appId, platform?) -> AppleListingSnapshot | ApiException
asc.createVersionRequest(appId, platform, versionString)
asc.patchInfoLocRequest(id, attrs) · asc.createInfoLocRequest(appInfoId, locale, attrs)
asc.patchVersionLocRequest(id, attrs) · asc.createVersionLocRequest(versionId|{versión nueva}, locale, attrs)
play.readListings(pkg) -> GoogleListingSnapshot | ApiException
  - abre una edición, lista y la borra en un finally; nunca deja ediciones abiertas
play.insertEditRequest · play.patchListingRequest({edición}, lang, attrs)
play.putListingRequest({edición}, lang, fullListing) · play.validateRequest · play.commitRequest
  - commitRequest lleva siempre ERROR_IF_IN_REVIEW

domain:
planListingChanges(app, snapshots, draft) -> ListingPlan
  ListingPlan{steps[] ordenados, skipped[{cell, reason}], conflicts[]}
  - orden App Store: crear versión → altas de idioma (info y versión) → PATCH
  - orden Google: insertar edición → PUT/PATCH → validate → commit
  - un paso con error de validación va a skipped, no a steps
  - determinista: mismo borrador + mismas instantáneas = mismo plan (CA-5, CA-12)

reconcile(plan, freshSnapshots) -> ListingPlan
  - saca a conflicts todo cambio cuyo base ≠ valor actual de la tienda (CA-9)

applyListingChanges(plan, clients, reread) -> ListingApplyResult
  - solo ejecuta pasos de plan.steps, en orden; sustituye marcadores
  - App Store: tras crear versión, relee sus textos y reconcilia los pasos de versión
    (conflicto = no se envía); si crear versión falla, se omiten todos los pasos de versión
  - App Store: un fallo no detiene los pasos independientes (CA-10)
  - Google: cualquier fallo antes del commit → DELETE de la edición, ningún cambio (CA-11, CA-17)
  - postcondición: devuelve resultado por paso; el llamante actualiza borrador e historial
```

## 4. Data model & flow

- **Archivo local**: `LocalData.listingDrafts: Map<appId, ListingDraft>` (clave JSON
  `listingDrafts`, ausente = vacío) y `LocalData.googleListingCache: Map<appId, {snapshot, readAt}>`
  (clave `googleListingCache`), que la GUI actualiza en cada lectura correcta de Google y que la
  CLI/MCP usan en lugar de leer Google (CA-19). `HistoryEntry.kind` opcional (`texts`; ausente = como hoy) y
  `details` con `{store, locale, field, before, after, ok, message}` por cambio.
- **Quitar app** borra su borrador; **separar** reparte el borrador por tienda
  (`replaceAfterSplit`).
- **Flujo de lectura**: abrir «Textos» → `listing_queries` lee en paralelo las tiendas vinculadas →
  instantáneas en un provider por app → la UI combina instantánea + borrador + validación.
- **Flujo de escritura**: Simular → `reconcile(planListingChanges(...), relectura)` → diálogo con la
  lista. Confirmar → nueva relectura y `reconcile` → `applyListingChanges` → resultado → los pasos
  aplicados salen del borrador; historial `texts` (si falla guardarlo, se avisa y se muestra el
  resultado igual).

## 5. Testing strategy

| CA | Nivel | Qué afirma | Qué se falsea |
|----|-------|------------|---------------|
| CA-1 | unit data + widget | lectura de las dos tiendas → tablas con idiomas | `MockClient` con fixtures |
| CA-2 | unit core | borrador sobrevive a `toJson`/`fromJson` | — |
| CA-3, CA-4, CA-8 | unit core | errores y avisos por celda; omitidos en el plan | — |
| CA-5, CA-12 | unit domain | plan determinista; `apply` envía exactamente `plan.steps` | clientes falsos que registran |
| CA-6, CA-18 | unit data + widget | solo lectura sin info/versión editable; desbloqueo con versión pendiente | fixtures por estado |
| CA-7, CA-15 | unit domain | orden crear versión → textos; marcador sustituido; fallo de alta omite versión | `MockClient` |
| CA-9 | unit domain | `reconcile` saca conflictos antes y después de confirmar | instantáneas distintas |
| CA-10 | unit domain | App Store parcial: resultado por paso | `MockClient` con 409 en un paso |
| CA-11, CA-17 | unit domain | Google: fallo en commit → DELETE de la edición; commit con ERROR_IF_IN_REVIEW | `MockClient` 400 `CHANGES_ALREADY_IN_REVIEW` |
| CA-13 | unit core | archivo antiguo sin claves nuevas carga | fixture JSON antiguo |
| CA-14 | unit data | todas las URLs construidas empiezan por los hosts permitidos | — |
| CA-19 | proceso + unit | CLI/MCP no hacen ninguna petición a Google; usan la caché y su fecha | `MockClient` que falla si se llama a Google |
| CA-16 | unit domain | idioma nuevo en App Store = alta en info y en versión | — |
| widget | widget | app → Textos → editar → Simular → la lista contiene el cambio | providers falsos |
| tools | proceso | `texts list` / `texts preview` y MCP `list_texts` / `preview_texts` | fixture de datos locales |

## 6. Sequencing & dependencies

1. Modelos y validación en `core` (sin dependencias).
2. Borradores en `LocalData` + `HistoryEntry.kind` + quitar/separar (depende de 1).
3. Lectura App Store (depende de 1). 4. Lectura Google (depende de 1). Paralelizables.
5. Constructores de escritura App Store. 6. Constructores Google. Paralelizables, dependen de 3/4.
7. `planListingChanges` + `reconcile` (depende de 1, 5, 6).
8. `applyListingChanges` (depende de 7).
9. UI de lectura y edición (depende de 2, 3, 4).
10. UI de idiomas, versión, Simular, Aplicar, conflictos, resultado e historial (depende de 8, 9).
11. CLI y MCP (depende de 7).
12. `REVIEW.md`, `.rsc/sello-config.json`, `decisions.md` y verificación de cierre.

## 7. Risks & open decisions

1. **Leer Google invalida otras ediciones** de la misma cuenta. *Disparador:* CI usando la misma
   cuenta de servicio. *Impacto:* una subida en curso falla. *Mitigación:* la lectura borra su
   edición al momento; aviso en la pantalla de Google y en la confirmación; `review-after` #5.
2. **Estados editables de App Store sin documentar.** *Impacto:* bloquear de más o de menos.
   *Mitigación:* editable = `PREPARE_FOR_SUBMISSION`, `DEVELOPER_REJECTED`, `REJECTED`,
   `METADATA_REJECTED`, `INVALID_BINARY` (no `WAITING_FOR_REVIEW` ni posteriores), en una sola
   lista de `core`;
   si la tienda rechaza un PATCH, el error se ve (principio 9). Para la info de la app: editable si
   no es la de estado publicado. Primera prueba real en modo Simular + un PATCH confirmado por Manel.
3. **Límites de App Store** no publicados en la API. *Mitigación:* constantes en `core` con la
   fuente; la tienda tiene la última palabra.
4. **Lista de idiomas admitidos** sin endpoint. *Mitigación:* lista fija en `core` para cada tienda,
   con la fecha de comprobación; un idioma no admitido lo rechaza la tienda con su mensaje.
5. **Versión nueva con textos distintos a los esperados.** *Mitigación:* relectura y `reconcile`
   tras crearla (CA-15).
6. **Tamaño del archivo local** con historial de descripciones largas. Aceptado (`review-after` #4).

Aislamiento: `main` está abierto en este proyecto (constitución, principio 11); no se abre rama.

## Tasks
<!-- generated by tasks on 2026-12-02; IDs are stable, do not renumber -->

Cada tarea de código sigue TDD: el test nuevo se ve en rojo antes de implementar y en verde al
terminar. «Pasa» = `flutter test <ruta>` en verde, salvo que se diga otra cosa. Riesgo calculado con
`npx @ericrisco/rsc risk` sobre las rutas previstas; T001 sube `listing_service.dart` a tier 2.

| ID | [P] | Task | Done-check | Depends-on | Trace | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| T001 |  | Add `listing_service.dart` to always-human paths | `REVIEW.md` lo lista; `npx @ericrisco/rsc risk packages/store_desk_core/lib/src/domain/listing_service.dart` → tier 2 | — | CA-5, CA-14 | 1 |
| T002 |  | Implement listing fields, limits, snapshot, draft and validation in core | `test/core/listing_text_test.dart` pasa: límites por campo (runas), avisos de keywords, obligatorios de idioma nuevo, desbloqueo con versión pendiente | T001 | CA-3, CA-4, CA-8, CA-18 | 1 |
| T003 |  | Persist drafts and history kind in local data; handle remove and split | `test/core/local_data_listing_test.dart` pasa: ida y vuelta JSON, fixture antiguo sin claves carga, quitar borra, separar reparte, caché de Google con `readAt`; `test/core` completo verde | T002 | CA-2, CA-13, CA-19 | 1 |
| T004 | [P] | Implement App Store listing read | `test/data/asc_listing_read_test.dart` pasa con fixtures: info publicada+editable, sin versión editable, varias plataformas, 403 → `ApiException` | T002 | CA-1, CA-6, CA-18 | 2 |
| T005 | [P] | Implement Google Play listing read | `test/data/play_listing_read_test.dart` pasa: abre edición, lista, borra la edición también si la lista falla | T002 | CA-1 | 2 |
| T006 |  | Add App Store write request builders | `test/data/asc_listing_requests_test.dart` pasa: cuerpos de crear versión, alta/PATCH de info y versión, marcador `{versión nueva}`, URLs solo de `api.appstoreconnect.apple.com` | T004 | CA-7, CA-14, CA-16 | 2 |
| T007 |  | Add Google Play write request builders | `test/data/play_listing_requests_test.dart` pasa: insert, PATCH, PUT de idioma nuevo, validate, commit con `ERROR_IF_IN_REVIEW`, marcador `{edición}`, URLs solo de `androidpublisher.googleapis.com` | T005 | CA-11, CA-14, CA-17 | 2 |
| T008 |  | Implement `planListingChanges` and `reconcile` | `test/domain/listing_plan_test.dart` pasa: orden de pasos, omitidos con motivo, determinismo, conflictos antes de confirmar, idioma nuevo en info y versión | T003, T006, T007 | CA-3, CA-5, CA-8, CA-9, CA-15, CA-16 | 2 |
| T009 |  | Implement `applyListingChanges` | `test/domain/listing_apply_test.dart` pasa: solo envía `plan.steps`, sustituye marcadores, relectura tras crear versión, fallo de alta omite versión, App Store parcial, Google fallo → DELETE edición, sin cancelar revisión | T008 | CA-5, CA-7, CA-9, CA-10, CA-11, CA-15, CA-17 | 2 |
| T010 |  | Add listing queries and providers | `test/domain/listing_queries_test.dart` pasa: lee las tiendas vinculadas, un fallo de una tienda no tapa la otra, una lectura correcta de Google actualiza la caché | T004, T005 | CA-1 | 1 |
| T011 |  | Build «Textos» read and edit UI | `test/features/listing_page_test.dart` pasa: app → Textos → tablas, contador, aviso de keywords, solo lectura sin versión, borrador marcado, descartar campo/idioma/app, elegir plataforma con varias, Recargar relee; `flutter analyze` 0 avisos | T003, T010 | CA-1, CA-2, CA-4, CA-6, CA-18 | 1 |
| T012 |  | Build add-language, prepare-version, simulate, apply, conflict and result flows | `test/features/listing_apply_flow_test.dart` pasa: editar → Simular lista el cambio; confirmación nombra app, tienda, idiomas, campos; conflicto visible; resultado por cambio; historial `texts`; aviso de ediciones de Google en la confirmación; «Preparar versión» propone el publicado +1 en el último componente | T009, T011 | CA-5, CA-7, CA-8, CA-9, CA-10, CA-15, CA-16 | 1 |
| T013 |  | Add `texts list` / `texts preview` CLI and `list_texts` / `preview_texts` MCP | `cd packages/store_desk_tools && dart test` pasa: misma lista de cambios que `planListingChanges`, ninguna escritura, ninguna petición a Google (caché con fecha o «sin lectura») | T008, T010 | CA-12, CA-19 | 1 |
| T014 |  | All done-checks pass + closing verification | `dart format --set-exit-if-changed lib test packages`, `flutter analyze`, `flutter test` y `dart test` del paquete de herramientas en verde; salida en `02-DOCS/wiki/sdd/verifications/textos-de-ficha-<fecha>.md`; captura de «Textos» como `review-after` | all | all ACs | — |

**T008 — Interfaces**
- Consumes: `ListingSnapshot`, `ListingDraft`, `validate(...)` (T002); constructores de T006/T007.
- Produces: `planListingChanges(app, snapshots, draft) -> ListingPlan{steps, skipped, conflicts}` y
  `reconcile(plan, freshSnapshots) -> ListingPlan`, deterministas.

**T009 — Interfaces**
- Consumes: `ListingPlan` (T008); `AscClient.send`, `PlayClient.send`, lecturas de T004/T005.
- Produces: `applyListingChanges(plan, clients, reread) -> ListingApplyResult{perStep: ok | ApiException | conflict | skipped}`.

**T013 — Interfaces**
- Consumes: `planListingChanges` (T008), `listing_queries` (T010), datos locales con `listingDrafts` (T003).
- Produces: CLI `store_desk texts list --app <id>` / `texts preview --app <id>`; MCP `list_texts{app}` / `preview_texts{app}`; salida = `ListingPlan.toText()`; Google desde `googleListingCache` con su fecha, nunca en directo.

## Review Workload Forecast

| Dimension | Forecast | Why |
| --- | --- | --- |
| Estimated changed lines | 2500–3500 (≈ mitad tests y fixtures) | 13 tareas, dos clientes, dominio nuevo, UI y herramientas |
| Files / areas | ~25: core, data apple/google, domain, features/listing, l10n, tools, fixtures, docs | ver §2 |
| Risk | máximo tier 2; 6 tareas tier 2 (T004–T009) | escriben o leen en las tiendas; tres refuters y revisión humana |
| Suggested delivery | ask-on-risk | supera el presupuesto de 400 líneas; `main` abierto, un commit por tarea; los tier 2 esperan el OK de Manel antes de commit |
