---
type: verification
slug: paginas-personalizadas
date: 2026-12-30
branch: claude/project-thread-jk0c6y
source_state: el commit que añade este archivo
---

# Verificación — paginas-personalizadas (2026-12-30)

| Comprobación | Resultado |
|---|---|
| `dart format`, `flutter analyze` y `dart analyze` de `store_desk_tools` | sin avisos |
| Batería entera de la app sin goldens (Linux, en tres partes) | 2281 en verde, 2 omitidos |
| `dart test` de `store_desk_tools` | 50 en verde, 1 omitido |
| Revisión visual en modo demo (ventana, claro) | hecha con imágenes de prueba, sin ver las miniaturas |
| Ninguna petición con `submitted` ni que borre páginas | comprobado en el código y con un test |

## Criterios de la spec

- Ver páginas, estado y copiar el enlace: `pages_page_test.dart`, `custom_pages_client_test.dart`.
- Crear desde la app, desde otra página o vacía: `custom_page_service_test.dart`, `pages_page_test.dart`.
- Borrador, Simular y Aplicar; no enviar si la tienda cambió: `pages_page_test.dart`.
- Versión nueva que completa lo que falte: `custom_page_service_test.dart`.
- Palabras clave, visibilidad y sus avisos: `pages_page_test.dart`.
- Añadir a un borrador de envío sin enviarlo: `custom_page_service_test.dart`, `pages_page_test.dart`.

## Capas no ejecutadas

- **HERRAMIENTA-AUSENTE** — goldens: solo se generan en el Mac. La barra lateral tiene una opción más.
- **HERRAMIENTA-AUSENTE** — `rsc risk` y `rsc review ledger`: `rsc` no está instalado en la nube. Toca
  escrituras a la tienda: tier 2, espera a Manel. La revisión de tres lentes tampoco se ha hecho.
- **HERRAMIENTA-AUSENTE** — compilar en macOS, iOS y Windows.
- **HERRAMIENTA-AUSENTE** — lectura y escritura con una cuenta real: las hace Manel en su Mac.
- **SUSTITUIDA** — cobertura: sin umbral medido; hay tests por criterio, pero no detectan que baje.

## Vuelta atrás

Revertir el merge. `pageDrafts` en `store_desk.json` es opcional: una versión anterior lo ignora (y lo pierde
al guardar). Lo creado en App Store Connect se queda allí.

## Veredicto

Parcial: lo comprobable sin tienda está en verde. Falta la prueba con una cuenta real antes de fusionar.
