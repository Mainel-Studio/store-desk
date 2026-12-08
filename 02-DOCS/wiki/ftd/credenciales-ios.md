---
author: Manel Fernandez
branch: feature/ios-target
status: in-progress
---
# Credenciales en iOS

## Intent
Guardar, leer y eliminar las credenciales en el llavero de iOS.

## Scope
Almacenamiento seguro en iOS y sus pruebas. Mantener los mecanismos existentes de macOS y Windows.

## Checklist
- [ ] Conectar las operaciones de credenciales al llavero nativo de iOS.
- [ ] Comprobar operaciones, errores y compilación iOS.

## Evidence
- iOS usaba una herramienta y un canal nativo que solo existen en macOS.
- Las siete pruebas de Flutter del canal pasan; la prueba nativa del ciclo de vida del llavero pasa en el iPhone Air existente.
- La compilación para simulador pasa. La comprobación de riesgo del árbol completo indica tier 2, por lo que se ha promovido a ASDD.

## Next
Completar la prueba integrada y la revisión humana de los cambios de credenciales; ver el plan ASDD.
