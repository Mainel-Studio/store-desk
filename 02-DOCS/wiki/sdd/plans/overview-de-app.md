---
type: plan
title: Plan — Overview de la app
description: Plan de estructura del Overview por app — estado de publicación, descargas, ingresos y puntuación por tienda desde fuentes oficiales, con foto local y refresco.
tags: [sdd, plan]
timestamp: 2026-12-03T13:00:00Z
topic: sdd
slug: overview-de-app
status: approved
---

# Plan — Overview de la app

> Spec: [../specs/overview-de-app.md](../specs/overview-de-app.md) · Constitution: [../constitution.md](../constitution.md) · Status: approved (autopiloto)
> Last updated: 2026-12-03 · tras analyze: filas con `Units` < 0 excluidas (M1), «Comprobar» de Apple (M5), done-checks e interfaces de T001/T005/T007/T008 ampliados (M2-M4, M6, L1)

## 0. Global Constraints

- **Solo lectura:** el Overview nunca escribe en las tiendas. En Google solo `POST edits` (abrir),
  `GET edits/{id}/tracks` y `DELETE edits/{id}` (siempre, también si la lectura falla), igual que
  `PlayClient.readListings`. Nunca `:commit`.
- **Hosts permitidos (peticiones nuevas):** `https://api.appstoreconnect.apple.com`,
  `https://itunes.apple.com` (ya usado para iconos), `https://androidpublisher.googleapis.com`,
  `https://storage.googleapis.com`, `https://oauth2.googleapis.com`. Ningún otro.
- **Permiso nuevo de Google:** `https://www.googleapis.com/auth/devstorage.read_only`, pedido con
  la misma cuenta de servicio y solo para leer el bucket de informes. Ruta always-human (tier 2).
- **Sin dependencias nuevas:** gzip y ZIP con `dart:io` (`GZipCodec`, `ZLibDecoder(raw: true)`),
  UTF-16 decodificado a mano. Si hiciera falta una, va a `decisions.md` (principio 2).
- **Errores:** todo fallo de tienda es `ApiException` con tienda, estado HTTP y mensaje; se ve en la
  tarjeta. Nunca un 0 en silencio. 401/403 de informes = «sin permiso», distinto de un error.
- **«Publicada»:** App Store = alguna `appStoreVersion` con `appVersionState` (o el obsoleto
  `appStoreState`) en `READY_FOR_DISTRIBUTION` o `READY_FOR_SALE`, en cualquier plataforma. Google
  Play = la pista `production` tiene una release con estado `completed` o `inProgress`.
- **Descargas:** App Store = suma de `Units` con `Product Type Identifier` ∈ {`1`, `1F`, `1T`,
  `F1`}, `Units` > 0 y `Apple Identifier` = id de la app. Google Play = suma de `Install events` (todas las instalaciones) del informe
  de instalaciones de la app.
- **Ingresos (brutos, US$):** App Store = Σ `Units × Customer Price` por `Customer Currency`, solo
  filas con `Units` > 0 (las devoluciones vienen en negativo y no se restan), de la app (`Apple Identifier` = id) o de sus compras (`Parent Identifier` = SKU de la app).
  Google Play = Σ `Charged Amount` por `Currency of Sale`, filas con `Package ID` = paquete y
  `Financial Status` = `Charged`. Conversión: `importe / fx` con `RateTableVersion.fxFor(moneda)`
  de la tabla que usa la app; moneda sin tipo → se informa aparte, no se suma.
- **Periodo:** 30 días que acaban en el último día con datos de cada tienda (incluido).
- **Puntuación:** App Store = `averageUserRating` y `userRatingCount` de iTunes Lookup con
  `country=us`. Google Play = `Total Average Rating` de la última fila con valor del informe de
  valoraciones; sin número de valoraciones.
- **Refresco:** automático al abrir si la foto tiene más de 60 min (o no hay); manual siempre.
- **Capas:** `features → domain → data | core`. El cálculo (ventanas, sumas, conversión, parseo de
  CSV/TSV) vive en `core`, puro y testeable; los clientes solo piden bytes y los entregan.
- **Commits:** gitmoji + Conventional Commits, sin `Co-Authored-By` de IA.

## 1. Context & constraints

- Criterios que dan forma al diseño: CA-2/CA-3/CA-15 (foto local + refresco por antigüedad),
  CA-4..CA-7 (estados en gris por fuente), CA-8/CA-9 (ventana y conversión), CA-10 (fuentes
  independientes), CA-11 (Google sin ediciones abiertas), CA-14 (cambio de app).
- Constitución: principios 7-9 (capas, clientes sin lógica, `ApiException`), 13 (credenciales solo
  en el llavero; número de vendedor e ID de bucket no son secretos y van en `store_desk.json`), 15
  (auth de Google = tier 2), 16 (fuentes verificadas, enlaces abajo), 17 (errores visibles).
- Decisiones en juego: «solo fuentes oficiales» (2026-12-02); «Publicada» (textos-de-ficha
  T004/T005); datos locales dañados se saltan (2026-12-02); tablas de índices con FX
  (tablas-ppa-fx).
- Fuera de alcance que el diseño no debe tocar: CLI/MCP, gráficas, desglose por país, reseñas,
  vista de todas las apps, cualquier escritura.

Fuentes verificadas (2026-12-03, principio 16):

- Ventas Apple: `GET /v1/salesReports`, filtros obligatorios `frequency`, `reportSubType`,
  `reportType`, `vendorNumber`; respuesta `application/a-gzip` —
  developer.apple.com/documentation/appstoreconnectapi/get-v1-salesreports.
- Columnas del informe resumen — developer.apple.com/help/app-store-connect/reference/reporting/summary-sales-report;
  tipos de producto — developer.apple.com/help/app-store-connect/reference/product-type-identifiers.
- Estados de versión (`appVersionState`; `appStoreState` obsoleto) —
  developer.apple.com/documentation/appstoreconnectapi/appversionstate.
- Las reseñas de App Store Connect no dan media; iTunes Lookup sí (`averageUserRating`,
  `userRatingCount`, por `country`).
- Google: `edits.tracks.list`, estados de release, `edits.delete` —
  developers.google.com/android-publisher/api-ref/rest/v3/edits.tracks.
- Informes de Play Console en Cloud Storage (rutas, columnas, UTF-16, 3-7 días, permisos,
  `devstorage.read_only`) — support.google.com/googleplay/android-developer/answer/6135870;
  `objects.list` / `objects.get?alt=media` — cloud.google.com/storage/docs/json_api/v1/objects.

## 2. Architecture

```text
features/overview  ──watch──▶  overviewProvider(appId)  (AsyncNotifier, familia por app)
   OverviewPage                     │ 1. emite la foto guardada (LocalData.overviews[appId])
   StoreCard ×2                     │ 2. si edad > 60 min o manual → domain.refreshOverview
features/settings (Cuentas)         ▼
   número de vendedor, bucket   domain/overview_service.dart
   + «Comprobar»                    │ por tienda y por fuente, cada una con su try/catch
                                    ▼
                core/overview.dart (puro)          data/ (solo HTTP + bytes)
                 · AppOverview / StoreOverview      · AscClient: appSku, appleVersions(published),
                 · Metric<T> (valor | gris | error)   salesSummary(vendor, día) → bytes|null,
                 · parseAppleSales(tsv)               lookupRating(appId, 'us')
                 · parseUtf16Csv(bytes)             · PlayClient: productionPublished(pkg),
                 · unzipFirst(bytes)                  listReports(bucket, prefix),
                 · window30(días con datos)           downloadReport(bucket, objeto)
                 · sumUsd(importes, tabla)                     │
                 · merge(previa, nueva)                        ▼
                                                 App Store Connect · iTunes · Play · Cloud Storage (EXTERNAL)
```

- `core/overview.dart` (INTERNAL): modelo serializable de la foto y todo el cálculo puro.
- `data/` (INTERNAL): peticiones; ningún cálculo de negocio (principio 8).
- `domain/overview_service.dart` (INTERNAL): orquesta las fuentes, aplica core y fusiona con la
  foto previa; nunca lanza: cada fallo queda dentro de su `Metric`.
- `overviewProvider` (INTERNAL): foto al instante, refresco por antigüedad o manual, guarda.
- UI (INTERNAL): tarjetas, estados en gris, acceso a Ajustes › Cuentas.

**Decisión principal: foto local por app y fuentes independientes.** La pantalla nunca espera a la
red (CA-2) y una fuente que falla no tumba las demás (CA-10). Alternativa descartada: pedir todo
cada vez y cachear en memoria; perdería CA-2 al reabrir la app y CA-3.

## 3. Interfaces & contracts

```text
Metric<T> =
  | Value(T)                         // dato bueno
  | Unavailable(reason)              // gris: notLinked | notPublished | missingVendor |
                                     //       missingBucket | noPermission | noRatings
  | Failed(ApiException, stale: T?)  // error con el mensaje; stale = último valor bueno

StoreOverview {
  store, linked: bool, published: Metric<bool>,
  downloads: Metric<int>, revenue: Metric<Revenue>, rating: Metric<Rating>,
  dataUntil: Date?            // último día con datos (descargas/ingresos)
}
Revenue { usd: double, unconverted: Map<currency, amount> }
Rating  { average: double, count: int? }
AppOverview { appId, apple: StoreOverview, google: StoreOverview, refreshedAt: DateTime }
  toJson / fromJson (fromJson tolera campos ausentes; una entrada dañada se salta)

core (puras):
  window30(lastDay) -> [lastDay-29 … lastDay]
  parseAppleSummary(tsvText) -> rows{appleId, parentId, productType, units, customerPrice, currency, date}
  appleDownloads(rows, appId, window) -> int
  appleRevenue(rows, appId, sku, window) -> Map<currency, amount>
  decodeUtf16Csv(bytes) -> rows (con BOM LE/BE; sin BOM = UTF-8)
  googleInstalls(rows, window) -> (int, lastDay?)
  googleRating(rows) -> Rating?   // última fila con Total Average Rating
  googleRevenue(rows, pkg, window) -> Map<currency, amount>
  unzipEntries(bytes) -> Map<name, bytes>   // método 0 y 8
  sumUsd(Map<currency, amount>, RateTableVersion) -> Revenue
  isStale(refreshedAt, now) -> bool            // > 60 min
  mergeOverview(previous?, fresh) -> AppOverview  // Failed toma stale del Value previo

data (sin lógica):
  AscClient.appSku(appId) -> String
  AscClient.appVersionStates(appId) -> List<String?>
  AscClient.salesSummary(vendor, Date) -> bytes?   // gunzip hecho; 404 → null; 401/403 → ApiException
  AscClient.lookupRating(appId, country) -> (average, count)?
  PlayClient.productionReleaseStatuses(pkg) -> List<String>  // abre, lee tracks, borra SIEMPRE
  PlayClient.listReports(bucket, prefix) -> List<objectName>    // scope devstorage.read_only
  PlayClient.downloadReport(bucket, objectName) -> bytes

domain:
  refreshOverview(app, LocalData, clients, now) -> AppOverview   // nunca lanza

LocalData (+ campos):
  overviews: Map<appId, AppOverview>
  appleVendorNumber: String?, googleReportsBucket: String?
  deleteApp(id) borra overviews[id]; al separar una app, cada parte se queda con su tienda
```

Ajustes › Cuentas: dos campos y un botón «Comprobar» por campo. Apple: pide los resúmenes de los
7 días anteriores; correcto si alguno da 200; si todos dan 404, aviso «sin informes en 7 días:
revisa el número de vendedor» (no se da por bueno); 401/403 → «sin permiso de ventas». Google: `listReports(bucket, 'stats/')` con `maxResults` bajo.

## 4. Data model & flow

1. Elegir app → `AppOption.overview` (primera del enum) → `OverviewPage`.
2. `overviewProvider(appId)` emite `LocalData.overviews[appId]` (o «cargando» si no hay).
3. Si no hay foto o `isStale` → `refreshOverview` en segundo plano:
   - Tienda no enlazada → todo `Unavailable(notLinked)`, sin peticiones (CA-4).
   - Apple: estados de versión → `published`. Si no publicada → cifras `notPublished`.
     Si no hay número de vendedor → descargas e ingresos `missingVendor`. Si hay: busca el último día
     con informe (de ayer hacia atrás, hasta 7 días), pide los 30 días (concurrencia 4), parsea,
     filtra por app/SKU. Puntuación por iTunes Lookup (no necesita vendedor).
   - Google: `productionReleaseStatuses` → `published`. Sin bucket → descargas, ingresos y
     puntuación `missingBucket`. Con bucket: informes del mes del último día y del anterior
     (`stats/installs/installs_<pkg>_<yyyyMM>_overview.csv`, `stats/ratings/ratings_<pkg>_<yyyyMM>_overview.csv`,
     `sales/salesreport_<yyyyMM>.zip`), localizados con `listReports` por prefijo.
   - Ingresos de cada tienda → `sumUsd` con la tabla de la app.
4. `mergeOverview(previa, nueva)` → se guarda en `LocalData.overviews[appId]` → la UI se repinta.
5. Cambio de app: la familia por `appId` aísla cada refresco; la página solo mira la de la app
   elegida (CA-14).

## 5. Testing strategy

| CA | Nivel | Qué afirma | Qué se simula |
| --- | --- | --- | --- |
| CA-1 | widget | Resumen es la primera entrada y la que abre al elegir app | LocalData en memoria |
| CA-2 | widget | con foto guardada se ven las cifras con una fuente que nunca responde | clientes con `Completer` sin completar |
| CA-3 | provider | tras refrescar, LocalData guarda la nueva foto | MockClient |
| CA-4..7 | unit (domain) + widget | cada `Unavailable` correcto y sin peticiones donde no tocan | MockClient que registra peticiones |
| CA-8 | unit (core) | suma exacta de 30 días hasta el último con datos; frontera de mes en Google | fixtures TSV/CSV |
| CA-9 | unit (core) | `sumUsd` con varias monedas y moneda sin tipo aparte | tabla de índices de ejemplo |
| CA-10 | unit (domain) | una fuente con 500 → `Failed` con stale; las otras `Value` | MockClient |
| CA-11 | unit (data) | Google: POST edit, GET tracks, DELETE siempre (también si tracks falla); ningún `:commit` | MockClient |
| CA-12 | widget | «Comprobar» muestra OK o el mensaje de la tienda | clientes falsos |
| CA-13 | widget | botón actualizar dispara refresco y muestra progreso | clientes falsos |
| CA-14 | provider | respuesta tardía de la app A no aparece en B | Completers |
| CA-15 | unit (core) | `isStale` a 59 y 61 min | reloj fijo |
| — | unit (core) | `decodeUtf16Csv` LE/BE/sin BOM; `unzipEntries` métodos 0 y 8; JSON ida y vuelta | bytes construidos en el test |
| — | golden | Overview claro/oscuro con los estados | datos fijos |

Prueba manual contra las tiendas reales en solo lectura, anotada en la verificación.

## 6. Sequencing & dependencies

1. **core**: modelo, parseo, cálculos, `LocalData` (+ JSON, borrar y separar). Sin red.
2. **data Apple**: `appSku`, `appVersionStates`, `salesSummary`, `lookupRating`. (dep. 1 solo por tipos)
3. **data Google** (tier 2): permiso de almacenamiento, `productionReleaseStatuses`, `listReports`,
   `downloadReport`.
4. **domain**: `refreshOverview` (dep. 1-3).
5. **provider**: `overviewProvider` con foto, antigüedad, manual y aislamiento por app (dep. 4).
6. **UI Overview** + `AppOption.overview` primera y por defecto + l10n (dep. 5).
7. **Ajustes › Cuentas**: campos y «Comprobar» (dep. 1-3).
8. **goldens** y prueba manual.

2 y 3 son paralelizables; 6 y 7 también.

## 7. Risks & open decisions

1. **Nombre del fichero de instalaciones de Google** (`_overview.csv` no confirmado en la página).
   *Impacto:* descargas de Google sin datos. *Mitigación:* localizar por prefijo
   `installs_<pkg>_<yyyyMM>_` y preferir `overview`; si no está, sumar el de `country`. Test con
   las dos variantes.
2. **Apple: 404 = «sin ventas ese día» o «aún no publicado»**. *Impacto:* fecha de corte mal.
   *Mitigación:* el último día con datos es el último con informe de la cuenta (cualquier app); si
   ninguno de los 7 últimos días existe, descargas e ingresos 0 con `dataUntil` nulo y aviso.
3. **Coste de 30 peticiones diarias a Apple por refresco.** *Mitigación:* refresco como mucho cada
   hora, concurrencia 4; los días ya leídos no se guardan (fuera de alcance), se acepta el coste.
4. **Clave de Apple sin rol de ventas → 403.** Se muestra «sin permiso» (CA-6). Test dedicado.
5. **Abrir una edición de Google invalida otras de la cuenta** (decisión textos-de-ficha). Igual que
   al leer Textos; se borra siempre. Se acepta en la app de escritorio; la CLI/MCP no lo usan.
6. **El informe de ventas de Google pesa** (todas las apps de la cuenta, un mes). Se descarga una
   vez por refresco; aceptable para uso interno.
7. **Escaparate EE. UU. para la puntuación de Apple** — `review-after` Q3; diferida su elección.

## Tasks
<!-- generated by tasks on 2026-12-03; IDs are stable, do not renumber -->

| ID | [P] | Task | Done-check | Depends-on | Trace | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| T001 |  | Add core overview model and pure calculations | `flutter test test/core/overview_test.dart` green (red first): window30, isStale 59/61, parseAppleSummary + appleDownloads/appleRevenue (filas con `Units` < 0 excluidas), googleRating sin filas → null, decodeUtf16Csv LE/BE/UTF-8, googleInstalls/googleRating/googleRevenue con frontera de mes, unzipEntries 0/8, sumUsd con moneda sin tipo, mergeOverview stale, JSON ida y vuelta | — | CA-8, CA-9, CA-10, CA-15 | 1 |
| T002 |  | Add overview snapshot and account fields to LocalData | `flutter test test/core/local_data_overview_test.dart` green: JSON ida y vuelta de `overviews`, `appleVendorNumber`, `googleReportsBucket`; entrada dañada saltada; `deleteApp` la borra; `splitListingData` reparte por tienda | T001 | CA-3 | 1 |
| T003 | [P] | Add Apple read methods for the overview | `flutter test test/data/asc_overview_test.dart` green: appSku, appVersionStates, salesSummary (gunzip; 404 → null; 403 → ApiException 403), lookupRating (US, ausente → null); token solo a api.appstoreconnect.apple.com, nunca a itunes.apple.com | T001 | CA-5, CA-6 | 2 |
| T004 | [P] | Add Google read methods for the overview | `flutter test test/data/play_overview_test.dart` green: productionReleaseStatuses hace POST edit, GET tracks y DELETE siempre (también si tracks falla), ningún `:commit`; listReports/downloadReport con token de `devstorage.read_only` solo a storage.googleapis.com; nombres de objeto codificados | T001 | CA-7, CA-11 | 2 |
| T005 |  | Implement refreshOverview orchestration | `flutter test test/domain/overview_service_test.dart` green: no enlazada sin peticiones; no publicada → gris; sin vendedor / sin bucket / 403 → Unavailable correcto; 500 en una fuente → Failed con stale y las demás Value; ingresos en US$ con la tabla de la app; sin valoraciones → `Unavailable(noRatings)` | T002, T003, T004 | CA-4, CA-5, CA-6, CA-7, CA-9, CA-10 | 1 |
| T006 |  | Add overviewProvider with snapshot, staleness and manual refresh | `flutter test test/features/overview_provider_test.dart` green: emite la foto sin red, refresca si > 60 min, no si ≤ 60, manual siempre, guarda en LocalData, respuesta de la app A no llega a B | T005 | CA-2, CA-3, CA-13, CA-14, CA-15 | 1 |
| T007 |  | Build Overview page and make it the first, default section | `flutter test test/features/overview_page_test.dart` green: «Resumen» primera del menú y abre al elegir app; tarjetas en cada estado (cargando sin foto, normal con «Datos hasta» y «Actualizado», no enlazada, no publicada, falta acceso con enlace a Cuentas, error con foto antigua, sin valoraciones, monedas sin convertir con aviso); botón actualizar; el enlace a Cuentas y el botón se activan con Tab + Enter; `flutter test` completo sin regresiones | T006 | CA-1, CA-2, CA-4..CA-7, CA-10, CA-13 | 1 |
| T008 | [P] | Add vendor number and reports bucket to Ajustes › Cuentas | `flutter test test/features/settings_overview_test.dart` green: guardar los dos campos; «Comprobar» muestra OK, el aviso de 7 días sin informes o el mensaje de la tienda; campos y botones alcanzables con Tab y activables con Enter | T002, T003, T004 | CA-12 | 1 |
| T009 |  | Add Overview goldens light and dark | `flutter test test/features/overview_golden_test.dart` green con goldens revisados a ojo | T007 | CA-1, CA-4..CA-7 | 1 |
| T010 |  | All done-checks pass + verify green | `dart format --set-exit-if-changed lib test packages`, `flutter analyze lib test` 0 issues, `flutter test` green; prueba manual en solo lectura anotada | all | all | — |

**T001 — Interfaces**
- Produces (en `packages/store_desk_core/lib/src/core/overview.dart`, exportado por `store_desk_core.dart`): `sealed class Metric<T>` con `Value<T>(T value)`, `Unavailable<T>(UnavailableReason reason)`, `Failed<T>({required int status, required String message, T? stale})`; `enum UnavailableReason { notLinked, notPublished, missingVendor, missingBucket, noPermission, noRatings }`; `class Revenue { double usd; Map<String,double> unconverted; }`; `class Rating { double average; int? count; }`; `class StoreOverview { Store store; bool linked; Metric<bool> published; Metric<int> downloads; Metric<Revenue> revenue; Metric<Rating> rating; DateTime? dataUntil; }`; `class AppOverview { String appId; StoreOverview apple; StoreOverview google; DateTime refreshedAt; }` con `toJson`/`fromJson`; funciones puras de §3 del plan con esos nombres.

**T003 — Interfaces**
- Produces en `AscClient`: `Future<String?> appSku(String appId)`, `Future<List<String?>> appVersionStates(String appId)`, `Future<String?> salesSummary(String vendorNumber, DateTime day)` (texto TSV ya descomprimido; `null` en 404), `Future<({double average, int count})?> lookupRating(String appId, {String country = 'us'})`.
- Petición de ventas: `GET /v1/salesReports?filter[frequency]=DAILY&filter[reportType]=SALES&filter[reportSubType]=SUMMARY&filter[version]=1_0&filter[vendorNumber]=<v>&filter[reportDate]=<yyyy-MM-dd>`.

**T004 — Interfaces**
- Produces en `PlayClient`: `Future<List<String>> productionReleaseStatuses(String pkg)`, `Future<List<String>> listReports(String bucket, String prefix)`, `Future<List<int>> downloadReport(String bucket, String object)`.
- URLs: `https://storage.googleapis.com/storage/v1/b/<bucket>/o?prefix=<p>` y `.../o/<objeto codificado>?alt=media`. El bucket debe casar con `^pubsite_prod_[A-Za-z0-9_]+$` o se lanza `ApiException` sin enviar nada.

**T005 — Interfaces**
- Consumes: T001-T004. Produces: `Future<AppOverview> refreshOverview({required LinkedApp app, required LocalData data, required AscClient? asc, required PlayClient? play, required DateTime now, AppOverview? previous})` en `packages/store_desk_core/lib/src/domain/overview_service.dart`; nunca lanza.

**T007 — Interfaces**
- Consumes: `overviewProvider` (T006).
- Produces: `OverviewPage({required LinkedApp app})` en `lib/src/features/overview/overview_page.dart`; `AppOption.overview` primera del enum con etiqueta `navOverview` («Resumen» / «Overview»), icono `Icons.dashboard_outlined` / `Icons.dashboard`.
- Navegación a Cuentas: `openAccountsRequestProvider = StateProvider<int>`; la página lo incrementa y el shell (`app.dart`) lo escucha con `ref.listen` para ir a Ajustes y abrir Cuentas como ya hace `_ConnectionStatus`.
- Al elegir app (`_AppSwitcher.onPicked`) el shell pone `_option = AppOption.overview`.

**T006 — Interfaces**
- Produces: `overviewProvider` = `AsyncNotifierProvider.family<OverviewNotifier, AppOverview?, String>`; `OverviewNotifier.refresh({bool force = false})`; `bool refreshing` visible para la UI.

## Review Workload Forecast

| Dimension | Forecast | Why |
| --- | --- | --- |
| Estimated changed lines | 1.800-2.400 (≈ 55 % tests) | 9 tareas; core y data con fixtures |
| Files / areas | ~16: core (2), data (2), domain (1), providers, features (overview, apps, settings, app shell), l10n (5), tests (8), goldens | |
| Risk | máx. tier 2; 2 tareas tier 2 (T003, T004) | clientes de tienda: panel de tres refuters + revisión humana (principio 15) |
| Suggested delivery | ask-on-risk | por encima de 400 líneas; tier 2 en data |
