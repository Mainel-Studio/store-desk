# Barra lateral: un solo estilo de item

**Intención.** Precios, Textos e Historial (destinos de `NavigationRail`) no se veían como Ajustes (widget propio): otro espaciado, otro hueco icono-texto, sin pastilla de selección.

**Alcance.** Solo la barra lateral de la ventana (`lib/src/app.dart`). El selector de apps y el estado de conexión no cambian.

## Checklist
- [x] `NavigationRail` sustituido por `SideNav`, con un único `_NavItem` para destinos y Ajustes — evidencia: `grep NavigationRail lib test` vacío.
- [x] Selección = pastilla `DeskSurfaces.selection` + icono y texto en `primary`, igual que los menús internos (Precios, Ajustes, Textos) — evidencia: goldens `pricing-*.png` y `settings-*.png` revisados a ojo.
- [x] Barra contraída: solo icono, etiqueta en tooltip.
- [x] Eliminado `navigationRailTheme`, ya sin uso.
- [x] `flutter analyze lib test`: sin issues. `flutter test`: 928 en verde.

**Siguiente paso.** Revisarlo en la app y fusionar la rama `sidebar-nav-style` en `main`.
