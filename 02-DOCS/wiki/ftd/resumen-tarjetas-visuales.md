---
author: Manel Fernandez
branch: resumen-tarjetas
status: done
merged: 2026-12-03
merged_by: Manel Fernandez
---

# Tarjetas del Resumen más llamativas

**Intención.** Las tarjetas de tienda del Resumen (una app y todas las apps) son filas de etiqueta
y valor del mismo tamaño: nada destaca y cuesta leerlas de un vistazo. Manel pidió (2026-12-03) que
se vean más llamativas y eligió el estilo «cifras protagonistas».

**Alcance.**
- Dentro: cabecera con la marca de la tienda y su estado; descargas e ingresos de 30 días en
  grande, lado a lado, separados por una línea; puntuación con 5 estrellas rellenas según la media,
  la media y «N valoraciones»; lo que falta como guion gris pequeño con su motivo y el enlace a
  Ajustes › Cuentas; la fecha de los datos al pie, en gris. Fondo plano: el color va en los datos
  (estrellas en ámbar, estado en verde), no en el marco.
- Fuera: datos, reglas de refresco, textos de error, gráficas, cambios del listado de apps.

## Checklist
- [x] Tarjeta rediseñada; todos los estados de siempre (normal, no enlazada, no publicada, falta
      acceso, error con valor antiguo, sin valoraciones, moneda sin convertir) — `overview_page_test`
      en verde; la puntuación ahora se comprueba como «4,6» + «321 valoraciones» (antes «4,6 ★
      (321)»), y hay test nuevo para «1 valoración» y para la media sin número.
- [x] Goldens `overview-*` y `all-apps-overview-*` regenerados y revisados a ojo en claro y oscuro.
      La primera versión dibujaba las estrellas de color 3 px por debajo de las grises (el `Align`
      ocupaba todo el alto); corregido con `heightFactor: 1` y revisado ampliando la imagen.
- [x] Cifras largas en tarjetas estrechas: enteras en una línea (se encogen) — test «cifras largas…»
      comprueba que el texto tiene todo su ancho natural; quitando el `FittedBox` falla («no cabe
      entero»). Una primera versión del test medía el alto y no detectaba el fallo: corregida.
- [x] Hallazgos del revisor corregidos: la línea de puntuación se encoge entera en una tarjeta
      estrecha (test «tarjeta de 200 px…», falla sin el arreglo); lado a lado, puntuación y fecha
      van al pie y quedan a la misma altura (test «lado a lado…», falla sin el arreglo); «antiguo»
      es una etiqueta pequeña y las estrellas antiguas más claras; la tarjeta no enlazada lo explica
      al pie; el guion se lee «No disponible» (test «no enlazada…»).
- [x] `flutter analyze`, `flutter test`, `rsc risk` tier 1; un revisor (código + diseño).

## Evidencia
- 2026-12-03: `flutter analyze lib test` → «No issues found!»; `flutter test` → «+1153: All tests
  passed!»; `rsc risk` → tier 1.
- Revisor (flutter-reviewer, contexto limpio). Código: sin altos; un medio (la puntuación podía
  salirse en tarjetas de menos de ~190 px) corregido; bajos: guion sin lectura (corregido), título
  leído dos veces y mensaje de error repetido (ya eran así antes; se dejan). Diseño: «fix» con tres
  puntos (alineación, estado antiguo, tarjeta no enlazada vacía); los tres atendidos.
- Límite conocido: si la puntuación de una tienda trae un mensaje de error debajo, su fila baja
  unos 16 px respecto a la otra tarjeta. Igualarlo exige una rejilla compartida entre tarjetas.
  Resuelto después en `resumen-alineacion-tarjetas` (fusionado el 2026-12-03, a842a60).
- Una ventana de 560 px desborda la cabecera de página (`DeskPageHeader`), que ya pasaba antes;
  no es de este cambio.
- verify antes del commit: `dart format` 0 cambios, `dart analyze --fatal-infos` sin issues,
  `flutter test --coverage` → «+1156: All tests passed!». La primera pasada del gate se colgó
  10 min al compilar a la vez que un `flutter run` en la misma carpeta; parada y repetida paso a
  paso. Build: el `flutter run -d macos` de Manel en esta rama → «Built Store Desk.app».
- Tras los arreglos: formato 0, `flutter analyze` sin issues, `flutter test` → «+1156: All tests
  passed!», goldens regenerados y revisados en claro y oscuro. Sin segunda ronda de revisor.

## Next
Fusionado en main el 2026-12-03 (14bcacd).
