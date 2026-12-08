---
type: verification
title: Verificación — historico-local-metricas — 2026-12-08
description: Veredicto con evidencia del histórico local de cifras y los filtros sin red.
tags: [sdd, verification]
timestamp: 2026-12-08T19:00:00Z
topic: sdd
slug: historico-local-metricas
source_state: f84c857 (dirty: cambios de la rama sin commit todavía)
---

# Verificación — historico-local-metricas — 2026-12-08

## Puerta del stack (config.yaml `testing.commands.verify`)
- `flutter analyze --no-pub` → PASS (sin avisos).
- `dart format --set-exit-if-changed lib test packages/store_desk_core/lib` → PASS (0 cambios).
- `flutter test --no-pub` → 1.329 pasan, 8 fallan. Los 8 fallan igual en `main` (comprobado con `git stash`): 7 goldens de macOS (`all_apps_overview_golden`, `overview_golden`, `simulate_dialog`) por fuentes de Linux, y `local_data_file_test` «si no se puede copiar…», que solo falla como root.

## Criterios de aceptación
- [x] CA1 cambiar de periodo sin red — `test/features/metrics_history_provider_test.dart` («los periodos filtran…»).
- [x] CA2 reabrir lee del disco — idem, segunda apertura sin peticiones.
- [x] CA3 Actualizar pide solo lo que cambia — idem y `test/domain/metrics_sync_test.dart` («Actualizar vuelve a pedir lo provisional…»).
- [x] CA4 histórico completo — `metrics_sync_test.dart` (Apple años/meses; Google todos los meses del bucket).
- [x] CA5 un fallo conserva lo guardado — `metrics_history_test.dart` (merge) y `metrics_sync_test.dart` («un fallo deja sus días…»).
- [x] CA6 valoración al final del periodo — `metrics_history_test.dart` (ratingAt) y `metrics_sync_test.dart` (Google).
- [x] CA7 histórico dañado — `metrics_history_provider_test.dart`.

## Plan de vuelta atrás
- `git revert` del merge. El histórico vive en la copia de informes (`metrics-history`); la versión anterior lo ignora.

## Capas no ejecutadas
- **HERRAMIENTA-AUSENTE** — cuentas reales: no hay claves en este entorno; nada contra App Store Connect ni Play Console.
- **HERRAMIENTA-AUSENTE** — goldens de macOS: solo se pueden comparar en un Mac.
- **NO-APLICA** — escrituras en tiendas: el cambio solo lee.

## Veredicto: PASS en lo que se puede comprobar sin cuentas reales. Falta la prueba con las cuentas de Manel (ver la spec).
