---
author: Manel Fernandez
branch: main
status: done
---

# Fase 2 — tests del núcleo

## Intent

Cubrir con tests sin red ni claves reales la lógica que decide precios y lo que se lee de las
tiendas (TAREA.md, Fase 2; constitución principio 5). Hoy las rutas de escritura no tienen ningún test.

## Scope

- Dentro: `PricingEngine.factor`, `nearestPoint`, `googlePrice`; `PlayClient.money` y
  `moneyToDouble`; `computeRows` (Apple y Google); parseo JSON:API de Apple (precios actuales con
  `manualPrices` y `automaticPrices`, puntos con paginación) y de Google (`onetimeproducts`,
  `inappproducts`, `subscriptions`) con `MockClient` y respuestas en `test/fixtures/`.
- Fuera: cambiar código de `lib/` (si un test destapa un bug, se registra y se decide aparte);
  peticiones de escritura (Fase 3, modo Simular); verificar las APIs contra la doc oficial (Fase 3).
- Claves: los clientes firman JWT. Los tests generan una clave EC P-256 y una RSA 2048 temporales con
  `openssl` en cada ejecución; no se versiona ninguna clave.

## Checklist

- [x] `factor`: intensidad 0 y 100, mínimo, máximo, EE. UU. = 1 — prueba: `flutter test`.
- [x] `nearestPoint`: escala logarítmica (caso donde lineal y log difieren), ignora ≤ 0, vacío → null.
- [x] `googlePrice`: d99, d90, n9, r; mínimo oficial; tope de Corea; límite ampliado.
- [x] `money`/`moneyToDouble`: ida y vuelta con 0, 2 y 3 decimales (JOD).
- [x] `computeRows`: Apple y Google con `ProductPricingData` de ejemplo.
- [x] Apple: precios actuales (manual + automático, futuros y terminados fuera) y puntos paginados.
- [x] Google: `onetimeproducts` paginado, respaldo a `inappproducts`, `subscriptions`, precios actuales.
- [x] `flutter test` verde, `flutter analyze` limpio, `dart format` limpio.

## Evidence

- Archivos: `test/core/pricing_engine_test.dart`, `pricing_engine_limits_test.dart`;
  `test/data/play_money_test.dart`, `play_client_test.dart`, `play_client_edges_test.dart`,
  `asc_client_test.dart`, `asc_client_edges_test.dart`; `test/domain/compute_rows_test.dart`,
  `compute_rows_wiring_test.dart`; `test/support/fake_store.dart`; 14 fixtures en `test/fixtures/`.
- Herméticos: `FakeStore` (un `MockClient` que falla ante cualquier petición sin ruta), claves EC
  P-256 y RSA 2048 generadas con `openssl` en un directorio temporal que se borra; sin llavero,
  sin red, sin claves en el repo. Requisito: `openssl` en el PATH.
- `flutter test`: «+64: All tests passed!». `flutter analyze`: «No issues found!».
  `dart format --set-exit-if-changed`: 0 cambiados. `lib/` sin cambios (`git diff --stat lib` vacío).
- Valores esperados calculados a mano desde las reglas (comentarios en cada test). Un fallo inicial
  (tope de Corea) era del test, no del código: el objetivo no superaba el límite; corregido.
- `rsc risk test …`: tier 1 → un revisor (refuter-tests). 102 mutantes en una copia aparte: 34
  sobrevivieron, 17 reales. Añadidos los tests de bordes; re-ejecutados los 16 aplicables: los 16
  KILLED (distancia log en Google, rejilla, d90, unidad en fx 5, tope de Corea exacto, límite
  ampliado exacto, redondeo de `money`, plan base, paginación legacy, `isBase`, tope de Corea en
  `computeRows`, respaldo `kFallbackFx`, fx 0, 404 del calendario manual, precio sin fecha).
- d90: 2,50 BRL → 2,90 es la terminación ,90 más cercana (0,40 frente a 0,60); fijado en test.

### Sin fijar a propósito (para la Fase 3, contra la doc oficial)

- Apple: empate de `startDate` entre precio manual y automático (hoy gana el automático).
- Google: el respaldo a `inappproducts` salta con cualquier error salvo 401 (también 403/500).
- Apple: rama de suscripciones (`subscriptions/{id}/prices`, `pricePoints`) sin test.
- Apple: decimales de precios enteros < 100 y frontera exacta de «hoy» (no hay reloj inyectable).

## Next

Fase cerrada (2026-12-08). En main y en origin. Siguió la Fase 3, modo Simular y verificación de las
APIs. Desde el 2026-12-08 los tests corren en CI (`.github/workflows/tests.yml`).
