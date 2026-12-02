---
author: Manel Fernandez
branch: main
status: done
---

# Aviso de valores PPP lejanos a los de fábrica

Intent: al guardar una versión de una PPP, avisar si un índice o un tipo de cambio está muy lejos del de fábrica, porque suele ser un error al teclear o un CSV con la relación invertida (US$ por moneda en lugar de moneda por US$). Cierra la entrada Q7 de `sdd/progress/tablas-ppa-fx.md` (hallazgo L5 del panel).

Scope:
- Núcleo: función pura que lista los valores lejanos. Índices: más del doble o menos de la mitad del de fábrica. Tipos de cambio: más del triple o menos de un tercio (la inflación los mueve más). Códigos sin valor de fábrica: no se comparan.
- Ajustes › PPP: al guardar, si hay valores lejanos, un diálogo los lista con su valor de fábrica; «Cancelar» o «Guardar igualmente». No bloquea.
- Fuera: aviso en Precios, límites duros, validar el JSON editado a mano.

## Checklist

- [x] Función del núcleo `farFromFactory` con tests: lejos ×2 en índices, justo ×2 no avisa, justo ×3 en tipos de cambio no avisa por redondeo (ILS 9.9 frente a 3.3; el test falla sin el margen, comprobado), código sin fábrica ignorado, relación invertida (ARS) detectada. `test/core/rate_tables_test.dart`.
- [x] Diálogo al guardar con los valores y su valor de fábrica (máx. 8 y «y N más»), textos es/en. Solo avisa de lo nuevo o cambiado respecto a la última versión. Test de widget: cancelar no guarda, «Guardar igualmente» guarda, un valor lejano ya guardado no vuelve a avisar. `test/features/rate_tables_ui_test.dart`.
- [x] `rsc risk` → tier 1; un revisor (corrección): sin bloqueos. L2 (límite y redondeo) arreglado; L1 (los números se muestran con punto) intencional: es el mismo formato que los editores (`MX;0.6`).
- [x] Gate verde: analyze sin avisos, tests en verde.

Not covered: la rama «y N más» (más de 8 valores) no tiene test de widget.

Next: ninguno.
