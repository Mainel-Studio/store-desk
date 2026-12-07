---
author: Manel Fernandez
branch: feature/ios-target
status: in-progress
---
# Selector de archivos de credenciales en iOS

## Intent
Abrir Archivos al elegir la clave .p8 de Apple o la clave JSON de Google Play.

## Scope
Filtros nativos, lectura y mensajes de error de los dos selectores de Cuentas. Sin cambiar llavero, autenticación ni distribución.

## Checklist
- [x] Reproducir rechazo del filtro actual en el adaptador de iOS.
- [x] Verificar filtros, cancelación, archivos incorrectos y errores con pruebas sin credenciales reales.
- [x] Validar build iOS y registrar qué se pudo comprobar del selector nativo.

## Evidence
El plugin iOS rechaza los filtros que solo definen extensiones antes de abrir Archivos. iOS recibe identificadores de tipo, mientras que Windows usa extensiones.

La tarea se promovió a ASDD por su clasificación tier 2. Pruebas de widget (8) y navegación (4), análisis de los archivos modificados y compilación de simulador superados. Sin confirmación visual de la hoja nativa ni credenciales reales.

## Next
Comprobar la hoja nativa al probar la siguiente compilación iOS.
