---
author: Manel Fernandez
branch: main
status: done
---

# «Textos»: menú de tienda e idiomas en acordeón

Intent: la página «Textos» enseña App Store y Google Play una debajo de otra, con todos los campos de todos los idiomas abiertos. Con varios idiomas es muy difícil ver nada (Manel, 2026-12-03). Se pide:

- un menú lateral en la página para elegir qué tienda se ve;
- cada idioma en un panel acordeón que, cerrado, enseña el idioma y el nombre de la app, y al abrirlo enseña los demás campos.

Scope:

- `lib/src/features/listing/listing_page.dart`:
  - Menú lateral con App Store y Google Play; se ve una sola tienda a la vez. Por defecto, App Store si la app la tiene vinculada; si no, Google Play.
  - Cada entrada del menú indica si esa tienda tiene borrador, avisos o un error de lectura, para que nada quede escondido. Marca lo mismo que los paneles: la plataforma de App Store que se ve y solo lo que difiere de la tienda.
  - Cada idioma es un panel plegable. Cabecera: código del idioma, nombre de la app (el del borrador si lo hay; si no, el de la tienda; «—» si está vacío), marcas «Idioma nuevo», «Borrador» y número de avisos, y «Descartar idioma».
  - Abierto, la cabecera solo deja el idioma, «Idioma nuevo» y «Descartar idioma»: el nombre, las marcas y los avisos ya se ven en los campos.
  - Los paneles empiezan cerrados; un idioma recién añadido se abre. Lo abierto se recuerda al cambiar de tienda.
- Lo que no cambia: la barra superior (Recargar, Descartar cambios de la app, Simular, Aplicar), que sigue actuando sobre las dos tiendas; la cabecera de cada tienda (plataforma, versión, avisos de solo lectura, «Preparar versión», «Añadir idioma», fecha de lectura de Google); el borrador, el plan y Aplicar.
- Textos nuevos en es y en.
- Spec `textos-de-ficha` CA-1: «una tabla por tienda» pasa a «una tienda a la vez, elegida en el menú, con un panel por idioma».

Suposiciones tomadas (revisables):

- La barra de Simular/Aplicar sigue siendo global: un solo Simular cubre las dos tiendas, como hoy. *Base:* el plan y la confirmación ya agrupan por tienda.
- El menú enseña las dos tiendas aunque una no esté vinculada (dice «no vinculada» al elegirla). *Base:* es lo que hace hoy la sección.

Fuera de alcance: lógica de borrador, plan, Aplicar, CLI y MCP.

## Checklist

- [x] Rojo: 6 tests de widget en `test/features/listing_page_test.dart` (grupo «menú de tienda y acordeón por idioma») fallaron por aserción antes del código (p. ej. `Found 0 widgets with text "Con borrador"`).
- [x] Verde: los 6 y los existentes. A los existentes solo se les añadió `_reveal` (elegir tienda y abrir idioma); la única aserción cambiada es la de CA-1, por la nueva redacción.
- [x] `rsc risk` → tier 1; un revisor (Opus) con mutantes en copia aislada. Sin bloqueantes. Arreglado:
  - C1: el aviso del menú no tenía test → test «el menú marca la tienda con avisos, y solo esa».
  - C2/C3: idioma nuevo y versión pendiente en el menú, avisos ocultos con el panel abierto, «—» sin nombre → tests nuevos.
  - C4/C5: el menú marcaba borradores iguales a la tienda o de otra plataforma que ningún panel enseña → ahora cuenta lo mismo que los paneles (rojo antes del arreglo).
  - C6: un error de lectura de la tienda que no se ve quedaba escondido → icono «No se pudo leer» en el menú (rojo antes del arreglo).
  - Intencional: C7, si eliges una tienda que deja de estar vinculada, la página se queda en ella con «no vinculada».
  - Los 6 mutantes que sobrevivían en la revisión ahora fallan.
- [x] Gate: `dart format --set-exit-if-changed lib test packages` (0 cambios), `flutter analyze` (No issues found), `flutter test` (928 pasan). Sin cambios en `packages/`.
- [x] Spec CA-1 actualizada.

Next: ver la página con datos reales (captura de «Textos», cola #6 de `textos-de-ficha`).
