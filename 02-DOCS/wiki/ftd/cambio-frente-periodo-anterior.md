---
author: Manel Fernandez
branch: feature/ios-target
status: in-progress
---

# Cambio frente al periodo anterior

**Intención.** Manel quiere saber de un vistazo si una cifra va mejor o peor. Junto a las
descargas y los ingresos se compara con el periodo anterior y se muestra un indicador pequeño:
verde hacia arriba con la mejora, rojo hacia abajo con el empeoramiento, o «Estable». Pedido por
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
- El cambio es un porcentaje redondeado a entero. «Estable» si redondea a 0 %.
- Periodo anterior a 0 y actual mayor que 0: flecha verde con la diferencia absoluta (no hay
  porcentaje posible). Los dos a 0: estable.
- Sin indicador cuando la comparación engañaría: cifra parcial (faltan días) en cualquiera de los
  dos lados, valor antiguo (error de la tienda), sin dato del periodo anterior, o ingresos con
  monedas sin convertir.
- Si los últimos días del periodo aún no están publicados («Datos hasta…»), el periodo anterior
  se acorta a los mismos días, para comparar lo mismo con lo mismo.

## Checklist
- [ ] Núcleo: `PeriodChange` (subida, bajada, estable; porcentaje o diferencia) con tests.
- [ ] Núcleo: ventana anterior del filtro de periodo, misma duración, `all` sin anterior.
- [ ] Núcleo: el filtro de periodo lee también el periodo anterior (por tienda, acortado a los
      días con datos) y lo deja en `PortfolioMetrics.previous`; los totales lo suman.
- [ ] Núcleo: la foto de una app guarda descargas e ingresos de los 30 días anteriores (Apple y
      Google), en JSON y tolerante a fotos viejas sin ese campo.
- [ ] UI: indicador bajo la cifra en `OverviewMetricPair`, con texto para lector de pantalla.
- [ ] Demo con los tres estados; goldens actualizados y revisados a ojo.
- [ ] `flutter analyze` sin issues, `flutter test` en verde, formato limpio.

## Evidencia
(pendiente)

## Siguiente paso
Implementar el núcleo.
