---
type: progress
title: Progreso — Overview de la app
description: Registro del bucle ASDD de overview-de-app y su cola de decisiones.
tags: [sdd, progress]
timestamp: 2026-12-03T12:30:00Z
topic: sdd
slug: overview-de-app
---

# Progreso — Overview de la app

> Spec: [overview-de-app](../specs/overview-de-app.md) · Modo: autopiloto

## Registro

- 2026-12-03 — `specify`: spec escrita, revisión en frío (5 hallazgos, incorporados), gate PASS.
- 2026-12-03 — `clarify`: sin preguntas que bloqueen; supuestos anotados abajo.
- 2026-12-03 — `plan` + `tasks`: 9 tareas + cierre; T003 y T004 tier 2.
- 2026-12-03 — `analyze`: GATE PASS (6 MEDIUM, 2 LOW, resueltos en plan/tasks).

## T003 — 2026-12-03
- status: complete (pendiente de aprobación humana, tier 2)
- files: packages/store_desk_core/lib/src/data/apple/asc_client.dart, test/data/asc_overview_test.dart
- risk: tier 2 (store-writes path, solo lecturas) — 3 refutadores
- review: ronda 1 → errores tipados de cuerpos ilegibles y 429 probado (f89bc72); ronda 2 → seguridad y corrección limpias, tests: 2 hallazgos (número de reintentos sin fijar, resultado que no es objeto) arreglados en 9064215
- controls: tests ✅ build ✅ security ✅ (sin escrituras, sin credenciales en logs) traceability ✅ (CA-5, CA-6, CA-8, CA-9)
- decision: Q11 (blocking) — aprobación humana tier 2

## T004 — 2026-12-03
- status: complete (pendiente de aprobación humana, tier 2)
- files: packages/store_desk_core/lib/src/data/google/play_client.dart, test/data/play_overview_test.dart
- risk: tier 2 — 3 refutadores
- review: ronda 1 → nombres vacíos/punto rechazados, bordes de edición y paginado cubiertos (b688558); ronda 2 → los tres limpios
- controls: tests ✅ build ✅ security ✅ (bucket con patrón, host fijo, edición siempre borrada, nunca commit) traceability ✅ (CA-5, CA-7, CA-11)
- decision: Q11 (blocking) — aprobación humana tier 2

## T001 — 2026-12-03
- status: complete
- files: packages/store_desk_core/lib/src/core/overview.dart, test/core/overview_test.dart
- risk: tier 1 — 1 revisor: APPROVE WITH NITS; el nit (5xx ayer y 404 el resto) tiene ya su test
- review: ronda 1 → 5 hallazgos arreglados (3ba7310); ronda 2 → 2 should-fix + 1 nit arreglados (07f557c): fecha de datos cuando ninguna cifra trae dato nuevo; prueba de zona horaria saltada y anunciada con TZ=UTC
- controls: tests ✅ (TZ=Europe/Madrid y TZ=UTC) build ✅ security n/a traceability ✅ (CA-8, CA-9, CA-10, CA-15)

## T002 — 2026-12-03
- status: complete
- red: 9 de 10 pruebas de `test/core/local_data_overview_test.dart` fallaban con los campos sin comportamiento
- green: 13/13 tras implementar y cerrar los dos nits de la revisión
- files: packages/store_desk_core/lib/src/core/local_data.dart, packages/store_desk_core/lib/src/core/overview.dart (`StoreOverview.notLinked`), test/core/local_data_overview_test.dart
- risk: tier 1 — 1 revisor: APPROVE WITH NITS; el nit (5xx ayer y 404 el resto) tiene ya su test
- review: 2 reportados → 2 nits (pruebas combinadas de unir y separar con borrador y caché) arreglados
- controls: tests ✅ (1040 en total) build ✅ security n/a traceability ✅ (CA-3)

## T005 — 2026-12-03
- status: complete
- red: las pruebas de `test/domain/overview_service_test.dart` fallaban sin `refreshOverview`
- green: 20/20 tras la ronda 1 y el refactor
- files: packages/store_desk_core/lib/src/domain/overview_service.dart, lib/src/domain/overview_service.dart, packages/store_desk_core/lib/store_desk_core.dart, test/domain/overview_service_test.dart
- risk: tier 1 — 1 revisor: APPROVE WITH NITS; el nit (5xx ayer y 404 el resto) tiene ya su test
- review: ronda 1 → F1-F4 + nits arreglados (915b46a): un fallo del SKU solo afecta a ingresos; la fecha de datos de Google sigue a ingresos si faltan instalaciones; los meses de instalaciones siguen la ventana; sin informes no se pide el SKU (6941a6e)
- controls: tests ✅ build ✅ security ✅ (solo lectura, hosts fijos) traceability ✅ (CA-2, CA-5..CA-11)

## T006 — 2026-12-03
- status: complete
- red: `test/features/overview_provider_test.dart` fallaba sin el proveedor
- green: 14/14
- files: lib/src/features/overview/overview_provider.dart, test/features/overview_provider_test.dart
- risk: tier 1 — 1 revisor: APPROVE WITH NITS; el nit (5xx ayer y 404 el resto) tiene ya su test
- review: ronda 1 → F1-F5 + nits arreglados (ccf929c, 6941a6e): error del refresco visible; temporizador cancelado al desechar; una app borrada no se guarda ni se muestra; refresco ligado a su build
- controls: tests ✅ build ✅ security n/a traceability ✅ (CA-2, CA-15)

## T007 — 2026-12-03
- status: complete
- red: las pruebas de `test/features/overview_page_test.dart` fallaban sin la página; cada arreglo de revisión se probó con un mutante (la prueba falla al quitarlo)
- green: 17/17 (página) y 16/16 (proveedor)
- files: lib/src/features/overview/overview_page.dart, lib/src/features/overview/overview_provider.dart, lib/src/features/apps/app_detail.dart, lib/src/app.dart, lib/src/providers.dart, lib/l10n/*, test/features/overview_page_test.dart, test/support/open_section.dart y 6 pruebas que ahora abren Precios con `openSection`, goldens de precios y ajustes regenerados
- risk: tier 1 — 1 revisor: APPROVE WITH NITS; el nit (5xx ayer y 404 el resto) tiene ya su test
- review: ronda 1 → F1-F6 arreglados (4015096): refresco al volver de Ajustes/Historial y al cambiar el acceso a informes; mensaje del estado de publicación que falla; elegir app en el selector abre Resumen; aviso de moneda también con valor antiguo. Ronda 2 → 2 should-fix arreglados (743cc4b): un refresco forzado que llega durante otro se repite al acabar; prueba de elegir la misma app. Ronda 3 → limpia
- controls: tests ✅ (1119) build ✅ security n/a traceability ✅ (CA-1, CA-2, CA-4..CA-7, CA-10, CA-13, CA-15)

## T008 — 2026-12-03
- status: complete
- red: `test/features/settings_overview_test.dart` y `test/domain/report_access_test.dart` fallaban sin las filas y las comprobaciones
- green: 14/14 y 11/11
- files: lib/src/features/accounts/report_access_row.dart, lib/src/features/accounts/accounts_page.dart, packages/store_desk_core/lib/src/domain/overview_service.dart (normalizar, validar y comprobar), lib/l10n/*, las dos pruebas
- risk: tier 1 — 1 revisor: APPROVE WITH NITS; el nit (5xx ayer y 404 el resto) tiene ya su test
- review: ronda 1 → F1, F2, F4, F5 arreglados (994ae38): validación local antes de guardar o enviar; `gs://` sin distinguir mayúsculas; guardas `mounted`; prueba de Tab que falla si no se llega. F3 (nit: la comprobación de Google pagina todo `stats/installs/`) queda así. Ronda 2 → 1 should-fix + 2 nits arreglados (743cc4b): pruebas de datos que llegan tarde; tocar el campo ya no impide rellenarlo. Ronda 3 → 1 nit arreglado (bd2e092): se quita cualquier carácter de formato invisible (`\p{Cf}`)
- controls: tests ✅ build ✅ security ✅ (no son secretos: van a datos locales, no al llavero; solo lectura) traceability ✅ (CA-11, CA-12)

## T009 — 2026-12-03
- status: complete
- files: test/features/overview_golden_test.dart, test/features/goldens/overview-light.png, test/features/goldens/overview-dark.png
- risk: tier 0 (solo pruebas)
- review: goldens revisados a ojo: Resumen primero; cifras, gris con motivo y enlace a Ajustes › Cuentas; valor antiguo con su error; aviso de moneda; legible en oscuro
- controls: tests ✅ traceability ✅ (CA-1, CA-4..CA-7, CA-10)

## T010 — 2026-12-03
- status: complete salvo la prueba manual
- controls: `dart format --set-exit-if-changed lib test packages` ✅ · `flutter analyze lib test` 0 issues ✅ · `flutter test` 1121 ✅
- prueba manual en solo lectura contra las cuentas reales: **no ejecutada**. Necesita a Manel con la app abierta, el número de vendedor y el ID del bucket. Pasos: abrir una app enlazada en las dos tiendas → Resumen; Ajustes › Cuentas → «Guardar y comprobar» de vendedor y bucket; volver a Resumen y ver las cifras. Solo hace lecturas (principio 14 no aplica)

## Cierre — 2026-12-03
- review: tier 2, 3 refutadores, 2 rondas → APPROVE WITH NITS ([registro](../reviews/overview-de-app.md)); panel registrado sobre 593923b
- controls: format ✅ analyze ✅ tests 1135 ✅; prueba manual no ejecutada
- decision: Q11 (blocking) sigue abierta — aprobación humana tier 2 antes de fusionar

## Prueba manual — 2026-12-03
- Manel probó la app desde la rama con sus cuentas reales (número de vendedor y bucket en Ajustes › Cuentas, Resumen de una app enlazada en las dos tiendas): «Todo bien». Solo lecturas.
- Copia previa de los datos locales: `store_desk.json.bak-antes-resumen-2026-12-03`.
- Q11 sigue abierta hasta que Manel la apruebe.

## Arreglo tras la prueba manual — 2026-12-03
- síntoma: Manel vio error de conectividad con Apple (Resumen y «Guardar y comprobar» del vendedor)
- causa (lectura real, solo lectura): `GET /v1/salesReports` del informe de ayer, aún no publicado, devuelve 500 y no 404; los días anteriores, 200. No era un permiso
- arreglo d34d5a8: `_latestAppleReport` busca hacia atrás y salta los 5xx; el resto de errores llega en el acto; un 5xx dentro de la ventana sigue siendo error
- red: 2 tests reproducían el fallo; green tras el arreglo; 3 mutantes muertos; 1140 tests
- prueba manual repetida: «Sí, funciona» (Manel)
- risk: tier 1 — 1 revisor: APPROVE WITH NITS; el nit (5xx ayer y 404 el resto) tiene ya su test

## Decision queue

- [review-after] Q1 — ingresos = ventas brutas estimadas, no lo que cobra Mainel, spec › Points to clarify, clarify
- [review-after] Q2 — ingresos en US$ con los tipos de la tabla de índices de la app, spec › CA-9, clarify
- [review-after] Q3 — puntuación de App Store del escaparate de EE. UU., spec › Points to clarify, clarify
- [review-after] Q4 — puntuación de Google = Total Average Rating del último día, sin número si no viene, spec › Points to clarify, clarify
- [review-after] Q5 — descargas = primeras descargas / instalaciones de usuario, spec › Points to clarify, clarify
- [review-after] Q6 — refresco automático solo si la foto tiene más de una hora, spec › CA-15, clarify
- [review-after] Q7 — sección «Resumen» en español y «Overview» en inglés, spec › Points to clarify, clarify
- [review-after] Q8 — App Store con varias plataformas: publicada si alguna lo está, cifras sumadas, spec › Points to clarify, clarify
- [review-after] Q9 — boceto de la tarjeta escrito por el agente como referencia, spec › What result they get, specify
- [review-after] Q10 — puntuación de App Store por iTunes Lookup (pública de Apple, ya usada para iconos), plan §0, analyze
- [blocking] Q11 — T003 y T004 (tier 2, lecturas de App Store Connect y Google Play): aprobación humana antes de fusionar. Recomendación: aprobar; panel de 3 limpio en ronda 2. Evidencia: commits 93f4314..9064215, este registro.
