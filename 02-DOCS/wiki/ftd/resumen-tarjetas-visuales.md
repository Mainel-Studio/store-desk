---
author: Manel Fernandez
branch: resumen-tarjetas
status: in-progress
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
- [ ] `flutter analyze`, `flutter test`, `rsc risk`; revisor si tier ≥ 1.

## Evidencia
- 2026-12-03: `flutter analyze lib test` → «No issues found!»; `flutter test` → «+1153: All tests
  passed!»; `rsc risk` → tier 1.

## Next
Esperar al revisor (código + veredicto de diseño) y corregir lo que encuentre.
