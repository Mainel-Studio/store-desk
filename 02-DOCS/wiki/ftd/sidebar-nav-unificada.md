---
author: Manel Fernandez
branch: sidebar-nav-style
status: done
merged: 2026-12-03
merged_by: Manel Fernandez
---

# Barra lateral: un solo estilo de item

**Intención.** Precios, Textos e Historial (destinos de `NavigationRail`) no se veían como Ajustes (widget propio): otro espaciado, otro hueco icono-texto, sin pastilla de selección.

**Alcance.** Solo la barra lateral de la ventana (`lib/src/app.dart`). El selector de apps y el estado de conexión no cambian.

## Checklist
- [x] `NavigationRail` sustituido por `SideNav`, con un único `_NavItem` para destinos y Ajustes — evidencia: `grep NavigationRail lib test` vacío.
- [x] Selección = pastilla `DeskSurfaces.selection` + icono y texto en `primary`, igual que los menús internos (Precios, Ajustes, Textos) — evidencia: goldens `pricing-*.png` y `settings-*.png` revisados a ojo.
- [x] Barra contraída: solo icono, etiqueta en tooltip.
- [x] Eliminado `navigationRailTheme`, ya sin uso.
- [x] Expandida, la etiqueta no se repite en tooltip (salvo el atajo de Ajustes): un lector de pantalla no la lee dos veces.
- [x] `rsc risk`: tier 1. Un revisor (flutter-reviewer): aprobado, sin hallazgos altos ni medios; el leve (tooltip duplicado) corregido.
- [x] `flutter analyze lib test`: sin issues. `flutter test`: 928 en verde.

**Estado.** Fusionado en `main` el 2026-12-03.

## Next
Fusionado en main el 2026-12-03 (1df180f).
