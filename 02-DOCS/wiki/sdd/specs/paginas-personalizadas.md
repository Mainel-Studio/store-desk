---
slug: paginas-personalizadas
title: Páginas de producto personalizadas de App Store
status: approved (Manel, 2026-12-30: «Fases 1 a 3: también palabras clave»; spec escrita a partir de la propuesta)
date: 2026-12-30
branch: claude/project-thread-jk0c6y
---

# Páginas de producto personalizadas de App Store

Propuesta (Claude Doc): https://claude.ai/artifact/N3D9VZSFjVsgUhT331z4Pz

## Problema y por qué

Una app puede tener hasta 70 páginas personalizadas en App Store, cada una con su enlace, su texto
promocional y sus capturas por idioma. Hoy se mantienen a mano en App Store Connect. Manel quiere
llevarlas desde Store Desk, junto al resto de la ficha.

## Lo que puede hacer la persona

1. Abrir «Páginas» (dentro de Ficha) en una app de App Store y ver sus páginas: estado, si hay otra
   versión publicada, idiomas, texto, capturas y palabras clave. Copiar el enlace.
2. Crear una página: vacía, con lo de la versión publicada de la app o con lo de otra página.
3. Cambiar nombre, texto promocional (170 caracteres), capturas, idiomas nuevos y el enlace profundo
   que abre la app. Todo queda en un borrador local hasta Aplicar.
4. Preparar una versión nueva de una página aprobada. La publicada sigue a la vista, con la misma
   dirección, hasta que Apple apruebe la nueva.
5. Asignar y quitar palabras clave por idioma, de las que App Store Connect da para la app.
6. Mostrar u ocultar una página.
7. Añadir la versión a un borrador de envío de App Store Connect, sin enviarlo.

## Qué resultado obtiene

- Simular enseña las peticiones. Aplicar enseña los cambios, pide confirmar, vuelve a leer App Store y
  solo envía si nada ha cambiado.
- Crear, preparar versión, mostrar u ocultar y añadir a revisión son acciones sueltas: cada una tiene su
  confirmación con las peticiones, y se vuelve a leer antes de enviar.
- Lo que falla se queda en el borrador, con el mensaje de la tienda. El envío queda en el historial.
  Sin respuesta o con un fallo 5xx se dice que no se sabe si se hizo.

## Lo que debe respetar

- Store Desk no envía a revisión ni publica: solo `POST reviewSubmissions` y
  `POST reviewSubmissionItems`, nunca `submitted`. Apple publica la página sola al aprobarla: se avisa.
- **Cambios que pueden verse sin revisión**: ocultar o mostrar una página aprobada y cambiar las palabras
  clave de una publicada. La confirmación lo avisa.
- Una versión aprobada o en revisión no se edita. Con cambios sin aplicar no se añade a revisión.
- Lo que Apple no copie al crear una página o una versión se completa. No quita ni cambia nada que ya esté.
  Al copiar otra página no se copian sus palabras clave: cada palabra debe llevar a una sola página.
- Capas de la constitución: modelos en `core/`, reglas en `domain/`, contratos en `ports/`, peticiones en
  `adapters/` y `data/`.
- El modo consulta oculta la edición, y la demo no envía nada.

## Pantalla

La de Juegos: la lista a la izquierda y la página a la derecha; en estrecho, una detrás de otra. Las
capturas usan la biblioteca de Capturas e imágenes.

## Fuera de alcance

- Resultados de cada página (fase 4) y pruebas A/B (fase 5) de la propuesta.
- Vídeos, borrar páginas, borrar un idioma que ya está en la tienda, Apple Ads, CLI y MCP.
- Google Play: su API pública no tiene fichas personalizadas ni experimentos.

## Cómo se comprueba

- Tests sin red: lectura, cuerpos de las peticiones, plan, bloqueos, envío con un fallo a mitad, versión
  nueva con y sin contenido copiado, borrador de envío, guardado, unir y separar apps.
- Tests de pantalla: lista, edición, simular, confirmar, acciones sueltas, demo, modo consulta y estrecho.
- Prueba real en el Mac de Manel con su cuenta (pendiente).

## API (verificada el 2026-12-30, OpenAPI 4.6.1)

- `/v1/appCustomProductPages`, `/v1/appCustomProductPageVersions`,
  `/v1/appCustomProductPageLocalizations` y su relación `searchKeywords`; `/v1/apps/{id}/searchKeywords`.
  https://developer.apple.com/documentation/appstoreconnectapi/post-v1-appcustomproductpages
- Capturas: `appAssetLibraryPlacements` con `appCustomProductPageLocalization`.
- Versiones de una página:
  https://developer.apple.com/help/app-store-connect/create-custom-product-pages/configure-multiple-product-page-versions
- Envío:
  https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-a-custom-product-page

Sin confirmar hasta probar con una cuenta real: qué copia Apple desde una plantilla o al crear otra
versión; si las palabras clave y la visibilidad se saltan la revisión; si el id de `appKeywords` es la
propia palabra (se enseña tal cual); si los tamaños de captura vienen en `CUSTOM_PRODUCT_PAGES` (si no, se
usan los de las versiones de la app); si una versión `REJECTED` se puede editar.
