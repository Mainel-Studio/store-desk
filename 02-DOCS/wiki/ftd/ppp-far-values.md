---
author: Manel Fernandez
branch: main
status: in-progress
---

# Aviso de valores PPP lejanos a los de fábrica

Intent: al guardar una versión de una PPP, avisar si un índice o un tipo de cambio está muy lejos del de fábrica, porque suele ser un error al teclear o un CSV con la relación invertida (US$ por moneda en lugar de moneda por US$). Cierra la entrada Q7 de `sdd/progress/tablas-ppa-fx.md` (hallazgo L5 del panel).

Scope:
- Núcleo: función pura que lista los valores lejanos. Índices: más del doble o menos de la mitad del de fábrica. Tipos de cambio: más del triple o menos de un tercio (la inflación los mueve más). Códigos sin valor de fábrica: no se comparan.
- Ajustes › PPP: al guardar, si hay valores lejanos, un diálogo los lista con su valor de fábrica; «Cancelar» o «Guardar igualmente». No bloquea.
- Fuera: aviso en Precios, límites duros, validar el JSON editado a mano.

## Checklist

- [ ] Función del núcleo con tests (umbrales, límites, códigos sin fábrica).
- [ ] Diálogo al guardar, textos es/en, test de widget (cancelar no guarda; guardar igualmente sí; un valor normal no avisa).
- [ ] `rsc risk`, revisor si tier 1, gate verde.

Next: implementar.
