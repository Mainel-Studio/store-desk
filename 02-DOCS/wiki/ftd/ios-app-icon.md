---
author: Manel Fernandez
branch: feature/ios-target
status: in-progress
---
# Icono de Store Desk en iOS

## Intent
Usar el diseño aprobado en las compilaciones para iPhone y iPad.

## Scope
Solo el catálogo AppIcon ya utilizado por Runner en iOS. Sin cambios en macOS, firma ni distribución.

## Checklist
- [x] Sustituir todas las variantes y mantener el PNG de 1024 px exacto.
- [x] Comprobar tamaños, opacidad y compilación nativa del catálogo.

## Evidence
- Las 15 imágenes son opacas y tienen las dimensiones requeridas por el catálogo; el PNG de 1024 px es idéntico al original aprobado (SHA-256 `f8be21e1ed98d1623508533de3d071965716b40e194ca5d7317825648b6ae7f2`).
- `actool` de Xcode compiló el catálogo para ambos dispositivos. iPhone e iPad conservan AppIcon como icono principal y los dos archivos de salida cambiaron. La única nota, por una variante de iPad antigua, aparece también en el catálogo anterior.
- RSC 4.2.3, alcance incremental: tier 1; revisión independiente sin hallazgos. No se ejecutó un archive firmado ni se distribuyó una build.

## Next
Comprobar el icono en la próxima build iOS de la rama.
