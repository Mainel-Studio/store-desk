---
author: Manel Fernandez
branch: feature/admob-exportar
status: done
merged: 2026-12-10
pr: #19
---
# AdMob: exportar la credencial para el iPhone

## Intent
Que Manel pueda llevar la credencial de AdMob del Mac al iPhone sin usar la terminal.

## Scope
En el Mac (y Windows), con AdMob enlazado, la tarjeta de AdMob tiene la fila «Usar en el iPhone» con el botón
«Exportar». Avisa de que el fichero da acceso de lectura a la cuenta, lo guarda donde elija el usuario y le
recuerda borrarlo tras importarlo en el iPhone con «Importar desde el Mac». No aparece en el iPhone ni sin cuenta.
Fuera: enlazar directamente en iOS (pendiente, ver `sdd/decisions.md`, 2026-12-10).

## Checklist
- [x] Proveedor que guarda el fichero con el diálogo nativo (inyectable en tests).
- [x] Fila «Usar en el iPhone» con aviso previo y mensaje con la ruta.
- [x] El fichero exportado se importa tal cual en iOS (mismo formato que lee «Importar desde el Mac»).
- [x] Textos en español e inglés.
- [x] Sin entitlements nuevos (el Mac ya tiene `files.user-selected.read-write`).
- [x] Revisión de seguridad: fichero con permisos 600 (antes de escribir el secreto, también si ya existía); aviso de que va sin cifrar; la importación rechaza ficheros de más de 64 KB. Tests en `admob_export_file_test.dart` y `admob_card_test.dart`.
- [x] Arreglo: «Importar desde el Mac» en iOS fallaba al pulsar, sin abrir el selector (Manel, 2026-12-10). Causa: el selector de iOS exige un tipo del sistema (UTI) y solo se le pasaba la extensión. Ahora pide `public.json`, como la tarjeta de Google. Test: el selector recibe `public.json`.
- [x] Probado por Manel en el Mac (2026-12-10): «Exportar» funciona. Importar en el iPhone: el selector se abre bien en el simulador del iPhone Air (Manel, 2026-12-10); falta ver la importación y los anuncios.

## Evidence
- `test/features/admob_card_test.dart`, grupo «Exportar para el iPhone»: el fichero se vuelve a leer con
  `AdMobCredentials.parse` y da la misma credencial; cancelar no exporta; no aparece en iOS ni sin cuenta.
- `flutter test`: suite en verde. `flutter analyze`: sin avisos.

## Next
Fusionado en main el 2026-12-10 (2609830).
