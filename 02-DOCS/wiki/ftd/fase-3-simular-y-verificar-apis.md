---
author: Manel Fernandez
branch: main
status: done
---

# Fase 3 — modo Simular y verificación de las APIs

## Intent

Ver las peticiones de escritura exactas antes de enviarlas, y alinear los clientes con la doc oficial
(TAREA.md, Fase 3). Spec aprobada por Manel el 2026-11-29:
[spec](../sdd/specs/fase-3-simular-y-verificar-apis.md).

## Scope

- Dentro: botón Simular con diálogo y Copiar; plan único para Simular y Aplicar; verificación de las
  APIs; tres correcciones de Google.
- Fuera: escrituras reales (solo con el OK de Manel, producto y países); Fase 4.

## Checklist

- [x] Verificar Apple y Google contra la doc oficial — prueba: sección «Evidencia» de la spec.
- [x] Spec escrita, `rsc spec gate` PASS, aprobada por Manel.
- [x] `WriteRequest` y constructores estáticos en los dos clientes; `send` es la única vía de escritura.
- [x] `planChanges` en `pricing_service.dart`; `applyChanges` envía el plan.
- [x] Botón Simular, diálogo y Copiar en `pricing_page.dart`.
- [x] Google: `oneTimeProducts` en list/get; `regionsVersion` de `convertRegionPrices`; respaldo solo 403/404.
- [x] `flutter test` verde, `flutter analyze` limpio, `dart format` limpio.
- [x] Revisión de tres refuters (ver Evidencia).
- [x] Lecturas reales y simulaciones de Apple y Google, hechas por Manel en la app.
- [x] Primera escritura real en Apple (Manel). Google: sin escritura real todavía.

## Evidence

- Tests nuevos: `test/domain/simulate_equals_apply_test.dart` (9: Simular ≡ Aplicar en Apple IAP,
  Apple suscripción, Google one-time, suscripción y legacy; territorio base; ninguna región; texto
  sin tokens), `test/data/play_client_fase3_test.dart` (5: 500/503 sin respaldo, 403 con respaldo,
  ruta `oneTimeProducts`, `regionVersion`), `test/features/simulate_dialog_test.dart` (1: diálogo,
  Copiar y ningún PATCH enviado).
- Revisión tier 2, tres refuters:
  - Corrección: nada importante. Arreglados dos detalles: una `regionVersion` vacía cae a Ajustes, y
    Simular avisa igual que Aplicar si falta la clave (`checkStoreClient`).
  - Seguridad: nada importante. Arreglado: `send` rechaza URLs fuera de la tienda, así el token no
    puede viajar a otro host. Queda anotado: el package de Android va sin codificar en la URL (ya
    era así; el host no cambia).
  - Tests: 35 mutantes, 19 supervivientes. Añadido `test/domain/apply_failures_test.dart`
    (escrituras que fallan, filas no enviadas, copia del producto, host, versión vacía) y
    ajustes en los demás. Segunda pasada: todos muertos salvo 2 del diálogo de error (sin test de
    widget a propósito; la lógica está cubierta en `planChanges` y `checkStoreClient`).
- `flutter test`: «+92: All tests passed!». `flutter analyze`: «No issues found!». Formato: 0 cambiados.
- Lectura real de Google (Manel, 2026-11-29): con la build anterior a la Fase 3 (ruta
  `onetimeproducts` en minúsculas) la carga daba «403 Please migrate to the new publishing API»: la
  lectura nueva fallaba y el respaldo a `inappproducts` lo rechazaba. Con la Fase 3 (`oneTimeProducts`,
  confirmado en el discovery doc de Google) ya no falla. Corrección extra: si el respaldo también
  falla, el error muestra primero el del API nuevo (test en `play_client_fase3_test.dart`).
- Simulación real de Apple (Manel, IAP 1234567890): estructura conforme a la doc (166 precios,
  ids `${priceN}` emparejados, puntos del propio IAP). Destapó que los precios automáticos se
  enviaban como manuales y quedaban congelados. Corregido (enmienda 4 de la spec): `CurrentPrice.
  appleManual` y solo manuales + seleccionados; tests en `asc_client_test.dart`,
  `simulate_equals_apply_test.dart` y `apply_failures_test.dart`.
  - Revisión: seguridad halló que, con un manual y un automático vigentes a la vez en un territorio,
    ganaba el automático y el manual se perdía al escribir; tests halló que después se reenviaba con
    el punto del automático. Regla final: `CurrentPrice.appleManualPointId` guarda el punto del
    precio manual vigente más reciente, y el calendario reenvía ese punto; los territorios sin
    manual vigente no se envían. Tests en `asc_client_edges_test.dart` (empate, lectura → plan con
    FRA, suscripciones nunca manuales). Segunda pasada de mutantes: solo sobrevive qué manual gana
    si hay dos vigentes solapados (no realista; sin test). `flutter test`: +97.
  - Limitación conocida (ya existía): los cambios manuales programados a futuro no se leen, así que
    reemplazar el calendario los cancela.
- Simulación real de Google (Manel, `com.example.demo` / `demo_supporter_pack`):
  `PATCH .../onetimeproducts/...?updateMask=purchaseOptions&regionsVersion.version=2026%2F01`;
  la versión llega de Google, no de Ajustes. Cuerpo completo, `Money` conforme a la doc, monedas y
  decimales correctos (JOD 2,390; KRW 5.700). A vigilar en la primera escritura: el cuerpo lleva
  `state` y `regionsVersion`, de solo lectura; si Google responde 400 por ellos, quitarlos.
- Primera escritura real (historial local de la app, 2026-11-29 12:12): Apple, Demo Tiles ·
  Supporter Pack, 164 territorios cambiados, 0 fallidos (p. ej. MX 49 → 38 MXN, BR 14,90 →
  10,50 BRL, CL 2.990 → 1.790 CLP). Apple aceptó el `POST /v1/inAppPurchasePriceSchedules`, con el
  mismo formato que envía el código actual. Se hizo con la build de las 12:07 (código de la
  Fase 1, antes de Simular y de la enmienda 4): los territorios automáticos no seleccionados se
  enviaron como manuales. Comprobación pendiente: reabrir el producto y ver «0 cambian».
- `rsc risk`: tier 2 (store-writes en los dos clientes y en `pricing_service.dart`).
- Cambio de UI no pedido: el contador «N territorios · M cambian» pasa a `Expanded` con elipsis,
  porque con el botón nuevo la barra se desbordaba en ventanas estrechas (lo destapó el test).

## Next

Fase cerrada (2026-12-08): todo el checklist está hecho y en main. Lo que queda no es de esta fase,
sino del proyecto:

- Primera escritura real en Google, cuando Manel la pida. Propuesta: `demo_supporter_pack`, uno o
  dos países de poco tráfico (p. ej. Islandia y Luxemburgo), y releer el producto después para
  comprobar que solo cambiaron esos. Vigilar si Google responde 400 por `state` y `regionsVersion`.
- Apple: reabrir Demo Tiles · Supporter Pack y comprobar que muestra «0 cambian».
