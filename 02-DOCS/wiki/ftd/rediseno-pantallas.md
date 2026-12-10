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
- [ ] Fase 2: «Capturas: un idioma» (detalle rediseñado).
- [ ] Fase 3: «Copiar capturas desde otro idioma» y selección de filas.
- [ ] Fase 4: Textos.
- [ ] Fase 5: Versiones (pantalla principal).
- [ ] Fase 6: Resumen y Apps.
- [ ] Fase 7: Precios.
- [ ] Fase 8: Historial.
- [ ] Fase 9: Ajustes y repaso final.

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

## Next

Fase 2: rediseñar el detalle de un idioma (`Idioma.dc.html`) con los grupos plegables y la lista de
idiomas con su punto de estado.
