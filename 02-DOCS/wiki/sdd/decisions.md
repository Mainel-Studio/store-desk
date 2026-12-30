---
type: decisions
title: store_desk — Decisiones SDD
topic: sdd
---

# Decisiones SDD

| Fecha | Decisión | Opciones | Por qué |
|-------|----------|----------|---------|
| 2026-11-29 | Constitución v1.0.0 ratificada. | — | Base del flujo ASDD. |
| 2026-11-29 | Tests obligatorios en core/domain/data, sin umbral de cobertura. | tests en núcleo · cobertura ≥80% · TDD estricto | Protege la lógica de precios y el parseo sin frenar la UI. |
| 2026-11-29 | Escrituras a tiendas, llavero y entitlements son always-human (tier 2). | always-human · solo OK en escrituras reales | Un error escribe precios reales en producción. |
| 2026-11-29 | Suelo UX mínimo práctico (M3, teclado, confirmación, errores visibles). | mínimo práctico · sin suelo a11y | Herramienta interna que escribe en producción. |
| 2026-11-29 | Spec descuentos-temporales (draft): solo IAP, suscripciones fuera; un único concepto "descuento" traducido a precio temporal (Apple) y oferta nativa (Google). | solo protección · descuento completo · incluir suscripciones | Reutiliza el cálculo por país; suscripciones en Apple afectan a suscriptores existentes. |
| 2026-11-29 | Clarify de descuentos-temporales: % único, días completos en zona fija, aviso a ±5 pp, un descuento a la vez, reaplicar no recalcula. | recomendaciones del agente · alternativas por pregunta | Manel acepta las 5 recomendaciones. |
| 2026-11-29 | Plan descuentos-temporales: los clientes construyen peticiones (`WriteRequest`) y un único `send` las envía; Simular y Aplicar comparten la petición. Sin almacén local de descuentos: la tienda es la fuente de verdad. | flag dryRun por método · WriteRequest + send | Simular = Aplicar por construcción (principio 14) y menos ramas en código tier 2. |
| 2026-11-29 | Fase 3: Simular y Aplicar salen de un único `planChanges`; los clientes construyen `WriteRequest` (sin cabeceras) y `send` solo acepta URLs de la propia tienda. | dryRun por método · plan compartido | Simular = Aplicar por construcción; coincide con el diseño del plan de descuentos-temporales (reconciliar al fusionar `feat/descuentos`). |
| 2026-11-29 | Google tras leer la doc oficial: `oneTimeProducts` en list/get (`onetimeproducts` solo en patch); `regionsVersion` de `convertRegionPrices.regionVersion` con Ajustes de respaldo; respaldo a `inappproducts` solo con 403/404. | mantener · corregir | Rutas de la doc; la doc no publica una versión fija; errores visibles (principio 9). Aprobado por Manel. |
| 2026-11-29 | Apple IAP: el calendario envía solo los precios que ya eran manuales más los seleccionados; los automáticos no se envían. | todos como manuales · solo manuales + seleccionados | Enviar los automáticos como manuales los congelaba y dejaban de seguir al territorio base. Aprobado por Manel tras la primera simulación real. |
| 2026-11-29 | T004–T005 (CA-7): al aplicar precios normales en un IAP de Apple, cada territorio con alguna entrada manual con fecha (temporal activo, temporal futuro o cambio programado) se reenvía tal cual, con sus puntos y fechas, y las filas seleccionadas de ese territorio se omiten con el motivo «tiene un cambio de precio con fecha». | recolocar el precio normal alrededor del temporal · omitir el territorio | Con los datos reales (spike T001) un temporal activo del territorio base tiene la misma forma que un precio normal seguido de un cambio programado: recolocar exigiría adivinar. Omitir cumple CA-7 sin adivinar y además conserva los cambios programados que la Fase 3 borraba. *review-after* para Manel. |
| 2026-11-29 | Decimales por moneda del motor de descuentos: tabla propia en `core/discount_engine` (0 decimales: JPY, KRW, CLP, etc.; 3: JOD, KWD, BHD, OMR, TND; 2 resto). Provisional. | tabla en core · mover desde data | No existe tabla en el repo (`play_client.money` fija 3 decimales fijos); Google calcula el precio final desde `relativeDiscount`, el motor solo da vista previa. |
| 2026-11-29 | T007 (Manel): en Apple, Store Desk solo puede retirar los descuentos que él mismo creó. Al crear uno guarda un registro local (IAP, inicio, fin y punto rebajado de cada territorio); Retirar usa ese registro y solo toca esos territorios y esas entradas. Los precios con fecha creados en la consola se muestran como «precio con fecha creado fuera de Store Desk», sin botón Retirar. Sustituye a la decisión del plan «sin almacén local de descuentos» para Apple (Google no lo necesita: las ofertas son explícitas). | solo los suyos · todos confirmando · solo leer | En los datos de Apple un descuento activo y un cambio de precio programado tienen la misma forma; retirar sin registro podría adelantar un cambio programado (hallado por los tres revisores Opus de T007). |
| 2026-11-29 | T007 (Manel): un descuento que incluya App Store empieza como pronto mañana (hora del Pacífico). | mañana · hoy | Evita enviar un precio normal de duración cero (`{null→hoy}`) que no sabemos si Apple acepta. Google puede empezar hoy. |
| 2026-11-29 | Spec `apps-como-centro` (Manel): la lista de apps pasa a ser la pantalla principal. Google se lista con el servicio de informes de Google Play y, si falla, se añade el paquete a mano; la unión Apple+Google se sugiere por identificador igual y Manel la confirma; Manel elige qué apps entran. Cadena en autopiloto. | Reporting+manual · solo manual · solo Reporting / sugerir · unir sola · a mano / elegir · todas | El servicio de publicación de Google no lista apps; unir sin confirmar arriesga mezclar apps distintas. |
| 2026-11-30 | `apps-como-centro` (Manel): aprobado el commit del tier 2 (`play_client.dart`: `listApps` con token propio del servicio de informes). | commit · esperar | Tres refuters sin hallazgos graves; ronda 1 arreglada; verify PASS. |
| 2026-11-30 | T010 cerrada tras la ronda 3: el único hallazgo (faltaba un test de la acción a través de `applyDiscountRemove`) se arregló como trivial en e214ee4, con el mutante comprobado en rojo. Nits sin arreglar: `action` es un `String` libre (solo dos literales internos). | arreglar como trivial · aparcar | Sin defecto de código; solo faltaba evidencia. |
| 2026-11-30 | T012 revisión r1: el historial local nunca esconde el resultado de una tienda (fallo = aviso «No se pudo guardar el historial: …» en el diálogo de resultado); con varias opciones de compra de Google se elige cuál recibe el descuento (por defecto la primera); los días por defecto se suman como días de calendario; Aplicar revalida con el reloj de ahora antes y después de confirmar y no envía si el plan cambió o dejó de valer. | avisar y seguir · abortar | Las tiendas ya respondieron: ocultar su resultado sería peor que perder una línea de historial. |

## Store Desk design system

- Use the existing Material 3 theme, indexed navigation and Riverpod state. The shared theme centralizes semantic colors and typography.
- Persist appearance with the local workspace settings. Workspaces written before the theme preference use the system appearance.
- Bundle Inter and JetBrains Mono under SIL OFL. Keep the existing Material icon family for desktop consistency. The design guide records the Lucide evaluation.
- Use the approved Pricing panel as composition guidance. Preserve the app-first workflow and verify on the existing macOS target.
| 2026-11-30 | Especificación aprobada para simulación local desde GUI, CLI y MCP en macOS. Una tienda y un producto por simulación. La GUI gestiona credenciales y vínculos. Licencia de publicación `GPL-3.0-only`. | Tres interfaces locales con núcleo compartido | Reutilizar catálogo, Llavero y cálculo de la GUI. Mantener MCP opcional y de solo lectura en esta entrega. |
| 2026-12-01 | Spec `precio-app-y-tipos` en autopiloto: precio de la app de pago de App Store como un tipo de producto más (leer, simular, aplicar); app gratuita como «Gratis» sin edición; Google Play solo con aviso; lista agrupada por tipo y luego tienda. | Solo lectura con enlace a la consola · por tienda y luego tipo · ocultar la app gratuita | Manel eligió las opciones recomendadas tras la objeción de coste. La API de Google no expone el precio de la app. El calendario de la app reutiliza las reglas de los IAP. |
| 2026-12-02 | tablas-ppa-fx (spec): cada tabla guarda índices y tipos de cambio; se elige por app con la de Ajustes por defecto; se actualiza editando o importando CSV; versiones solo se añaden y una app usa la última. Descarga automática, versión fijada y elección por producto quedan fuera. | índices y FX juntos · solo índices · tablas separadas; por app · por producto · global | Respuestas de Manel; objeción registrada: con el FX de la tienda activo, versionar FX aporta poco. Piloto automático. |
| 2026-12-02 | tablas-ppa-fx (plan): modelo en `store_desk_core`; `toJson` sigue escribiendo `plrOverrides`/`fxOverrides` con la tabla por defecto para poder volver atrás. | dejar de escribirlas · escribirlas | Un revert tras guardar perdería los valores editados. |
| 2026-12-02 | tablas-ppa-fx (T3): en Ajustes › Tablas, si no se puede guardar, lo que se ve vuelve a lo de disco (`mutateOrRevert`); el resto de la app sigue con `mutate`. | cambiar `mutate` para todos · solo en Tablas | La spec lo pide para las tablas; cambiar `mutate` en todas partes queda fuera de alcance. |
| 2026-12-02 | Manel: Store Desk no incluye recursos externos ni depende de herramientas de terceros por ahora. Solo habla con las APIs oficiales de App Store Connect y Google Play. Nada de servicios de keywords o ASO, traducción automática ni recursos remotos. Aplica a la futura gestión de textos de ficha y a todo lo demás. | solo APIs de las tiendas · integrar terceros | App autónoma de uso interno; menos superficie de seguridad y ninguna dependencia de servicios ajenos. |
| 2026-12-02 | Spec `textos-de-ficha` (Manel): alcance completo (ver, borrador local, simular, aplicar; CLI/MCP solo lectura y simulación); si App Store no tiene versión editable, Store Desk la crea con el número que propone y Manel confirma; editar y añadir idiomas, no quitar; novedades solo de App Store. Cadena en autopiloto. | completo · ver y editar · solo ver / bloquear y explicar · crear versión / solo editar · editar y añadir · también quitar | Manel elige crear versión frente a la recomendación de bloquear; objeción registrada en la spec (poco ahorro frente a las consolas con pocas apps). |
| 2026-12-02 | `textos-de-ficha` (Manel, analyze hallazgo 1): la CLI y el MCP leen los textos de Google Play de la última lectura de la app de escritorio, con su fecha; nunca abren una edición en Google. App Store se lee en directo. | aceptar ediciones temporales · última lectura de la app · CLI/MCP sin Google | Leer en Google abre una edición que invalida otras de la misma cuenta (p. ej. CI); el MCP sigue siendo de solo lectura también en el efecto. |
| 2026-12-02 | `textos-de-ficha` T002: «palabra repetida» en keywords se comprueba por palabra, también entre términos distintos; los obligatorios de un idioma nuevo en App Store se buscan en la plataforma de la versión pendiente si la hay. Al añadir un idioma copiando otro, la UI (T012) escribe los valores copiados en el borrador como ediciones; la validación no lee `copiedFrom`. | por término · por palabra / copia en UI · copia en validación | Hallazgos de la revisión de T002 (F1 reproducido en rojo); la copia explícita deja ver y editar lo copiado antes de aplicar. |
| 2026-12-02 | `textos-de-ficha` (Manel): en las tareas tier 2 basta el resumen del orquestador tras el panel de tres refuters y los arreglos; no hace falta enseñarle cada diff antes del commit. La revisión humana del principio 15 es la lectura de ese resumen; Manel puede pedir el diff de cualquier tarea. Las escrituras reales en las tiendas siguen exigiendo su OK explícito (principio 14). | ver cada diff · basta el resumen | Respuesta de Manel durante T004/T005. |
| 2026-12-02 | Datos locales: una entrada dañada de `store_desk.json` se salta y el resto se carga; si se salta algo o el archivo entero no se puede leer, antes de seguir se copia a `store_desk.json.bak-<fecha>` y se avisa en pantalla con la ruta de la copia. Si el archivo existe pero no se puede leer ni copiar, no se carga y no se guarda nada. | empezar vacío (antes) · bloquear la app hasta arreglar el archivo · saltar entradas + copia + aviso | Empezar vacío borraba todo en el siguiente guardado. Bloquear deja la app inútil por una línea. La copia conserva lo saltado para recuperarlo a mano; el aviso cumple los principios 9 y 17. FTD `local-data-survives-damage`. |
| 2026-12-02 | `textos-de-ficha` T004/T005: el cliente de App Store solo manda el token a URLs que, ya analizadas, son `https`, del host exacto, sin usuario y en el puerto 443 (`_ascUri`), tanto al leer (incluidos los `links.next`) como al escribir. «Publicada» = READY_FOR_DISTRIBUTION/READY_FOR_SALE; si no hay, se muestra de solo lectura la primera no editable. Una plataforma explícita que no está entre las versiones lanza error, salvo si la app no tiene versiones (hace falta para preparar la primera). En Google, el error de la lectura gana siempre al del borrado de la edición. | prefijo de texto · URL analizada | Revisión tier 2 en tres rondas: el prefijo de texto dejaba pasar `@otro.host`. |
| 2026-12-02 | textos-de-ficha T006/T007 | Los marcadores (`{versión nueva}`, `{versión nueva/<idioma>}`, `{edición}`) se sustituyen solo en la URL (como segmento codificado, nunca vacío, `.` ni `..`) y en campos `id` cuyo valor entero es un marcador. El texto de la ficha nunca se interpreta. | Alternativa: escapar o rechazar marcadores en el texto; descartada porque rechaza texto legítimo de Manel. Motivo: lo confirmado = lo enviado (CA-5) y un id hostil no puede cambiar `ERROR_IF_IN_REVIEW` (CA-17). Hallazgos L32–L40, ronda 1. |
| 2026-12-02 | textos-de-ficha T008 | Con «Preparar versión» pendiente y sin información de app editable, nombre, subtítulo e idiomas nuevos van a la información de app nueva que Apple crea con la versión, con marcadores `{info nueva}` y `{info nueva/<idioma>}`; Aplicar relee tras crear la versión y los sustituye. Nunca se escribe en la información publicada. | Alternativa: que Aplicar rehaga los pasos tras releer; descartada porque enviaría pasos que Manel no confirmó (CA-5). Motivo: CA-18 desbloquea nombre y subtítulo al preparar versión; CA-16 exige el idioma en info y versión. Hallazgos C2 / SEC-T008-1, ronda 1. |
| 2026-12-02 | textos-de-ficha T009 | Si el commit de Google falla sin estado HTTP (estado 0) o con 5xx, el resultado es «desconocido»: no se borra la edición, el commit queda fallido con `commitOutcomeUnknown` y los pasos previos de Google se marcan igual. Un 4xx en el commit sí borra la edición (`editDiscarded`). Lo que decide es el estado del error, no si la petición llegó a salir: un fallo sin estado antes de enviarla (p. ej. red al pedir el token) también cuenta como desconocido (lado seguro: la edición caduca sola); un 4xx antes de enviarla borra la edición. | Alternativa: borrar ante cualquier fallo; descartada porque un 5xx de pasarela puede llegar tras publicar y diríamos «no cambió nada» con los textos ya en vivo. Hallazgos Q2 (ronda 1) y R2C-Q1 (ronda 2). |
| 2026-12-03 | textos-de-ficha T011 | La lectura de «Textos» se separa en dos proveedores: App Store por (app, plataforma) y Google por app. Cambiar de plataforma solo relee App Store. Un borrador se quita cuando el valor escrito coincide con el valor actual de la tienda (`withEdit(..., current:)`), no con la base; la base original se conserva para detectar conflictos. | Alternativa: un proveedor combinado con la plataforma en la clave; descartada porque cada cambio de plataforma abría y cerraba una edición de Google (plan §7 riesgo 1). Hallazgos T011-01 y T011-08. |
| 2026-12-03 | textos-de-ficha T012 | Simular y Aplicar releen las dos tiendas con los proveedores de lectura (`ref.refresh`), y Aplicar relee otra vez tras confirmar; si ese segundo plan incluye algo que la lista confirmada no tenía (`planCovers`), no se envía nada y se pide simular de nuevo; un segundo plan menor (menos pasos o menos campos, p. ej. un conflicto nuevo) sí se envía. Un paso se considera confirmado solo si algún paso confirmado tiene el mismo tipo, método y URL y su cuerpo es idéntico salvo atributos que faltan (ids, relaciones, tipos y valores restantes iguales). Los idiomas admitidos son listas fijas en core (`kAppleListingLocales`, `kGoogleListingLocales`, la de Google verificada el 2026-12-03 contra la ayuda de Play Console, la de Apple sin contrastar con una lista oficial de códigos porque Apple solo publica nombres; la tienda rechaza con su mensaje los que no admita). Copiar un idioma funciona también en Google. El historial `texts` guarda una entrada por tienda con cada cambio aplicado, fallido o no enviado tras la confirmación (los conflictos no entran; un commit de Google de resultado desconocido se guarda con `ok: null` y `outcome: unknown`, y el mensaje de un paso omitido de App Store es el suyo, no el de otro). Los envíos de «Textos» salen por `listingSendersProvider` (sustituible en tests). | Alternativa: enviar cualquier segundo plan; descartada porque un plan con algo no confirmado (un paso nuevo, otro destino u otro valor) dejaría de ser lo que Manel confirmó (CA-5). Pendiente: contrastar los códigos de Apple con App Store Connect. |
| 2026-12-03 | textos-de-ficha T013 | La lista de cambios de Simular (GUI) y de `texts preview` / `preview_texts` sale de una sola función de core, `previewListingPlan`: recorta lo que ya vale lo mismo, planifica, reconcilia con la lectura y omite los obligatorios que faltan. `texts list` enseña el borrador de la plataforma sobre la que actuaría el plan y da `platform` (la del plan) y `readPlatform` (la leída). | copiar los pasos en la CLI · función compartida | CA-12 pide la misma lista; con dos copias se separaban (L130). |
| 2026-12-03 | Spec `overview-de-app` (Manel): sección Overview primera y por defecto al elegir app; por tienda, estado de publicación, descargas e ingresos de los últimos 30 días y puntuación media; se pinta con la última foto guardada y se refresca en segundo plano; lo no enlazado, no publicado o sin acceso, en gris con su motivo. Alcance completo en las dos tiendas aunque pida número de vendedor de Apple e ID del bucket de informes de Google Play. Cadena en autopiloto. | completo · solo estado y puntuación · Apple completo y Google después / foto guardada · siempre fresco / 30 días · mes en curso · histórico | Manel elige las recomendadas. Objeción registrada: Google solo da estas cifras por los informes de Play Console en Cloud Storage (mensuales, 3-7 días de retraso, permisos globales). |
| 2026-12-03 | overview-de-app (plan): foto del Overview por app en `store_desk.json` y fuentes independientes; puntuación de App Store por iTunes Lookup (`country=us`), porque App Store Connect no da la media; Google con informes de Play Console en Cloud Storage y permiso `devstorage.read_only` (tier 2); «publicada» en Google = release `completed` o `inProgress` en `production`; sin dependencias nuevas (gzip/ZIP con `dart:io`, UTF-16 a mano). | pedir todo cada vez · foto local / añadir `archive` · `dart:io` | CA-2 y CA-10 piden pintar sin red y aislar fallos; menos superficie con `dart:io`. Fuentes verificadas el 2026-12-03 (enlaces en el plan). |
| 2026-12-03 | overview-de-app (analyze, autopiloto): App Store excluye filas con `Units` < 0 (devoluciones) de descargas e ingresos; «Comprobar» de Apple solo da OK si algún resumen de los 7 días anteriores existe; Overview navega a Cuentas con `openAccountsRequestProvider`; done-checks de T001/T005/T007/T008 cubren carga, fechas, sin valoraciones, monedas sin convertir y teclado. | sumar todas las filas · solo positivas / 404 = OK · 404 = aviso | Hallazgos M1-M6 y L1 del análisis; la spec dice que las devoluciones no se restan y un 404 no prueba que el número sea correcto. |
| 2026-12-03 | overview-de-app T001 (ronda 2): `window30` toma el día del calendario tal como llega (local o UTC), sin pasar antes a UTC; `mergeOverview` conserva la fecha de datos previa solo si descargas e ingresos fallan los dos; un importe sin `usd` o una cifra fallida sin estado hacen saltar la foto (`FormatException`); un SKU vacío no casa con filas sin padre. | pasar a UTC · día local / fecha nueva siempre · previa si fallan las dos · por cifra | Hallazgos R1-R4 (R3 confirmado; R1, R2, R4 plausibles y baratos). La fecha es por tienda, no por cifra: con una cifra nueva no hay una sola fecha correcta y se elige la nueva. |
| 2026-12-03 | overview-de-app T002 | El número de vendedor y el bucket solo se cambian con `LocalData.withReportAccess` (null borra); `copyWith` los conserva. Al separar una app, la original se queda la foto de App Store y la nueva la de Google (la otra tienda como no enlazada); al unir, la foto de la app que desaparece se descarta. | copyWith con centinela · setter único / repartir · borrar al separar | Un `copyWith` nullable no distingue «no tocar» de «borrar»; repartir conserva lo que ya se sabía de cada tienda. |
| 2026-12-03 | overview-de-app T006/T007 | El refresco y el reloj del Resumen se inyectan (`overviewRefresherProvider`, `overviewClockProvider`). El proveedor vive toda la sesión y la página llama a `refresh()` al abrirse, al volver desde Ajustes o Historial (`workspaceVisitProvider`) y, forzado, al cambiar el vendedor o el bucket; un forzado que llega durante otro refresco se repite al acabar. Elegir app en el selector abre siempre Resumen, también la misma app. | autoDispose · vive la sesión / perder el forzado · repetirlo | IndexedStack mantiene la página montada; sin estas señales una foto antigua o un acceso nuevo no se renovaban (hallazgos F1 y T007-1). |
| 2026-12-03 | overview-de-app T008 | Vendedor y bucket se limpian (espacios, `gs://` sin distinguir mayúsculas, ruta tras `/`, cualquier carácter de formato `\p{Cf}`) y se validan en local (`^[0-9]+$`, `^pubsite_prod_[A-Za-z0-9_]+$`) antes de guardar o enviar; un valor inválido no se guarda ni sale a la red. El campo toma el valor guardado si llega tarde, salvo que la persona ya haya escrito. | validar en la tienda · validar en local | Un valor mal pegado (URL de la consola) iría al host de Storage como nombre de bucket; con la validación local nunca sale. |
| 2026-12-03 | overview-de-app T007 (pruebas) | Con Resumen por defecto, las pruebas que usaban Precios lo abren con `test/support/open_section.dart` (`openSection(tester, label)`). | repetir el toque en cada prueba · helper común | Una sola forma de llegar a una sección; 18 pruebas dependían del antiguo valor por defecto. |
| 2026-12-03 | overview-de-app T005 | En Google, si faltan las instalaciones, la fecha de datos sigue a los ingresos (último día de la ventana) y sin ninguna de las dos es null («Sin datos en el periodo»). Un fallo del SKU de App Store solo afecta a ingresos, y sin informes no se pide el SKU. | fecha nula si faltan instalaciones · seguir a ingresos | Una cifra sin la otra sigue siendo dato válido del periodo (hallazgos F1-F3 de T005). |
| 2026-12-03 | overview-de-app (prueba manual) | Al buscar el último resumen diario de Apple (7 días desde ayer), un 5xx cuenta como «aún no publicado» y se pasa al día anterior; si ningún día sale y alguno dio 5xx, llega ese error. Otros errores (400, 401, 403) llegan en el acto. Dentro de la ventana de 30 días un 5xx sigue fallando la cifra. | tratar solo 404 · saltar 5xx al buscar | App Store Connect responde 500, no 404, por el informe de ayer antes de publicarlo (comprobado con la cuenta real el 2026-12-03). |
| 2026-12-08 | Spec `cache-informes-tiendas` (Manel): guardar en el dispositivo, por cuenta, los informes diarios ya descargados de App Store y Google Play; el resumen de cada app y el filtro de fechas leen de la misma copia y solo piden huecos, días provisionales y fallidos. La ventana del filtro sigue terminando hoy; los días sin publicar muestran «Datos hasta el X» y «parcial» queda para fallos reales. La copia se excluye de iCloud, se conserva por cuenta y tiene botón de borrar. Cadena en autopiloto tras aprobar la especificación. | solo en memoria · copia local / ventana hasta el último informe · hasta hoy / incluir · excluir iCloud / borrar con credenciales · conservar + botón | La revisión del 8 de diciembre reprodujo con datos falsos cifras de 170 y 0 frente a 300 y 150 cuando fallan días; la alternativa solo en memoria no conserva nada entre sesiones ni el historial que Apple borra a los 365 días. |
| 2026-12-08 | cache-informes-tiendas (Manel, tras tres paneles con carreras al borrar): cada cuenta tiene una cola de disco (leer, escribir, borrar en orden) y la copia solo guarda la cuenta que está en Ajustes (`keeps`). | contadores de generación y comprobaciones sueltas · cola por cuenta + solo la cuenta actual | Las comprobaciones sueltas dejaban huecos en cada ronda; con la cola, un borrado siempre va después de lo que ya estaba en marcha y lo deshace. |
| 2026-12-08 | cache-informes-tiendas (unión de `8f8ec89`): las reglas del arreglo remoto se llevan a la copia local, no se aplican encima. La copia guarda de Google solo el fichero `_overview` o un desglose (una fila por día y segmento) y los cobros con número de pedido y SKU; el resumen de cada app lee también el informe del mes siguiente; solo las filas cobradas reservan un cobro. Apple y Google tienen versión de copia propia. | aplicar las reglas sobre filas ya guardadas · guardarlas ya filtradas | Así el filtro de fechas y el resumen de cada app leen las mismas filas y coinciden (CA6); la versión propia evita descargar otra vez todo Apple por un cambio de Google. |
| 2026-12-08 | Spec `historico-local-metricas` (Manel): al enlazar se descarga todo el histórico de las tiendas y se guarda por día (descargas, ingresos, valoraciones) por cuenta; Actualizar fuerza el refresco; cambiar el filtro solo filtra lo guardado, sin red. Apple día a día los últimos 360 días y por meses y años antes; el mes frontera es el mensual menos sus días. | leer por periodo (antes) · histórico local | Cada periodo leía de la red con otro reparto de informes y el resultado dependía de qué peticiones salían bien; los filtros no cuadraban entre sí. |
| 2026-12-09 | Spec `widgets-metricas` (Manel): widgets de macOS e iOS (pequeño y mediano) con descargas e ingresos netos del portafolio; periodo configurable (hoy, 7, 30, 90 días, este mes); con la app abierta, refresco del histórico cada 3 horas. El widget solo lee un resumen JSON por tramos (días sueltos y meses de Apple) que la app guarda en el App Group (`MJ9P3QK34V.com.mainelstudio.store-desk` en macOS, `group.com.mainelstudio.store-desk` en iOS). | solo Mac · Mac e iOS · dentro de la app / el widget lee el histórico entero · resumen de 120 días / refresco con la app cerrada ahora · después | Manel eligió Mac e iOS y el periodo configurable. El resumen evita que el widget conozca el formato del histórico y las monedas; el refresco con la app cerrada necesita un agente aparte y queda para el siguiente paso. |
| 2026-12-09 | widgets-metricas (Manel): refresco en segundo plano en iOS con `BGAppRefreshTask` (`com.mainelstudio.store-desk.refresh`, cada 3 h como mínimo); en macOS, de momento solo con la app abierta. | app en barra de menús · agente launchd · nada en macOS | Manel eligió «de momento, nada» en macOS y sí en iOS. El acceso del Llavero (`WhenUnlockedThisDeviceOnly`) no se cambia: es *always-human*. |
| 2026-12-09 | Spec `ingresos-admob` (Manel): ingresos por anuncios de AdMob por app y día, guardados en el histórico local y mostrados aparte de las ventas y en un total. Solo lectura, una cuenta, solo AdMob (sin mediación). | consola de AdMob a mano · integración en Store Desk | Las ventas solas infravaloran las apps con anuncios; la consola no permite comparar ni filtrar sin red. |
| 2026-12-09 | ingresos-admob (clarify, autopiloto): ciclo 1 = núcleo + CLI + MCP; interfaz, enlace OAuth y widgets diferidos a un ciclo con boceto aprobado. Importes en la moneda de AdMob; día de la zona de la cuenta. | todo de una vez · por ciclos | La interfaz necesita una referencia visual aprobada por Manel. |
| 2026-12-10 | Spec `gestion-de-versiones` (Manel): gestión de versiones en cinco fases (ver · preparar · enviar y publicar · despliegue gradual · capturas). Store Desk no sube binarios: usa las builds y versionCodes que ya están en la tienda. Capturas como biblioteca de la app con asignaciones por tienda; en Google viajan en la edición del lanzamiento. | capturas antes · subir binarios · orden propuesto | Recomendación aceptada: la fase 1 no escribe y ya sirve; Apple copia las capturas a cada versión nueva, así que pueden esperar. Apple dejó obsoletos los `appScreenshotSets` (App Asset Library). |

## 2026-12-10 — admob-ciclo2 (autopiloto, spec `specs/admob-ciclo2.md`)

- **iOS no trae ni guarda el histórico de AdMob en este ciclo.** Opciones: (a) portar el histórico a iOS;
  (b) solo importar la credencial desde el Mac y dejar el histórico en macOS. Elegida (b): el histórico
  local (`LocalAdHistory`) depende de la CLI del llavero de macOS, y el alcance del ciclo es el enlace.
  Efecto: en iOS la tarjeta muestra el id de editor y «Los ingresos de AdMob se traen desde el Mac».
  Revisar en el ciclo que porte el histórico a iOS.
- **La credencial de AdMob viaja dentro de `Credentials` (`credentialsProvider`).** Opciones: un proveedor
  propio que lee el llavero, o añadirla al mismo proveedor que ya lee Apple y Google. Elegida la segunda:
  los tests que sustituyen `credentialsProvider` no llegan al llavero (un proveedor propio dejó 45 pruebas
  con temporizadores pendientes).
- **Cliente OAuth por definiciones de compilación** (`ADMOB_OAUTH_CLIENT_ID`/`_SECRET`), no versionado. Sin
  ellas, «Enlazar AdMob» muestra un aviso y no abre el navegador (constitución §5).
- **`crypto` pasa a dependencia directa** del núcleo y de la raíz (`^3.0.3`). Ya estaba en el árbol como
  transitiva (3.0.8): no entra ningún paquete nuevo. Motivo: PKCE necesita SHA-256.
- **El navegador se abre con `/usr/bin/open`** (macOS), sin paquete nuevo. Mismo patrón que `security`.
- **Desenlazar conserva el histórico** y borra solo la credencial (decisión D3 de la cola de progreso).
- **Errores del enlace sin cuerpo de respuesta.** El intercambio de token solo muestra el estado HTTP, para
  que un secreto que el servidor devuelva no llegue a la pantalla ni a los logs.
- **Cuenta de AdMob = la primera de la API de cuentas** (D2).
- **Resumen de app: tarjetas de anuncios solo en US$.** Ventas y anuncios en otras monedas no se convierten en
  esta tarjeta (el histórico de AdMob guarda importes sin convertir). Opciones: convertir con las tablas de
  cambio del usuario, o mostrar solo US$. Elegida la segunda: la conversión de anuncios queda para cuando
  Manel la pida. «estimado» es una nota de texto bajo la cifra, no una insignia (diferencia con el boceto,
  que dice «badge»; se revisa con Manel al ver la captura).

## 2026-12-10 — Anuncios de AdMob: dónde se ven y widgets

- **Dentro de las tarjetas, no en fila aparte** (decisión de Manel). En el resumen de una app, la tarjeta de App
  Store muestra los anuncios de iOS y la de Google Play los de Android; en el portafolio, cada app muestra su total
  de anuncios. Sustituye la fila «Ventas / Anuncios / Ventas + anuncios» del boceto aprobado (ciclo 2, parte A).
- **Apps ocultas en AdMob**: la API (v1 y v1beta) no expone si una app está oculta. Manel elige marcarlas a mano
  con «Ignorar esta app» en la lista de asociación; una app ignorada no cuenta para nada.
- **Widgets de iOS y macOS** (pendiente, cambio propio por ASDD): mostrarán «Anuncios» y «Ventas + anuncios»
  (decisión de Manel). Afecta al contrato `WidgetSnapshot` Dart↔Swift; spec `widgets-metricas` aún en borrador.

## 2026-12-10 — Anuncios por tienda y total del portafolio (implementación)

- **Anuncios por plataforma con `adRevenueByAppPlatform`**, junto a `adRevenueByApp` (que se queda: la CLI y el aviso de
  apps sin asignar la usan). Las apps de AdMob de plataforma «otra» no entran en ninguna tienda ni en el total: AdMob
  siempre da iOS o Android; si llegara una sin plataforma, no tendría dónde mostrarse.
- **Ventana de la tienda = su `dataUntil`**, como el resto de sus cifras; el periodo anterior, los 30 días previos.
  En el portafolio, los anuncios siguen el periodo elegido y su periodo anterior de igual longitud.
- **Portafolio: «Ventas» junto a «Anuncios» en la entrada de cada app.** La petición dice «junto a sus ventas»; las
  ventas son la suma de las tiendas de la app, igual que el total del portafolio (`PortfolioMetrics.combine`).
- **Sin textos nuevos**: se reutilizan «Anuncios», «Ventas», «estimado» y la nota de monedas sin convertir. Por eso
  no hubo que regenerar `gen-l10n`.
- **Prueba de 200 px con credenciales de prueba**: la tarjeta ya consulta AdMob; sin la sustitución, la lectura de
  credenciales real dejaba un temporizador pendiente.
- **Anuncios convertidos a US$** (decisión de Manel, 2026-12-10; sustituye «solo US$» del ciclo 2): los anuncios se
  convierten con la misma tabla de cambio que las ventas (`sumUsd`): en el Resumen de una app, la tabla de la app; en
  el de todas las apps y en el total, la predeterminada. Una moneda sin tipo va aparte («Sin convertir»). La CLI y el
  MCP siguen dando los importes por moneda, sin convertir.
- **Widget de iOS y macOS** (decisión de Manel, 2026-12-10; sustituye «Anuncios» y «Ventas + anuncios»): el widget
  muestra tres cifras, **Descargas | Ventas | Anuncios**. Cambio propio por ASDD tras el PR de `feature/admob-ignorar-apps`.
- **Spec `widgets-anuncios`** (2026-12-10, autopilot): widget con Descargas | Ventas | Anuncios; pequeño en
  columna, mediano en fila; sin AdMob, dos cifras como hoy; iOS descarga AdMob con la credencial importada (al
  abrir, cada 3 h y en segundo plano). Spec aparte de `widgets-metricas` (borrador de otra rama) para no mezclar
  su aprobación con este ciclo.

## 2026-12-10 — Anuncios en los widgets: decisiones de la implementación (widgets-anuncios)

- **Tramo sin ganancias es 0, no ausente** (`adEarningsBySpan`): `filterSeries` ya suma los tramos vacíos como 0, así que
  el resumen hace lo mismo. Solo así la suma del widget cuadra con `adsPortfolioTotal` (CA1); «—» queda para «ningún
  tramo de AdMob en el periodo».
- **`ads: true` solo cuando AdMob está conectado**: con cuenta sin datos el widget enseña «—»; sin cuenta no enseña la
  columna. Las claves nuevas son opcionales y la versión del formato se queda en 1: un widget viejo las ignora y uno
  nuevo lee un resumen viejo como «sin AdMob».
- **`admobOnMacProvider` sigue siendo «puede enlazar» (macOS y Windows)**; el nuevo `admobCanSyncProvider` es «puede
  traer el histórico» (lo anterior más iOS). Así los tests que simulan macOS siguen valiendo y el enlace no se abre en
  iOS. La descarga de iOS reutiliza la credencial importada (cliente OAuth dentro de la credencial, no el de la
  compilación).
- **Histórico de iOS en la carpeta de la app** (`admobLocalHistoryFor(ios: true)`): `LocalAdHistory.macOS()` lee el
  llavero del Mac y no sirve en iPhone. Las asociaciones e ignoradas de AdMob viven en el iPhone (Q3 en review-after).
- **AdMob en el refresco en segundo plano** va con `Future.wait` a la vez que las tiendas, dentro del mismo presupuesto de
  25 s. Un fallo de AdMob se queda en su tarjeta y no toca el resumen de tiendas; si no le da tiempo, se guarda lo que
  hay.
- **`admobSyncProvider` invalida el histórico y la última sincronización tras guardar**: así la app y el widget ven los
  datos nuevos también cuando el refresco se lanza desde el canal (app abierta), sin pasar por la tarjeta.
- **El widget solo se vuelve a escribir cuando AdMob cambia de valor** (`identical(prev, next)`): sin cuenta, pasar de
  «cargando» a «sin cuenta» no escribe otra vez el mismo resumen.
- **Se quita la clave `admobDataOnMac`** de los dos ARB y se regenera `gen-l10n`: el texto «se traen desde el Mac» ya
  no es cierto en iOS.
- **Swift sin tests unitarios**: se verifica con `swiftc -typecheck` (macOS e iOS simulador) y con los dos builds de
  Flutter, que compilan la extensión del widget. No se ha probado en un dispositivo: queda para la prueba manual (T7).

## 2026-12-10 — Credencial de AdMob en el iPhone

- **Ahora: botón «Exportar» en el Mac** (decisión de Manel): guarda un fichero que el iPhone importa con «Importar
  desde el Mac». Avisa de que el fichero lleva el acceso a la cuenta y hay que borrarlo tras importarlo.
- **Pendiente: enlazar directamente en iOS** (cliente OAuth de tipo iOS sin secreto, esquema de URL en
  `Info.plist`, `ASWebAuthenticationSession`). Recomendado por seguridad y para no depender del Mac; Manel lo deja
  para más adelante.

## 2026-12-10 — Rediseño de pantallas, fase 0: estado de las capturas

- **Las funciones de estado viven en `store_desk_core/domain/screenshot_status.dart`**, junto a
  `appleImageIssues` y `googleImageIssues`, que reutilizan. Solo leen lo ya leído y guardado; lo que se
  envía lo sigue decidiendo `planScreenshots`, que no se toca.
- **Igual o distinto se compara como el plan**: en App Store por `appleAssets` (id local de cada asset
  colocado) y en Google por sha256. Un mismo número en otro orden es un cambio.
- **Obligatorias solo en App Store** (`AppleShotGroup.required`). En Google no se marca «Falta»: la app
  no sabe qué exige Google a cada idioma; el mínimo de 2 de teléfono se ve como «Problema» si el
  borrador deja una sola.
- **Orden de los estados**: problema > igual > falta > cambio. Un borrador que vacía una obligatoria
  se ve como «Falta». Un borrador en un idioma que la tienda no tiene es «Problema» (el plan lo bloquea
  con `noLocale`). Sin lectura de la tienda, un borrador se ve como cambio sin número de origen.
- **Piezas de diseño con estados propios** (`DeskCellState`), no con el enum del dominio: así sirven
  también para Textos en fases posteriores.

## 2026-12-10 — Rediseño de pantallas, fase 1: matriz de capturas

- **La matriz es la entrada del panel Capturas** y el editor de siempre pasa a ser el detalle de una
  casilla, con «Todos los idiomas» para volver. La barra de pendientes (Descartar, Simular, Aplicar)
  queda fija abajo en las dos vistas, con las mismas claves y acciones de antes.
- **Un solo selector de tipo** para las dos tiendas: «Capturas» enseña App Store y Google; cabecera y
  búsqueda solo App Store; los tipos promocionales de Google solo Google. El editor conserva sus
  selectores por tienda.
- **«Solo dispositivos principales» vale también para Google**: TV y Wear se esconden salvo que
  tengan capturas o borrador, como los tamaños antiguos de App Store.
- **La matriz lee las dos tiendas al abrir** (antes Google solo se leía al elegir su pestaña). Es una
  lectura: abre y borra una edición de Google, como la pestaña.
- **Idiomas por su código**: no hay nombres de idioma en la app; la búsqueda filtra por código.
- **Pendiente**: «N imágenes» son las imágenes distintas del borrador, no las que de verdad se suben
  (eso depende de lo leído y lo dice Simular).

## 2026-12-10 — Rediseño de pantallas, fase 2: un idioma

- **Un grupo plegable por ranura de la tienda elegida**, en lugar de los desplegables de idioma,
  dispositivo y tipo: App Store enseña capturas, después cabecera y búsqueda; Google, los tipos de
  captura y después los promocionales. Empiezan abiertos los que tienen borrador, un problema o una
  obligatoria vacía, y el que se abrió desde la matriz.
- **«Tamaños antiguos»**: los tamaños de App Store que no son principales y no tienen nada en ese
  idioma (ni en la tienda ni en el borrador) van juntos en un grupo plegado. Sustituye a «Todos los
  tamaños» en esta vista; la matriz conserva «Solo dispositivos principales».
- **Grupo activo**: el último que se abrió o se tocó (un toque en cualquier parte del grupo). Se
  marca con borde y «Aquí se añaden», y la biblioteca dice «Se añaden a: …». Al cambiar de idioma se
  queda en el mismo dispositivo si existe. Si no hay ninguno, el primero de los abiertos.
- **«Solo las que sirven» activado por defecto**, como en la maqueta, con «Se ven N de M» para que
  no parezca que faltan imágenes. Solo cuentan los problemas de medida (`appleSize`, `exactSize`,
  `googleSize`, `googleRatio`); formato, peso o transparencia se siguen viendo en el borrador.
- **Anterior y Siguiente recorren todos los idiomas en el orden de la matriz** (alfabético), sin
  el filtro de la matriz: con un filtro, el idioma que se arregla saldría de la lista mientras se
  edita.
- **Sin arrastrar y soltar**: botones de siempre (añadir, mover, sacar). No hay texto «Suelta aquí».
- **Tiendas por idioma**: se ven las vinculadas que tienen ese idioma, tienen borrador para él o aún
  no se han leído; si ninguna cumple, todas las vinculadas (para ver sus avisos).
- **«Traer de…»** junta «Copiar de <idioma>», «Usar las de App Store» y «Usar la cabecera»; se
  puede usar también sin borrador. En una obligatoria vacía, «Usar las de <idioma>» si otro idioma
  tiene borrador para esa ranura.

## 2026-12-10 — Rediseño de pantallas, fase 3: copiar a otros idiomas y selección

- **El cálculo vive en `store_desk_core/domain/screenshot_copy.dart`** (`copyShotsToLocales`,
  `shotSlotEmpty`), junto a `screenshot_status.dart`, sin Flutter y con tests propios. Solo cambia
  el borrador con `withSlot`; lo que se envía lo sigue decidiendo `planScreenshots`.
- **Solo se copia el borrador** del idioma de origen. Las ranuras sin borrador salen desactivadas
  («vacío, no hay nada que copiar»); se listan las principales y las que el origen tiene en el
  borrador.
- **«Vacía» = sin capturas en la tienda y sin borrador.** Un borrador vacío (quitar todas) cuenta
  como decisión tomada: no se rellena. Sin lectura de la tienda, cuenta como 0.
- **«Solo los vacíos»** marca los idiomas con alguna de las ranuras elegidas vacía (los que
  «rellenar solo los vacíos» cambiaría). «Los que no tienen borrador»: ninguna de las ranuras
  elegidas tiene borrador. Un destino que ya es igual no cuenta como cambio.
- **«Cuántas se sustituyen» cuenta ranuras**, no imágenes: «se sustituyen 2 ranuras».
- **«Usar estas en todos los idiomas» desaparece del grupo**: lo hace el diálogo con «Todos» y
  «Sustituir las suyas por estas».
- **Selección de la matriz**: la barra va fija encima de «Pendiente de aplicar» para que se vea con
  muchas filas. Al cambiar el filtro o la búsqueda se desmarcan las filas que dejan de verse: las
  acciones nunca tocan filas ocultas. «Dejar como en la tienda» quita del borrador solo las ranuras
  de las columnas que se ven (tipo elegido y «Solo dispositivos principales»), con confirmación.
- **Desde la matriz** el diálogo deja elegir tienda (si hay dos) e idioma de origen entre los que
  tienen borrador; los destinos son los idiomas marcados que tiene esa tienda.

## 2026-12-10 — Rediseño de pantallas, fase 4: Versiones como centro de la versión

- **Los resúmenes viven en `store_desk_core/domain/version_overview.dart`** (`versionShotsSummary`,
  `versionShotsAttention`, `versionTextsSummary`), junto a `screenshot_status.dart`, que reutilizan.
  Solo cuentan con lo ya leído y el borrador local; no tocan el plan ni lo que se envía.
- **App Store se lee al abrir Versiones; Google Play no.** Las capturas (`appleShotsProvider`) y la
  ficha (`appleListingProvider`) de App Store son lecturas sin efectos, con la misma clave de
  plataforma que usa el panel Capturas. Leer las capturas o la ficha de Google abre una edición,
  así que de Google solo se usa el borrador local y las notas del lanzamiento, que ya se leían
  aquí. Por eso Google dice «Sin cambios pendientes» o «N idiomas con borrador», nunca «N de M».
- **Cifras solo en la versión que se prepara** (la editable en App Store o borrador en Google; si
  no hay, la más nueva) y solo si lo leído es de esa versión (`versionString`). Al elegir una
  anterior se ven el alcance y las acciones, sin cifras: el borrador es de la versión en
  preparación. Las notas de Google de cada lanzamiento sí salen en cualquier versión.
- **«Idiomas que piden atención» solo mira capturas** (obligatoria vacía o problema), que es lo
  único que se sabe sin leer más. «Sin novedades» queda fuera: no se sabe si la tienda lo exige.
- **Imágenes promocionales usan el alcance de las capturas** (`VersionDatum.screenshots`): en App
  Store la cabecera y la búsqueda van con la versión; en Google el gráfico es de toda la ficha. No
  se añade un dato nuevo a `kVersionScope`. «Abrir imágenes» abre la matriz con el gráfico
  destacado (o la cabecera si la app solo está en App Store).
- **Se quita el cuadro fijo «Qué cambia con cada versión»** y sus textos: la leyenda de la tarjeta
  («Versión: sale con esta versión», «Toda la ficha: cambia para todos en cuanto se aprueba») y
  las etiquetas por fila lo sustituyen. Binario y despliegue se ven en las tarjetas de cada
  tienda; nombre y subtítulo, en Textos. «Datos para la revisión» ya no se nombra en esta pantalla.
- **«Ir a Textos» pide el cambio al marco** con `openTextsRequestProvider`, igual que el Resumen
  pide Cuentas con `openAccountsRequestProvider`.
- **«Editar» o «Preparar» en una tarjeta** solo en la versión que abre «Preparar versión» (la
  editable de App Store o la siguiente): editable en App Store, borrador en Google, o «Preparar»
  si esa tienda aún no la tiene. Abre el mismo panel que «Preparar versión nueva».
- **Se ven 5 versiones** y «Ver las N anteriores»; la elegida se ve siempre.

## 2026-12-10 — Rediseño de pantallas, fase 5: Textos

- **El estado de cada idioma y lo pendiente por tienda viven en
  `store_desk_core/domain/listing_locale_status.dart`** (`listingLocaleStatus`,
  `listingStorePending`, `listingFieldOfVersion`), sin Flutter y con tests propios. Cuentan como la
  pantalla de antes: solo la plataforma que se ve y solo lo que difiere de la tienda.
- **Un idioma a la vez en el centro** en lugar del acordeón: se elige en la lista de la izquierda
  (las filas conservan la clave `locale-header-<tienda>-<idioma>`) o con Anterior y Siguiente, que
  recorren todos los idiomas sin el filtro, como en Capturas. Empieza elegido el primero (en Google,
  el idioma por defecto). Al añadir un idioma, se elige.
- **Lista de idiomas común**: `DeskLocaleList` (sistema de diseño) sirve a Capturas y a Textos. La
  nota de cada idioma dice «nuevo», «N cambios» y «N avisos»; el punto es rojo si un aviso bloquea,
  naranja con avisos, azul con cambios y verde si está al día. Los avisos son los de
  `validateListing` (límite, obligatorio, URL que falta, palabras clave).
- **Grupos por alcance**: en App Store, «De la versión» lleva descripción, palabras clave, texto
  promocional, novedades y URL de soporte (`ListingScope.version` y `always`: el texto promocional
  vive en la versión aunque se cambia siempre); «De toda la ficha», nombre, subtítulo y URL de
  privacidad. En Google Play todo va en «De toda la ficha». La etiqueta de alcance es la de
  `DeskScopeTag`, con el número de la versión pendiente o de la que se ve.
- **El nombre ya no sale en la cabecera del idioma**: en el acordeón servía para reconocer un idioma
  cerrado; ahora el campo Nombre está siempre a la vista. Se quita el test de «sin nombre, —».
- **Selector de tienda con su pendiente** («App Store · 3 pendientes», «Google Play · al día»): cuenta
  campos cambiados, idiomas nuevos y la versión por crear. Conserva los iconos «Con avisos» y «No se
  pudo leer». Sustituye a la marca «Con borrador».
- **Descartar, Simular y Aplicar pasan a `DeskPendingBar`** con «Pendiente de aplicar: App Store: 2
  idiomas, 3 campos · Google Play: 1 idioma, 1 campo · versión 1.1 nueva». Claves
  `listing-simulate` y `listing-apply` de siempre; Descartar estrena `listing-discard`. Sin borrador,
  la barra dice el texto de antes («Sin cambios: no hay nada que simular ni aplicar»).
- **En iPhone**, una columna: la lista de idiomas va plegada en «Idiomas» encima del idioma elegido
  (como en Capturas) y la barra de lo pendiente apila sus botones. Su buscador se vacía al plegarla.
- **Se quitan cuatro textos sin uso** (`listingToggleLocale`, `listingDiscardApp`, `listingSimulate`,
  `listingApply`) y «Añadir idioma» y «Copiar URL a otros idiomas» llevan «…» porque abren un
  diálogo.

## 2026-12-10 — Rediseño de pantallas, fase 6: marco de la app y «Pendiente de aplicar»

- **Lo pendiente vive en `store_desk_core/domain/pending_drafts.dart`** (`pendingDrafts`), junto a
  los demás cálculos del rediseño. Solo lee `LocalData`: borrador de textos, de capturas (con
  `shotPendingSummary`) y versión en preparación (`ReleaseDraft`). Los borradores de apps que ya no
  están en la lista no cuentan.
- **Precios no sale en lo pendiente**: no guarda borrador. Lo propuesto se calcula al abrir el
  producto con sus ajustes (que sí se guardan, pero son una configuración, no un cambio por
  aplicar). Inventar un borrador de precios cambiaría el modelo de datos; queda fuera.
- **Textos cuenta como la barra de Textos** («2 idiomas, 3 campos · versión 2.4.0 nueva»), pero
  con todo el borrador: sin leer la tienda no se sabe si un campo ya la iguala.
- **«Abrir» lleva a la sección donde se aplica**: textos a Textos (`openTextsRequestProvider`);
  capturas y versión a Versiones (nuevo `openVersionsRequestProvider`, hermano del de Textos).
  Desde el Resumen de todas las apps elige antes la app. Capturas abre Versiones y no el panel de
  capturas: no hay petición para abrirlo desde fuera y no se añade una.
- **Sin línea de estado de la versión en la tienda**: el Resumen de una app no lee versiones de
  las tiendas y la fase no añade lecturas. Solo se ve la versión en preparación del borrador local
  («Versión 2.4.0 en preparación: App Store, Google Play»).
- **Navegación sin cambios**: la barra lateral ya cambia entre Resumen, Precios, Textos y Versiones.
  Solo gana un punto azul (`nav-pending-<sección>`) en Textos y Versiones cuando hay borrador; con
  la barra plegada, el punto va sobre el icono.
- **Hueco cero sin borradores**: la tarjeta y su separación no se pintan si no hay nada, así los
  goldens del Resumen (sin borradores) no cambian.

## 2026-12-10 — Rediseño de pantallas, fase 7: Precios

- **Sin cambios en el cálculo ni en lo que se envía**: `computeRows`, `rowsOnFallbackFx`,
  `preparePricePreview`, `planChanges` y `applyChanges` se llaman igual y con lo mismo. Simular y
  Aplicar siguen enviando los territorios marcados.
- **Filtros con su número en lugar de «Solo cambios»**: «Todos», «Con cambios» (el de inicio, como
  «Solo cambios» encendido), «Sin tipo de cambio» (filas sin propuesto) y «Con cambio de respaldo»
  (las de `rowsOnFallbackFx`, las mismas del aviso). Los dos últimos solo salen si hay alguna fila
  o si están elegidos. Desaparece el texto «N territorios · M cambian»: lo dicen los filtros. No
  hay filtro «fallaría»: la pantalla no lo calcula sin simular.
- **Simular y Aplicar pasan a `DeskPendingBar`** con «Pendiente de aplicar: 2 territorios de Pro en
  App Store» y los textos de siempre en los botones («Simular 2 cambios», «Aplicar 2 cambios»),
  que usan las pruebas. La barra gana tres opciones: `showDiscard` (Precios no guarda borrador, no
  hay nada que descartar), textos propios de los botones y `stackWidth` (con textos largos se
  apila antes, a 760 px). Claves nuevas `pricing-simulate` y `pricing-apply`.
- **Ajustes en una sola franja** (`pricing-settings`): precio base, ajuste por poder adquisitivo
  (el mismo deslizador, más corto), tabla, factores y, en Google, terminación y límite. Son los
  controles de siempre; el precio base sigue siendo el primer campo. «Mantener el precio a quien ya
  está suscrito» no está en esta pantalla hoy (es de Ajustes) y no se añade: la nota de debajo lo
  sigue diciendo.
- **Precio propuesto que cambia en la píldora de «cambio»** (`DeskStatusPill`, con la letra de las
  cifras gracias a su nuevo `style`). El cálculo del ancho de columnas suma el relleno de la
  píldora. Se lee igual que antes: «Precio modificado: …».
- **Lista de productos**: cada uno dice su precio base guardado (`basePrices`) y, si ya se abrió en
  esta sesión, «N cambios» (`pricingChangesProvider`, en memoria). No se lee la tienda para los
  que no se han abierto: no se sabe y no se dice. Los grupos App / Compras / Suscripciones y su
  despliegue son los de antes.
- **En el teléfono sigue la lista y la ficha con «Atrás»** en vez de un selector: ya existía, tiene
  pruebas propias y funciona igual con la franja y la barra.
- **`_cellColors` solo pide el color de aviso para «Falta»**: así la píldora de «cambio» sirve en
  pantallas que se prueban sin el tema de Store Desk.

## 2026-12-10 — Rediseño de pantallas, fase 8: Historial, Apps y Ajustes con Cuentas

- **La vista del historial vive en `store_desk_core/domain/history_view.dart`** (`historyKind`,
  `historyOutcome`, `historyMatches`, `historyByDay`), sin Flutter y con tests propios. Solo leen
  las entradas guardadas; no cambia cómo se escriben.
- **Tipos del historial**: los que ya existen. `kind` dice textos, versiones o capturas; sin `kind`,
  descuentos si el detalle lleva `type: discount` y si no, precios. Los filtros solo enseñan los
  tipos que hay (y «Todo»).
- **Resultado**: sin fallos, «Aplicado» (punto verde); con fallos y algún cambio, «Parcial»
  (naranja); solo fallos, «Falló» (rojo). Los números de siempre siguen en la línea de debajo,
  que ahora lleva la hora y no la fecha: la fecha es la del grupo («Hoy», «Ayer» o «30 nov 2026»,
  con el reloj de `overviewClockProvider` para poder probarlo).
- **Búsqueda** en el nombre guardado (app y producto) y en cualquier valor del detalle (país,
  idioma, mensaje de la tienda). Los números de los filtros cuentan todo el historial, no lo
  filtrado.
- **Apps**: cada fila dice «N borradores sin aplicar» (los de `pendingDrafts`, fase 6) o «Al día»
  y una píldora por tienda («App Store», «Google Play: sin vincular»). La fila pasa de `DeskRow` a
  una propia para que las píldoras bajen de línea en el teléfono; conserva `app-row-<id>` y abrir
  al pulsar. La cabecera de una app abierta (`app_detail.dart`) no cambia: sale en los goldens del
  Resumen y sus acciones (importar, unir, separar, icono) quedan igual.
- **Cuentas**: la cabecera de cada cuenta lleva punto y píldora: «Conectada», «Sin conectar»,
  «Con error» (AdMob con la última lectura fallida, `admobSyncFailedProvider`) o «Conectada, con un
  aviso» (App Store o Google Play con informes que no se pudieron descargar,
  `metricsSyncErrorProvider`, o con «Guardar y comprobar» diciendo que no hay permiso). Para lo
  último, la fila de acceso a informes anota su resultado en `reportAccessResultProvider` (memoria
  de la sesión). Ninguna comprobación nueva, nada cambia en el llavero.
- **Servidor MCP y tablas**: el MCP usa la misma cabecera, así que cambia solo de estilo (píldora
  en lugar de etiqueta); su lógica y la de las tablas no se tocan.

## 2026-12-10 — Rediseño de pantallas, fase 9: Widgets de iOS y macOS (parte Dart)

- **El resumen del widget lleva `pendingDrafts`**: cuántos borradores locales hay por aplicar en
  todas las apps (`pendingDrafts(data).length`, los mismos que el Resumen de la fase 6). Solo se
  escribe si es mayor que 0, como `ads`. Sale de los datos locales: ni tiendas ni credenciales.
- **`kWidgetSnapshotVersion` sigue en 1**: la clave es opcional. Un widget anterior la ignora
  (`JSONDecoder` no falla con claves de más) y el nuevo lee un resumen anterior como «0
  borradores». Es la misma regla que se siguió con `ads` (plan widgets-anuncios).
- **Se vuelve a guardar el resumen cuando cambia el número de borradores**: `widgetSyncProvider`
  escucha también `localDataProvider` y solo guarda si el número cambia (o al llegar los datos por
  primera vez), con el histórico que ya hay. Otros cambios de los datos locales (ajustes, cachés)
  no reescriben el widget. Si aún no hay histórico, el número llega con el siguiente guardado.

## 2026-12-10 — Rediseño de pantallas, fase 9: Widgets de iOS y macOS (parte Swift, sin compilar)

- **Cambio en píldora**: subida y bajada llevan el mismo texto y color de antes sobre un fondo del
  mismo color al 15 % (`Capsule`). Estable sigue siendo la flecha gris sin fondo. Las etiquetas de
  accesibilidad no cambian.
- **Punto de estado en el pie**: naranja si falta el ingreso de una tienda o el periodo es parcial
  (faltan días); verde en el resto, también con «Datos hasta el X», que es lo normal (como en el
  mockup). Los textos del pie y su orden no cambian; el punto se oculta a VoiceOver porque el texto
  ya dice el aviso.
- **«N borradores por aplicar» solo en el mediano** y solo si hay alguno, abajo a la izquierda con
  el pie a la derecha. Se traduce en `Localizable.xcstrings` con plural (`%lld`, one/other) en
  inglés y español, como el resto de textos del widget.
- **Solo APIs que el widget ya usaba o de SwiftUI básico** (`Capsule`, `Circle`,
  `background(_:in:)`, `layoutPriority`); no cambian el tipo del widget, su intent, los tamaños,
  los App Groups ni el proyecto de Xcode. Va en un commit aparte del de Dart: si no compila en el
  Mac, se revierte solo.

## 2026-12-12 — Revisión de arquitectura: puertos, adaptadores y registro de conexiones

- **El núcleo es hexagonal y la prueba de capas no admite excepciones**: `core`, `domain`,
  `application` y `ports` no importan `adapters` ni `data`. Opciones: dejar una lista de
  pendientes que solo encoge (así se hizo durante la migración) o cerrarla. Se cerró al sacar el
  último archivo (`desk_queries`), para que un import nuevo hacia fuera falle en CI.
- **Las escrituras van tras puertos de construcción de peticiones** (`ports/*_writing.dart`), y los
  adaptadores delegan en los constructores que ya tenían `AscClient` y `PlayClient`. Se descartó
  reescribir las peticiones como comandos de dominio: cambiaba lo que se envía sin poder probarlo
  con cuentas reales. Precios es la excepción: su planificación por tienda sí se movió entera a
  una estrategia por tienda (`PricePlanner`).
- **Una conexión se describe con datos** (`ConnectionDescriptor`, `kConnections`) y su interfaz se
  apunta en `kConnectionUis` (tarjeta, estado, refresco propio). Microsoft Store no se implementa:
  se deja el hueco.
- **`LocalData` sigue siendo un único archivo**: un guardado es todo o nada. Lo que cambia es el
  acceso: cada tema tiene su repositorio (`AppRecords`, `HistoryLog`) y las pantallas no reescriben
  el agregado entero.
- **La lógica de las pantallas que envían vive en controladores** (`ListingController`,
  `ScreenshotsController`, `ReleaseController`) y en `ApplyFlow`; los widgets se quedan con
  diálogos y avisos.
- **Enmienda de la constitución v1.1.0** (principios 7 y 8) para que digan esto.

## 2026-12-13 — Descarga de tipos de cambio e índices de nivel de precios

- **Fuentes públicas, gratuitas y sin clave**, tras dos puertos (`ExchangeRateSource`,
  `PriceLevelSource`) con un adaptador cada uno en `adapters/rates/`.
- **Tipos de cambio: ExchangeRate-API, acceso abierto** (`open.er-api.com/v6/latest/USD`,
  https://www.exchangerate-api.com/docs/free). Una vez al día, ~160 monedas, pide atribución (la
  pantalla la enseña). Se descartaron los tipos de referencia del BCE y frankfurter: unas 30
  monedas, y Google Play cobra en muchas más (NGN, VND, PKR…).
- **Índices: Banco Mundial, PA.NUS.GDP.PLI** («Price level index (GDP)», EE. UU. = 100, CC BY 4.0,
  https://data.worldbank.org/indicator/PA.NUS.GDP.PLI), dividido entre 100. El indicador clásico
  PA.NUS.PPPC.RF (EE. UU. = 1) está en los archivos del Banco y la API responde «not found».
- **No son conexiones**: no llevan credenciales ni tarjeta en Cuentas, así que no entran en
  `kConnections`; la app las monta en `providers.dart`, como `kPricePlanners`.
- **Descargar no guarda**: los valores se mezclan en el editor de la PPP elegida como un CSV
  importado; se guardan con «Guardar como versión nueva», que avisa de los valores muy alejados de
  los de fábrica. La PPP de fábrica no ofrece descargar: hay que duplicarla.

## 2026-12-18 — Microsoft Store (spec microsoft-store)

- **Tercera tienda en el dominio** (`Store.microsoft`) y conexión en el registro, con su tarjeta en
  Cuentas. Las capacidades se apuntan cuando su adaptador está hecho, así que una pantalla que
  aún no la sabe usar no la ofrece.
- **Solo las tiendas enlazadas**: el Resumen (de una app y de todas) y la lista de Apps ya no
  enseñan tarjetas ni píldoras de tiendas en las que la app no está (petición de Manel). Una app
  enlazada a una tienda sin cuenta conectada sí enseña su tarjeta, con el aviso de conectarla
  (`UnavailableReason.noAccount`); antes se veía como «no enlazada». Microsoft Store tampoco sale
  en la barra lateral mientras no esté conectada (`ConnectionUi.listedWhenOff`).
- **Credencial en un solo JSON** (`microsoft.credentials`), como AdMob: tres textos, sin archivo.
  Se comprueba listando las apps antes de guardar.
- **API clásica de análisis** (`/v1.0/my/analytics/*`) y no la de informes programados de
  Partner Center Insights: responde al momento, día a día, sin crear consultas ni esperar CSV.
  No pasa por la copia local de informes; el histórico local se guarda igual que el de las otras
  tiendas, en su espacio (`microsoft-<hash del inquilino>`).
- **Ingresos sin impuestos** (precio pagado − impuesto) y en US$ de Microsoft; sin reembolsos
  porque la API no los da.

## 2026-12-22 — Gráfico de evolución (spec grafico-resumen)

- **Dentro del Resumen**, no en una sección nueva: los totales hacen de selector y el gráfico se
  pliega (Manel). «Estadísticas» queda para cuando haya más contenido, por ejemplo países.
- **Una cifra a la vez**: descargas y dólares en dos ejes sugieren relaciones que no existen.
- **Dibujado con `CustomPaint`**, sin librería de gráficas: hacen falta huecos, tramos
  incompletos y marcas numeradas, y así no entra una dependencia.
- **Un día sin publicar corta el total** aunque otras tiendas ya tengan datos: sumarlas a medias se
  leería como una caída.
- **«Todo» va por años** si alguna parte solo existe como bloque de Apple: no se reparte.
- **Antes y después**: 7 días a cada lado, sin el día del cambio, solo de la app y tiendas
  cambiadas. No se compara hasta tener los 7 días posteriores.
- **Morado para Microsoft Store en el gráfico**: su azul no se distingue del de App Store.

## 2026-12-23 — Logros y leaderboards (spec juegos)

- **Todo queda preparado, nada se publica**: en Apple, versión en `PREPARE_FOR_SUBMISSION`; en
  Google, borrador. Se publica desde App Store Connect y Play Console.
- **Recursos `v2` de Game Center**: los `v1` están obsoletos.
- **«Juegos» solo se ve en juegos**: Game Center activo en la ficha pública, ID de Play Games o la
  marca del editor de la app. No gasta cuota de las tiendas.
- **El ID de proyecto de Play Games se escribe a mano**: ninguna API lo da a partir del paquete.
- **Simular ejecuta el mismo envío con un emisor que solo apunta las peticiones**, así no puede
  enseñar algo distinto de lo que se manda.
- **Iconos de Google por ZIP**: la API dejó de aceptarlos. El ZIP lleva solo los logros nuevos del
  borrador, porque Google no dice que la importación actualice los que ya existen.
- **Lista y ficha juntas** (Manel, entre tres propuestas): la ficha tenía unos 30 controles. No sigue
  a Textos, que tiene muchos campos por idioma; un logro tiene tres.
- **Importar logros solo para App Store**: Play Console ya importa los de Google con sus iconos, que la
  API no admite. Formato propio en CSV, con una fila por logro e idioma, porque Apple no tiene uno.
- **Una fila mala deja fuera su logro entero**, no se importa a medias; un icono que falta solo avisa.
- **Importar completa los logros que ya existen** (2026-12-24, pedido por Manel): se reconocen por su id, solo
  entra lo que cambia y una celda vacía no borra. Un icono ya subido se da por igual si coinciden nombre y
  tamaño del archivo, porque los de la tienda no se bajan para compararlos.
- **Añadir a un borrador de envío no es enviarlo** (2026-12-24, pedido por Manel): sigue sin haber ninguna
  petición que envíe a revisión. Se reutiliza el borrador que haya, porque uno sin enviar parece que no se
  puede borrar con la API.
- **El modo consulta es un ajuste del dispositivo, no de las claves** (2026-12-24, pedido por Manel): igual en
  todas las plataformas y desactivado de fábrica. Además de ocultar la edición, los clientes de las tiendas
  rechazan cualquier escritura. Lo que solo cambia datos locales (apps, cuentas, tablas PPP) sigue permitido.
  La CLI y el MCP no lo leen.

## 2026-12-24 — Estimación de descargas con Firebase (spec estimacion-firebase)

- **Fuente: `first_open` de Google Analytics**, aprobada por Manel. No hay otra API oficial con descargas
  más recientes, y leer Play Console con la sesión de una persona se descartó: no es una API.
- **Sumada a la cifra, con nota**: Manel prefirió ver el total con las estimadas y, debajo, cuántas son.
  Se guarda aparte del histórico real y no entra en comparaciones ni en el efecto de los cambios. Los widgets también la suman.
- **Se ajusta por app** con la proporción de los últimos 28 días publicados; sin al menos 7 días y 20
  aperturas no se ajusta.
- **iOS también**, a petición de Manel: la misma cuenta de servicio lee las apps de iOS de Analytics.
- **Se activa a mano** en la tarjeta de Google Play: sin permiso en Analytics solo daría errores. No es
  otra conexión del registro porque usa la misma cuenta de servicio y no tiene credencial propia.
- **En la demo no sale**: sus informes llegan hasta ayer.

## 2026-12-24 — El Resumen en pantallas estrechas

- **Una fila por cifra y avisos cortos** por debajo de 640 px, a petición de Manel: con tres columnas los
  avisos ocupaban más que las cifras. El detalle de las estimadas se abre al pulsar el aviso. En
  escritorio no cambia.

## 2026-12-30 — Páginas personalizadas de App Store (spec paginas-personalizadas)

- **Fases 1 a 3**, elegidas por Manel: ver, crear y editar, y palabras clave, visibilidad y borrador de envío.
- **Contenido en borrador, acciones sueltas aparte**: crear una página, preparar una versión, mostrarla u
  ocultarla y añadirla a revisión se envían al confirmarlas, porque lo demás depende de que ya existan.
- **Se completa lo que Apple no copie**: su documentación no dice qué copia desde una plantilla. Se espera, se
  vuelve a leer y solo se añade lo que falte.
- **Las palabras clave no se copian al duplicar una página**: Apple recomienda que cada una lleve a una sola.
- **Sin borrar páginas ni idiomas**: no se puede deshacer y se hace en App Store Connect.
