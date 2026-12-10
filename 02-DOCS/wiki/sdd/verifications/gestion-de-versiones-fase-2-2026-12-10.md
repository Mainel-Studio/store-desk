---
type: verification
title: Verificación — Gestión de versiones, fase 2 (preparar)
topic: sdd
slug: gestion-de-versiones-fase-2-2026-12-10
---

# Verificación — Gestión de versiones, fase 2 (2026-12-10)

> Spec: [gestion-de-versiones](../specs/gestion-de-versiones.md) · Plan: fase 2, §4–§6 de
> [gestion-de-versiones](../plans/gestion-de-versiones.md)

Alcance (Manel, 2026-12-10: «Sí, solo preparar»): crear la versión de App Store, elegir build, tipo de
publicación y despliegue en 7 días, escribir novedades y dejar un borrador en producción de Google Play.
**Ningún paso envía a revisión ni publica**: no existe ese tipo de paso.

## Comprobaciones ejecutadas

| Qué | Resultado |
|-----|-----------|
| `dart format --set-exit-if-changed lib test` (app y core) | limpio |
| `flutter analyze` | sin problemas |
| `dart analyze` en store_desk_core y store_desk_tools | sin problemas |
| `flutter test --exclude-tags golden` (bundle de CI) | 1.588 pasan, 2 omitidos |
| `dart test` en store_desk_tools | 35 pasan, 1 omitido |

## Criterios y tareas

| Tarea | Evidencia |
|-------|-----------|
| T7 `ReleaseDraft` y `LocalData.releaseDrafts` | `test/core/release_draft_test.dart`: JSON, quitar, unir (se suman tiendas), separar, selección |
| T8 peticiones | `test/data/versions_write_test.dart` (tipo de publicación, build, despliegue, `listBuilds`, PUT de pista con el JSON original, marcadores) y `test/data/versions_read_test.dart` (bundles y su fallo tolerado) |
| T9 `planRelease` | `test/domain/release_service_test.dart`: sin envío a revisión, límite de 500 (500 justos caben), versionCode sin subir o ya publicado, versión editable con otro número, número ya existente, borrador de Google sustituido, lectura vieja sin JSON original |
| T10 `applyRelease` | mismo fichero: éxito con la versión nueva resuelta releyendo; conflicto en Google (no envía y borra la edición); fallo al crear la versión (sus pasos se omiten, Google sigue); commit 5xx (no borra) y 4xx (borra); plan bloqueado no se aplica |
| T11 panel | `test/features/prepare_release_test.dart`: flujo completo con Simular y Aplicar (lista exacta de peticiones, ninguna a `reviewSubmissions`), bloqueo que no envía nada, descartar |

## No comprobado

- **Cuentas reales**: falta que Manel lo pruebe en su Mac con una versión de verdad (escritura real, tier 2,
  principio 14). Sugerencia: una app con un número que no importe, solo App Store primero.
- La forma de `phasedReleaseState: INACTIVE` al activar el despliegue y el `DELETE` al quitarlo están según la
  documentación oficial (enlaces en el plan, §4); no se han probado contra la API.
