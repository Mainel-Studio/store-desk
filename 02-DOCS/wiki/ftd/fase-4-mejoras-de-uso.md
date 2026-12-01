---
author: Manel Fernandez
branch: main
status: done
---

# Fase 4 — mejoras pequeñas de uso

## Intent

Tres mejoras de uso de `TAREA.md`, Fase 4: exportar la tabla a CSV, recordar la última app y el
último producto, y avisar cuando se usa el tipo de cambio de respaldo.

## Scope

- Dentro:
  - **CSV:** botón «Exportar CSV» en la tabla de un producto. Guarda con el diálogo nativo
    (`file_selector`, ya en el proyecto). Un archivo por tienda y producto, con app, producto e ID.
  - **Recordar:** la app y el producto elegidos se guardan en el registro local y se restauran al
    abrir la app.
  - **Aviso:** banda visible en la tabla cuando algún país usa el tipo de cambio de respaldo
    porque la tienda no dio el suyo.
- Fuera: cualquier cambio en las rutas de escritura (`lib/src/data/apple|google`,
  `pricing_service.dart`) y en los entitlements; la lógica nueva va en archivos de dominio propios.
- Formato CSV (no hay muestra de la herramienta web en el repo, así que se fija aquí): UTF-8,
  con BOM (para que Excel en Mac lea los acentos), separador `,`, comillas RFC 4180, punto decimal, una fila por territorio de la tabla. Columnas:
  `store,app,product_name,product_id,store_product_id,base_option,country,iso2,iso3,currency,`
  `current,proposed,proposed_usd,factor,plr,changes,apple_price_point_id,fx_source`.

## Checklist

- [x] CSV: función pura `pricesCsv` con test (columnas, escape de comas y comillas, decimales).
- [x] CSV: botón y diálogo de guardar en la tabla.
- [x] Recordar: `lastAppId` y `lastProductKey` en `LocalData`, guardados al elegir; test de ida y
      vuelta del JSON y de restauración al arrancar.
- [x] Aviso: función pura que lista los países con tipo de cambio de respaldo, con test; banda en
      la tabla.
- [x] `flutter test` verde, `flutter analyze` limpio, `dart format` limpio.
- [x] `rsc risk` y revisión según el tier.

## Evidence

- Archivos: `lib/src/domain/price_table.dart` (nuevo: `fxSourceFor`, `rowsOnFallbackFx`,
  `pricesCsv`, `csvFileName`); `pricing_page.dart` (botón Exportar CSV, banda de aviso);
  `local_store.dart` (`lastAppId`, `lastProductKey`, `withSelection`); `providers.dart`
  (`currentProductKeyProvider`, `selectAppAndProduct`, guardados en fila); `app_editor.dart`.
  Sin cambios en `lib/src/data/apple|google`, `pricing_service.dart` ni entitlements.
- Tests: `test/domain/price_table_test.dart` (origen del cambio igual que `computeRows`, aviso,
  CSV con escape, decimales JOD y BOM, nombre de archivo), `test/domain/remember_selection_test.dart`
  (JSON, JSON antiguo, restaurar al abrir, app borrada, cambio de app, guardados seguidos sin
  solaparse), `simulate_dialog_test.dart` (banda visible con JO y botón Exportar CSV).
- `flutter test`: «+113: All tests passed!». `flutter analyze`: «No issues found!». Formato limpio.
- `rsc risk`: tier 1 → un revisor (refuter-correctness): nada importante. Arreglado lo que proponía:
  guardados del registro local en fila (cada clic en un producto guarda y dos guardados a la vez
  compartían el archivo temporal); USD sin cambio de la tienda no cuenta como respaldo (vale 1);
  BOM en el CSV; nombre de archivo nunca vacío ni oculto.
- Prueba manual (Manel, 2026-11-29): exportó el CSV desde la app; las columnas le sirven.
- Anotado, sin cambiar: al editar una app se olvida el producto elegido (ya era así); los nombres
  que empiezan por `=`, `+`, `-` o `@` no se protegen contra fórmulas de hoja de cálculo (son
  nombres propios de Manel).

## Next

Fase cerrada. Pendiente del proyecto: la primera escritura real (ver Fase 3).
