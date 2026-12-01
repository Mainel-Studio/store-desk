---
type: plan
title: Plan — Descuentos temporales en IAP
description: Plan técnico de los descuentos temporales: motor de rebaja, constructores de peticiones por tienda, lectura de descuentos existentes y protección del calendario de Apple.
tags: [sdd, plan, pricing, discounts]
timestamp: 2026-11-29T14:00:00Z
topic: sdd
slug: descuentos-temporales
branch: feat/descuentos
status: approved
---

# Plan — Descuentos temporales en IAP

> Spec: [../specs/descuentos-temporales.md](../specs/descuentos-temporales.md) (approved) ·
> Constitution: [../constitution.md](../constitution.md) v1.0.0 · Status: approved (Manel, 2026-11-29: «Apruebo el plan»)
> Last updated: 2026-11-29

## 0. Global Constraints

- **Capas:** `features → domain → data | core`. `data/` nunca importa `domain/` ni `features/`
  (constitución 7). `AscClient` y `PlayClient` no calculan precios (constitución 8).
- **Errores:** todo fallo de API es `ApiException` con tienda, estado HTTP y mensaje de la tienda;
  nunca se traga (constitución 9).
- **Simular = Aplicar:** las dos usan la misma petición construida; Aplicar solo añade el envío
  (constitución 14). Ninguna escritura real sin OK de Manel que nombre producto, países y fechas.
- **Tests:** todo cambio en `core/`, `domain/`, `data/` con tests sin red (`MockClient`,
  `test/fixtures/`). Un bug se corrige con un test rojo primero (constitución 5–6).
- **Calidad:** `dart format --set-exit-if-changed lib test` y `flutter analyze` sin avisos en cada
  commit (constitución 4). Commits gitmoji (`✨ feat(discounts): …`), autoría humana, sin
  `Co-Authored-By` (constitución 10, 12).
- **Tier 2:** `asc_client.dart` y `play_client.dart` (clase `store-writes` en `rsc risk`) son
  always-human: tres refuters y revisión humana obligatoria (constitución 15, `REVIEW.md`).
- **Reutilizar Fase 3:** `WriteRequest(method, url, body)` sin cabeceras, `send(WriteRequest)` como
  única vía de escritura en cada cliente (rechaza hosts ajenos), `WritePlan`/`PlannedWrite` y el
  diálogo de Simular con Copiar. No se crea un segundo mecanismo.
- **Valores de la spec (decisiones de clarify):** porcentaje entero 1–99, único para todos los
  países · periodo por días completos en una zona horaria fija mostrada en pantalla · fila marcada
  si `|real − pedido| > 5` puntos · un solo descuento programado o activo por producto · reaplicar
  precios normales conserva el descuento sin recalcularlo.
- **Alcance:** solo IAP. Apple: IAP de `inAppPurchasesV2`. Google: productos únicos de la API nueva
  (`googleSource == 'onetime'`). Suscripciones y `inappproducts` antiguos: sin soporte.
- **Hechos de API verificados (2026-11-29):**
  - Apple `InAppPurchasePriceInlineCreate.attributes`: solo `startDate` y `endDate`, tipo `date`,
    opcionales. `InAppPurchasePrice.attributes`: `startDate`, `endDate`, `manual`.
    `POST /v1/inAppPurchasePriceSchedules` exige territorio base. Fuentes:
    [inline create](https://developer.apple.com/tutorials/data/documentation/appstoreconnectapi/inapppurchasepriceinlinecreate.json),
    [price](https://developer.apple.com/tutorials/data/documentation/appstoreconnectapi/inapppurchaseprice.json),
    [POST schedules](https://developer.apple.com/tutorials/data/documentation/appstoreconnectapi/post-v1-inapppurchasepriceschedules.json).
  - Apple (ayuda de ASC): el inicio de un cambio temporal va de hoy al final del año natural
    siguiente; la duración máxima es un año; si incluye el territorio base, Apple no hace ajustes
    automáticos durante ese periodo.
    [Fuente](https://developer.apple.com/help/app-store-connect/manage-in-app-purchases/schedule-price-changes-for-in-app-purchases).
  - Google `OneTimeProductOffer`: `offerId` (minúsculas, números, guiones, ≤ 63), `state`
    (`DRAFT`, `ACTIVE`, `INACTIVE`, `CANCELLED`; solo lectura), `discountedOffer` con `startTime`
    y `endTime` (RFC 3339) y `redemptionLimit` opcional, `regionalPricingAndAvailabilityConfigs[]`
    con `regionCode`, `availability` (`AVAILABLE`) y exactamente uno de `noOverride`,
    `relativeDiscount` (fracción de **descuento**, 0 < x < 1: 0.3 = −30 %), `absoluteDiscount`
    (Money), `free`. El descuento relativo es inválido si el resultado queda bajo el mínimo regional.
  - Google endpoints (base `.../androidpublisher/v3/applications/{pkg}/oneTimeProducts/{productId}/purchaseOptions/{purchaseOptionId}/offers`):
    `GET` lista (paginado), `POST :batchUpdate` (cuerpo `requests[]` con `oneTimeProductOffer`,
    `updateMask`, `regionsVersion.version`, `allowMissing: true` para crear; ≤ 100 por llamada),
    `POST /{offerId}:activate`, `POST /{offerId}:deactivate`.
    [Fuente](https://developers.google.com/android-publisher/api-ref/rest/v3/monetization.onetimeproducts.purchaseOptions.offers).

## 1. Context & constraints

- Criterios que dan forma al diseño: CA-3 y CA-4 (Simular idéntico a Aplicar) obligan a separar
  **construir** la petición de **enviarla**. CA-7 obliga a que la lectura de Apple conserve los
  precios temporales y a que la escritura normal los reenvíe. CA-5 y CA-2b obligan a derivar el
  estado del descuento desde lo que hay en la tienda.
- Código actual que se toca (tras la Fase 3, fusionada en esta rama el 2026-11-29):
  `AscClient.currentPrices` descarta precios futuros y terminados y guarda en
  `CurrentPrice.appleManualPointId` el punto manual vigente **más reciente**. Durante un descuento
  activo, ese punto es el **rebajado**: `planChanges` lo reenviaría con `startDate: null`, y el
  descuento se volvería **permanente**. Con un descuento programado, el temporal futuro no se lee y
  el reemplazo del calendario lo **borra**. `AscClient.iapPricesRequest` solo admite un punto por
  territorio sin fechas. Los tres defectos son los que CA-7 corrige.
- Dependencias de `TAREA.md`: Fases 2 y 3 hechas en `main` (+97 tests). Este plan reutiliza su
  patrón `WriteRequest` + `send` + `WritePlan`; lo que antes era la tarea "crear WriteRequest" ya
  no hace falta.
- Fuera de alcance que el diseño no debe invadir: suscripciones, `inappproducts`, límites de canje,
  descuentos por país, varias ofertas por producto, campañas multi-producto.

## 2. Architecture

```text
features/pricing
  DiscountPanel (lista + estado) ── DiscountDialog (form + tabla previa + Simular/Aplicar)
        │                                   │
        ▼                                   ▼
domain/discount_service ──────────────► core/discount_engine   (puro: rebaja, punto Apple,
  · readDiscounts(product, data)            descuento real, marca ±5, mínimos, días → fechas)
  · preview(product, data, draft)
  · buildCreate / buildRemove  ──► WriteRequest[] (por tienda)
  · send(requests)  ───────────────┐
        │                          │
        ▼                          ▼
data/apple/AscClient           data/google/PlayClient
  · schedule(p) → entradas        · listOffers(pkg, p) → ofertas
    con start/end                 · offerUpsertRequest / activateRequest /
  · scheduleRequest(...)            deactivateRequest  → WriteRequest
    → WriteRequest                · send(WriteRequest)
  · send(WriteRequest)
        │                          │
        ▼                          ▼
  App Store Connect (externo)   Google Play Developer API (externo)
```

- **core/discount_engine** (interno, puro) — dada la fila normal de cada país y el porcentaje,
  calcula el precio objetivo, el punto de Apple o el precio de Google, el descuento real y la marca.
  También convierte días + zona horaria en las fechas de cada tienda.
- **domain/discount_service** (interno) — orquesta: valida el borrador, deriva descuentos existentes
  y su estado, pide a los clientes las peticiones y las envía por tienda, y produce el resultado por
  tienda y la entrada de historial.
- **WriteRequest / WritePlan** (interno, ya existe en `domain/models.dart` y
  `domain/pricing_service.dart`) — la petición construida y el plan que muestra Simular. El
  descuento produce un `WritePlan` por tienda.
- **AscClient / PlayClient** (interno) — añaden lectura de calendario y ofertas, constructores de
  peticiones y un `send` genérico. Sin lógica de precios.
- **features/pricing** (interno) — panel de descuentos del producto y diálogo de creación.

**Decisión principal:** los clientes **construyen** las peticiones como valores (`WriteRequest`) y
un único `send` las envía. Simular pinta la lista; Aplicar llama a `send` con la misma lista.
*Por qué:* es la única forma de que CA-3/CA-4 y el principio 14 se cumplan por construcción y no
por disciplina. *Alternativa descartada:* un flag `dryRun` en cada método de escritura; duplica
ramas en código tier 2 y permite que Simular y Aplicar diverjan.

**Decisión secundaria:** no hay almacén local de descuentos. La tienda es la fuente de verdad.
Apple: todo precio manual con `endDate` es un descuento (también los creados a mano en la consola;
esto resuelve el *área no formulable* de la spec adoptándolos). Google: toda oferta `discountedOffer`
del producto es un descuento; las creadas por Store Desk usan `offerId = sd-<aaaammdd>-<pct>`.
El historial local registra lo aplicado, como hoy.

## 3. Interfaces & contracts

```text
DiscountDraft { percent: int 1..99, startDay: Date, endDay: Date, stores: {apple?, google?} }
  - startDay y endDay incluidos; zona = kDiscountTimeZone (constante única, visible en la UI)

DiscountEngine.validate(draft, today, existing: Discount?) -> ok | DraftError
  DraftError ∈ {endBeforeStart, startInPast, tooLong(>1 año), startTooFar(>fin del año siguiente),
                alreadyHasDiscount}

DiscountEngine.rows(normalRows, percent, store, applePoints?) -> DiscountRow[]
  DiscountRow { iso2, normal: LocalPrice, discounted: LocalPrice, applePointId?, realPercent,
                flagged: bool (|real−percent| > 5), atMinimum: bool }
  - Apple: discounted = nearestPoint(normal × (1 − percent/100)) entre los puntos del territorio,
    nunca ≥ normal (si el más cercano es el normal, se toma el inmediatamente inferior)
  - Google: discounted = normal × (1 − percent/100) redondeado a la unidad facturable; si queda
    bajo el mínimo regional → discounted = mínimo, atMinimum = true

DiscountEngine.storeDates(draft) -> AppleDates { startDate, endDate } | GoogleTimes { startTime, endTime }
  - pendiente de spike T001: formato de `date` de Apple y si `endDate` es inclusivo o exclusivo

Discount { store, startDay, endDay, status: scheduled | active | ended, realPercentRange,
           source: storeDesk | console, ref: (Apple: entradas temporales) | (Google: offerId, state) }
DiscountService.readDiscounts(product, data, today) -> Discount[]

AscClient.schedule(p) -> AppleScheduleEntry[] { iso3, pointId, startDate?, endDate?, manual }
AscClient.scheduleRequest(iapId, baseIso3, entries: AppleScheduleEntry[]) -> WriteRequest  (static)
  - sustituye a iapPricesRequest; iapPricesRequest queda como envoltorio (entradas sin fechas)
    para no romper los tests de la Fase 3
  - precondición: entries contiene el territorio base con startDate = null y endDate = null
  - invariante: incluye TODAS las entradas manuales vigentes y futuras que deban seguir existiendo,
    con sus fechas; una entrada temporal nunca se envía sin sus fechas
AscClient.send(WriteRequest)  (ya existe, Fase 3)

CurrentPrice.appleManualPointId — cambio de contrato:
  - es el punto del precio manual NORMAL (sin endDate) vigente; nunca el de un temporal

PlayClient.listOffers(pkg, p) -> GoogleOffer[] { offerId, state, startTime, endTime, regions }
PlayClient.offerUpsertRequest(pkg, p, offerId, times, regions[], regionsVersion) -> WriteRequest
  - regions[]: { regionCode, relativeDiscount } o { regionCode, absoluteDiscount } (mínimos)
PlayClient.activateRequest(pkg, p, offerId) -> WriteRequest
PlayClient.deactivateRequest(pkg, p, offerId) -> WriteRequest
PlayClient.send(WriteRequest)  (ya existe, Fase 3)

DiscountService.buildCreate(product, data, draft, rows) -> { apple: WriteRequest[], google: WriteRequest[] }
  - Apple: UNA petición de calendario = entradas normales actuales + entradas temporales del descuento
  - Google: upsert (allowMissing) + activate (si T001 confirma que hace falta)
DiscountService.buildRemove(product, data, discount) -> WriteRequest[]
  - Apple: calendario sin las entradas temporales de ese descuento
  - Google: deactivate
DiscountService.send(requests) -> StoreResult { store, ok, error? } por tienda
  - una tienda que falla no deshace la otra (CA-9)

applyChanges (precios normales, existente) — cambio de contrato:
  - el calendario enviado a Apple incluye las entradas temporales vigentes y futuras tal cual (CA-7)
  - la confirmación lista los descuentos que se conservan
```

## 4. Data model & flow

**Entidades**

- `ProductPricingData` gana `appleSchedule: AppleScheduleEntry[]` (todas las entradas, no solo las
  vigentes) y `googleOffers: GoogleOffer[]`. `current` sigue igual.
- `DiscountDraft`, `DiscountRow`, `Discount`, `WriteRequest`, `StoreResult`: nuevos, inmutables.
- `HistoryEntry` reutilizado con `details` de tipo `discount` (`percent`, `startDay`, `endDay`,
  `action: create | remove`). Sin cambio de esquema JSON incompatible.

**Precio normal durante un descuento activo:** `current` devuelve el precio rebajado vigente. El
precio normal de cada territorio se toma de la entrada de `appleSchedule` sin fechas (Apple) o del
precio de la opción de compra (Google).

**Flujo principal** (crear −30 % del 1 al 8 de diciembre en ambas tiendas)

1. El panel carga `ProductPricingData` (con calendario y ofertas) → `readDiscounts` → ninguno.
2. Manel abre el diálogo → `validate(draft)` → ok → `rows(...)` por tienda → tabla previa con
   marcas.
3. Simular → `buildCreate` → se muestran las peticiones (método, ruta, cuerpo) con botón copiar.
4. Aplicar → confirmación con producto, países, fechas y descuento → `send` por tienda.
5. Resultado por tienda → entrada de historial → recarga → `readDiscounts` → "programado".

- Consistencia: Apple es atómico por producto (una sola petición). Google son dos pasos (upsert y
  activate); si falla el segundo, la oferta queda en `DRAFT` y el panel la muestra como "sin
  activar" con opción de reintentar o retirar.
- Migración: ninguna. `store_desk.json` no cambia de forma incompatible.

## 5. Testing strategy

| Criterio | Nivel | Qué afirma | Qué se simula |
| --- | --- | --- | --- |
| CA-1 | unit (core) | tabla con normal, rebajado y real por país, Apple y Google | puntos y precios de ejemplo |
| CA-1b | unit (core) | 30 %: real 24,9 → marcado; 25 y 35 → no; 35,1 → marcado | — |
| CA-2 | unit (core) | cada `DraftError` y el caso válido | `today` inyectado |
| CA-2b | unit (domain) | con descuento programado/activo → `alreadyHasDiscount` | `Discount` de ejemplo |
| CA-3 | contract (data) | cuerpo de Apple = fixture aprobado: base sin fechas + temporales con fechas | `MockClient` captura |
| CA-4 | contract (data) | cuerpo de Google = fixture aprobado: `allowMissing`, `discountedOffer`, `relativeDiscount` | `MockClient` captura |
| CA-3/4 | unit (domain) | Simular y Aplicar usan la misma instancia de petición | cliente falso que registra |
| CA-5 | unit (data+domain) | calendario con temporal futuro, vigente y pasado → 3 estados | fixtures JSON:API |
| CA-6 | contract | retirar Apple quita solo esas entradas; Google llama a `:deactivate` | `MockClient` |
| CA-7 | contract (regresión) | `applyChanges` con temporal existente reenvía la entrada intacta | fixture con temporal; **test rojo primero** |
| CA-8 | unit (domain) | `inappproducts` y suscripciones → tienda deshabilitada con motivo | productos de ejemplo |
| CA-9 | unit (domain) | Apple 422 + Google ok → dos resultados, error con mensaje de la tienda | clientes falsos |
| CA-10 | CI local | format, analyze, test | — |

- Sin tests de widget (la constitución no los exige en `features/`). La UI se valida a mano con el
  boceto de §6.
- Los fixtures de las peticiones (CA-3, CA-4) se aprueban por Manel en T011; hasta entonces
  son provisionales.
- Real, no simulado: solo la prueba final T014, con OK explícito.

## 6. Sequencing & dependencies

Boceto de la UI propuesto (referencia para aprobar con este plan):

```text
┌ Producto: gems_500 · App Store + Google Play ─────────────────────────────┐
│ Descuentos                                         [ + Nuevo descuento ]  │
│  ● Programado  −30 %  1–8 dic 2026 (zona de T001)  Apple · Google   [Retirar] │
└───────────────────────────────────────────────────────────────────────────┘

┌ Nuevo descuento ──────────────────────────────────────────────────────────┐
│ Descuento [ 30 ] %   Desde [ 01/12/2026 ]  Hasta [ 08/12/2026 ]  Zona: ⓘ   │
│ Tiendas  [x] App Store   [x] Google Play   (Google: sin soporte — motivo)  │
│ País       Normal     Con descuento   Real    Tienda                       │
│ España     4,99 €     3,49 €          −30 %   Apple                        │
│ India ⚠    ₹ 99       ₹ 79            −20 %   Apple  (fuera de ±5)         │
│ …                                                                          │
│                              [ Simular ]   [ Aplicar en 2 tiendas ]  Esc   │
└───────────────────────────────────────────────────────────────────────────┘
```

1. **Spike de API** (solo lectura + acción manual de Manel en las consolas) — bloquea todo
   constructor de escritura. Responde: formato de `date`, `endDate` inclusivo o exclusivo, zona
   horaria efectiva, si `POST` de calendario sustituye todo, estado de una oferta nueva de Google
   y si hace falta `:activate`.
2. **Motor puro** (`core/discount_engine`) — sin dependencias, en paralelo con el spike.
3. **Regresión CA-7 en Apple** (lectura del calendario completo + `scheduleRequest` + `planChanges`
   que conserva temporales) — tras el spike. Va antes de crear descuentos porque es el mismo
   calendario y protege lo que ya existe hoy.
4. **Apple: crear y retirar** ∥ **Google: listar, crear, activar, desactivar** — ficheros
   distintos.
5. **Servicio de descuentos** → **UI** → **verify de cierre** → **primera escritura real**.

- Ya no hace falta crear `WriteRequest` ni `send`: los trajo la Fase 3.
- Orden duro: el spike antes de cualquier constructor de escritura (constitución 16). El detalle,
  con done-checks, está en `## Tasks`.

## 7. Risks & open decisions

**Riesgos**

| Riesgo | Disparador | Impacto | Mitigación |
| --- | --- | --- | --- |
| El `POST` de calendario de Apple sustituye todo y se pierden precios | enviar un calendario incompleto | precios reales borrados en producción | T001 lo confirma; el constructor exige base + todas las entradas; test CA-7; tier 2 |
| `endDate` de Apple es exclusivo (o al revés) | descuento acaba un día antes o después | campaña mal fechada | T001 con un caso real; test de `storeDates` |
| Zona horaria distinta entre tiendas | fechas a medianoche en zonas distintas | descuento desfasado unas horas entre tiendas | una sola zona (`kDiscountTimeZone`) fijada en T001 y mostrada en la UI |
| Oferta de Google creada en `DRAFT` y nunca activa | falta `:activate` o falla | descuento no visible en Play | T001 confirma; el panel muestra "sin activar" con reintento |
| Descuento relativo bajo el mínimo regional | precio bajo o divisa débil | Google rechaza la oferta | `absoluteDiscount` hasta el mínimo y fila marcada |
| Temporal en el territorio base congela ajustes automáticos de Apple | descuento incluye el base | otros países no se reajustan por divisa durante el periodo | aviso en la confirmación; aceptable para periodos cortos |
| IAP de Apple no aprobado no admite cambios programados | producto en borrador | error 409/422 | no confirmado en la doc: se deja que la tienda responda y se muestra su mensaje; si T001 lo confirma, se deshabilita antes (CA-8) |
| `regionsVersion` caducado | Google cambia la versión | rechazo de la oferta | reutilizar el valor ya configurado en Ajustes; error visible |

**Decisiones abiertas**

- `kDiscountTimeZone` — se cierra en T001. Propuesta inicial: la zona en la que Apple aplica las
  fechas; si Apple usa la del territorio, se usa Europe/Madrid y se avisa del desfase.
- Límites de Apple (duración máxima un año, inicio hasta el final del año siguiente) — se añaden
  como errores de validación (`tooLong`, `startTooFar`). Es un caso límite nuevo respecto a la spec
  aprobada; se registra en `## Revisions` de la spec al aprobar este plan.
- Activar o no la oferta de Google en la misma acción — se cierra en T001.

## Tasks
<!-- generated by tasks on 2026-11-29; IDs are stable, do not renumber -->

Comandos: `flutter test <ruta>`; cierre: `dart format --set-exit-if-changed lib test && flutter analyze && flutter test`.

| ID | [P] | Task | Done-check | Depends-on | Trace | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| T001 | [P] | Investigar la API con un descuento creado a mano (solo lectura) | Manel crea en cada consola un descuento de prueba; Store Desk solo lee; existen `test/fixtures/apple/schedule_temporary.json` y `test/fixtures/google/offers_list.json`; la sección `## Spike T001` de este plan responde las 6 preguntas (formato de `date`, `endDate` inclusivo, zona horaria, sustitución del calendario, estado de oferta nueva, `:activate`) y fija `kDiscountTimeZone` | — | CA-3, CA-4, CA-5 | 1 |
| T002 | [P] | Escribir los tests rojos del motor de descuentos | `flutter test test/core/discount_engine_test.dart` falla porque `discount_engine.dart` no existe; cubre CA-1, CA-1b (24,9 / 25 / 35 / 35,1), CA-2 (cada `DraftError`) y mínimos de Google | — | CA-1, CA-1b, CA-2 | 1 |
| T003 |  | Implementar `validate` y `rows` en `core/discount_engine` | `flutter test test/core/discount_engine_test.dart` verde | T002 | CA-1, CA-1b, CA-2 | 1 |
| T004 |  | Escribir el test rojo de la regresión CA-7 | `flutter test test/domain/apply_keeps_discount_test.dart` falla en 3 casos: (a) temporal activo → `planChanges` envía el punto rebajado sin fechas; (b) temporal programado → desaparece del calendario; (c) temporal terminado → no se reenvía (este pasa ya) | T001 | CA-7 | 1 |
| T005 |  | Conservar los temporales de Apple al reemplazar el calendario | T004 verde; los 97 tests previos verdes; `appleManualPointId` nunca apunta a un temporal | T004 | CA-7, CA-5 | 2 |
| T006 |  | Implementar `storeDates` (días + zona → fechas de cada tienda) | casos nuevos en `test/core/discount_engine_test.dart` verdes, con el `endDate` inclusivo o exclusivo que fijó T001 | T001, T003 | CA-2, CA-3, CA-4 | 1 |
| T007 | [P] | Construir las peticiones de Apple para crear y retirar un descuento | `flutter test test/domain/apple_discount_plan_test.dart` verde: crear = base sin fechas + temporales con fechas, igual al fixture; retirar = calendario sin esos temporales | T005, T006 | CA-3, CA-6 | 2 |
| T008 | [P] | Leer ofertas de Google y construir upsert, activate y deactivate | `flutter test test/data/play_offers_test.dart` verde: parseo de `offers_list.json`; cuerpo con `allowMissing`, `discountedOffer`, `relativeDiscount` y `absoluteDiscount` en mínimos; rutas `:activate` y `:deactivate` | T001, T006 | CA-4, CA-5, CA-6 | 2 |
| T009 |  | Implementar `readDiscounts`, `buildCreate` y `buildRemove` | `flutter test test/domain/discount_service_test.dart` verde: 3 estados, `alreadyHasDiscount`, tiendas sin soporte con motivo, un `WritePlan` por tienda, Simular y Aplicar con la misma instancia | T007, T008 | CA-2b, CA-3, CA-4, CA-5, CA-8 | 1 |
| T010 |  | Enviar por tienda y registrar en el historial | casos nuevos en `test/domain/discount_apply_test.dart` verdes: Apple 422 + Google ok → dos resultados con el mensaje de la tienda; entrada de historial `discount` con `create`/`remove` | T009 | CA-6, CA-9 | 1 |
| T011 |  | Aprobar las peticiones simuladas con un producto real | Manel ve en Simular las peticiones de Apple y Google para un IAP real y las aprueba en chat; se guardan como fixtures aprobados de T007 y T008 | T009 | CA-3, CA-4 | 1 |
| T012 |  | Construir el panel y el diálogo de descuentos | `flutter analyze` limpio; recorrido manual según el boceto de §6 (crear, Simular, Copiar, confirmar, retirar, Esc/Tab/Enter) con captura en la evidencia; la confirmación de Aplicar precios normales lista los descuentos que se conservan | T010, T011 | CA-1, CA-2, CA-2b, CA-6, CA-7, CA-8, CA-9 | 1 |
| T013 |  | Pasar el verify de cierre y la revisión de tres refuters | `dart format --set-exit-if-changed lib test && flutter analyze && flutter test` sale 0; todos los done-checks marcados; tres refuters sin hallazgos abiertos en T005, T007 y T008 | T012 | CA-10, todos | 2 |
| T014 |  | Hacer la primera escritura real | OK de Manel en chat con producto, países y fechas; captura de cada consola con el precio temporal; entrada en el historial; releer el producto y ver solo ese cambio | T013 | todos | 2 |

**T004 — Interfaces**
- Consumes: `planChanges(...) -> WritePlan` (Fase 3); fixture `schedule_temporary.json` (T001).
- Produces: casos rojos que fijan el contrato de `appleManualPointId` (punto manual normal, nunca temporal).

**T005 — Interfaces**
- Consumes: `AscClient.iapPricesRequest(iapId, baseIso3, Map<iso3, pointId>)` (Fase 3).
- Produces: `AppleScheduleEntry { iso3, pointId, startDate?, endDate? }`;
  `ProductPricingData.appleSchedule: List<AppleScheduleEntry>`;
  `static WriteRequest AscClient.scheduleRequest(String iapId, String baseIso3, List<AppleScheduleEntry> entries)`;
  `iapPricesRequest` delega en `scheduleRequest` con entradas sin fechas.

**T006 — Interfaces**
- Produces: `DiscountEngine.storeDates(DiscountDraft) -> ({String appleStart, String appleEnd, String googleStart, String googleEnd})`
  con los formatos que fijó T001; `const kDiscountTimeZone`.

**T007 — Interfaces**
- Consumes: `scheduleRequest` (T005), `storeDates` (T006), `DiscountRow.applePointId` (T003).
- Produces: `static WriteRequest AscClient.discountScheduleRequest(String iapId, String baseIso3, List<AppleScheduleEntry> keep, List<AppleScheduleEntry> add)`.

**T008 — Interfaces**
- Consumes: `storeDates` (T006), `DiscountRow` (T003), `WriteRequest`, `send` (Fase 3).
- Produces: `PlayClient.listOffers(String pkg, StoreProduct p) -> Future<List<GoogleOffer>>`;
  `GoogleOffer { offerId, state, startTime, endTime, regions: Map<iso2, double relative> }`;
  `static WriteRequest offerUpsertRequest(...)`, `activateRequest(...)`, `deactivateRequest(...)`;
  `offerId = 'sd-<aaaammdd>-<pct>'`.

**T009 — Interfaces**
- Consumes: T003, T005, T007, T008.
- Produces: `readDiscounts(StoreProduct, ProductPricingData, DateTime today) -> List<Discount>`;
  `buildCreate(...) -> Map<Store, WritePlan>`; `buildRemove(...) -> Map<Store, WritePlan>`.

## Review Workload Forecast

| Dimension | Forecast | Why |
| --- | --- | --- |
| Estimated changed lines | 1.300–1.800 (≈ 45 % tests y fixtures) | 14 tareas; motor, dos clientes, servicio, UI |
| Files / areas | ~14: `core/discount_engine`, `asc_client`, `play_client`, `models`, `pricing_service`, `discount_service`, `features/pricing` (2), 4 tests, 3 fixtures | |
| Risk | máx. tier 2; 5 tareas tier 2 (T005, T007, T008, T013, T014) | `store-writes` en los dos clientes: tres refuters y revisión humana |
| Suggested delivery | `ask-on-risk`, en 3 entregas a `main` | supera el presupuesto por defecto de 400 líneas; ver abajo |

Entregas propuestas:
1. **Protección (T001–T005):** arregla CA-7 aunque no se use nunca un descuento. Es un bug real
   de hoy: con un descuento hecho a mano en la consola, Aplicar lo borra o lo vuelve permanente.
   Se fusiona primero.
2. **Constructores y servicio (T006–T011).**
3. **UI y primera escritura (T012–T014).**

## Spike T001

### Google — 2026-11-29 (lectura real, `com.example.demo`)
`GET .../oneTimeProducts/-/purchaseOptions/-/offers?pageSize=100` → 200. Fixture:
`test/fixtures/google/offers_list.json`.
- `demo_supporter_pack` / `legacy-base` tiene **dos** ofertas:
  - `discount-50`: `state: ACTIVE`, `relativeDiscount: 0.5` en las 174 regiones,
    `startTime 2026-11-15T10:00:00Z`, `endTime 2027-02-01T00:00:00Z`.
  - `test` (la creada por Manel para el spike): `state: DRAFT`, `relativeDiscount: 0.2`, solo
    `startTime 2026-11-29T15:00:00Z`, **sin `endTime`**.
- Respuestas:
  - **Una oferta nueva queda en `DRAFT`**: hace falta `:activate` después de crearla.
  - **`endTime` es opcional**: puede existir una oferta sin fin. La lectura lo muestra como
    "sin fecha de fin"; Store Desk siempre envía las dos fechas.
  - Las horas son libres (no medianoche): la lectura conserva el instante exacto.
  - La consola lista todas las regiones de la opción de compra, cada una con `relativeDiscount`.
  - `purchaseOptionId` real: `legacy-base`.
- Consecuencia para CA-2b: `demo_supporter_pack` ya tiene un descuento activo hasta el
  1 de febrero de 2027; Store Desk no dejará crear otro hasta que termine o se retire.
- Una oferta en `DRAFT` cuenta como descuento "sin activar" (no bloquea CA-2b; se puede activar o
  retirar desde el panel). *Suposición tomada, `review-after`.*

### Apple — 2026-11-29 (lectura real, todas las apps)
Barrido de `manualPrices` y `automaticPrices` de todos los IAP. Fixtures:
`test/fixtures/apple/schedule_temporary_manual.json` y `schedule_temporary_automatic.json`
(Demo App, `soundbank.buzz`, id 1234567891).
- **11 IAP de Demo App ya tienen un cambio de precio temporal activo** (los `soundbank.*`
  hasta el 2027-01-31 y `bundle.collection.toy` hasta el 2027-02-01). Demo Tiles no tiene ninguno.
- Forma de un temporal **activo** creado en la consola:
  - `manualPrices`: 175 entradas `startDate: null, endDate: 2027-01-31, manual: true` con el
    precio **rebajado** (USA 0,99) + 1 entrada del territorio base `startDate: 2027-01-31,
    endDate: null` con el precio **normal** (USA 1,99).
  - `automaticPrices`: 174 entradas `startDate: 2027-01-31, endDate: null, manual: false` con el
    precio normal equiparado (ESP 1,99; JPN 300).
  - Es decir: al terminar, solo el territorio base tiene precio manual; el resto vuelve a seguirlo
    de forma automática.
- Respuestas:
  - **Formato de `date`:** `AAAA-MM-DD` (fecha sin hora).
  - **`endDate` es exclusivo:** el temporal acaba el día en que empieza el siguiente precio
    (`endDate` del rebajado = `startDate` del normal). Para "del 1 al 8 de diciembre" se envía
    `startDate 2026-12-01`, `endDate 2026-12-09`.
  - **Zona horaria:** el id del precio codifica el instante (`"ed":1801382400` =
    2027-01-31 08:00 UTC = 00:00 hora del Pacífico, PST). → `kDiscountTimeZone =
    America/Los_Angeles`. Google se envía a esa misma medianoche del Pacífico para alinear las dos
    tiendas. *Pendiente:* comprobar en verano si Apple usa PDT (07:00 UTC); `review-after`.
  - **Un temporal activo se ve como precio vigente sin `startDate`.** El precio normal de cada
    territorio durante el descuento se saca de la entrada futura (manual del base o automática del
    resto), no del precio vigente.
  - Sustitución del calendario: no se ha probado escribiendo (es una escritura). Se mantiene la
    suposición del plan: el `POST` sustituye todo y hay que reenviar todas las entradas.
- **Riesgo real hoy (CA-7):** en esos 11 IAP, Aplicar precios normales desde Store Desk (Fase 3)
  reenviaría el punto rebajado con `startDate: null` y sin `endDate`, y no reenviaría la entrada
  futura del territorio base: **la rebaja se volvería permanente**. Hasta T005, no usar Aplicar
  en IAP de Demo App.
