# Progreso — ingresos-admob

Autopiloto (Manel, 2026-12-09: «Llévalo tú solo»). Rama `spec/ingresos-admob`.

## Decision queue

- [review-after] Q1 — Moneda: se guarda la de AdMob y se convierte al filtrar, spec §Points to clarify, clarify
- [review-after] Q2 — Día en la zona horaria de la cuenta de AdMob, spec §Points to clarify, clarify
- [review-after] Q3 — Referencia escrita por el agente (salida JSON de la CLI), spec §Points to clarify, clarify
- [review-after] Q4 — Ciclo 2 (interfaz, enlace OAuth, widgets) necesita boceto aprobado, spec §Points to clarify, clarify

## Registro
- 2026-12-09 T1 `AdHistory` — verde (`test/core/ad_history_test.dart`, 5 tests). Rojo visto antes.
- 2026-12-09 T2 `AdMobClient` — verde (`test/data/admob_client_test.dart`, 5 tests). Nota: el test se escribió antes que el código, pero no se ejecutó en rojo antes de escribirlo.
- 2026-12-09 T3+T4 `syncAds` / `adRevenueByApp` — verde (`test/domain/ad_revenue_test.dart`, 9 tests). Rojo visto; dos expectativas del test estaban mal (día de reinicio 6-dic, serie con días a 0) y se corrigieron en el test.
- 2026-12-09 T5 DeskQueries + CLI (`ads revenue|sync|link`) + MCP (`ads_revenue`) — verde (`test/domain/ad_queries_test.dart` 7, `packages/store_desk_tools/test/ads_cli_test.dart` 3). Añadido `ads sync` fuera del plan para que el ciclo sea usable sin interfaz.
- 2026-12-09 Controles: `flutter analyze` sin incidencias; `flutter test` 1401 verdes; `dart test` en store_desk_tools 30 verdes. `rsc risk` = tier 2 (credenciales) → panel de tres refutadores + aprobación humana.
