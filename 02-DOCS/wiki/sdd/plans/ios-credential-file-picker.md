---
type: plan
title: Reparación del selector de archivos en iOS
branch: feature/ios-target
status: approved
---
# Plan de reparación

- T1 (CA1, CA2, CA4): pasar grupos con UTI y extensión, validar el nombre antes de usar XFile para leer; mantener la autenticación y el guardado existentes.
- T2 (CA3): diferenciar errores de selección/lectura, tipo incorrecto y JSON malformado con textos seguros en los dos idiomas.
- T3 (CA1–CA4): ejecutar pruebas de widget con archivos ficticios, análisis y build de iOS. Intentar comprobar navegación y la hoja nativa en simulador.
- Riesgo tier 2 por clasificación del harness. Obtener aprobación humana del alcance; revisión de corrección, seguridad y pruebas; registrar resultados antes del push. Sin merge ni publicación.
- Reversión: revertir solo el commit del selector; no hay migraciones ni cambios en datos.

## Approval
Manel aprobó validar con archivos ficticios y subir la corrección a `feature/ios-target` el 7 de diciembre de 2026. No incluye merge ni publicación.
