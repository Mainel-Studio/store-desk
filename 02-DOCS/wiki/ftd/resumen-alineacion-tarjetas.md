---
author: Manel Fernandez
branch: resumen-alineacion
status: done
merged: 2026-12-03
merged_by: Manel Fernandez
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
- [x] Revisor (tier 1, flutter-reviewer): sin altos; goldens «ship». Medio: en el Resumen de todas
      las apps las claves de orden 0-5 se repiten por app. Comprobado que el orden ya era correcto
      (las cabeceras de app separan los grupos: el test nuevo pasa también sin arreglo); aun así,
      cada app tiene ahora su propio nodo de semántica, y el test queda de guarda. Bajos (posible
      costura a escala no entera, granularidad distinta en estrecho, hueco bajo la puntuación) se
      dejan: los goldens no muestran costura.

## Evidencia
- 2026-12-03: `dart format` 0 cambios; `dart analyze --fatal-infos` → «No issues found!»;
  `flutter test --coverage` → «+1157: All tests passed!»; `rsc risk` → tier 1.

## Next
Fusionado en main el 2026-12-03 (3c50c17).
