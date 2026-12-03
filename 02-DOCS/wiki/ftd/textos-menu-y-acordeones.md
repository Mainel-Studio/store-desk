---
author: Manel Fernandez
branch: main
status: in-progress
---

# «Textos»: menú de tienda e idiomas en acordeón

Intent: la página «Textos» enseña App Store y Google Play una debajo de otra, con todos los campos de todos los idiomas abiertos. Con varios idiomas es muy difícil ver nada (Manel, 2026-12-03). Se pide:

- un menú lateral en la página para elegir qué tienda se ve;
- cada idioma en un panel acordeón que, cerrado, enseña el idioma y el nombre de la app, y al abrirlo enseña los demás campos.

Scope:

- `lib/src/features/listing/listing_page.dart`:
  - Menú lateral con App Store y Google Play; se ve una sola tienda a la vez. Por defecto, App Store si la app la tiene vinculada; si no, Google Play.
  - Cada entrada del menú indica si esa tienda tiene borrador o avisos, para que nada quede escondido.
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

- [ ] Rojo: tests de widget del menú (una tienda visible; cambiar de tienda) y del acordeón (cerrado enseña idioma y nombre; al abrir, los campos; idioma nuevo abierto; marca de borrador y avisos en la cabecera; lo abierto se recuerda al cambiar de tienda).
- [ ] Verde, y los tests existentes adaptados solo en la navegación (`_reveal`: elegir tienda y abrir idioma), sin tocar aserciones.
- [ ] `rsc risk` y la revisión que toque.
- [ ] Gate: format, analyze, `flutter test`.
- [ ] Spec CA-1 actualizada.
