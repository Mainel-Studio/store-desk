---
type: progress
title: Progreso — Descuentos temporales en IAP
topic: sdd
slug: descuentos-temporales
branch: feat/descuentos
---

# Progreso — Descuentos temporales en IAP

> Plan: [../plans/descuentos-temporales.md](../plans/descuentos-temporales.md) · append-only.
> Modelos (pedido de Manel, 2026-11-29): implementadores `developer` en Sonnet (o Haiku en tareas
> mecánicas); revisión y validación de cada tarea en Opus.
> Fallbacks: no existe `02-DOCS/wiki/sdd/config.yaml`; se usan los comandos de la constitución
> (`dart format --set-exit-if-changed lib test`, `flutter analyze`, `flutter test`). `analyze` no
> se ejecutó antes de implementar; la cobertura criterio↔tarea se revisó a mano.

## Decision queue

- **review-after** · T009 — un registro obsoleto o terminado sigue "explicando" sus precios
  normales con fecha, así que esos no aparecen en la lista; crear se niega igualmente con un error
  visible. Forma probablemente irreal. Evidencia: revisión Opus de T009, ronda 3.
- **review-after** · T009 — sin confirmar en Google: (a) si `:deactivate` funciona sobre una oferta
  en `DRAFT`; (b) si el redondeo de Google con `relativeDiscount` coincide con la vista previa cerca
  del precio mínimo. Se comprueba en T011/T014.
- **review-after** · T007 · tier 2 — sin comprobar con datos reales: tras empezar un descuento
  creado por Store Desk, ¿Apple mantiene como manual el precio normal `{E→null}` de los
  territorios que no son el base? Si lo pasa a automático, Retirar se negará siempre ("cambiaron
  fuera de Store Desk"). Se comprueba en T011/T014. Evidencia: revisión Opus de T007, ronda 3.
- **review-after** · constitución 7 — `data/local/local_store.dart` importa `domain/models.dart`
  (ya pasaba antes; T007 añade `AppleDiscountRecord`). Decidir si se enmienda la regla o se mueve.
- **review-after** · T008 · tier 2 — CA-5 está escrito solo para Apple; la lectura de ofertas de
  Google no tiene criterio propio. *Propuesta:* ampliar CA-5 a las dos tiendas ("Given un producto
  con un precio temporal (Apple) o una oferta con descuento (Google)…"). T009 lo prueba ya así.
  Evidencia: revisión de tests de T008, ronda 1.
- **review-after** · T005 · tier 2 — regla CA-7: los territorios con precios con fecha se reenvían
  tal cual y sus filas se omiten (decisions.md, 2026-11-29). Evidencia: spike T001.
- **review-after** · T001 — una oferta de Google en `DRAFT` no bloquea crear otra (CA-2b); Apple en
  horario de verano (PDT) sin comprobar con datos reales.

## Base — 2026-11-29
- base sha: 0dd1785 (tras fusionar main con Fases 2 y 3; +97 tests verdes)

## T001 — 2026-11-29
- status: complete
- evidencia: lecturas reales (solo GET) de Google (`offers`, 2 ofertas) y Apple (`manualPrices` y
  `automaticPrices` de todos los IAP; 11 temporales activos en Demo App). Fixtures en
  `test/fixtures/google/offers_list.json` y `test/fixtures/apple/schedule_temporary_*.json`.
  Respuestas en `## Spike T001` del plan. `kDiscountTimeZone = America/Los_Angeles`.
- review-after: oferta en `DRAFT` no bloquea CA-2b; Apple en horario de verano (PDT) sin comprobar.

## T002–T003 — 2026-11-29
- status: complete
- implementador: `developer` (Sonnet). Revisión: tres refuters Opus (r1) + un revisor Opus (r2).
- red: 337f0ba — 19 tests fallan por aserción (stub). r1: cabee7b — 16 fallan.
- green: 80784d7 y 88ac98b — `flutter test` +138, analyze limpio, formato limpio.
- risk: `rsc risk` dio tier 2 por `.rsc/knowledge-sync.json` (fichero del harness sin commit, fuera
  del diff de la tarea); se aplicó el panel de tres igualmente.
- review: r1 21 reportados → 4 confirmados should-fix (L1 límite con decimales, L2 invariante de
  precio, L3 Google con un país, L4 decimales) → todos arreglados; r2 `VERDICT: pass`, 2 nits
  (guarda `minor <= 0` sin test; desbordamiento con importes absurdos) — no se arreglan.
- controls: tests ✅ build/analyze ✅ seguridad ✅ (sin I/O ni secretos) trazabilidad ✅ (CA-1,
  CA-1b, CA-2).
- spec: corregida la contradicción del día único (review-after).

## T006 — 2026-11-29
- status: complete
- implementador: `developer` (Sonnet). Revisión: un revisor Opus (tier 1).
- red: 47949cf — 12+ tests fallan por aserción (stubs). green: a7e8d16 — `flutter test` +154.
- review: `VERDICT: pass`; comparado con la base de zonas horarias (zoneinfo) en 5.479 días y
  ~181.000 instantes, y con 7 zonas horarias de máquina; 0 discrepancias. 1 nit (sin test con
  entrada no UTC en `todayInDiscountZone`; el código es correcto) — no se arregla.
- controls: tests ✅ analyze ✅ formato ✅ seguridad ✅ (sin I/O ni dependencias) trazabilidad ✅
  (CA-2, CA-3, CA-4).

## T004–T005 — 2026-11-29
- status: complete (pendiente de aprobación humana: tier 2)
- implementador: `developer` (Sonnet). Revisión: tres refuters Opus (r1) + un revisor Opus con las
  tres lentes (r2, r3).
- red: 6a5d4cc — 3 fallan (el temporal activo se reenvía sin `endDate`; el futuro desaparece).
  r1: 2c6c0f7 — 4 fallan. r2: 1dd7683 — 4 fallan.
- green: da114bc (+142), a6ca516 (+197), e3c06f6 (+201).
- review: r1 — corrección y seguridad pass, tests changes-needed → L5 día en UTC en vez de Pacífico,
  L6 inicio pasado reenviado, L7/L8 casos sin test, L9 precios manuales fuera de la lista perdidos;
  r2 — L10 duplicado en territorios fuera de la lista con fecha (introducido por L9); r3 — `VERDICT:
  pass`, 0 hallazgos, 6 mutantes muertos. Todos los hallazgos arreglados.
- comprobación nueva: si un territorio quedara con dos precios con el mismo inicio, no se envía
  nada y se muestra el error (Simular y Aplicar igual).
- controls: tests ✅ analyze ✅ formato ✅ seguridad ✅ trazabilidad ✅ (CA-7, CA-5).
- efecto en datos reales: en los 11 IAP de Demo App con temporal activo, Aplicar precios
  normales no envía nada y explica que se conservan los precios con fecha.

## Aprobación humana — 2026-11-29
- Manel aprueba las tareas tier 2 a partir del resumen de los revisores («Con el resumen»).
  Alcance: T004–T005 (cerrada, ronda 3 sin hallazgos). T008 se fusiona solo si su ronda 3 pasa;
  si no, queda aparcada en la cola de decisiones y no se fusiona.
- Comprobado en `main`: la primera escritura real de Apple (Fase 3) fue en Demo Tiles, que no
  tiene precios temporales; no afectó a los temporales de Demo App.

## T008 — 2026-11-29
- status: complete (tier 2, aprobado por Manel con el resumen)
- implementador: `developer` (Sonnet). Revisión: tres refuters Opus (r1) + un revisor Opus con las
  tres lentes (r2, r3).
- red/green: 10d8d67 → 383378f (+188); r1 17770f8 → 6db2983 (+224); r2 e58e9a3 → 0d84ddb (+243).
- review: r1 — L11 el upsert aceptaba cualquier id (podía reescribir `discount-50`), L12 ids
  deterministas; r2 — L13 la protección contra ids repetidos era opcional; r3 — `VERDICT: pass`,
  4 nits de tests (sin arreglar).
- resultado: Store Desk solo crea y activa ofertas `sd-aaaammdd-pct[-n]` que no existen; retirar
  acepta cualquier oferta; respuestas mal formadas → `ApiException` visible.
- controls: tests ✅ analyze ✅ formato ✅ seguridad ✅ trazabilidad ✅ (CA-4, CA-5, CA-6).

## T007 — 2026-11-29
- status: complete (tier 2; pendiente de aprobación humana para fusionar)
- implementador: `developer` (Sonnet). Revisión: tres refuters Opus (r1) + un revisor Opus con las
  tres lentes (r2, r3).
- red/green: 0c445d1 → 0f5ece4 (+272); r1 e7ffbee → f6e5f59 (+282); r2 db5ceca → 2a97b9d (+291).
- review: r1 — Retirar trataba cualquier precio con fecha como descuento (adelantaba cambios
  programados) → decisiones de Manel: solo se retiran descuentos registrados por Store Desk;
  inicio en Apple como pronto mañana. r2 — L14 el precio posterior no se comprobaba, L15 retirada
  parcial silenciosa → regla todo o nada. r3 — `VERDICT: pass`, 2 nits y 1 pregunta (cola).
- controls: tests ✅ analyze ✅ formato ✅ seguridad ✅ trazabilidad ✅ (CA-3, CA-6, CA-2b, CA-2).
- Aprobación humana de T007 (Manel, 2026-11-30: «Sí, fusiona»).

## T009 — 2026-11-30
- status: complete (tier 1)
- implementador: `developer` (Sonnet). Revisión: un revisor Opus con las tres lentes (r1, r2, r3).
- red/green: 38e836a → bccbc62 (+315); r1 438eefc → 38ad810 (+320); r2 cedefd1 → 05b2f9d (+326).
- review: r1 — resumen de descuentos de consola con entradas equivocadas (fechas al revés, estado
  activo en uno programado), registros obsoletos bloqueando; r2 — descuento fantasma junto a uno de
  Store Desk, guardas sin test; decidido además: todo precio con fecha se muestra, y Retirar solo
  aparece si la retirada simulada funcionaría. r3 — `VERDICT: pass`, 2 nits y 1 pregunta (cola).
- controls: tests ✅ analyze ✅ formato ✅ seguridad ✅ trazabilidad ✅ (CA-2, CA-2b, CA-3, CA-4,
  CA-5, CA-6, CA-8).

## Pausa — 2026-11-30
- T010–T014 en espera (decisión de Manel): otra sesión está rehaciendo en `main` las pantallas y
  los clientes ("apps como centro") sin commit. La interfaz de descuentos se construirá encima de
  esa estructura cuando se fusione. Siguiente paso al reanudar: T010 (envío por tienda, registro
  local de Apple, historial), luego T011 con Manel.

## T010 — 2026-11-30
- status: complete (tier 1)
- implementador: `developer` (Sonnet; test final con Haiku). Revisión: Opus (r1, r2, r3).
- red/green: bed8f4e → bbeeb9a (+386); r1 635d79f → 874e411 (+395); r2 8bd62a0 → 9dafed7; r3
  e214ee4 (solo test, mutante comprobado en rojo).
- review: r1 — L21 un fallo al guardar el registro tiraba los resultados de las tiendas → ahora
  `DiscountApplyOutcome{results, recordError}`; r2 — L22 mensaje de resultado incierto según la
  tienda y no según la acción; r3 — sin defectos, faltaba un test (arreglado como trivial).
- controls: tests ✅ analyze ✅ formato ✅ seguridad ✅ (sin cuerpos ni secretos en historial)
  trazabilidad ✅ (CA-6, CA-9).

## T011 — 2026-11-30

- Estado: completada. Manel aprobó en el chat las tres peticiones simuladas para
  Founder’s Edition de Ikimono, IAP Apple `6828126404` y producto Google
  `edition.founders`, opción de compra `buy`.
- Caso aprobado: 30 % del 2 al 8 de diciembre de 2026, ambos inclusive, en horario
  del Pacífico. Los datos del producto se consultaron en ambas tiendas. El
  simulador preparó el calendario de Apple para 166 territorios y la oferta
  de Google para 172 regiones.
- Fixtures aprobados de T007 (CA-3) y T008 (CA-4), con método, URL y cuerpo íntegros:
  - `test/fixtures/apple/discount_create_founders_approved.json`
  - `test/fixtures/google/discount_create_founders_approved.json`
  - `test/fixtures/google/discount_activate_founders_approved.json`
- Se verificó que los fixtures reproducen exactamente las tres peticiones
  mostradas. La aprobación cubre la simulación. No se envió ninguna de las
  peticiones ni se aplicó el descuento.

## T012 — 2026-11-30

- Estado: completada. Se verificó manualmente el recorrido en la compilación
  de depuración de macOS, desde la ficha del producto hasta **Descuentos**,
  **Nuevo descuento** y **Simular**.
- Google Play, Founder’s Edition de Ikimono: se eligió el 2 de diciembre en
  el selector y se comprobó la vista previa del 30 % en 172 regiones. Simular
  mostró las dos peticiones (`:batchUpdate` y `:activate`). Copiar mostró el
  aviso «Peticiones copiadas». La captura quedó en el chat de verificación.
  Se repitió el recorrido en la compilación final.
- App Store, Supporter Pack de Demo Tiles: se comprobó la vista previa en
  166 territorios y la simulación del `POST /v1/inAppPurchasePriceSchedules`.
  Enter cerró la simulación y Escape descartó el borrador. La ficha de Apple
  de Founder’s Edition seguía bloqueada por su estado tras corregir el
  cliente. Su fixture de T011 se obtuvo con el constructor de peticiones.
- Google Play, Supporter Pack de Demo Tiles: se abrió la confirmación de
  Retirar de la oferta activa y se canceló. El panel siguió mostrándola
  activa. Los tests de interfaz con clientes simulados cubren el diálogo
  con ambas tiendas, la confirmación de Aplicar y el aviso de precios con
  fecha conservados al aplicar precios normales.
- Se corrigieron el desbordamiento de la ficha en la ventana estrecha de
  macOS y la lectura del estado de aprobación de IAP de Apple. Se añadieron
  pruebas de regresión para ambos problemas. Compilación de macOS correcta,
  análisis sin avisos y 421 tests en verde.
- La verificación manual terminó en la simulación o en la cancelación de
  los diálogos. No se escribió ningún cambio en las tiendas.

## T013 — 2026-11-30

- Estado: abierta. Formato y análisis correctos, con 421 tests en verde
  y cobertura sobre `92a7023`.
- Revisión final tier 2 de corrección, seguridad y tests: un hallazgo
  bloqueante y cuatro correcciones requeridas. Veredicto **CHANGES REQUESTED**.
  [Informe de revisión](../reviews/descuentos-temporales.md).
- La revisión se completó sin escrituras en las tiendas.

### Cierre de T013

- Estado: completada. Los cinco hallazgos iniciales se resolvieron. Los
  revisores independientes de corrección, seguridad y tests aprobaron la
  revisión final sin hallazgos abiertos.
- Formato sin cambios en 57 archivos, análisis sin avisos y 430 tests con
  cobertura en verde. Se ejecutó también `flutter analyze --no-pub`.
- Los tres fixtures aprobados de T011 se comprobaron con clientes simulados.
  Los precios de referencia se obtuvieron mediante consultas de solo lectura.
  No se aplicó ni se retiró ningún descuento.
- [Informe de revisión final](../reviews/descuentos-temporales.md).
