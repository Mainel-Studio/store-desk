---
author: Manel Fernandez
branch: feature/ios-target
status: done
---

# Cambio frente al periodo anterior

**Intención.** Manel quiere saber de un vistazo si una cifra va mejor o peor. Junto a las
descargas y los ingresos se compara con el periodo anterior y se muestra un indicador pequeño:
verde hacia arriba con la mejora, rojo hacia abajo con el empeoramiento, o gris si se mantiene. Pedido por
Manel el 2026-12-09, «dentro de la app y en los widgets».

**Alcance.**
- Dentro:
  - Resumen de una app (tarjetas App Store / Google Play, ventana de 30 días que acaba en el
    último día con datos): se compara con los 30 días justo anteriores.
  - Resumen de todas las apps: tarjeta de totales y tarjetas de cada app, con el periodo elegido
    (semana, mes, trimestre, año): se compara con un periodo de la misma duración justo antes.
  - Con «Todo» no se compara (no hay periodo anterior).
  - Modo demo con cifras de periodo anterior, para ver los tres estados.
- Fuera: puntuación (no es una cifra de periodo), widgets de la pantalla de inicio del sistema
  (el proyecto no tiene; «widgets» se entiende como las tarjetas), CLI/MCP.

**Decisiones por defecto (Manel no las fijó).**
- El cambio es un porcentaje redondeado a entero. Estable si redondea a 0 %: solo una flecha
  gris horizontal, sin texto (Manel, 2026-12-09, tras ver la vista previa).
- Periodo anterior a 0 y actual mayor que 0: flecha verde con la diferencia absoluta (no hay
  porcentaje posible). Los dos a 0: estable.
- Sin indicador cuando la comparación engañaría: cifra parcial (faltan días) en cualquiera de los
  dos lados, valor antiguo (error de la tienda), sin dato del periodo anterior, o ingresos con
  monedas sin convertir.
- Si los últimos días del periodo aún no están publicados («Datos hasta…»), el periodo anterior
  se acorta a los mismos días, para comparar lo mismo con lo mismo.

## Checklist
- [x] Núcleo: `PeriodChange` (subida, bajada, estable; porcentaje o diferencia) —
      `test/core/period_change_test.dart` grupo `PeriodChange.between`.
- [x] Núcleo: ventana anterior del filtro, misma duración, `all` sin anterior, acortada a los días
      con datos — grupo `previousPortfolioWindow`.
- [x] Núcleo: el filtro lee el periodo anterior (por tienda y último día con datos) en
      `PortfolioMetrics.previous`; los totales comparan solo si todas las partes lo tienen —
      grupo `PortfolioMetrics: cambio`; `portfolio_overview_test` «one Apple report…» comprueba
      que se pide la semana anterior acortada (23–29 nov).
- [x] Tras un 401/403/429 de Apple no se pide el periodo anterior — tests «Apple 401/403/429
      stops new report batches» (fallaban antes del arreglo).
- [x] Núcleo: la foto de una app guarda descargas e ingresos de los 30 días anteriores (Apple y
      Google), en JSON y tolerante a fotos viejas — grupo `StoreOverview: periodo anterior`;
      `overview_service_test` «camino feliz» y «Google compara las descargas solo con 30 días
      cubiertos».
- [x] UI: `ChangeIndicator` bajo la cifra en `OverviewMetricPair` (Resumen de una app, totales y
      tarjetas de todas las apps), con texto para lector de pantalla —
      `test/features/overview_change_test.dart`.
- [x] Vista previa en un sitio aprobada por Manel antes de seguir (2026-12-09).
- [x] Demo con los tres estados.
- [x] `flutter analyze` sin issues, `flutter test` en verde, formato limpio.

## Evidencia
- 2026-12-09: `flutter analyze` → «No issues found!». `flutter test` → «+1337: All tests passed!».
  `.rsc/skills/flutter/scripts/verify.sh` → «all checks passed».
- `rsc risk` → tier 2, pero mide toda la rama `feature/ios-target` contra `origin/main` (28
  commits previos y ficheros de harness ya modificados), no este cambio solo. Sin revisor externo:
  autocomprobación hecha.
- Goldens existentes sin cambios: sus datos no traen periodo anterior.

## Límites conocidos
- «Año» en App Store casi nunca tiene flecha: Apple guarda los diarios unos 360 días y el año
  anterior queda incompleto.
- El filtro de periodo hace el doble de lecturas la primera vez (luego salen de la copia local);
  las cifras aparecen cuando las dos lecturas acaban.
- La foto de una app pide 30 informes diarios más a Apple la primera vez.

## Siguiente paso
Commit y llevar la rama a `main` cuando Manel lo decida.
