---
author: Manel Fernandez
branch: claude/project-thread-x573hn
status: in-progress
---
# Rediseño de pantallas (capturas, idioma, copiar y resto)

## Intent

Llevar a la app el rediseño aprobado (maquetas HTML de `Capturas`, `Idioma`, `Copiar`, `Main` y las
demás pantallas). La primera meta es que las capturas de muchos idiomas se revisen de un vistazo:
una matriz con un idioma por fila y el estado de cada dispositivo en las dos tiendas, en vez de ir
idioma a idioma y ranura a ranura. Solo cambia la interfaz: Store Desk nunca envía a revisión ni
publica, y Simular y Aplicar siguen haciendo lo mismo.

## Scope

Dentro:
- Piezas comunes en `lib/src/design_system/`: etiqueta de alcance («Versión 2.4.0» / «Toda la
  ficha»), filtros con contador, estado de casilla (punto y píldora), barra de pendientes y grupo
  plegable.
- Funciones puras de estado de las capturas por casilla y por idioma, calculadas con lo ya leído y
  guardado (`screenshot_status.dart` en `store_desk_core/domain`, junto a `screenshot_service`).
- Pantalla por pantalla, en fases (lista abajo). Todo texto en español e inglés (l10n) y una sola
  columna en anchos estrechos (iOS).

Fuera:
- Cambiar la lógica que planifica o aplica (`planScreenshots`, `applyScreenshots`,
  `listing_service`, `pricing_service`), los clientes de las tiendas, el llavero o los
  entitlements.
- Enviar a revisión o publicar.

## Checklist

- [x] Fase 0: piezas comunes y estado de capturas — prueba: `flutter test
  test/design_system/desk_review_pieces_test.dart test/domain/screenshot_status_test.dart` (6 y 15
  tests en verde).
- [x] Fase 1: «Capturas: todos los idiomas» (matriz de idiomas y dispositivos) — prueba: `flutter
  test test/features/screenshots_panel_test.dart` (10 tests en verde, los 4 de antes con el paso
  por la matriz y 6 nuevos del grupo «matriz de todos los idiomas», también a 390 px de ancho).
- [x] Fase 2: «Capturas: un idioma» — prueba: `flutter test
  test/features/screenshots_panel_test.dart` (15 tests en verde: los 4 del flujo de siempre
  rehechos con los grupos y 5 nuevos del grupo «un idioma», también a 390 px de ancho).
- [x] Fase 3: «Copiar a otros idiomas y selección múltiple» — prueba: `flutter test
  test/domain/screenshot_copy_test.dart test/features/screenshots_panel_test.dart` (6 tests de la
  función pura y 19 de la pantalla, 4 nuevos del grupo «copiar a otros idiomas y selección»,
  también a 390 px).
- [x] Fase 4: «Versiones como centro de la versión» — prueba: `flutter test
  test/domain/version_overview_test.dart test/features/versions_page_test.dart
  test/features/prepare_release_test.dart` (6 tests de las funciones puras; 12 de la pantalla,
  también a 390 px y en la app con «Ir a Textos»; 2 nuevos de las tarjetas en Preparar).
- [x] Fase 5: «Textos» — prueba: `flutter test test/domain/listing_locale_status_test.dart
  test/features/listing_page_test.dart test/features/listing_apply_flow_test.dart
  test/features/draft_import_flow_test.dart test/features/mobile_listing_test.dart
  test/features/mobile_demo_flow_test.dart` (6 tests de las funciones puras; 40 de la pantalla, 7
  nuevos del grupo «tiendas, lista de idiomas e idioma elegido»; uno nuevo a 390 px).
- [x] Fase 6: «Marco de la app: pestañas, barra lateral y Pendiente de aplicar en Resumen» —
  prueba: `flutter test test/domain/pending_drafts_test.dart
  test/features/pending_drafts_card_test.dart` (6 tests de la función pura y 9 de las pantallas,
  también a 390 px en iPhone).
- [x] Fase 7: «Precios» — prueba: `flutter test test/features/pricing_page_test.dart
  test/design_system/desk_review_pieces_test.dart test/features/mobile_pricing_test.dart
  test/features/simulate_dialog_test.dart --exclude-tags golden` (6 tests nuevos de la pantalla,
  también a 390 px; 2 nuevos de las piezas).
- [x] Fase 8: «Historial, Apps y Ajustes con Cuentas» — prueba: `flutter test
  test/domain/history_view_test.dart test/features/history_page_test.dart
  test/features/apps_list_test.dart test/features/accounts_status_test.dart` (4 tests de las
  funciones puras; 6 del Historial, 2 de Apps y 5 de Cuentas, todos con uno a 390 px).
- [x] Fase 9: «Widgets de iOS y macOS» — prueba de la parte Dart: `flutter test
  test/domain/widget_snapshot_test.dart test/widget_bridge_test.dart` (3 tests nuevos del resumen
  y 1 del guardado al cambiar los borradores). **La parte Swift (píldoras, punto de estado y
  «N borradores por aplicar») NO se ha compilado ni ejecutado**: aquí no hay Xcode. Queda en su
  propio commit para poder revertirla sola.

## Evidence

- Fase 0 (2026-12-10): `flutter test test/design_system/desk_review_pieces_test.dart
  test/domain/screenshot_status_test.dart test/l10n_test.dart test/l10n_core_test.dart`: «All
  tests passed!». `flutter analyze`: «No issues found!». `dart format --set-exit-if-changed lib
  test packages`: 0 cambiados.

- Fase 1 (2026-12-10): los 10 tests de `screenshots_panel_test.dart` fallan sin el cambio de
  `screenshots_panel.dart` (comprobado con `git stash`) y pasan con él. Suite completa
  (`flutter test --exclude-tags golden test/all_tests_bundle.dart`): 1756 pasan, 2 omitidos, 0
  fallan (antes 1729). `flutter analyze`: «No issues found!». `dart format`: 0 cambiados.
- Sin verificar: nadie lo ha visto aún en una pantalla real (macOS ni iPhone); solo tests de widget.

- Fase 2 (2026-12-10): con los tests nuevos y sin la vista nueva, 9 de 15 tests de
  `screenshots_panel_test.dart` fallan; con `screenshots_locale_view.dart` y
  `screenshots_library.dart`, «All tests passed!» (15). `flutter analyze`: «No issues found!».
  `dart format --set-exit-if-changed lib test packages`: 0 cambiados.
- Sin verificar: la vista de un idioma solo se ha visto en tests de widget (1400 y 390 px de ancho),
  no en una pantalla real.

- Fase 3 (2026-12-10): `screenshot_copy_test.dart` no compila sin `copyShotsToLocales` y pasa con
  ella (6 tests). Los 4 tests nuevos de `screenshots_panel_test.dart` fallan sin el diálogo ni la
  selección y pasan con ellos (19 en total). Suite completa (`flutter test --exclude-tags golden
  test/all_tests_bundle.dart`): 1771 pasan, 2 omitidos, 0 fallan (antes 1756). `flutter analyze`:
  «No issues found!». `dart format`: 0 cambiados.
- Sin verificar: el diálogo y la barra de selección solo se han visto en tests de widget, no en
  una pantalla real.

- Fase 4 (2026-12-10): `version_overview_test.dart` y `versions_page_test.dart` se escribieron
  antes que el código y no compilaban sin él (faltaban `versionShotsSummary` y
  `openTextsRequestProvider`); con él, «All tests passed!» (6 + 12). `prepare_release_test.dart`
  (5) y `screenshots_panel_test.dart` (19) siguen en verde abriendo desde la pantalla nueva.
  `flutter analyze`: «No issues found!». `dart format`: 0 cambiados.
- Sin verificar: la pantalla nueva de Versiones solo se ha visto en tests de widget (1400 y 390 px
  de ancho), no en una pantalla real; tampoco cuánto tarda leer las capturas de App Store al abrirla
  en una app con muchos idiomas.

- Fase 5 (2026-12-10): `listing_locale_status_test.dart` no compilaba sin las funciones y pasa
  con ellas (6). Con los tests nuevos y la pantalla de antes, 13 de `listing_page_test.dart`
  fallaban; con la pantalla nueva, «All tests passed!» (40). `listing_apply_flow_test.dart`,
  `draft_import_flow_test.dart`, `mobile_listing_test.dart` y `mobile_demo_flow_test.dart` en verde
  tras ajustar 4 tests a la estructura nueva (la etiqueta «Versión x» repite el número; en el
  teléfono la lista va plegada). `flutter analyze`: «No issues found!». `dart format`: 0 cambiados.
- Fases 4 y 5, suite completa (`flutter test --exclude-tags golden test/all_tests_bundle.dart`):
  1787 pasan tras la fase 4 y 1797 tras la 5, 2 omitidos, 0 fallan (antes 1771).
- Sin verificar: Textos solo se ha visto en tests de widget (1400, 390 y 320 px), no en una pantalla
  real.

- Fase 6 (2026-12-10): `pending_drafts_test.dart` no compilaba sin `pendingDrafts` y pasa con ella
  (6). Sin los cambios de `app.dart`, los dos Resúmenes y `providers.dart` (comprobado con
  `git stash`), 6 de los 9 tests de `pending_drafts_card_test.dart` fallan; con ellos, «All tests
  passed!». `overview_page_test`, `all_apps_overview_test`, `apps_flow_test`, `versions_page_test`
  y los de navegación móvil siguen en verde (88). Suite completa (`flutter test --exclude-tags
  golden test/all_tests_bundle.dart`): 1812 pasan, 2 omitidos, 0 fallan (antes 1797). `flutter
  analyze`: «No issues found!». `dart format`: 0 cambiados. Los goldens del Resumen no cambian:
  sus datos no tienen borradores y sin ellos no se pinta nada nuevo.
- Sin verificar: la tarjeta y el punto de la barra lateral solo se han visto en tests de widget
  (1280 y 390 px), no en una pantalla real.

- Fase 7 (2026-12-10): con los tests nuevos y la pantalla de antes, los 6 de
  `pricing_page_test.dart` fallan; con la nueva, «All tests passed!». Siguen en verde
  `product_groups_test`, `mobile_pricing_test`, `simulate_dialog_test` (sin goldens),
  `discounts_ui_test`, `rate_tables_ui_test`, `apply_history_test`, `demo_workspace_test` y
  `mobile_demo_flow_test`. Suite completa (`flutter test --exclude-tags golden
  test/all_tests_bundle.dart`): 1820 pasan, 2 omitidos, 0 fallan (antes 1812). `flutter analyze`:
  «No issues found!». `dart format`: 0 cambiados.
- Goldens que cambian (no se pueden generar en Linux): `pricing-light.png`, `pricing-dark.png`,
  `pricing-narrow-light.png`, `pricing-narrow-dark.png` y `pricing-confirmation.png`, con `flutter
  test --update-goldens --tags golden test/features/simulate_dialog_test.dart` en el Mac.
- Sin verificar: Precios solo se ha visto en tests de widget (1400, 844 × 390, 390 y 217 px), no
  en una pantalla real.

- Fase 8 (2026-12-10): `history_view_test.dart` no compilaba sin las funciones y pasa con ellas
  (4). Sin el cambio de `history_page.dart` (comprobado con `git stash`), los 6 tests de
  `history_page_test.dart` fallan; sin el de `apps_page.dart`, falla el de las píldoras (el de 390
  px vigila que no haya desbordes y pasaba antes). Los 5 de `accounts_status_test.dart` fallaban
  antes de la píldora. Siguen en verde `admob_card_test`, `mcp_card_test`,
  `settings_overview_test`, `report_copy_test`, `rate_tables_ui_test`, `app_smoke_test`,
  `apps_flow_test` y los de navegación móvil (118). Suite completa (`flutter test --exclude-tags
  golden test/all_tests_bundle.dart`): 1837 pasan, 2 omitidos, 0 fallan (antes 1820). `flutter
  analyze`: «No issues found!». `dart format`: 0 cambiados. Ningún golden cambia en esta fase:
  Historial, Apps y Cuentas no salen en ellos.
- Sin verificar: Historial, Apps y Cuentas solo se han visto en tests de widget (1280 y 390 px), no
  en una pantalla real.

- Fase 9 (2026-12-10): `widget_snapshot_test.dart` no compilaba sin `pendingDraftCount` y el test
  del guardado fallaba (se guardaba 1 vez, no 2) sin escuchar los datos locales; los dos pasan con
  el cambio. Suite completa (`flutter test --exclude-tags golden test/all_tests_bundle.dart`): 1841
  pasan, 2 omitidos, 0 fallan (antes 1837). `store_desk_tools` (`dart test`): 50 pasan, 1 omitido.
  `flutter analyze`: «No issues found!». `dart format`: 0 cambiados.
- Sin verificar: el widget en Swift (`StoreDeskWidget.swift`, `WidgetSnapshot.swift`,
  `Localizable.xcstrings`) no se ha compilado ni visto; no hay tests de Swift del widget en el
  repositorio. Se comprueba con `flutter build macos --debug` y `flutter build ios --simulator
  --no-pub` en el Mac y añadiendo el widget pequeño y el mediano.

## Next

Manel compila y prueba en su Mac (app, widgets) y regenera los goldens de Precios.
