---
author: Manel Fernandez
branch: claude/project-thread-e2ikxp
status: done
merged: 2026-12-18
pr: #81
---
# Guía de ayuda dentro de la app

## Intent

Manel echaba en falta una ayuda dentro de la app que documente cómo funciona todo: configurar
las cuentas, gestionar versiones, importar fichas para las tiendas, etc. (pedido el 2026-12-17).

## Scope

Dentro:
- Pantalla **Ayuda** (`lib/src/features/help/`): temas a la izquierda con búsqueda (sin
  mayúsculas ni acentos, en título y contenido), tema a la derecha, «Siguiente» al pie. En una
  ventana estrecha (iPhone), primero la lista y luego el tema.
- Acceso: fila **Ayuda** al pie de la barra lateral, sobre Ajustes, y en el Mac el menú
  **Help › Store Desk Help** (⌘?), por el canal `store_desk/menu` (`openHelp`).
- Contenido en Markdown reducido, uno por idioma: `assets/help/help_es.md` y `help_en.md`.
  Cada tema empieza con `# Título {#id}`; el id permite abrir un tema desde código
  (`helpTopicProvider`). Sintaxis admitida en `help_content.dart`.
- 20 temas: primeros pasos, cuentas, informes del Resumen, AdMob, apps, Resumen y métricas,
  precios, descuentos, tablas PPP, textos, importar borrador, capturas, versiones, borradores,
  historial, ajustes y modo demo, MCP, widgets, problemas frecuentes y datos.

Fuera (posibles mejoras):
- Botones «?» en cada pantalla que abran su tema.
- Capturas de pantalla dentro de la guía.

## Mantenimiento

Al cambiar una función, actualiza su tema en los dos `.md`. Los tests exigen que las dos guías
tengan los mismos temas en el mismo orden.

## Checklist

- [x] Parser y pantalla — prueba: `test/features/help_page_test.dart`.
- [x] Barra lateral y menú de macOS — prueba: test «Ayuda se abre…» en `apps_flow_test.dart`.
- [x] Textos de la interfaz en es y en (l10n).
- [x] `dart format`, `flutter analyze` y suite completa en verde.
- [ ] Probado en el Mac (menú ⌘? y aspecto).

## Evidence

- `flutter test --exclude-tags golden` (bundle de CI): 1992 pasan, 2 saltados (2026-12-17).
- `flutter analyze`: «No issues found!».

## Next
Fusionado en main el 2026-12-18 (bfdc421).
