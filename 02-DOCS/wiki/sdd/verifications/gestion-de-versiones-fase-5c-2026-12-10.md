---
type: verification
title: Verificación — Gestión de versiones, fase 5c (lotes, reintentos y avance real)
topic: sdd
slug: gestion-de-versiones-fase-5c-2026-12-10
---

# Verificación — Gestión de versiones, fase 5c (2026-12-10)

> Plan: fase 5c, §15–§17 de [gestion-de-versiones](../plans/gestion-de-versiones.md)

Alcance (Manel, 2026-12-10): las capturas van por lotes de idioma y dispositivo, con reintentos ante
503, y todos los envíos a las tiendas muestran una barra de avance real con %, tiempo transcurrido y
tiempo restante. **Nada envía a revisión ni publica.**

## Comprobaciones ejecutadas

| Qué | Resultado |
|-----|-----------|
| `dart format --set-exit-if-changed lib test packages` | limpio |
| `flutter analyze`; `dart analyze` en core y tools | sin problemas |
| `flutter test --exclude-tags golden` (bundle de CI) | 1.699 pasan, 2 omitidos |
| `dart test` en store_desk_tools | 50 pasan, 1 omitido |

## Tareas

| Tarea | Evidencia |
|-------|-----------|
| T24 reintentos | `test/data/retry_policy_test.dart`: qué estados y métodos se repiten, esperas 2/5/15/30 s, `Retry-After` con tope, App Store repite un 503 al enviar y al subir bytes, el commit de Google con 503 no se repite. Tests de lectura de Google ajustados: un DELETE con 500 ahora se repite. |
| T25 lotes | `test/domain/shot_batches_test.dart`: App Store termina un lote antes de empezar el siguiente y reutiliza la imagen ya subida; un lote que falla no para los demás; una imagen aún en proceso se espera en el lote siguiente. Google: una edición y un commit por lote; un lote que falla borra solo su edición; si Google no guardó todas, no se confirma. |
| T26 avance | `shot_batches_test.dart`, grupo «avance»: unidades por lote, nunca hacia atrás, acaba en 100 %, lote/tienda/idioma en cada aviso. |
| T27 diálogo | `test/features/write_progress_view_test.dart`: barra sin valor mientras lee, 25 %, «10 de 40 imágenes», «Lote 3 de 12», «Google Play · es-ES · Teléfono», «Transcurrido: 0:30 · Quedan unos 1:30»; el diálogo se cierra solo. |

## No comprobado

- **Cuentas reales** (tier 2): falta la prueba en el Mac de Manel con una ficha grande.
- Que con lotes y reintentos desaparecen los 503 reales: depende de la carga de las tiendas.
- La estimación del tiempo restante es lineal: en App Store el procesado de cada imagen pesa más al
  principio de cada lote.
