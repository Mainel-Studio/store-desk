---
author: Manel Fernandez
branch: resumen-alineacion
status: in-progress
---

# Resumen: puntuación y fecha alineadas entre tarjetas

**Intención.** Lado a lado, la fila de puntuación de una tarjeta quedaba unos 16 px más baja que la
de la otra cuando una traía un error bajo la puntuación (límite anotado en
`resumen-tarjetas-visuales`). Manel pidió arreglarlo el 2026-12-03.

**Alcance.**
- Dentro: con las tarjetas lado a lado, cada tarjeta se parte en tres franjas (cifras, puntuación,
  pie) y cada franja mide lo mismo en las dos; los fondos se tocan y se ven como dos tarjetas. El
  lector de pantalla lee una tarjeta entera y luego la otra. Ventana estrecha: sin cambios.
- Fuera: contenido, textos, colores, la cabecera de página a 560 px.

## Checklist
- [x] Separadores, «Puntuación» y fecha a la misma altura en las dos tarjetas aunque una lleve un
      aviso en las cifras y la otra un error bajo la puntuación — test «lado a lado, separador…»;
      con las tarjetas enteras sin franjas (mutante) falla.
- [x] Orden de lectura: una tarjeta entera antes que la otra — test «lado a lado, se lee…»; sin
      `OrdinalSortKey` (mutante) falla.
- [x] Goldens regenerados y revisados a ojo en claro y oscuro: todo alineado, sin costuras entre
      franjas.
- [ ] Revisor (tier 1).

## Evidencia
- 2026-12-03: `dart format` 0 cambios; `dart analyze --fatal-infos` → «No issues found!»;
  `flutter test --coverage` → «+1157: All tests passed!»; `rsc risk` → tier 1.

## Next
Esperar al revisor y corregir lo que encuentre; luego commit y fusión en `main`.
