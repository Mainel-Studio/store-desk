---
author: Manel Fernandez
branch: claude/project-thread-8s502u
status: in-progress
---
# Importar borrador (textos y capturas desde una carpeta)

## Intent

Preparar en Store Desk una versión con muchos idiomas sin rellenar campo a campo. Caso real:
Sudokuly 1.2.0, 15 idiomas, unos 130 campos de texto y 315 capturas en 45 ranuras. El MCP solo
lee y los datos de la app viven en su contenedor de macOS, así que el borrador solo se puede cargar
desde la propia app. Un botón «Importar borrador…» en Textos lee una carpeta elegida por Manel y
rellena el borrador local de textos y de capturas. No envía nada: luego se revisa, se simula y se
aplica como siempre.

## Scope

Dentro:
- Textos desde un JSON de fichas: `{idioma: {ios_locale, play_locale, ios: {name, subtitle,
  keywords, promo, description, whats_new}, play: {title, short, full}}}`. Los idiomas que la
  tienda aún no tiene se añaden como idiomas nuevos. La base de cada edición es el valor actual de
  la tienda, igual que al escribir a mano.
- Capturas desde `<idioma>/app-store/iphone/`, `<idioma>/app-store/ipad-13/` y
  `<idioma>/google-play/` (PNG o JPEG, por orden de nombre). Cada ranura se sustituye. El grupo de
  App Store se elige por medidas entre los del iPhone o del iPad.
- Resumen antes de guardar y avisos de lo que se salta.

Fuera:
- Banners (gráfico destacado de Play, artes de App Store).
- Notas de versión de Google Play (`play.notes`): van en el borrador de versión, no en Textos.
- Enviar, simular o aplicar: siguen siendo los botones de siempre.

## Checklist

- [x] Lógica pura en `store_desk_core` (`draft_import.dart`) — prueba: tests de idioma nuevo,
  base, campos vacíos, ranuras de Apple por medidas, Google, idioma sin ficha.
- [x] Botón (icono con tooltip, para no desbordar la cabecera a 1050 px) y lectura de carpeta en
  la página Textos — prueba: test de widget con carpeta temporal y selector falso.
- [x] Textos en español e inglés (l10n) — prueba: `flutter gen-l10n` sin errores.
- [x] `flutter analyze` y tests en verde — prueba: salida.
- [ ] `rsc risk` y revisión según el tier.

## Evidence

- `flutter test test/domain/draft_import_test.dart test/features/draft_import_flow_test.dart`:
  10 tests, «All tests passed!» (2026-12-10).
- `flutter analyze lib test packages/store_desk_core`: «No issues found!».
- `flutter test` completo: 1689 pasan, 4 fallan (goldens `overview_golden_test` y
  `simulate_dialog_test`, 0,09 % de píxeles). Fallan igual en `origin/main` sin este cambio
  (comprobado en un worktree aparte), así que no son de esta función.
- Carpeta real de Sudokuly 1.2.0: 15 idiomas, 90 campos de App Store, 45 de Google Play, 105
  capturas de iPhone, 105 de iPad y 105 de Google Play reconocidas.
- `rsc risk`: tier 1, un revisor.

## Next

Revisión de tier 1; después compilar e importar la carpeta de Sudokuly.
