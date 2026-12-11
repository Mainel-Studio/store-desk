---
author: Manel Fernandez
branch: claude/vaciar-ranura
status: in-progress
---
# Vaciar ranura en varios idiomas

## Intent
Quitar todas las imágenes de una ranura (p. ej. iPhone 6,9") en muchos idiomas sin ir imagen a imagen.
Pedido por Manel el 2026-12-11 al preparar Sudokuly 1.2.1 («un botón de vaciar ranura sería genial»).

## Scope
- Dentro: acción «Vaciar ranura…» en la barra de selección de la matriz de Capturas; elige una columna
  visible y deja su lista vacía en el borrador para los idiomas marcados.
- Fuera: cambios en la aplicación a la tienda (ya trata la lista vacía como «quitar todas»).

## Checklist
- [x] Acción y diálogo — test `matriz: vaciar una ranura en los idiomas marcados`.
- [x] Suite sin goldens y analyze limpios.
- [x] Revisión (tier 1, un revisor): solo se vacían los idiomas que la tienda tiene con imágenes; sin imágenes en la tienda se quita el borrador; si no queda nada, aviso. Cubierto en el mismo test.

## Evidence
- `flutter test --exclude-tags golden`: 1.845 pasan (tras la revisión, igual). `flutter analyze lib test packages/store_desk_core`: sin problemas.

## Next
Revisión y subir a main; Manel lo usa para quitar las de 6,9" de Sudokuly 1.2.1.
