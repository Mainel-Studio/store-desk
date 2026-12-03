---
author: Manel Fernandez
branch: cabecera-estrecha
status: done
merged: 2026-12-03
merged_by: Manel Fernandez
---

# Cabecera de página en ventana estrecha

**Intención.** `DeskPageHeader` pone título y botones en una fila; en una ventana de ~560 px no
caben y la fila se desborda (visto el 2026-12-03 al probar el Resumen). Manel pidió arreglarlo.

**Alcance.**
- Dentro: por debajo de 520 px de ancho útil, los botones bajan a una línea propia bajo el título
  (y saltan de línea si hace falta). La columna del título ocupa solo su alto. Vale para las 6
  páginas que usan la cabecera.
- Fuera: otras partes de la ventana estrecha (cabecera de ficha de app, barra lateral).

## Checklist
- [x] Ancho: botones en la línea del título; estrecho (300 px): bajo el título y sin pasar del
      borde — `test/design_system/desk_page_header_test.dart`; con el umbral a 0 (mutante) falla.
- [x] `dart format` 0, `flutter analyze` sin issues, `flutter test` → «+1160: All tests passed!»
      (goldens sin cambios), `rsc risk` tier 1.
- [x] Revisor (tier 1, flutter-reviewer): aprobado. Revisó los 5 usos: ninguno bajo un widget
      intrínseco; sin botones y con ancho infinito se comporta como antes. Bajo (no regresión):
      por encima de 520 px, botones de texto muy largo aún podrían no caber, igual que antes.

## Evidencia
- 2026-12-03: salidas citadas en el checklist.

## Next
Fusionado en main el 2026-12-03 (f542777).
