---
author: Manel Fernandez
branch: retirar-reexportaciones-core
status: done
---
# Retirar las reexportaciones transitorias de store_desk_core

## Intent

Completar la transición iniciada en [Preparación de descuentos y reglas compartidas](preparacion-descuentos-y-reglas-core.md). Cada consumidor debe importar `package:store_desk_core/store_desk_core.dart`, la entrada pública del paquete.

## Scope

Migrar las referencias de la tabla y retirar los 19 archivos de una línea. El cambio se limita a imports y reexportaciones. Para el adaptador de credenciales, conservar el canal nativo, las claves de cuenta y el comportamiento de los errores.

El inventario cubre las directivas Dart `import` y `export` de `lib/`, `test/` y `packages/`, incluidos imports relativos. Al iniciar la tarea quedaba un consumidor de producción, `lib/src/credential_writer.dart`, y quedaban 42 archivos de pruebas. CLI y MCP ya usan la entrada pública. Las tres reexportaciones sin consumidores detectados son `listing_queries.dart`, `listing_service.dart` y `overview_service.dart`.

| Reexportación en la app | Consumidores |
| --- | --- |
| `lib/src/core/core_text.dart` | `lib/src/credential_writer.dart`, `test/domain/discount_apply_test.dart`, `test/features/discounts_ui_test.dart`, `test/l10n_core_test.dart` |
| `lib/src/core/countries.dart` | `test/core/rate_tables_test.dart`, `test/domain/apple_discount_plan_test.dart`, `test/domain/apply_dated_edges_test.dart`, `test/domain/apply_keeps_discount_test.dart`, `test/domain/compute_rows_wiring_test.dart`, `test/domain/discount_service_test.dart`, `test/domain/price_table_test.dart`, `test/l10n_test.dart` |
| `lib/src/core/discount_engine.dart` | `test/core/discount_engine_test.dart`, `test/domain/apple_discount_plan_test.dart`, `test/domain/demo_discount_contract_test.dart`, `test/domain/discount_service_test.dart` |
| `lib/src/core/keychain.dart` | `lib/src/credential_writer.dart`, `test/data/credential_writer_test.dart`, `test/l10n_core_test.dart` |
| `lib/src/core/pricing_engine.dart` | `test/core/pricing_engine_limits_test.dart`, `test/core/pricing_engine_test.dart`, `test/core/rate_tables_test.dart`, `test/data/asc_client_edges_test.dart`, `test/domain/app_catalog_test.dart`, `test/domain/app_price_plan_test.dart`, `test/domain/apple_discount_plan_test.dart`, `test/domain/apply_dated_edges_test.dart`, `test/domain/apply_failures_test.dart`, `test/domain/apply_keeps_discount_test.dart`, `test/domain/compute_rows_test.dart`, `test/domain/compute_rows_wiring_test.dart`, `test/domain/price_table_test.dart`, `test/domain/rate_table_pricing_test.dart`, `test/domain/simulate_equals_apply_test.dart`, `test/features/rate_tables_ui_test.dart` |
| `lib/src/core/rate_tables.dart` | `test/core/rate_tables_test.dart`, `test/features/rate_tables_ui_test.dart` |
| `lib/src/data/api_exception.dart` | `test/data/app_icon_clients_test.dart`, `test/data/asc_app_price_test.dart`, `test/data/asc_client_test.dart`, `test/data/asc_overview_test.dart`, `test/data/play_client_fase3_test.dart`, `test/data/play_client_test.dart`, `test/data/play_list_apps_test.dart`, `test/data/play_offers_test.dart`, `test/data/play_overview_test.dart`, `test/domain/discount_apply_test.dart`, `test/features/apps_flow_test.dart`, `test/features/discounts_ui_test.dart`, `test/l10n_core_test.dart` |
| `lib/src/data/apple/asc_client.dart` | `test/data/app_icon_clients_test.dart`, `test/data/asc_app_price_test.dart`, `test/data/asc_client_edges_test.dart`, `test/data/asc_client_test.dart`, `test/data/asc_overview_test.dart`, `test/domain/app_price_plan_test.dart`, `test/domain/apple_discount_plan_test.dart`, `test/domain/apply_dated_edges_test.dart`, `test/domain/apply_failures_test.dart`, `test/domain/apply_keeps_discount_test.dart`, `test/domain/demo_discount_contract_test.dart`, `test/domain/simulate_equals_apply_test.dart`, `test/features/app_icons_test.dart`, `test/features/discounts_ui_test.dart`, `test/features/product_groups_test.dart` |
| `lib/src/data/google/play_client.dart` | `test/data/app_icon_clients_test.dart`, `test/data/play_client_edges_test.dart`, `test/data/play_client_fase3_test.dart`, `test/data/play_client_test.dart`, `test/data/play_list_apps_test.dart`, `test/data/play_money_test.dart`, `test/data/play_offers_test.dart`, `test/data/play_overview_test.dart`, `test/domain/apply_failures_test.dart`, `test/domain/demo_discount_contract_test.dart`, `test/domain/discount_service_test.dart`, `test/domain/simulate_equals_apply_test.dart`, `test/features/app_icons_test.dart`, `test/features/apply_history_test.dart`, `test/features/discounts_ui_test.dart`, `test/features/rate_tables_ui_test.dart`, `test/features/simulate_dialog_test.dart` |
| `lib/src/domain/app_catalog.dart` | `test/domain/app_catalog_test.dart`, `test/features/app_icons_test.dart` |
| `lib/src/domain/apple_discount_plan.dart` | `test/domain/apple_discount_plan_test.dart` |
| `lib/src/domain/discount_apply.dart` | `test/domain/demo_discount_contract_test.dart`, `test/domain/discount_apply_test.dart` |
| `lib/src/domain/discount_service.dart` | `test/data/asc_client_test.dart`, `test/domain/app_price_plan_test.dart`, `test/domain/demo_discount_contract_test.dart`, `test/domain/discount_apply_test.dart`, `test/domain/discount_service_test.dart` |
| `lib/src/domain/listing_queries.dart` | Sin referencias en el repositorio |
| `lib/src/domain/listing_service.dart` | Sin referencias en el repositorio |
| `lib/src/domain/models.dart` | `test/core/rate_tables_test.dart`, `test/data/app_icon_clients_test.dart`, `test/data/asc_app_price_test.dart`, `test/data/asc_client_edges_test.dart`, `test/data/asc_client_test.dart`, `test/data/asc_overview_test.dart`, `test/data/play_client_edges_test.dart`, `test/data/play_client_fase3_test.dart`, `test/data/play_client_test.dart`, `test/data/play_list_apps_test.dart`, `test/data/play_offers_test.dart`, `test/data/play_overview_test.dart`, `test/domain/app_catalog_test.dart`, `test/domain/app_price_plan_test.dart`, `test/domain/apple_discount_plan_test.dart`, `test/domain/apply_dated_edges_test.dart`, `test/domain/apply_failures_test.dart`, `test/domain/apply_keeps_discount_test.dart`, `test/domain/compute_rows_test.dart`, `test/domain/compute_rows_wiring_test.dart`, `test/domain/demo_discount_contract_test.dart`, `test/domain/discount_apply_test.dart`, `test/domain/discount_service_test.dart`, `test/domain/price_table_test.dart`, `test/domain/rate_table_pricing_test.dart`, `test/domain/remember_selection_test.dart`, `test/domain/simulate_equals_apply_test.dart`, `test/features/app_icons_test.dart`, `test/features/apply_history_test.dart`, `test/features/apps_flow_test.dart`, `test/features/discounts_ui_test.dart`, `test/features/local_data_notice_test.dart`, `test/features/product_groups_test.dart`, `test/features/rate_tables_ui_test.dart`, `test/features/simulate_dialog_test.dart`, `test/l10n_core_test.dart` |
| `lib/src/domain/overview_service.dart` | Sin referencias en el repositorio |
| `lib/src/domain/price_table.dart` | `test/domain/price_table_test.dart`, `test/domain/rate_table_pricing_test.dart` |
| `lib/src/domain/pricing_service.dart` | `test/data/asc_client_edges_test.dart`, `test/domain/app_price_plan_test.dart`, `test/domain/apple_discount_plan_test.dart`, `test/domain/apply_dated_edges_test.dart`, `test/domain/apply_failures_test.dart`, `test/domain/apply_keeps_discount_test.dart`, `test/domain/compute_rows_test.dart`, `test/domain/compute_rows_wiring_test.dart`, `test/domain/discount_apply_test.dart`, `test/domain/rate_table_pricing_test.dart`, `test/domain/simulate_equals_apply_test.dart` |

## Checklist

- [x] Migrar los consumidores, consolidar imports duplicados y comprobar que ninguna directiva referencia las 19 rutas antiguas.
- [x] Revisar si hay consumidores externos conocidos antes de retirar las rutas.
- [x] Con las reexportaciones aún presentes, ejecutar `flutter analyze --no-pub` y pasar las pruebas focalizadas de credenciales, clientes y pantallas. Usar tiendas simuladas.
- [x] Eliminar las reexportaciones y repetir el análisis. Ejecutar la suite completa con `flutter test --no-pub` desde la raíz. En `packages/store_desk_tools`, ejecutar `dart analyze` y `dart test` para comprobar la CLI y MCP.
- [x] Verificar que el diff se limita a imports, reexportaciones y documentación. Clasificar las rutas retiradas con `rsc risk`, que indica la revisión requerida, antes de aplicar el cambio. Las rutas protegidas de clientes, llavero y servicios de escritura requieren el circuito de revisión que corresponda.

Pruebas focalizadas antes de eliminar los archivos:

| Área | Pruebas que deben pasar |
| --- | --- |
| Canal de credenciales y mensajes | `test/data/credential_writer_test.dart`, `test/l10n_core_test.dart` |
| Clientes de Apple y Google | Directorio `test/data/`, con transporte simulado |
| Planes y protección de envíos | Directorio `test/domain/`, incluidos descuentos y equivalencia de Simular y Aplicar |
| Flujos de pantalla | `test/features/apps_flow_test.dart`, `test/features/discounts_ui_test.dart`, `test/features/listing_apply_flow_test.dart`, `test/features/simulate_dialog_test.dart`, `test/features/apply_history_test.dart` y `test/features/rate_tables_ui_test.dart` |

## Evidence

Inventario del 4 de diciembre de 2026. La migración anterior cerró con 1161 pruebas de Flutter y 27 de CLI y MCP. Esos resultados son la referencia previa. Etapa de migración verificada el 4 de diciembre de 2026. Los 43 archivos Dart cambian solo imports. El rastreo encontró cero consumidores de las 19 reexportaciones, que siguen presentes. `flutter analyze --no-pub` terminó sin incidencias y pasaron 1046 pruebas focalizadas, incluidas las de credenciales, clientes, planes y pantallas. La revisión independiente no encontró hallazgos.

RSC clasificó las rutas de credenciales como tier 2. Esta ficha sirve de entrada para la revisión ASDD antes de integrar o retirar las rutas protegidas. Compilación nativa y escaneo de seguridad sin ejecutar en esta etapa.

Después de la retirada, pasaron 1161 pruebas de Flutter y 27 de CLI y MCP. Ambos análisis estáticos y `git diff --check` salieron limpios. Las 19 rutas ya no existen en el checkout aislado y siguen con cero referencias en el repositorio. El [panel ASDD y la comprobación externa](../sdd/reviews/retirar-reexportaciones-core.md) quedaron registrados.

## Next

Retirada local verificada. La integración de tier 2 queda pendiente de aprobación humana.
