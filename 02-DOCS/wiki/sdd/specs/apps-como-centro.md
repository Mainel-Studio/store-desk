---
type: spec
title: Spec — Store Desk centrado en las apps
description: WHAT y WHY de importar las apps de App Store y Google Play, unir las que son la misma app y convertir la lista de apps en la pantalla principal, con las opciones de cada app dentro.
tags: [sdd, spec]
timestamp: 2026-11-29T15:00:00Z
topic: sdd
slug: apps-como-centro
branch: main
status: clarified
---

# Spec — Store Desk centrado en las apps

> Slug: `apps-como-centro` · Status: clarified · aprobada en autopiloto, no punto por punto · Created: 2026-11-29
> Inherits: [constitution](../constitution.md)
> Decisiones de Manel (2026-11-29): Google se lista con su servicio de informes y, si falla, a mano ·
> unión sugerida por identificador igual y confirmada por él · él elige qué apps entran · autopiloto.

## Problem & why

Store Desk se organiza hoy por funciones: la pantalla principal es «Precios» y la app con la que se
trabaja se elige en un desplegable. Cada app se da de alta a mano: se elige la app de Apple de una
lista y se escribe a mano el paquete de Google. Manel quiere que el centro sea su catálogo de apps.
Al abrir ve sus apps; al entrar en una ve lo que puede hacer con ella. Hoy solo «Precios», pero
vendrán más opciones, y la estructura por funciones no escala: cada función nueva tendría que repetir
su propio selector de app.

## Cost of not building it

Poco a corto plazo. El alta manual funciona y Manel tiene pocas apps. El coste real es doble: cada app
nueva exige un alta a mano con un paquete escrito sin errores, y cada función futura (más allá de
precios) tendría que colgar del desplegable de «Precios» o duplicarlo. Ese segundo coste crece con
cada función.

## The cheapest alternative

Mover el desplegable de apps arriba del todo y dejar el alta manual. Resuelve la navegación, pero no
la importación ni la unión: el catálogo sigue siendo trabajo a mano, y Manel pidió expresamente
recuperar las apps de las tiendas.

## Goals

- Con las credenciales configuradas, Manel recupera las apps de App Store y de Google Play y elige
  cuáles entran en Store Desk.
- Una app que existe en las dos tiendas aparece una sola vez en Store Desk.
- La pantalla principal es la lista de apps de Store Desk.
- Al elegir una app, Manel ve sus opciones; hoy, «Precios», que se comporta como ahora.

## Non-goals / out of scope

- Opciones nuevas por app (fichas de tienda, reseñas, métricas). Solo se prepara el sitio.
- Crear apps en las tiendas o cambiar nada de ellas: importar solo lee.
- Sincronización automática periódica o en segundo plano: se recupera cuando Manel lo pide.
- Unión por nombre, por icono o por parecido aproximado.
- Iconos de las apps descargados de las tiendas.
- Varias cuentas por tienda.
- Cambios en el cálculo, la simulación o el envío de precios y descuentos.
- Historial por app: el historial sigue siendo una pantalla global.

## Users & context

Manel, único usuario (uso interno de Mainel Studio), en su Mac, con sus apps publicadas en una o en
las dos tiendas. Ya tiene apps dadas de alta a mano en Store Desk, con precios base y ajustes
guardados.

## What the user can do

- **Recuperar apps.** Con al menos una tienda conectada en «Cuentas», pedir la lista de apps de las
  tiendas conectadas.
- **Elegir qué entra.** De lo encontrado, marcar qué apps añadir a Store Desk. Lo que no marca no
  entra, y puede añadirlo en una recuperación posterior.
- **Confirmar o rechazar uniones sugeridas.** Cuando una app de Apple y una de Google tienen el mismo
  identificador, se le proponen unidas; él acepta o las deja separadas.
- **Unir y separar a mano.** Unir una app que solo está en Apple con una que solo está en Google, y
  separar una app unida en dos.
- **Añadir una app de Google a mano** escribiendo su paquete, cuando la lista de Google no se pudo
  obtener o no la incluye.
- **Quitar una app de Store Desk**, sin tocar la tienda.
- **Entrar en una app** desde la lista y elegir una de sus opciones («Precios»).

## What result they get

- La pantalla principal muestra una fila por app de Store Desk, con su nombre y en qué tiendas está
  (App Store, Google Play o las dos), con sus identificadores.
- Al entrar en una app ve su nombre, sus tiendas y la lista de opciones. «Precios» abre la gestión de
  precios actual de esa app: productos, tabla, simular, aplicar y descuentos, sin el desplegable de
  apps.
- Referencia aprobada: ninguna visual todavía. Se acepta contra los criterios de abajo, y la primera
  captura queda como `review-after` en la cola de decisiones para que Manel la confirme.

## What it must respect

- Las apps ya registradas conservan su id, nombre, enlaces, precios base y ajustes. El historial y
  los registros locales de descuentos de Apple siguen apuntando a la misma app (decisions.md, T007).
- Importar no escribe nada en ninguna tienda.
- Una recuperación nunca duplica una app ya registrada: se reconoce por su id de Apple o por su
  paquete de Google.
- Las claves siguen en el llavero; los datos de las apps siguen en el archivo local (constitución).
- Simular, aplicar y los descuentos se comportan igual que antes de este cambio (specs de fase 3 y
  descuentos temporales).
- Toda lectura nueva de una tienda se contrasta con la documentación oficial vigente (constitución,
  principio 16) y se prueba sin red.

## How it proves it

- Tests sin red de: la lectura de la lista de apps de cada tienda (respuesta correcta, vacía, sin
  permiso y servicio no activado), la sugerencia de uniones, la unión y separación a mano, la
  importación sin duplicados y la carga de datos guardados antes del cambio.
- Un test de widget recorre: lista de apps → entrar en una → «Precios» → aparece la tabla de esa app.
- `flutter analyze` y `flutter test` en verde; la salida queda en el progreso de la spec.
- Una captura de la lista de apps y de la ficha de una app, como `review-after` para Manel.

## Behaviour

- **Main path.** Manel pulsa «Recuperar apps». Store Desk muestra lo encontrado en cada tienda
  conectada, ya agrupado: las parejas con identificador igual aparecen como una sola app propuesta,
  marcadas como unión sugerida. Las apps ya registradas aparecen como ya añadidas. Manel marca las que
  quiere, acepta o rechaza cada unión sugerida y confirma. Las apps marcadas aparecen en la lista
  principal.
- **Ya registrada en una tienda, nueva en la otra.** Si una app registrada solo con Apple tiene ahora
  una app de Google con identificador igual, se le sugiere completar la unión de esa app registrada,
  no crear otra.
- **Unir a mano.** Desde una app que está solo en una tienda, Manel elige una app de la otra tienda
  que no esté ya unida a otra. La app resultante conserva el id, el nombre y los ajustes de cálculo
  de la app desde la que se unió, y junta los precios base de las dos (cada uno es de su tienda, no
  chocan). Si la otra app tenía ajustes propios, se le avisa de que se pierden antes de confirmar.
- **Separar.** Una app unida se convierte en dos: la original conserva su id, su nombre, sus ajustes,
  su historial y lo de Apple; la nueva se queda con lo de Google, sus precios base de Google y una
  copia de los ajustes.
- **Sin apps.** Sin ninguna app en Store Desk, la pantalla principal explica qué hacer: conectar una
  tienda en «Cuentas» o, si ya hay alguna, recuperar apps.
- **Una sola tienda conectada.** Se recupera solo de esa; la otra se indica como no conectada.
- **Google no da la lista.** Si el servicio de Google no está activado, la cuenta no tiene permiso o
  falla la red, se muestra el motivo en claro, se sigue mostrando lo de Apple, y se ofrece añadir un
  paquete de Google a mano. Al añadirlo, se comprueba que la cuenta tiene acceso, como hoy.
- **Una app ya registrada desaparece de la tienda** (borrada o sin acceso). Sigue en Store Desk; no se
  borra sola.
- **Recuperar dos veces seguidas** da el mismo resultado y no duplica nada.
- **Mientras recupera** se ve que está cargando, por tienda; un fallo de Apple se trata igual que uno
  de Google: motivo en claro y lo de la otra tienda sigue visible.
- **Muchas apps.** Se recuperan todas, aunque la tienda las entregue en varias páginas.
- **Quitar una app** pide confirmación. Su historial se conserva.
- **Al abrir Store Desk** vuelve a la última app y al último producto elegidos, como ya decidió la
  fase 4, y desde ahí se puede volver a la lista. Sin app recordada, o si ya no existe, se abre la
  lista (antes se abría la primera app).
- **Editar una app** (nombre, identificadores) sigue siendo posible desde su ficha.

## Acceptance criteria

- **CA-1.** Given Apple y Google conectados con apps, When Manel pulsa «Recuperar apps», Then ve las
  apps de las dos tiendas y nada se escribe en ninguna tienda.
- **CA-2.** Given una app de Apple con bundle id `com.x.y` y una de Google con paquete `com.x.y`, When
  se muestra lo recuperado, Then aparecen como una sola app con unión sugerida.
- **CA-3.** Given una unión sugerida, When Manel la rechaza y confirma, Then quedan dos apps separadas
  (si las marcó las dos).
- **CA-4.** Given una lista recuperada, When Manel confirma con solo algunas marcadas, Then solo esas
  entran en la lista principal.
- **CA-5.** Given una app ya registrada, When se recupera otra vez, Then aparece como ya añadida y no
  se crea una segunda.
- **CA-6.** Given una app registrada solo con Apple y una app de Google con el mismo identificador,
  When se recupera, Then se sugiere completar esa app registrada y, al aceptar, la app conserva su id,
  precios base y ajustes.
- **CA-7.** Given una app solo de Apple y otra solo de Google, When Manel las une a mano, Then queda
  una app con las dos tiendas, el id y los ajustes de la app desde la que unió, y los precios base de
  las dos.
- **CA-8.** Given una app unida, When Manel la separa, Then quedan dos apps, una por tienda; la original
  conserva id, ajustes y precios base de Apple, y la nueva lleva los precios base de Google.
- **CA-9.** Given Google conectado pero sin acceso a la lista de apps, When se recupera, Then se ve el
  motivo, se ven las apps de Apple y se puede añadir un paquete de Google a mano.
- **CA-10.** Given datos guardados antes de este cambio, When se abre Store Desk, Then todas las apps
  aparecen en la lista principal con sus precios base y ajustes intactos.
- **CA-11.** Given la lista de apps, When Manel entra en una y elige «Precios», Then ve los productos
  y la tabla de precios de esa app, y simular, aplicar y descuentos funcionan como antes.
- **CA-12.** Given ninguna app en Store Desk, When se abre, Then la pantalla principal dice cómo
  conectar una tienda o recuperar apps.
- **CA-13.** Given una app en Store Desk, When Manel la quita y confirma, Then desaparece de la lista,
  su historial sigue en «Historial» y la tienda no cambia.
- **CA-15.** Given una app y un producto recordados, When se abre Store Desk, Then se ve esa app con
  ese producto; Given una app recordada que ya no existe, Then se ve la lista de apps.
- **CA-14.** Given una tienda que entrega la lista en varias páginas, When se recupera, Then aparecen
  las apps de todas las páginas.

## Points to clarify

- **suposición tomada** — la «misma app» se detecta por bundle id de iOS igual al paquete de Android,
  comparado exacto. *Base:* es la convención habitual y Manel eligió sugerir por identificador.
  *Riesgo:* si sus apps usan identificadores distintos, casi todo se unirá a mano (CA-7 lo cubre).
- **suposición tomada** — la lista de Google sale del servicio de informes de Google Play, que pide un
  permiso de acceso adicional al token y que el servicio esté activado en el proyecto de Google Cloud.
  *Base:* el servicio de publicación actual no lista apps. *Riesgo:* si Manel no puede activarlo, solo
  queda la vía manual (CA-9).
- **suposición tomada** — navegación principal: Apps · Cuentas · Historial · Ajustes; «Precios» deja
  de ser pestaña y pasa a ser opción de cada app. *Base:* es lo pedido. *Riesgo:* bajo.
- **suposición tomada** — al unir a mano se conservan id, nombre y ajustes de la app desde la que se
  une, y se juntan los precios base de las dos. *Base:* los precios base van por tienda y no chocan;
  los ajustes sí. *Riesgo:* si Manel prefiere los ajustes de la otra, se elige al unir.
- **suposición tomada** — el servicio de Google exige activarlo y dar permiso a la cuenta de servicio;
  no se pudo leer la página oficial de configuración. *Base:* la referencia de la API sí se leyó
  (lista paginada con `packageName` y `displayName`, permiso propio). *Riesgo:* el mensaje de error
  debe bastar para que Manel lo active; si no, la vía manual sigue.
- **suposición tomada** — Store Desk reabre la última app y producto (fase 4); si no hay, la lista.
  *Base:* respeta la decisión de la fase 4 «recordar selección». *Riesgo:* bajo.
- **suposición tomada** — quitar una app conserva su historial; separar deja el historial en la app
  original. *Base:* el historial es un registro, no un dato de la app.
- **suposición tomada** — el nombre de una app nueva es el de la tienda (Apple si está en las dos), y
  se puede cambiar. *Base:* el registro actual ya permite renombrar.
- **decisión diferida** — iconos de las apps y opciones nuevas por app.
- **área no formulable** — qué hacer con apps registradas que la tienda ya no devuelve; de momento solo
  se conservan.

## Clarifications

- 2026-11-30 — Unir con datos en las dos apps → se juntan precios base, ajustes de la de origen →
  los precios base llevan la tienda en su clave y no chocan.
- 2026-11-30 — Separar → los precios base de Google se van con la app nueva → no perder trabajo.
- 2026-11-30 — Google, listado → servicio de informes, paginado → referencia oficial leída hoy.
- 2026-11-30 — Arranque → se mantiene «reabrir la última app» de la fase 4; solo cambia el caso sin
  app recordada (lista en vez de la primera app) → abrir siempre en la lista contradecía la fase 4.
- 2026-11-30 — quitar con historial, carga y paginación → suposiciones
  registradas en autopiloto, en la cola `review-after`.

## Revisions

- 2026-11-29 — creada. Aprobada en autopiloto (Manel: «Autopiloto»), no punto por punto.
