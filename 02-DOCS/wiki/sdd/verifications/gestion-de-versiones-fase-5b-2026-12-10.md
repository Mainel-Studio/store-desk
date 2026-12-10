---
type: verification
title: Verificación — Gestión de versiones, fase 5b (imágenes promocionales)
topic: sdd
slug: gestion-de-versiones-fase-5b-2026-12-10
---

# Verificación — Gestión de versiones, fase 5b (2026-12-10)

> Plan: fase 5b, §11–§14 de [gestion-de-versiones](../plans/gestion-de-versiones.md)

Alcance (Manel, 2026-12-10: «Aprobar, solo imágenes»): cabecera y búsqueda de App Store en la versión
en preparación; gráfico destacado, icono y banner de TV de Google. Sin vídeos. **Nada envía a revisión
ni publica.**

## Comprobaciones ejecutadas

| Qué | Resultado |
|-----|-----------|
| `dart format --set-exit-if-changed lib test packages` | limpio |
| `flutter analyze`; `dart analyze` en core y tools | sin problemas |
| `flutter test --exclude-tags golden` (bundle de CI) | 1.679 pasan, 2 omitidos |
| `dart test` en store_desk_tools | 50 pasan, 1 omitido |

## Tareas

| Tarea | Evidencia |
|-------|-----------|
| T19 ranura con tipo y asset creativo | `test/domain/promo_images_test.dart` (prefijos `HEADER:`/`SEARCH:`, `creative:` en `appleAssets`) |
| T20 lectura | `test/data/screenshots_data_test.dart`: ref data con cabecera y búsqueda (límite 1, `CREATIVE_ASSETS`, nunca obligatorias); colocaciones filtradas por los tres tipos, sin vídeos; Google lee los tipos nuevos |
| T21 plan y aplicación | `test/domain/promo_images_test.dart`: medidas exactas de Google, icono PNG ≤ 1 MB, una por ranura, cabecera subida como creativa aunque ya fuera captura y colocada como `PRODUCT_PAGE_HEADER_ASSET`, «sin cambios» después |
| T22 pantalla | `test/features/screenshots_panel_test.dart`: tipo «Cabecera», aviso de iOS 27, tipo «Gráfico destacado» sin selector de dispositivo, medida mala marcada, Aplicar con la lista exacta de peticiones |
| T23 CLI/MCP | `process_test.dart`, grupo «capturas»: la cabecera sale como `HEADER:IPHONE_TEST` |

## No comprobado

- **Cuentas reales** (tier 2): falta la prueba en el Mac de Manel.
- Que el filtro `filter[placementType]` con varios valores separados por comas funciona contra la API
  real (según el OpenAPI es `style: form, explode: false`).
- Las medidas de cabecera y búsqueda vienen de la ref data en cada lectura; en los tests son de prueba.
