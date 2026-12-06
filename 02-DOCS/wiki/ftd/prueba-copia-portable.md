---
author: manelfera
branch: fix/portable-backup-test
status: done
---
# Prueba portable de copia del catálogo

## Intent

Cerrar el fallo de verificación de Windows recogido al terminar el modo demo.
Si falla la copia de seguridad de un catálogo dañado, Store Desk debe negarse
a guardarlo y dejar el original intacto.

## Scope

Cambiar solo la preparación de la prueba de `LocalDataFile`: usar una ruta
de destino ocupada por un directorio con fecha fija en vez de `chmod`. No
cambiar la política de almacenamiento, la demo, las capturas de referencia ni
la compilación o distribución de la app.

## Checklist

- [x] El destino produce `FileSystemException` sin depender de comandos o ACL.
- [x] El guardado sigue lanzando `StateError` y conserva el archivo original.
- [x] Pasan las pruebas del archivo local y el análisis de la prueba.

## Evidence

- El runner Linux comprobó que un directorio en el destino de `File.copy`
  causa `FileSystemException` sin alterar el archivo ni el directorio.
- `flutter test --no-pub test/core/local_data_file_test.dart`: 11 superadas.
- `dart analyze test/core/local_data_file_test.dart`: sin incidencias.
- Revisión independiente y `rsc 4.2.3 risk` (nivel 1): no hubo bloqueos.
- No se ejecutó la suite nativa de Windows ni se tocaron las comparaciones
  de capturas anteriores a la demo.

## Next

Revisar la prueba en una suite nativa de Windows cuando haya runner disponible.
