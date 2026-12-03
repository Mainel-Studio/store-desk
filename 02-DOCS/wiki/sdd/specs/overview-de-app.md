---
type: spec
title: Spec — Overview de la app
description: WHAT y WHY de la sección Overview de cada app — estado de publicación, descargas, puntuación e ingresos por tienda, de lectura rápida, con lo no disponible en gris.
tags: [sdd, spec]
timestamp: 2026-12-03T12:00:00Z
topic: sdd
slug: overview-de-app
branch: main
status: clarified
---

# Spec — Overview de la app

> Slug: `overview-de-app` · Status: clarified · aprobada en autopiloto, no punto por punto · Created: 2026-12-03
> Inherits: [constitution](../constitution.md)
> Decisiones de Manel (2026-12-03): alcance completo en las dos tiendas (descargas, puntuación,
> ingresos y estado) aunque pida configurar accesos nuevos · se pinta al instante con la última
> foto guardada y se refresca en segundo plano · descargas e ingresos de los últimos 30 días ·
> Overview es la primera sección y la que se abre por defecto · cadena en autopiloto.
> Objeción registrada (2026-12-03): Google Play no da estas cifras por la API que Store Desk usa
> hoy; salen de los informes de Play Console en Cloud Storage, mensuales y con 3-7 días de retraso,
> y piden el ID del bucket y permisos globales de la cuenta de servicio. Apple pide el número de
> vendedor para ventas. Manel decide seguir con el alcance completo.

## Problem & why

Al abrir una app, Store Desk entra directo en Precios o en Textos. Esas pantallas leen las tiendas
y tardan. Para saber cómo va una app (si está publicada, cuánto se descarga, qué puntuación tiene,
cuánto ingresa) Manel tiene que abrir App Store Connect y Play Console, cada una con su panel. Falta
una portada de la app que se lea en segundos y que no cargue nada pesado.

## Cost of not building it

Manel sigue abriendo dos consolas para una consulta de un minuto, por cada app. Con pocas apps el
coste es bajo: unos minutos a la semana. La segunda pérdida es que Precios o Textos cargan aunque
solo se quisiera mirar. El coste es real pero pequeño; el valor está en la comodidad de tenerlo
todo en un sitio.

## The cheapest alternative

Una portada solo con lo que ya está en local (tiendas enlazadas, último cambio aplicado, borradores
pendientes), sin cifras. Es gratis y se pinta al instante, pero no responde a lo que Manel pidió:
descargas, puntuación e ingresos. Otra opción barata es dejar solo estado y puntuación, sin
configurar nada; Manel la descartó al elegir el alcance completo.

## Goals

- Al abrir una app, Manel ve en una sola pantalla, por tienda, si está publicada, sus descargas y
  sus ingresos de los últimos 30 días y su puntuación media.
- La pantalla se pinta al instante con la última foto guardada y se pone al día sola cuando esa
  foto tiene más de una hora.
- Lo que no existe (tienda no enlazada, app no publicada) o no se puede saber (falta un acceso)
  se ve en gris y dice por qué.

## Non-goals / out of scope

- Gráficas, tendencias o comparaciones con el periodo anterior.
- Desglose por país, por producto o por versión.
- Texto de las reseñas o responder reseñas.
- Métricas de suscripciones (activas, bajas, renovaciones) y de errores o estabilidad.
- Exponer el Overview en la CLI o el MCP.
- Avisos, notificaciones o refresco periódico con la ventana cerrada.
- Una vista resumen de todas las apps juntas.
- Elegir otro periodo que no sean los últimos 30 días.
- Cualquier escritura en las tiendas: el Overview solo lee.
- Servicios de terceros (ASO, analítica): solo fuentes oficiales de Apple y Google.

## Users & context

Manel, único usuario (uso interno de Mainel Studio), con la app de escritorio abierta y una app
elegida en el selector. Quiere saber de un vistazo cómo está esa app antes de decidir si entra en
Precios o en Textos.

## What the user can do

- Con una app elegida, abrir Overview: es la primera sección del menú lateral y la que se abre al
  elegir una app.
- Pedir que se actualice ya, sin esperar al refresco automático.
- Desde un dato en gris por falta de acceso, ir a Ajustes › Cuentas para dar ese acceso.
- En Ajustes › Cuentas, guardar el número de vendedor de Apple y el ID del bucket de informes de
  Google Play, y comprobar que funcionan.

## What result they get

Una tarjeta por tienda, en el orden App Store y Google Play, según este boceto de referencia
(se acepta como referencia en autopiloto; ver la cola de decisiones):

```text
┌ App Store ───────────── ● Publicada ┐  ┌ Google Play ─────── ● Publicada ┐
│ Descargas (30 días)        1.234     │  │ Descargas (30 días)       5.678 │
│ Ingresos  (30 días)     US$ 456,78   │  │ Ingresos  (30 días)   US$ 90,12 │
│ Puntuación          4,6 ★ (321)      │  │ Puntuación        4,3 ★ (1.024) │
│ Datos hasta el 1 dic · actualizado hace 5 min │  Datos hasta el 28 nov … │
└──────────────────────────────────────┘  └─────────────────────────────────┘
```

- Tienda no enlazada a la app: la tarjeta entera en gris con «No enlazada».
- Enlazada pero no publicada: insignia «No publicada» y cifras en gris con «—».
- Falta un acceso (número de vendedor, ID del bucket o permisos): esa cifra en gris con el motivo
  y un acceso directo a Ajustes › Cuentas; las demás cifras se ven normal.
- La tienda respondió con error: el mensaje de la tienda visible en la tarjeta; se mantiene la
  última foto guardada, marcada con su fecha.

## What it must respect

- Principio 7: solo la capa de datos habla con las tiendas; principio 8: los clientes no llevan
  lógica de negocio (el cálculo de los 30 días y la suma no viven en el cliente).
- Principio 9 y 17: todo fallo de API llega como error con tienda, estado y mensaje, y se ve en
  pantalla; nunca un cero en silencio.
- Principio 13: el número de vendedor y el ID del bucket no son secretos, pero las credenciales
  siguen solo en el llavero; nada de credenciales en `store_desk.json`, historial ni logs.
- Principio 14: el Overview no escribe nunca en las tiendas.
- Principio 15: tocar la autenticación de Google (un permiso nuevo) es ruta always-human (tier 2).
- Principio 16: cada fuente de datos se verifica contra la documentación oficial antes de
  implementarla, con el enlace en el plan o el commit.
- Decisión 2026-12-02: solo APIs y fuentes oficiales de Apple y Google, sin terceros.
- Decisión 2026-12-02 (textos-de-ficha T004/T005): «Publicada» en App Store = alguna versión en
  READY_FOR_DISTRIBUTION o READY_FOR_SALE.
- Decisión 2026-12-02 (textos-de-ficha): leer Google no debe dejar ediciones abiertas que
  invaliden otras de la misma cuenta.
- Principio 2: si leer los informes (comprimidos, CSV en UTF-16) pide una dependencia nueva, se
  registra en `decisions.md`.
- Precios, Textos e Historial siguen funcionando igual; solo cambia que Overview va primero y es
  la que abre.
- El menú lateral usa el item único de la barra (FTD `sidebar-nav-unificada`).

## How it proves it

- Tests sin red con respuestas de ejemplo de cada fuente: cada criterio de cálculo (30 días,
  suma, puntuación, publicada sí/no, falta de acceso, error) tiene un test con su fixture.
- Un test de widget por estado de la tarjeta (normal, no enlazada, no publicada, falta acceso,
  error con foto previa) y goldens claro/oscuro del Overview, revisados a ojo.
- Una prueba manual contra las tiendas reales con las cuentas de Manel, en solo lectura,
  registrada en el fichero de verificación con la fecha y lo que se vio (sin cifras sensibles).

## Behaviour

- Main path: al elegir una app se abre Overview. Se pinta al momento con la última foto guardada
  de esa app (con la fecha de los datos y la hora de la última actualización). Si esa foto tiene
  más de una hora, o no hay foto, se pide a las tiendas una nueva en segundo plano; al llegar, se
  reemplaza y se guarda. Con una foto de una hora o menos, solo se refresca si Manel lo pide.
- Descargas: primeras descargas de la app en los últimos 30 días con datos de cada tienda; no
  cuentan actualizaciones.
- Ingresos: ventas de los últimos 30 días con datos, en US$.
- Puntuación: media y, si la tienda lo da, número de valoraciones; si no lo da, solo la media.
- Cada tienda muestra hasta qué día llegan sus datos: no coinciden entre tiendas.
- Edge: app sin foto guardada → las cifras muestran un estado de carga hasta la primera respuesta.
- Edge: app recién publicada sin datos en el periodo → 0 descargas y US$ 0, no gris.
- Edge: sin valoraciones → «Sin valoraciones», no 0 estrellas.
- Edge: cambiar de app a mitad de un refresco → nunca se muestran cifras de otra app.
- Error paths: una fuente que falla no tumba las demás; su cifra muestra el error de la tienda y,
  si hay foto previa, la mantiene marcada como antigua.

## Acceptance criteria

- CA-1 Given una app elegida, When Manel la elige en el selector, Then se abre Overview y es la
  primera entrada del menú lateral, por encima de Precios y Textos.
- CA-2 Given una foto guardada de la app, When se abre Overview, Then sus cifras se ven sin
  esperar a la red, con la fecha de los datos y la hora de la última actualización.
- CA-3 Given una foto guardada, When llega una nueva de las tiendas, Then la pantalla muestra la
  nueva y al reabrir la app es la que aparece primero.
- CA-4 Given una tienda no enlazada a la app, When se abre Overview, Then su tarjeta está en gris
  con «No enlazada» y no se pide nada a esa tienda.
- CA-5 Given una app enlazada sin versión publicada en una tienda, When se abre Overview, Then esa
  tarjeta muestra «No publicada» y sus cifras en gris.
- CA-6 Given App Store sin número de vendedor guardado, o con una clave sin permiso de informes
  de ventas, When se abre Overview, Then descargas e
  ingresos de App Store están en gris con el motivo y un acceso a Ajustes › Cuentas, y la
  puntuación y el estado se ven normal.
- CA-7 Given Google Play sin ID de bucket o sin permiso de informes, When se abre Overview, Then
  descargas, ingresos y puntuación de Google están en gris con el motivo y el acceso a Ajustes, y
  el estado de publicación se ve normal.
- CA-8 Given informes con datos diarios, When se calcula el periodo, Then descargas e ingresos
  suman exactamente los 30 días que acaban en el último día con datos de esa tienda, y la tarjeta
  muestra ese día.
- CA-9 Given ventas en varias monedas, When se calculan los ingresos, Then se muestran en US$
  convertidos con los tipos de cambio de la tabla de índices que usa la app (spec
  `tablas-ppa-fx`), y una moneda sin tipo en esa tabla se cuenta aparte con un aviso, nunca a 0.
- CA-10 Given una fuente que responde con error, When se refresca, Then el mensaje de la tienda se
  ve en su tarjeta, las demás cifras siguen y la foto previa se conserva marcada como antigua.
- CA-11 Given cualquier apertura o refresco del Overview, When termina, Then no se ha hecho
  ninguna escritura en las tiendas y no queda ninguna edición de Google abierta.
- CA-12 Given Ajustes › Cuentas, When Manel guarda el número de vendedor o el ID del bucket y pulsa
  comprobar, Then ve si el acceso funciona o el mensaje de la tienda si no.
- CA-13 Given Overview abierto, When Manel pide actualizar, Then se piden datos nuevos y se ve que
  está actualizando hasta que terminan.
- CA-14 Given un cambio de app a mitad de un refresco, When llega la respuesta de la app anterior,
  Then no se muestra en la app actual.
- CA-15 Given una foto guardada hace 59 minutos, When se abre Overview, Then no se pide nada a las
  tiendas; Given una de 61 minutos, Then se pide una foto nueva.

## Points to clarify

- **suposición tomada** — ingresos = ventas brutas estimadas (lo que paga el cliente, con
  impuestos según cada tienda), no lo que cobra Mainel. *Base:* el informe neto de Google
  («earnings») solo está el día 5 del mes siguiente y no sirve para 30 días móviles. *Riesgo:* si
  Manel quiere netos, cambian CA-9 y la fuente de Google.
- **suposición tomada** — moneda US$, convertida con los tipos de cambio de la tabla de índices de
  la app (spec `tablas-ppa-fx`), no con el tipo de cambio de cada tienda. *Base:* los precios base
  ya están en US$ y esa tabla es la fuente de tipos versionada de Store Desk. *Riesgo:* si prefiere
  EUR o la tabla está desactualizada, cambia CA-9.
- **suposición tomada** — si el informe de valoraciones de Google no trae el número de
  valoraciones, la tarjeta solo muestra la media. *Base:* la ayuda de Play Console solo nombra
  «Total Average Rating». *Riesgo:* el boceto pierde el «(n)» en Google.
- **suposición tomada** — puntuación de App Store = la del escaparate de Estados Unidos.
  *Base:* la fuente pública de Apple da la media por escaparate y consultar todos supera su límite
  de unas 20 llamadas por minuto. *Riesgo:* si las ventas de Manel están en España, la media de EE.
  UU. no le representa; alternativa: elegir el escaparate en Ajustes.
- **suposición tomada** — puntuación de Google Play = «Total Average Rating» del último día del
  informe mensual de valoraciones. *Base:* ayuda de Play Console (answer/6135870). *Riesgo:* va con
  3-7 días de retraso.
- **suposición tomada** — «Descargas» = primeras descargas (App Store) e instalaciones de usuario
  (Google Play), sin actualizaciones ni reinstalaciones. *Base:* es lo que ambas consolas llaman
  descargas en su panel. *Riesgo:* las dos tiendas no cuentan exactamente igual.
- **suposición tomada** — el refresco automático ocurre al abrir Overview si la foto tiene más de
  una hora; si no, solo al pedirlo. *Base:* los informes van con días de retraso; refrescar cada
  vez gasta llamadas sin datos nuevos. *Riesgo:* el estado de publicación puede ir hasta una hora
  atrasado.
- **suposición tomada** — la sección se llama «Resumen» en español y «Overview» en inglés.
  *Base:* la interfaz está traducida a los dos idiomas y el resto del menú va en español.
  *Riesgo:* si Manel prefiere «Overview» también en español, solo cambia la etiqueta.
- **suposición tomada** — en App Store, una app con varias plataformas (iOS, macOS) cuenta como
  publicada si alguna lo está, y descargas e ingresos suman todas. *Base:* la tarjeta es por
  tienda, no por plataforma. *Riesgo:* si quiere ver cada plataforma, cambia la tarjeta.
- **suposición tomada** — la foto guardada del Overview es dato de la app: se borra al quitar la
  app y, al separar una app en dos, cada tienda se lleva su parte; si está dañada en disco se
  salta como las demás entradas (decisión 2026-12-02, datos locales). *Base:* así se tratan ya los
  borradores de textos y la caché de Google. *Riesgo:* ninguno conocido.
- **suposición tomada** — los ingresos solo cuentan la app y sus compras dentro de la app; sin
  devoluciones restadas. *Base:* las ventas brutas de los dos informes no las restan en el mismo
  momento. *Riesgo:* la cifra puede ser algo más alta que la de las consolas.
- **pregunta abierta** — campos exactos de los informes de ventas de Apple (filtros obligatorios,
  columnas de unidades y precio, latencia) y de la puntuación media de Apple: la verificación del
  2026-12-03 no pudo leer las páginas de referencia. Se cierra en `plan` (principio 16).
- **pregunta abierta** — cómo leer «publicada» en Google Play sin dejar ediciones abiertas.
  Se cierra en `plan` contra la referencia de la API.
- **decisión diferida** — escaparate elegible para la puntuación de App Store.
- **área no formulable** — si Manel querrá luego ver el Overview de todas las apps juntas; afecta
  a cómo se guarda la foto, pero aún no se puede enunciar.

## Clarifications

- 2026-12-03 (autopiloto) — Paso de `clarify` sobre las cinco filas de la lista de huecos. Leídos
  la constitución, `decisions.md` y las specs `textos-de-ficha` y `tablas-ppa-fx`. Nadie a quien
  preguntar: cada decisión queda como suposición tomada y como entrada `review-after` en
  `progress/overview-de-app.md`.
- Qué podrá hacer → nombre de la sección en cada idioma → «Resumen» / «Overview» → coherencia con
  el resto del menú en español.
- Qué resultado obtiene → app con varias plataformas en App Store → una tarjeta por tienda que suma
  todas → la tarjeta es por tienda.
- Qué debe respetar → ciclo de vida de la foto guardada → como los borradores de textos (se borra
  con la app, se reparte al separar, se salta si está dañada) → decisiones previas.
- Cómo lo demuestra → CA-2 se comprueba con una fuente que no responde nunca; CA-11 con un cliente
  simulado que registra cada petición.
- Resultado de los puntos tipados: las ocho suposiciones tomadas siguen en pie (la regla de la hora
  ya está en el cuerpo y en CA-15); las dos preguntas abiertas son hechos de las APIs, no decisiones
  de Manel, y se cierran en `plan` contra la documentación oficial (principio 16); la decisión
  diferida (escaparate elegible) queda fuera; el área no formulable (Overview de todas las apps)
  sigue anotada, sin cambios.

## Revisions

- 2026-12-03 — borrador inicial en autopiloto.
- 2026-12-03 — revisión en frío: regla de la hora unificada (CA-15), fuente de tipos de cambio
  citada (CA-9), número de valoraciones de Google opcional, CA-6 cubre la clave sin rol de ventas,
  dependencias nuevas registradas (principio 2).
