---
author: Manel Fernandez
branch: feature/ios-target
status: done
---
# Menú de iOS sin labels sobrantes

## Intent
En el iPhone, la navegación repetía textos: una barra superior con la app y la sección, y debajo la cabecera de la app y el título de la página con lo mismo. Se quitan las repeticiones y se acerca el aspecto al de escritorio.

## Scope
Solo la disposición en teléfono (iOS o Android, ancho menor de 700). Escritorio y iPad no cambian. Acordado con el usuario el 8 de diciembre de 2026, a partir de capturas del simulador. Fuera de alcance: los chips de Ajustes siguen centrados y el subtítulo «0 apps» del selector sigue igual (no se eligieron).

## Checklist
- [x] Quitar la barra superior móvil (botón ☰ con nombre de app y sección).
- [x] El botón ☰ va en la cabecera de cada pantalla: a la izquierda del título en Apps, Resumen general, Historial y Ajustes.
- [x] Con una app abierta, ☰ sustituye a la flecha «<» de su cabecera; icono de 40 y nombre en `titleLarge`. Volver a la lista se hace desde el menú.
- [x] Las páginas dentro de la app (Resumen, Precios, Textos) no repiten el botón.
- [x] En Ajustes móvil, la cabecera (con ☰) va antes de los chips de sección.
- [x] El cajón lateral usa un solo color (el de la barra lateral), también en las áreas seguras.
- [x] Precios en móvil sin el rótulo «Pricing» sobre los grupos de productos.
- [x] Pruebas de widgets, análisis y `verify.sh` en verde; comprobación en el simulador.

## Evidence
- Pruebas nuevas en `test/features/mobile_menu_labels_test.dart`: fallaron antes del cambio (texto «All apps» presente, flecha «<» presente, cajón sin color propio) y pasan después. Cubren Apps, Historial, Ajustes, Resumen, Precios y Textos en teléfono, el color del cajón y que escritorio conserva la flecha y no muestra ☰.
- Las pruebas móviles existentes (`mobile_navigation_test`, `mobile_demo_flow_test`, `mobile_pricing_test`, `mobile_listing_test`) siguen pasando con la misma clave `mobile-open-navigation`.
- Simulador iPhone Air (iOS 27.2), modo demo: Apps, cajón, Ajustes, Resumen general, Resumen de la app y Precios comprobados con capturas.
- `mobile_navigation_test` buscaba el texto «History» de la barra quitada; ahora comprueba el título de la página, «Change history».
- La golden `test/features/goldens/all-apps-overview-dark-ios.png` se regeneró a propósito: muestra ☰ junto a «Resumen», sin barra encima. La golden de escritorio no cambia.
- `flutter analyze lib test`: sin incidencias. `.claude/skills/flutter/scripts/verify.sh`: «all checks passed», 1278 pruebas superadas.
