---
author: Manel Fernandez
branch: main
status: done
---

# Los datos locales sobreviven a un archivo dañado

Intent: `LocalStore.load` capturaba cualquier error al leer `store_desk.json` y devolvía `LocalData()` vacío. El siguiente guardado pisaba el archivo y se perdían apps, historial, borradores y caché. Bastaba una entrada mala (un borrador de `listingDrafts`, una fila del historial). Lo encontró la revisión de T003 de `textos-de-ficha` y quedó fuera de ese alcance.

Scope:

- `packages/store_desk_core/lib/src/core/local_data.dart`: `LocalData.fromJson` lee entrada a entrada. Una app, tabla, fila de historial, descuento, borrador o caché ilegible se salta; un ajuste con tipo inesperado vuelve a su valor por defecto. Cada salto se avisa por `onSkip` con su ubicación (`listingDrafts.a2`, `history[0]`).
- `packages/store_desk_core/lib/src/data/local/local_data_file.dart` (nuevo): leer y guardar el archivo. Si salta entradas o no puede leer el archivo entero, antes de devolver nada copia el archivo a `store_desk.json.bak-<fecha>` (sin pisar copias anteriores) y deja un `issue`. Si el archivo existe pero no se puede leer ni copiar, `load` lanza y `save` se niega a escribir.
- `packages/store_desk_core/lib/src/data/local/catalog_reader.dart`: `CatalogReader.parse` compartido; la CLI y el MCP también se benefician de la lectura por entrada.
- `lib/src/data/local/local_store.dart`: delega en `LocalDataFile` y expone `loadIssue`.
- `lib/src/providers.dart`: `mutate` se niega si la carga falló, y `mutateOrRevert` no «revierte» a vacío. Sin esto, la primera edición tapaba el aviso de error con un catálogo vacío.
- `lib/src/features/local_data/local_data_notice.dart` (nuevo) en `lib/src/app.dart`: aviso sobre el contenido con lo saltado y la ruta de la copia (texto seleccionable, se puede cerrar), o el error de carga sin botón de cerrar.
- Textos `localDataUnreadable`, `localDataSkipped`, `localDataLoadError` en es y en.

Fuera de alcance: los ficheros de `textos-de-ficha` no cambian; solo su lectura pasa a ser tolerante.

## Checklist

- [x] Rojo primero (principio 6). `test/core/local_data_file_test.dart` con la lógica anterior extraída tal cual a `LocalDataFile`:
  - «una entrada dañada no borra las apps ni el historial al guardar»: `Expected: ['a1', 'a2']` · `Actual: []`.
  - «un archivo ilegible se conserva en una copia antes de guardar»: `Expected: an object with length of <1>` · `Actual: []`.
- [x] Verde: los dos casos y nueve más (aviso con ubicaciones y copia idéntica al original; archivo limpio sin copia; sin archivo; motivo del archivo ilegible; dos copias en el mismo segundo no se pisan; archivo que no se puede leer → ni carga ni guarda; copia imposible en carpeta de solo lectura → no guarda y el original sigue intacto; guardar antes de cargar se niega; archivo antiguo copiado junto a él).
- [x] Aviso visible: `test/features/local_data_notice_test.dart` (entradas saltadas con copia y Cerrar; archivo ilegible con motivo; error de carga sin Cerrar; carga limpia sin aviso).
- [x] Decisión en `02-DOCS/wiki/sdd/decisions.md` (2026-12-02, datos locales).
- [x] `rsc risk` → tier 1; un revisor de corrección. Un hallazgo a arreglar: tras un error de carga, `mutate` partía de `LocalData()` y tapaba el aviso; `mutateOrRevert` volvía a vacío. Arreglado con el test «tras un error de carga, editar no deja la app vacía sin aviso», rojo antes (`Expected: throws StateError`, luego `Expected: false · Actual: true`) y verde después. Nits sin arreglar: la CLI y el MCP no avisan de entradas saltadas (solo leen); cada arranque con una entrada dañada deja otra copia `.bak` hasta que se guarda; la comprobación de nombre de copia no es atómica (dos instancias en el mismo segundo).
- [x] Gate: `dart format --set-exit-if-changed lib test packages` (0 cambios), `flutter analyze` (No issues found), `flutter test` (618 pasan), `dart test` en `packages/store_desk_tools` (11 pasan).

Next: la CLI y el MCP podrían avisar de las entradas saltadas. Si la carga falla del todo, Ajustes muestra un indicador de carga sin fin bajo el aviso (ya pasaba antes). Mostrar ahí el error en vez del indicador queda como mejora aparte.
