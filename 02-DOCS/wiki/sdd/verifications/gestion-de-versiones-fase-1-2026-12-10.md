---
type: verification
title: Verificación — Gestión de versiones, fase 1 (ver versiones)
topic: sdd
slug: gestion-de-versiones
timestamp: 2026-12-10T12:00:00Z
---

# Verificación — Gestión de versiones, fase 1

> Spec: [gestion-de-versiones](../specs/gestion-de-versiones.md) · Plan:
> [gestion-de-versiones](../plans/gestion-de-versiones.md) · Fecha: 2026-12-10 · Flutter 3.50.2 (Linux)

## Comandos

| Comando | Resultado |
|---------|-----------|
| `dart format --set-exit-if-changed lib test` y paquetes | limpio |
| `flutter analyze` | No issues found |
| `dart analyze` en `packages/store_desk_tools` | No issues found |
| `flutter test --exclude-tags golden` | 1.359 en verde tras ajustar `apps_flow_test` (el menú lateral tiene una opción más: «Versiones») |
| `dart test test/process_test.dart` en `store_desk_tools` | en verde, con el grupo nuevo «versiones» |

Los golden de macOS no se ejecutan en Linux (como en CI).

## Criterios

| CA | Evidencia |
|----|-----------|
| CA-1 | `test/data/versions_read_test.dart` (lectura de las dos tiendas, build, despliegue, edición de Google siempre borrada), `test/core/releases_test.dart` (estados y %), `test/features/versions_page_test.dart` (pantalla con las dos tiendas). |
| CA-2 | `releases_test.dart` (filtro por plataforma en `buildVersionRows`), `versions_page_test.dart` (chips de plataforma), `process_test.dart` (`--platform`). |
| CA-3 | `process_test.dart` grupo «versiones»: CLI = MCP, Google de la caché con su fecha, sin cliente de Google, catálogo sin tocar; error de App Store sin filtrar el mensaje. |
| CA-6 | `releases_test.dart` (`kVersionScope`) y `versions_page_test.dart` (tabla «Qué cambia con cada versión»). |

## Prueba con cuentas reales

- 2026-12-10: Manel abre «Versiones» en su Mac con sus cuentas reales y ve bien sus versiones
  («Lo veo bien»).

## Sin comprobar todavía

- Que `include=build,appStoreVersionPhasedRelease` devuelve build y despliegue en una versión real
  con despliegue en 7 días activo.
