---
type: verification
title: Verificación — Gestión de versiones, fase 5 (capturas, solo imágenes)
topic: sdd
slug: gestion-de-versiones-fase-5-2026-12-10
---

# Verificación — Gestión de versiones, fase 5 (2026-12-10)

> Spec: [gestion-de-versiones](../specs/gestion-de-versiones.md) · Plan: fase 5, §7–§10 de
> [gestion-de-versiones](../plans/gestion-de-versiones.md)

Alcance (Manel, 2026-12-10: «Aprobar, solo imágenes»): capturas de App Store (versión editable, por
idioma y grupo de dispositivo) y de Google Play (por idioma y tipo). Sin vídeos, icono, gráfico
destacado ni banners. **Nada envía a revisión ni publica.** No cambian los entitlements.

## Comprobaciones ejecutadas

| Qué | Resultado |
|-----|-----------|
| `dart format --set-exit-if-changed lib test packages` | limpio |
| `flutter analyze` | sin problemas |
| `dart analyze` en store_desk_core y store_desk_tools | sin problemas |
| `flutter test --exclude-tags golden` (bundle de CI) | 1.629 pasan, 2 omitidos |
| `dart test` en store_desk_tools | 37 pasan, 1 omitido |

## Tareas

| Tarea | Evidencia |
|-------|-----------|
| T12 biblioteca y borrador | `test/core/screenshots_test.dart` (cabeceras PNG/JPEG, alfa, JSON, quitar, unir, separar) y `test/data/shot_library_test.dart` (copia con sha256, sin duplicar, rechaza lo que no es imagen, copia cambiada) |
| T13 lectura | `test/data/screenshots_data_test.dart`: ref data, colocaciones, imágenes de Google con la edición siempre borrada |
| T14 comprobación | `test/domain/screenshot_service_test.dart`: medidas exactas, alfa y tamaño de Apple; lados, proporción, alfa y 15 MB de Google |
| T15 peticiones | `test/data/screenshots_data_test.dart`: reserva, PUT sin token solo a `*.apple.com`, commit, colocación, orden, subida de Google |
| T16 plan y aplicación | `test/domain/screenshot_service_test.dart`: éxito en las dos tiendas, ranura sin cambios, sin versión editable, límites, conflicto en App Store y en Google, imagen rechazada al procesar, proceso lento, subida fallida (edición borrada), historial |
| T17 pantalla | `test/features/screenshots_panel_test.dart`: añadir imágenes (y rechazar un .txt), ranura de App Store, reordenar, «Usar las de App Store» en Google, Simular sin enviar, Cancelar sin enviar, Aplicar con la lista exacta de peticiones, historial y borrador vacío; medida mala que bloquea sin pedir confirmación |
| T18 CLI/MCP | `packages/store_desk_tools/test/process_test.dart`, grupo «capturas»: misma salida en CLI y MCP, sin tocar Google |

## No comprobado

- **Cuentas reales**: falta que Manel lo pruebe en su Mac (escritura real, tier 2, principio 14).
  Sugerencia: una app y un idioma que no importen, primero App Store con una versión en preparación.
- La forma exacta de las respuestas de la App Asset Library sale de la documentación y del OpenAPI
  4.6.1 (enlaces en el plan, §7); no se ha probado contra la API.
- Las miniaturas de lo que ya está en las tiendas (URL públicas) no se prueban en los tests.
