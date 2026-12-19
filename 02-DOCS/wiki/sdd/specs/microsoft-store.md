---
slug: microsoft-store
title: Microsoft Store en Store Desk
status: approved-autopilot (Manel, 2026-12-18: «Ejecútalo entero, todo lo que se pueda mejorar en el código actual, hazlo»; spec escrita a partir del informe aprobado, no punto por punto)
date: 2026-12-18
branch: claude/project-thread-qv7t64
---

# Microsoft Store en Store Desk

Informe previo (Claude Doc): «Microsoft Store en Store Desk: qué se puede integrar»,
https://claude.ai/artifact/95g9nysGLSAfec8K4QqDWy

## Problema y por qué

Store Desk ya está publicado en Microsoft Store, y Manel quiere gestionar esa tienda desde el
mismo sitio que App Store y Google Play: cifras, ficha, imágenes, precios y versiones.

## Lo que puede hacer la persona

1. Conectar su cuenta de Partner Center en Ajustes › Cuentas con una aplicación de Microsoft
   Entra ID (ID de inquilino, ID de cliente y clave secreta). «Comprobar y guardar» lista las apps
   antes de guardar.
2. Enlazar una app con su Store ID desde el editor de la app (lista de apps de Partner Center).
3. Ver en el Resumen de la app y en el de todas las apps las descargas, los ingresos y la
   puntuación de Microsoft Store. Solo se enseñan las tarjetas de las tiendas en las que está la
   app; una tienda enlazada sin cuenta conectada enseña el aviso de conectarla.
4. Editar en Textos la ficha de Microsoft por idioma: descripción, descripción corta,
   características y palabras clave (una por línea) y novedades. El nombre es un nombre reservado
   y se cambia en Partner Center. Aplicar crea un envío (copia del último publicado) o reutiliza
   el pendiente si aún está en `PendingCommit`, pone los textos y lo guarda con un PUT del envío
   entero, con `targetPublishMode: Manual`. No lo confirma: se envía a certificación desde
   Versiones o desde Partner Center. Con un envío ya confirmado (en certificación, publicándose…)
   no se envía nada y se dice por qué. Las imágenes van con la subida del ZIP (fase del MSIX).
5. Precios por país con los niveles de Microsoft: aplazado (Manel, 2026-12-19) mientras no haya apps ni complementos de pago en Microsoft Store. La API no da la tabla de niveles; hará falta el .csv de «ver tabla de conversión» de Partner Center.
6. En Versiones, una tarjeta de Microsoft Store enseña el envío en curso (estado, paquetes y
   errores de Microsoft) y el último publicado. «Subir paquete MSIX» elige un .msix (o bundle),
   lo añade al envío editable (o a uno nuevo), sube el ZIP a la URL SAS del envío (Put Blob en
   `*.blob.core.windows.net`) y guarda el envío con publicación manual. «Enviar a certificación»
   pide confirmar, pone `targetPublishMode: Manual` si hace falta y hace el commit. Las dos
   acciones quedan en el historial.

## Lo que debe respetar

- Store Desk no publica: cada escritura va a un envío de Partner Center con publicación manual
  (`targetPublishMode: Manual`). Microsoft lo certifica y Manel decide cuándo sale.
- Solo hay un envío pendiente por app. Si se edita en Partner Center un envío creado por la API, la
  API ya no puede tocarlo: se avisa antes de enviar.
- Las credenciales solo viven en el llavero (cuenta `microsoft.credentials`), nunca en el JSON
  local ni en los logs (principio 13).
- Una tienda nueva es una carpeta de adaptador y una línea de registro (principio 8): Microsoft se
  apunta en `kConnections` y `kConnectionUis`, y cada capacidad se añade cuando está hecha.

## Fuera de alcance

- Rebajas temporales (la API las marca como obsoletas) y suscripciones (no documentadas en la API;
  además Microsoft no deja subir su precio).
- Responder reseñas (Microsoft documenta esa API como «no operativa»).
- Apps MSI/EXE (otra API).
- CLI y MCP: siguen siendo de App Store y Google Play.

## Cómo se comprueba

- Tests sin red con `MockClient` para el cliente (`test/microsoft/`): token de Entra ID, apps con
  `@nextLink`, adquisiciones de app y complementos sin impuestos, valoraciones por estrellas,
  errores con el mensaje de Microsoft.
- Resumen e histórico con una fuente falsa: ventana de 30 días hasta el último día completo
  (`DataFreshnessTimestamp` − 1), comparación con los 30 anteriores, días sin filas = 0, días
  posteriores pendientes.
- Textos (`test/microsoft/microsoft_listing_test.dart`): listas una por línea, límites (20
  características de 200, 7 palabras clave de 40 y 21 palabras), plan con envío nuevo o
  pendiente, envío ocupado, conflicto con lo leído, idioma nuevo sin descripción, y el PUT con el
  envío entero y los textos nuevos.
- Versiones (`test/microsoft/microsoft_submission_test.dart` y `..._card_test.dart`): ZIP que
  `unzip -t` da por bueno, CRC-32, subida con envío nuevo y con uno en certificación, commit con
  publicación manual, Put Blob solo a Azure Blob Storage, y la tarjeta confirmando antes de
  enviar.
- Prueba real en el Mac de Manel con su cuenta (pendiente).

## API (verificada el 2026-12-18)

- Token: `POST https://login.microsoftonline.com/{tenant}/oauth2/token`, client credentials,
  `resource=https://manage.devcenter.microsoft.com`.
- Apps: `GET /v1.0/my/applications` (https://learn.microsoft.com/windows/uwp/monetize/get-all-apps).
- Análisis: `appacquisitions`, `inappacquisitions`, `ratings` con `aggregationLevel=day` y
  `groupby=date`, 10 000 filas por página
  (https://learn.microsoft.com/windows/uwp/monetize/get-app-acquisitions,
  https://learn.microsoft.com/windows/uwp/monetize/get-in-app-acquisitions,
  https://learn.microsoft.com/windows/uwp/monetize/get-app-ratings).
- Ingresos = `purchasePriceUSDAmount − purchaseTaxUSDAmount` de la app y sus complementos. El
  precio pagado incluye el impuesto (en el ejemplo de Microsoft, 3,99 con 0,66 de IVA). No hay
  reembolsos en esta API: la regla «ingresos menos reembolsos» no se puede cumplir del todo.
- Envíos: https://learn.microsoft.com/windows/uwp/monetize/manage-app-submissions
- Límites de la ficha: https://learn.microsoft.com/windows/apps/publish/publish-your-app/msix/add-and-edit-store-listing-info
  (descripción 10 000, novedades 1500, descripción corta 1000, 20 características de 200) y
  https://learn.microsoft.com/windows/apps/publish/publish-your-app/add-additional-information
  (7 palabras clave de 40 caracteres, 21 palabras en total).
