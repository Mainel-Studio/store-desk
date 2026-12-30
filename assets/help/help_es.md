# Primeros pasos {#start}

Store Desk gestiona tus apps de App Store, Google Play y Microsoft Store desde un solo sitio: precios regionales, descuentos, textos de la ficha, capturas, versiones y métricas.

## El recorrido básico

1. Conecta tus cuentas en **Ajustes › Cuentas** (App Store Connect, Google Play, Microsoft Store o las que uses).
2. En **Apps**, pulsa **Recuperar apps** para traer las apps de las tiendas.
3. Elige una app en el selector de arriba de la barra lateral. Verás sus secciones: **Resumen**, **Precios**, **Ficha** (Textos, Capturas e imágenes y, en App Store, Páginas) y **Versiones**. Los juegos tienen además **Juegos**.
4. Haz los cambios. Se guardan como **borrador** en este equipo.
5. Pulsa **Simular** para ver exactamente qué peticiones se enviarían. No se envía nada.
6. Pulsa **Aplicar** y confirma. Store Desk vuelve a leer la tienda justo antes de enviar.
7. Revisa el resultado en **Historial**.

## Lo que Store Desk nunca hace

- No envía nada sin que pulses **Aplicar** y confirmes.
- No envía versiones de App Store a revisión ni publica versiones. Eso lo haces tú en App Store Connect y Play Console.
- En Google Play, una versión queda siempre en borrador en el carril elegido. La lanzas tú desde Play Console.
- En Microsoft Store, los cambios van a un envío de Partner Center con **publicación manual**. Solo va a certificación cuando pulsas **Enviar a certificación** en Versiones, y no sale hasta que lo publicas en Partner Center.

> En Google Play, los cambios de textos y capturas sí se envían a revisión al aplicar, porque Google no deja guardarlos sin enviarlos. Si tienes activada la publicación gestionada (Play Console › Resumen de publicación), no se publican hasta que pulses «Publicar» allí.

## La barra lateral

- Arriba, el selector de app. «Todas las apps» muestra el Resumen general y la lista de apps.
- Un punto junto a una sección indica que tiene un borrador sin aplicar.
- Abajo ves el estado de cada cuenta (verde: conectada; gris: sin conectar; rojo: con error). Al pulsarlo se abre **Ajustes › Cuentas**.
- **Ayuda** abre esta guía. En el Mac también está en el menú **Ayuda** (⌘?).

# Configurar las cuentas {#accounts}

Store Desk funciona con una sola tienda o con varias. Las cuentas se configuran en **Ajustes › Cuentas**.

## App Store Connect

1. En App Store Connect, ve a **Usuarios y acceso › Integraciones › App Store Connect API**.
2. Crea una **clave de equipo** con rol **App Manager** o **Admin**. Las claves de equipo valen para todas las apps de la cuenta.
3. Anota el **Issuer ID** y el **Key ID** y descarga el archivo **.p8**. Apple solo deja descargarlo una vez: guárdalo en un sitio seguro.
4. En Store Desk, escribe el Issuer ID y el Key ID, pulsa **Elegir .p8**, elige el archivo y pulsa **Probar y guardar**.

Si la prueba falla, revisa que los dos ID sean de la misma clave y que la clave no esté revocada.

## Google Play

1. En Google Cloud, crea un proyecto (o usa uno que tengas) y activa la **Google Play Android Developer API**.
2. Crea una **cuenta de servicio** y descarga su clave en formato **JSON**.
3. En Play Console, ve a **Usuarios y permisos**, invita el correo de la cuenta de servicio y dale acceso a tus apps con permiso para gestionar productos, precios y la ficha de la tienda.
4. En Store Desk, pulsa **Elegir JSON y guardar** y elige el archivo.

Para que **Recuperar apps** pueda listar tus apps de Google, activa también la **Google Play Developer Reporting API** en el mismo proyecto de Google Cloud (APIs y servicios › Biblioteca). Si no la activas, puedes escribir el package de Android a mano al crear la app.

## Microsoft Store

Microsoft usa una aplicación de Microsoft Entra ID asociada a tu cuenta de Partner Center.

1. En Partner Center, abre **Configuración de la cuenta › Administración de usuarios › Aplicaciones de Microsoft Entra** y pulsa **Agregar aplicaciones de Microsoft Entra** (o crea una nueva).
2. Dale el rol **Administrador** (Manager). Sin él, Store Desk puede leer pero no cambiar nada.
3. Abre la aplicación y pulsa **Agregar clave**. Anota el **ID de inquilino**, el **ID de cliente** y la **clave secreta**. La clave solo se ve una vez y caduca: cuando caduque, crea otra y cámbiala aquí.
4. En Store Desk, escribe los tres datos en **Microsoft Store** y pulsa **Probar y guardar**. Store Desk lista tus apps para comprobar que funciona.

Microsoft Store solo aparece en la barra lateral cuando está conectada.

## Dónde se guardan las claves

- En el Mac, en el llavero protegido de macOS, nunca en archivos de la app. Solo Store Desk puede leerlas y no te pide permiso. La primera vez que abres una versión nueva, mueve ahí las claves guardadas por versiones anteriores, y macOS puede preguntarte una vez por cada una.
- En el iPhone y el iPad, en el llavero del dispositivo.
- En Windows, cifradas para tu cuenta de usuario.

### Sincronizar claves con iCloud

En el Mac, el iPhone y el iPad, **Ajustes › Cuentas › Sincronizar claves con iCloud** guarda las claves en el Llavero de iCloud. Viene desactivada.

- Tus otros dispositivos con el mismo Apple ID usan las mismas claves en cuanto activan también la opción. No hace falta enlazar las cuentas de nuevo.
- Todos los dispositivos que sincronizan tienen los mismos permisos. Si quieres permisos distintos en el Mac y en el iPhone (por ejemplo, solo lectura en el iPhone), crea cuentas distintas en cada tienda y deja la opción desactivada.
- Si al activarla ya hay claves sincronizadas desde otro dispositivo, se usan esas y se borran las de este.
- Quitar o cambiar una cuenta afecta a todos los dispositivos que sincronizan.
- Al desactivarla, las claves se quedan solo en este dispositivo y se borran de iCloud: los demás dispositivos dejan de tenerlas.
- Necesitas el Llavero de iCloud activado. La clave del servidor MCP no se sincroniza.

## Ver y cambiar una cuenta

Una cuenta conectada solo muestra su estado: si está **Conectada**, qué clave usa y si las **Estadísticas del Resumen** están **Activadas** (con el número de vendedor o el bucket de informes) o **Sin configurar**. Los datos no se ven ni se pueden tocar sin querer.

- Para ver o cambiar los datos, pulsa **Cambiar**. Ahí puedes elegir otro .p8 o JSON, escribir el número de vendedor o el bucket y pulsar **Probar y guardar**. **Cancelar** cierra el formulario sin guardar.
- Para quitar la clave de este equipo, pulsa **Quitar**. Store Desk te pide confirmación antes de borrarla.

# Informes para el Resumen {#reports}

Las descargas, los ingresos y las puntuaciones del Resumen salen de los informes de cada tienda. Para leerlos, cada cuenta necesita un dato más en **Ajustes › Cuentas**.

## App Store: número de vendedor

1. En App Store Connect, abre **Pagos e informes financieros** y copia tu **número de vendedor** (solo cifras).
2. En Store Desk, escríbelo en **Número de vendedor** y pulsa **Guardar y comprobar**.

Si dice que no hay informes de los últimos 7 días, revisa el número. Si dice que la clave no tiene permiso, la clave necesita acceso a informes de ventas.

## Google Play: bucket de informes

1. En Play Console, abre **Descargar informes** y pulsa **Copiar URI de Cloud Storage**. Es algo como `gs://pubsite_prod_…`.
2. En Store Desk, pégalo en **Bucket de informes** y pulsa **Guardar y comprobar**.

Para leer los **ingresos** de Google, la cuenta de servicio necesita además el permiso de cuenta **Ver datos financieros** en Play Console. Sin él, las descargas y las puntuaciones funcionan, pero los ingresos no.

## Estimación de descargas con Firebase

Google Play tarda varios días en publicar las descargas y App Store, alrededor de uno. Si tu app lleva Firebase, Store Desk puede estimar los días que faltan, en Android y en iOS. Es opcional y se configura una sola vez. Usa la cuenta de servicio de Google Play, también para las apps de iOS.

**1. Activa las API en Google Cloud**

1. En Google Cloud, elige arriba el proyecto de la cuenta de servicio que usas en Store Desk.
2. En **APIs y servicios › Biblioteca**, busca **Google Analytics Data API** y pulsa **Habilitar**.
3. Haz lo mismo con **Google Analytics Admin API**.

**2. Copia el email de la cuenta de servicio**

En **Ajustes › Cuentas › Google Play Console**, junto a **Estimación con Firebase**, pulsa **Copiar email**. Termina en `.iam.gserviceaccount.com`.

**3. Dale acceso en Google Analytics**

1. En Google Analytics, elige la propiedad de tu app. Hay una por cada proyecto de Firebase.
2. Ve a **Administrador** y, dentro de **Propiedad**, abre **Gestión de accesos**. Necesitas ser administrador de la propiedad.
3. Pulsa **+ › Añadir usuarios** y pega el email.
4. Desmarca el aviso por correo, elige el rol **Lector** y pulsa **Añadir**.
5. Repítelo con cada propiedad. Si varias están en la misma cuenta de Analytics, puedes hacerlo una sola vez en la **Gestión de accesos** de la **Cuenta**, que da acceso a todas.

**4. Actívala en Store Desk**

En **Ajustes › Cuentas › Google Play Console**, junto a **Estimación con Firebase**, pulsa **Activar**. Store Desk reconoce cada app por su package en Android y por su bundle ID en iOS, y dice en qué tiendas la ha encontrado. Si das acceso a otra propiedad más adelante, pulsa **Volver a comprobar**.

> Si Analytics rechaza el email, revisa que esté bien copiado y prueba otra vez al cabo de unos minutos. Si una app no aparece en Analytics, comprueba en la consola de Firebase, en **Configuración del proyecto › Integraciones**, que Google Analytics está activado. Si lo activas ahora, solo hay datos desde ese momento.

## Copia local de informes

Los informes ya descargados se guardan en este equipo y solo se piden los que faltan. **Borrar copia local** obliga a descargarlos otra vez. Cuidado: Apple solo conserva los informes diarios y mensuales durante un tiempo limitado; los que la tienda ya no tiene no se pueden recuperar.

# AdMob {#admob}

AdMob añade los ingresos por anuncios al Resumen. Es solo lectura.

1. En **Ajustes › Cuentas › AdMob**, pulsa **Enlazar AdMob** e inicia sesión con tu cuenta de Google en el navegador.
2. Cuando lleguen los datos, pulsa **Asociar apps** para decir a qué app de Store Desk corresponde cada app de AdMob. Las que coinciden se asocian solas. Puedes **Ignorar** las que no quieras ver.
3. **Actualizar** vuelve a pedir los datos.

Para usar AdMob en el iPhone sin volver a enlazar, en el Mac pulsa **Exportar** (fila «Usar en el iPhone»), pasa el archivo al iPhone por AirDrop o iCloud Drive, impórtalo con **Importar desde el Mac** y borra el archivo después. El archivo no va cifrado y da acceso de lectura a tu cuenta. Si tienes activada **Sincronizar claves con iCloud** en los dos dispositivos, no hace falta: el iPhone ya usa la cuenta de AdMob del Mac.

**Desenlazar** borra la credencial de este equipo. Los ingresos ya guardados se conservan.

# Apps {#apps}

La página **Apps** (con «Todas las apps» elegido) lista las apps que gestiona Store Desk.

## Traer las apps de las tiendas

Pulsa **Recuperar apps**. Store Desk lee las apps de cada tienda conectada y te deja elegir cuáles añadir. Si una app está en App Store y Google Play con el mismo identificador, Store Desk propone unirlas en una sola («Misma app en varias tiendas»). Una app de Microsoft Store se propone unida a la que se llama igual, porque Partner Center no tiene bundle id. Puedes dejarlas **Separadas**.

## Crear una app a mano

Pulsa **Nueva app**, ponle nombre, elige la app de App Store Connect y escribe el **package de Android**. **Probar** comprueba que la cuenta de Google tiene acceso a ese package.

## Acciones de una app

En el menú de acciones de cada app:

- **Editar**: cambia el nombre o los enlaces con cada tienda. Aquí se enlaza la app de **Microsoft Store** (eliges su app de Partner Center). Si es un juego, activa **Es un juego** y escribe su ID de Play Games.
- **Elegir icono…** y **Actualizar icono**: si cada tienda tiene un icono distinto, eliges cuál usa Store Desk.
- **Unir con una app de otra tienda…**: junta dos apps que son la misma, sean de la tienda que sean y aunque se llamen distinto. Aparecen las apps registradas y las de tus cuentas de las tiendas en las que esta app aún no está.
- **Separar App Store…**, **Separar Google Play…**, **Separar Microsoft Store…**: saca esa tienda a una app nueva; el resto se queda en esta.
- **Quitar de Store Desk**: la quita de Store Desk. Las tiendas no cambian y su historial se conserva.

> Una app de Store Desk es un ID de Apple y un package de Google. Una app universal (iOS y macOS en el mismo registro de Apple) es una sola app. Una app de Mac con un registro propio es otra app distinta.

# Resumen y métricas {#overview}

## Resumen de todas las apps

Con «Todas las apps» elegido, **Resumen** muestra los totales de todas tus apps y una tarjeta por app con descargas, ingresos y puntuación.

- **Periodo**: 7 días, 30 días, 90 días, 1 año o Todo. Cada cifra se compara con el periodo anterior.
- **Gráfico**: pulsa Descargas, Ingresos o Anuncios en los totales para ver su evolución; pulsa otra vez la misma cifra para ocultarla. La línea gris es el periodo anterior. Puedes separar el total por tienda o por app.
- **Cambios en este periodo**: lo que has aplicado desde Store Desk, numerado también en el gráfico, con la media diaria de los 7 días anteriores y los 7 posteriores en esa app y esas tiendas. La fecha es la del envío: una versión o unos textos pueden publicarse después. La diferencia dice qué pasó, no por qué.
- **Ingresos** son siempre ingresos menos reembolsos, en todas las pantallas.
- **Descargas de Google Play** cuentan todas las instalaciones, reinstalaciones incluidas.
- **Descargas estimadas**: si activas la estimación con Firebase, las descargas incluyen las que se calculan para los días que Google Play o App Store aún no han publicado, y debajo ves cuántas son; en el teléfono, pulsa ese aviso para ver los días y las tiendas. En el gráfico de 7 y 30 días van con línea discontinua. Firebase cuenta la primera vez que se abre la app tras instalarla, no la descarga, y Store Desk lo ajusta con lo que se han diferenciado las dos cifras en las últimas semanas de cada app. También salen en los widgets. No cuentan en la comparación con el periodo anterior ni en «Cambios en este periodo». Cuando llega el dato de la tienda, las sustituye.
- **Puntuación**: en App Store, la media de los países donde tienes descargas; en Google Play, la media que da Google; en Microsoft Store, la media de todas las valoraciones por estrellas.
- **Microsoft Store**: descargas de la app e ingresos de la app y sus complementos, sin impuestos y en dólares. Microsoft no da los reembolsos en su API, así que no se restan.
- Solo se ven las tarjetas de las tiendas en las que está la app. Si una tienda está enlazada pero su cuenta no está conectada, la tarjeta lo dice.
- **Pendiente de aplicar** lista los borradores de todas las apps que aún no has aplicado.

## Cómo se actualizan los datos

La primera vez que una cuenta tiene acceso a los informes, Store Desk descarga todo el histórico y lo guarda por días en este equipo. Después solo pide lo nuevo. Cambiar de periodo no usa la red: solo filtra los datos guardados. **Actualizar** (o **Actualizar todas**) fuerza una lectura nueva.

Las tiendas publican los informes con retraso: «Datos hasta el…» indica el último día disponible.

## Resumen de una app

Al elegir una app se abre su Resumen: los totales del periodo con su gráfico y sus cambios, el estado de publicación en cada tienda y lo pendiente de aplicar en esa app. Sin acceso a los informes, solo se ven las tarjetas de cada tienda.

# Precios {#pricing}

En **Precios** ajustas el precio de la app, de los productos (compras dentro de la app) y de las suscripciones en cada país.

## Cómo calcula Store Desk el precio

Para cada país, Store Desk parte de un **precio base en US$**, lo ajusta por **poder adquisitivo** (paridad de poder de compra, PPP) y lo convierte a la moneda local.

- **Factor mín.** y **Factor máx.** limitan cuánto puede bajar o subir el precio respecto al base.
- **Terminación**: automática, siempre en ,99 o en números redondos.
- En Apple se elige el **punto de precio** real más cercano. En Google se redondea y se respetan los límites de la tienda (activa **Límite de 10.000 US$** si tu cuenta de Google admite precios más altos).
- Por defecto se usan los **tipos de cambio de cada tienda**. Si una tienda no da el suyo, se usa el de la tabla PPP y la fila lo avisa: revísala antes de aplicar.
- Cada app usa la tabla PPP predeterminada, salvo que elijas otra en Precios.

## Cambiar precios

1. Elige un producto en la lista de la izquierda.
2. Escribe el precio base y ajusta los factores y la terminación.
3. La tabla muestra para cada país el precio actual, el propuesto y la diferencia. Usa la búsqueda y los filtros (Con cambios, Sin tipo de cambio, Con cambio de respaldo).
4. Marca los territorios que quieres cambiar (**Todos** o **Ninguno** para ir rápido).
5. Pulsa **Simular** para ver las peticiones y luego **Aplicar**.

**Exportar CSV** guarda la tabla en un archivo.

## Lo que conviene saber

- **Apple, compras dentro de la app**: se envía el calendario de precios completo. Los precios manuales que no marques se conservan, y los precios con fecha (descuentos o cambios programados) también.
- **Apple, suscripciones**: por defecto los suscriptores actuales conservan su precio. Se cambia en **Ajustes › General**.
- **Google**: solo se cambian las regiones que el producto ya tiene configuradas. En suscripciones, el precio nuevo es para suscriptores nuevos; la migración de los actuales se hace en Play Console.
- El precio de la app en Google Play se gestiona en Play Console. Las apps gratis no se editan.

# Descuentos {#discounts}

Los descuentos temporales se crean desde **Precios**, con el producto elegido: **Mostrar descuentos › Nuevo descuento**.

1. Escribe el **porcentaje** (de 1 a 99), el **primer día** y el **último día** (incluido). Los días se interpretan en la zona horaria que se indica, igual para las dos tiendas.
2. Elige las **tiendas**.
3. Revisa la tabla: las filas con ⚠ tienen un descuento real que se aleja más de 5 puntos del pedido o están en el precio mínimo de la tienda.
4. Pulsa **Simular** y luego **Aplicar**.

Límites:

- Un descuento dura como mucho un año y empieza como pronto mañana (hora del Pacífico en App Store).
- Solo puede haber un descuento programado o activo por producto.
- En App Store, el producto debe estar aprobado.
- De momento no hay descuentos para el precio de la app ni para suscripciones.

Para quitar un descuento, retíralo desde su fila en la lista de descuentos y confirma con **Retirar**. Un descuento creado fuera de Store Desk se retira desde App Store Connect.

# Tablas PPP {#ppp}

En **Ajustes › PPP** están los índices de nivel de precios por país y los tipos de cambio de respaldo que usa el cálculo de precios.

- **Por defecto** son los valores de fábrica. Es de solo lectura: **Duplicar** crea una copia que sí puedes cambiar.
- **Nueva PPP** crea una tabla nueva. **Usar por defecto** la hace la predeterminada para todas las apps.
- Cada cambio guardado crea una **versión nueva**. Puedes abrir versiones anteriores; guardar una crea otra versión con esos valores.
- **Importar CSV…** carga valores en formato `ISO;valor` (índices, EE. UU. = 1) o `MONEDA;unidades por 1 US$` (tipos de cambio).
- **Descargar tipos actuales** (ExchangeRate-API) y **Descargar del Banco Mundial** (índice de nivel de precios) traen datos públicos. Solo funcionan en una tabla tuya, no en la de fábrica.

Si un valor es más del doble o menos de la mitad del de fábrica (o un tipo de cambio más del triple o menos de un tercio), Store Desk pide confirmación por si es un error al teclear.

El Historial guarda qué tabla y versión se usó en cada cambio de precios.

# Textos de la ficha {#texts}

En **Textos** editas los textos de la ficha de cada tienda, por idioma.

## Qué campos hay

- **App Store**: nombre, subtítulo, URL de la política de privacidad y URL de soporte (de toda la ficha); descripción, palabras clave y texto promocional (de la versión).
- **Google Play**: título, descripción corta y descripción completa.
- **Microsoft Store**: descripción, descripción corta, características y palabras clave (una por línea) y novedades de esta versión. El nombre es uno de tus nombres reservados y se cambia en Partner Center.
- Las **novedades** se escriben en **Versiones**, al preparar la versión.

Cada campo lleva una etiqueta: **Versión** (sale con esa versión) o **Toda la ficha** (cambia para todos en cuanto se aprueba).

## Campos en solo lectura

En App Store, la descripción, las palabras clave y las novedades solo se pueden cambiar si hay una versión en preparación. El nombre y el subtítulo, si hay información de app editable. Para desbloquearlos, pulsa **Preparar versión**, escribe el número y aplica: la versión se crea al aplicar, junto con los textos.

## Editar

- La lista de idiomas muestra cuáles tienen cambios o avisos. Usa los filtros **Con cambios** y **Con avisos**.
- Store Desk avisa de lo que la tienda rechazaría: textos que pasan del límite, campos obligatorios vacíos, palabras clave repetidas o que ya están en el nombre, espacios junto a las comas.
- **Añadir idioma…** da de alta un idioma nuevo; puedes copiar los textos de otro.
- **Copiar URL a otros idiomas…** rellena las URL de privacidad y de soporte en los idiomas que no las tienen.
- **Descartar** vuelve un campo, un idioma o todo el borrador al texto de la tienda.

## Simular y aplicar

**Simular** muestra lo que se enviará, lo que no se incluye y por qué, y los **conflictos**: textos que cambiaron en la tienda después de que empezaras a editar. **Aplicar** vuelve a leer la tienda y no envía un campo que haya cambiado entretanto.

> Leer Google Play abre y cierra una edición. Si alguien tiene otra edición abierta con la misma cuenta, puede interrumpirla.

## Microsoft Store

Los textos se leen del envío en curso de Partner Center o, si no hay, del último publicado. Al aplicar, Store Desk crea un envío nuevo (copia del último publicado) o usa el que está sin enviar, pone los textos y lo guarda con publicación manual. **No lo envía a certificación**: eso lo haces en **Versiones** o en Partner Center, cuando el envío tenga todo lo que quieres.

Límites: 20 características de 200 caracteres y 7 palabras clave de 40 caracteres, con 21 palabras en total.

> Si un envío ya está en certificación, no se puede cambiar nada hasta que termine. Y si editas en Partner Center un envío que creó Store Desk, Microsoft ya no deja cambiarlo desde la API: termina ese envío allí.

# Importar borrador (fichas desde una carpeta) {#import}

**Importar borrador…**, en **Textos**, carga de una vez los textos y las imágenes de una app desde una carpeta del disco. Sirve para preparar una versión con muchos idiomas sin rellenar campo a campo. No se envía nada a las tiendas: después revisas, simulas y aplicas como siempre.

## Estructura de la carpeta

```
<carpeta>/
├── fichas.json                  textos (obligatorio)
├── es/                          un idioma, como en el JSON
│   ├── app-store/
│   │   ├── iphone/              capturas de iPhone
│   │   ├── ipad-13/             capturas de iPad 13"
│   │   ├── header.png           cabecera (opcional)
│   │   └── search-results.png   búsqueda (opcional)
│   └── google-play/
│       ├── 01-….png             capturas de teléfono
│       ├── tablet-7/            tablet 7" (opcional)
│       ├── tablet-10/           tablet 10" (opcional)
│       └── feature-graphic.png  gráfico destacado (opcional)
└── ja/ …
```

- El nombre de cada carpeta de idioma tiene que coincidir con una clave del JSON (`es`, `ja`, `zh-Hans`…). Las carpetas que no coinciden se ignoran. Pueden estar a cualquier profundidad.
- Imágenes PNG o JPEG, de hasta 50 MB. Se colocan por orden de nombre: numéralas (`01-`, `02-`…).
- Todo es opcional menos el JSON. Una carpeta que solo tiene `google-play/` solo cambia las imágenes de Google Play.

## El JSON de textos

Store Desk lee el primer `.json` de la carpeta con esta forma (hasta 5 MB). La clave de primer nivel es el idioma:

```
{
  "es": {
    "ios_locale": "es-ES",
    "play_locale": "es-ES",
    "ios": {
      "name": "…", "subtitle": "…",
      "keywords": "…,…,…", "promo": "…",
      "description": "…", "whats_new": "…",
      "privacy_url": "…", "support_url": "…"
    },
    "play": { "title": "…", "short": "…", "full": "…" }
  }
}
```

- `ios_locale` es el código de App Store (`es-ES`, `ja`, `zh-Hans`…) y `play_locale` el de Google Play (`es-ES`, `ja-JP`…). Sin uno de ellos, ese idioma no se toca en esa tienda. Hace falta al menos uno.
- Cualquier campo se puede omitir. Los vacíos se ignoran.
- Las notas de versión de Google Play no van aquí: se escriben en **Versiones**.

## Dónde va cada imagen

- `app-store/iphone/` y `app-store/ipad-13/`: al primer tamaño de iPhone o de iPad que acepte todas las imágenes, hasta 10.
- `app-store/header.*`: cabecera de la página de producto (3840×1646 o 5244×2950, PNG sin transparencia).
- `app-store/search-results.*`: imagen de resultados de búsqueda (de 1920×1280 a 3840×2560, o 5244×2950).
- `google-play/*`: capturas de teléfono, de 2 a 8.
- `google-play/tablet-7/` y `tablet-10/`: capturas de tablet, hasta 8.
- `google-play/feature-graphic.*`: gráfico destacado, 1024×500.

## Qué hace la importación

1. Elige la carpeta. Store Desk la lee junto con las fichas actuales de las tiendas.
2. Un resumen muestra cuántos campos de texto, idiomas nuevos, ranuras e imágenes se importan, y los avisos de lo que se salta. Si algo no cuadra, cancela: no se guarda nada hasta que pulses **Guardar en el borrador**.
3. Cada texto entra en el borrador como un cambio sobre el valor actual de la tienda. Los idiomas que la tienda no tiene se añaden como idiomas nuevos. Cada ranura importada sustituye a la del borrador; lo demás se conserva.

> En App Store, los textos necesitan una versión editable o una versión preparada en Store Desk. Prepárala antes de importar.

## Orden para aplicar

1. **Textos › Simular › Aplicar**, para que los idiomas nuevos existan en cada tienda.
2. **Capturas e imágenes › Aplicar**, primero App Store y luego Google Play.
3. Envía la versión a revisión tú mismo en App Store Connect y Play Console.

Para llenar una segunda ranura del mismo tipo (por ejemplo otro tamaño de iPhone), importa otra carpeta que solo tenga el JSON y las carpetas `iphone`. Cada importación sustituye solo las ranuras que llena.

# Capturas e imágenes {#screenshots}

En **Capturas e imágenes** gestionas las capturas y las imágenes promocionales de cada tienda, por idioma y dispositivo.

## La matriz

La vista principal es una tabla: una fila por idioma y una columna por dispositivo. Cada celda indica si está igual que en la tienda, si tiene un borrador sin aplicar, si falta una obligatoria, si una imagen no sirve o si el idioma no existe en esa tienda. Usa la búsqueda, los filtros (**Con cambios**, **Incompletos**, **Con problemas**) y **Solo dispositivos principales** para centrarte.

Puedes seleccionar varios idiomas y:

- **Copiar capturas desde otro idioma…**
- **Vaciar ranura…**: deja vacía una columna; al aplicar se quitan de la tienda sus imágenes. Útil para dejar un tamaño que ya no usas.
- **Dejar como en la tienda**: quita del borrador lo que habías cambiado.

## Editar un idioma

Pulsa un idioma para abrir su editor. Cada dispositivo es un grupo plegable que muestra lo que hay en la tienda y el borrador. La **biblioteca** de la derecha guarda tus imágenes (se copian a Store Desk); filtra solo las que sirven para el grupo abierto. Puedes ordenar, sacar o añadir imágenes, traerlas de otro idioma o usar las de App Store en Google Play.

## Imágenes promocionales

- **App Store**: cabecera de la página de producto e imagen de resultados de búsqueda, una por dispositivo. Van con la versión en preparación y solo se ven en iOS y iPadOS 27 o posterior.
- **Google Play**: gráfico destacado (1024×500), icono (512×512) y banner de TV (solo apps de Android TV).

## Aplicar

- **App Store**: se sustituyen las capturas de las ranuras que cambian. La versión tiene que estar en preparación. App Store tarda un poco en procesar cada imagen.
- **Google Play**: primero **Subir y validar**, que prueba las ranuras en una edición temporal sin enviar nada. Después eliges **Enviar a revisión en Google Play** o **Conservar borrador local**.

Si App Store aún procesa las imágenes o algo queda a medias, la ranura lo dice: vuelve a aplicar en unos minutos.

# Versiones {#versions}

**Versiones** muestra las versiones de la app en cada tienda y te deja preparar la siguiente. Store Desk prepara la versión; nunca la envía a revisión ni la publica.

## Ver las versiones

Cada tienda tiene su tarjeta con el estado de la versión (en preparación, en revisión, lista para publicar, publicada…), la build o los códigos de versión, el tipo de publicación y el porcentaje de despliegue. Debajo, **Contenido de la versión por idioma** resume novedades, capturas, imágenes promocionales y textos, y lista los idiomas que piden atención.

## Preparar una versión nueva

Pulsa **Preparar versión nueva** y escribe el **número de versión**. Después, para cada tienda:

**App Store**

- **Plataforma** (si la app tiene varias).
- **Build**: elige una ya procesada. Store Desk no sube binarios de Apple: súbela antes con Xcode o Transporter.
- **Publicación**: manual, al aprobarse o programada (con fecha).
- **Despliegue en 7 días**: activar o quitar el lanzamiento gradual.
- **Novedades** por idioma.

**Google Play**

- **Carril**: producción, pruebas abiertas, cerradas, internas o uno propio.
- **App bundle (.aab)**, opcional: se sube al aplicar y su versionCode se añade a la versión. Sin .aab, marca un versionCode que ya esté en Google Play.
- **Nombre del lanzamiento** y **novedades** por idioma (hasta 500 caracteres). **Copiar de App Store** reutiliza las de Apple.

Luego **Simular** y **Aplicar**. En App Store se crea la versión y se rellenan sus datos. En Google Play la versión queda **en borrador** en el carril elegido; la lanzas tú desde Play Console.

> En el Mac, el permiso para leer el .aab dura mientras Store Desk está abierto. Si cierras la app antes de aplicar, vuelve a elegir el archivo.

**Descartar borrador** borra lo preparado en este equipo, sin tocar las tiendas.

## Microsoft Store

Si la app está en Microsoft Store, arriba aparece su tarjeta: el envío en curso (su estado, sus paquetes y lo que dice Microsoft) y el último publicado.

- **Subir paquete MSIX**: elige el .msix (o .msixbundle) y confirma. Se añade al envío sin enviar (o a uno nuevo) y se sube a Partner Center. No se envía a certificación.
- **Enviar a certificación**: manda el envío en curso, con todo lo que lleva (textos, paquetes…), a certificación de Microsoft con **publicación manual**. Cuando Microsoft lo apruebe, lo publicas tú en Partner Center.

# Páginas personalizadas {#pages}

**Páginas**, dentro de **Ficha**, reúne las páginas de producto personalizadas de App Store: versiones de tu ficha con texto promocional y capturas propios, cada una con su enlace. Apple admite hasta 70 por app, solo en apps de iPhone y iPad ya publicadas. Google Play no deja gestionar las suyas desde fuera de Play Console.

## Ver y copiar el enlace

Elige una página en la lista para ver su estado, sus idiomas, textos, capturas y palabras clave. **Copiar enlace** copia la dirección para usarla en anuncios, correos o redes.

## Crear una página

Pulsa **Nueva página**, ponle nombre (solo lo ves tú) y elige con qué empezar: la versión publicada de la app, otra página o una vacía. Se crea en App Store Connect en preparación: nadie la ve todavía.

## Editar

- El **texto promocional** (170 caracteres), las **capturas** y las **palabras clave** son de cada idioma. **Al abrir la app, ir a** es un enlace profundo de tu app, el mismo en todos los idiomas (iOS 18 o posterior).
- Las capturas salen de la misma biblioteca de imágenes que **Capturas e imágenes**.
- Los cambios se guardan como borrador. **Simular** enseña qué se enviaría y **Aplicar** lo envía cuando confirmas.
- Una página aprobada no se puede cambiar directamente: pulsa **Preparar versión nueva**. La publicada sigue a la vista, con el mismo enlace, hasta que Apple apruebe la nueva.

## Palabras clave

Con **Asignar palabras…** eliges qué búsquedas pueden enseñar esta página en vez de la ficha normal. La lista sale de las palabras clave de la versión aprobada de tu app. Usa cada palabra en una sola página.

> En una página publicada, el cambio de palabras clave puede verse en App Store al aplicar, sin pasar por revisión. Store Desk te avisa antes.

## Mostrar, ocultar y revisión

- **⋯ › Ocultar en App Store…** hace que quien abra el enlace deje de ver la página. Se puede volver a mostrar.
- **⋯ › Añadir a revisión en App Store…** la añade a un borrador de envío. Store Desk no lo envía: pulsa **Enviar a revisión** en App Store Connect. Cuando Apple la aprueba, se publica sola.

Store Desk no borra páginas ni idiomas; eso se hace en App Store Connect.

# Juegos {#games}

**Juegos** reúne los logros y leaderboards de Game Center (App Store) y de los Servicios de juegos de Play (Google Play). Los que se llaman igual en las dos tiendas salen juntos en una fila.

La sección aparece si la app tiene Game Center en su ficha publicada. Si no, abre **Editar** en el menú de acciones de la app y activa **Es un juego**.

## Conectar Google Play

1. En Play Console, abre el juego y ve a **Crecer › Servicios de juegos de Play › Configuración y gestión › Configuración**. Copia el **ID de proyecto** (solo números).
2. En Store Desk, abre **Juegos**, pega el ID y pulsa **Traer logros**. Si la sección no aparece, abre **Editar** en el menú de acciones de la app y activa **Es un juego**.
3. La cuenta de servicio necesita permiso para editar los juegos en Play Console › Usuarios y permisos.

App Store no necesita nada más: se usa la misma clave de API. Si el juego aún no tiene Game Center, actívalo antes en App Store Connect.

No hay que importar lo que ya tienes en las tiendas: Store Desk lo lee al abrir Juegos.

## Revisar

- Cambia entre **Logros**, **Leaderboards** y **Grupos** (solo App Store). Elige uno en la lista y su ficha se abre al lado.
- **⋯ › Por revisar** enseña los que tienen idiomas que faltan, iconos que faltan o datos distintos en cada tienda. Quita el filtro con la ✕.
- Debajo de la lista ves los puntos que llevas: App Store admite 1000 en total y Google Play 2000.
- Si dos filas son el mismo logro con nombres distintos, abre la de App Store y usa **⋯ › Emparejar con Google Play…**.

## Crear y editar

Pulsa **Nuevo logro** (o **Nuevo leaderboard**, o **Nuevo grupo**) o elige uno de la lista. Los textos van primero: cambia de idioma en el desplegable, que también sirve para añadir o quitar idiomas. Los puntos y el resto de datos están abajo, en **Datos › Cambiar**. **Crear también en…** copia a la otra tienda un elemento que solo está en una.

- Los campos bloqueados ya no se pueden cambiar porque el elemento está publicado.
- **⋯ › Archivado** (App Store) lo quita del juego sin borrarlo. Store Desk no borra logros ni leaderboards.
- **Se repite** (App Store) pone a cero un leaderboard cada cierto tiempo.
- **⋯ › Reordenar en App Store** cambia el orden en que los ven los jugadores.

## Importar logros de un archivo

Para crear o completar muchos logros de App Store a la vez, usa **⋯ › Importar logros de un archivo…**. Hace falta un CSV en UTF-8 con una fila por logro e idioma; **Guardar una plantilla** te da uno con ejemplos (no está en iPhone ni iPad).

- **id**, **reference_name**, **points**, **hidden** y **repeatable** son del logro: basta con ponerlos en su primera fila. En las demás, repite el **id** o déjalo vacío.
- **locale**, **name**, **before_earned** y **earned** son de cada idioma.
- **icon** es el nombre del archivo del icono. Si solo lo pones en un idioma, vale para todos.

Elige a la vez el CSV y los iconos, o un ZIP con todo. Antes de importar ves qué entra y qué no. Nada se envía hasta que pulses **Aplicar**.

Puedes importar el mismo archivo otra vez. Un logro que ya existe se reconoce por su **id** (o por **reference_name** si no pones id) y solo entra lo que cambia: textos, idiomas nuevos e iconos. Una celda vacía no borra nada, y los puntos de un logro publicado no cambian. Si el archivo dice que un logro tiene los cambios en el borrador, solo falta aplicarlos.

En Google Play, importa los logros desde Play Console, que sí admite los iconos.

## Iconos

- **App Store**: un PNG o JPEG de 1024 × 1024 por idioma. Se sube al aplicar.
- **Google Play**: Google no deja enviar iconos desde fuera de Play Console. Para los logros nuevos, elige un icono de 512 × 512 y usa **⋯ › ZIP de logros para Play Console**. Impórtalo en Play Console y elimina esos logros del borrador: si además los aplicas, se crean dos veces.

## Añadir a revisión en App Store

**⋯ › Añadir a revisión en App Store…** añade de una vez los logros, leaderboards y grupos preparados a un borrador de envío, sin entrar en cada uno. Usa el borrador que ya hay o crea uno nuevo. Lo que está incompleto o tiene cambios sin aplicar sale en la lista con el motivo.

Store Desk no envía el borrador: cuando esté todo, pulsa **Enviar a revisión** en App Store Connect. Mientras un elemento esté en el borrador, sus textos e iconos no se pueden cambiar; para cambiarlos, quítalo antes del borrador en App Store Connect.

Los primeros logros, leaderboards o grupos de una app tienen que ir con una versión de la app que use Game Center. Añade esa versión al mismo borrador en App Store Connect.

## Aplicar

**Simular** enseña qué se enviaría; **Aplicar** lo envía cuando confirmas. Nada se envía a revisión ni se publica:

- **App Store**: los textos y los iconos quedan preparados. Después añádelos a revisión, como se explica arriba.
- **Google Play**: quedan como borrador. Publícalos tú en Play Console › Servicios de juegos de Play.

> En App Store, los puntos, la visibilidad, el orden y el resto de datos de un elemento ya publicado pueden cambiar para los jugadores al aplicar, sin pasar por revisión. Store Desk te avisa antes.

# Borradores y «Pendiente de aplicar» {#drafts}

Todo lo que cambias en Textos, Capturas e imágenes, Páginas, Versiones y Juegos se guarda como borrador en este equipo hasta que lo aplicas. Puedes cerrar Store Desk y seguir otro día.

- En la barra lateral, un punto marca las secciones con borrador.
- **Pendiente de aplicar**, en el Resumen, lista los borradores de todas las apps; **Abrir** te lleva a cada uno.
- La barra **Pendiente de aplicar** de cada pantalla resume lo que cambiará y tiene **Descartar**.
- Los borradores no se comparten entre equipos: lo que preparas en el Mac no aparece en el iPhone.

# Historial {#history}

**Historial** guarda todo lo que se ha enviado a las tiendas, agrupado por día: precios, descuentos, textos, versiones, capturas, páginas y juegos.

- Filtra por tipo, busca por app o detalle, o marca **Solo con fallos**.
- Cada entrada indica si se aplicó, quedó parcial o falló. Ábrela para ver el detalle de cada petición.
- El historial es local: no se borra al quitar una app.

# Ajustes {#settings}

## General

- **Apariencia**: sistema, claro u oscuro.
- **Idioma**: sistema, español o inglés.
- **Usar los tipos de cambio de cada tienda**: si se desactiva, se usan los de la tabla PPP.
- **Mantener el precio a los suscriptores actuales de Apple**: si se desactiva, las bajadas se aplican a todos y las subidas piden su consentimiento.
- **Versión de regiones de Google Play**: solo de respaldo; cámbiala si Google pide una más reciente.
- **Copiar copia de seguridad**: copia al portapapeles tus datos locales (apps, ajustes, tablas, historial). No incluye las claves.
- **Modo consulta**: ver más abajo.
- **Modo demo**: ver más abajo.

## Modo consulta

Con el **Modo consulta** activado ves las descargas, los ingresos, los precios, los textos, las capturas, las versiones y los juegos, pero no puedes editarlos ni enviar nada a las tiendas. Usa las mismas claves: no necesitas otras con menos permisos.

- Viene desactivado y es un ajuste de cada dispositivo. Puedes tenerlo en el móvil y no en el ordenador.
- Para editar, pulsa **Activar edición** en la barra que aparece dentro de cada app. Para volver a solo consultar, actívalo de nuevo en Ajustes › General.
- Los borradores no se pierden: siguen ahí cuando vuelves a activar la edición.
- Lo que solo cambia Store Desk sigue disponible: importar, crear o quitar apps, las cuentas y las tablas PPP.

## Modo demo

Con el **Modo demo** activado, Store Desk muestra apps de ejemplo con datos inventados y la publicación en tiendas desactivada. Sirve para explorar la app o hacer capturas sin tocar tus cuentas. Al desactivarlo (o al reiniciar la app) vuelves a tus datos.

# Agentes de IA (MCP) {#mcp}

El **servidor MCP** deja que los agentes de IA de este ordenador (Claude, Cursor…) consulten tus apps, productos, precios, textos, versiones y capturas. Es **solo lectura**: un agente no puede cambiar nada en las tiendas.

1. En **Ajustes › Cuentas › Servidor MCP**, activa **Atender a los agentes de IA**.
2. En **Cómo conectar un agente**, copia el bloque de tu agente (Claude Code, Cursor u otros, Claude Desktop). Ya lleva la dirección y la clave.
3. Pégalo en la configuración del agente.

- Solo funciona con Store Desk abierto y solo desde este ordenador.
- No compartas la clave. **Nueva clave** invalida la anterior al momento; tendrás que actualizarla en cada agente.
- Si dice que el puerto está ocupado, cierra el otro programa que lo usa y pulsa **Reintentar**.

# Widgets {#widgets}

Store Desk tiene widgets para el escritorio del Mac y la pantalla de inicio del iPhone y el iPad, en tamaño pequeño y mediano. Muestran descargas e ingresos del periodo que elijas (hoy, 7 días, 30 días, 90 días o este mes), la comparación con el periodo anterior y cuántos borradores tienes sin aplicar. En «Editar widget» eliges también qué cifras salen: descargas, ingresos y anuncios (estos, si has conectado AdMob). El mediano añade un gráfico por días, y ahí mismo eliges si enseña descargas, ingresos, anuncios o ingresos y anuncios juntos, y si va en barras o en línea. Si has activado la estimación con Firebase en ese dispositivo, las descargas incluyen las estimadas y el widget dice cuántas son.

Los widgets usan los datos guardados en el equipo: abre Store Desk de vez en cuando para que se actualicen.

# Problemas frecuentes {#troubleshooting}

## Google Play

- **«Envía esta app a revisión automáticamente»**: Google no deja guardar cambios sin enviarlos en algunas apps. No se ha aplicado nada. Revisa Play Console › Resumen de publicación.
- **Límite diario de Google**: Google limita las consultas y los cambios guardados por día. Se renuevan a medianoche de California (hacia las 9:00 en España).
- **No se listan mis apps**: activa la Google Play Developer Reporting API o escribe el package a mano.
- **Sin ingresos de Google**: falta el permiso «Ver datos financieros» de la cuenta de servicio.
- **La estimación con Firebase da un error**: si dice que una API no se ha usado o está desactivada, actívala en el proyecto de Google Cloud que indica y espera unos minutos. Si no coincide ninguna app, da acceso de lector a la cuenta de servicio en la propiedad de Google Analytics de cada proyecto de Firebase.

## Microsoft Store

- **«Hay un envío en curso»**: el envío ya está en certificación o publicándose. Espera a que acabe.
- **La API no puede cambiar el envío**: se editó en Partner Center. Termínalo o bórralo allí.
- **No se conecta**: revisa que la aplicación de Entra ID tenga el rol Administrador en Partner Center y que la clave secreta no haya caducado.

## App Store

- **Campos en solo lectura**: prepara una versión nueva (en Textos o en Versiones).
- **«App Store aún procesa las imágenes»**: espera unos minutos y vuelve a aplicar.
- **No hay builds**: sube la build con Xcode o Transporter y espera a que termine de procesarse.

## En general

- **Elegir un .p8 o un JSON no hace nada**: si el archivo está en iCloud sin descargar, Store Desk no puede leerlo y a los 15 segundos lo dice. En Finder, haz clic derecho sobre él › **Descargar ahora** y vuelve a elegirlo.
- **La tienda está ocupada (503)**: Store Desk envía por lotes y reintenta solo.
- **«La tienda cambió»**: alguien cambió algo en la tienda mientras editabas. No se envió nada: vuelve a simular.
- **macOS pide permiso para el llavero**: solo pasa una vez, al mover las claves de una versión anterior. Pulsa «Permitir siempre».
- **No se pudo leer el archivo de datos locales**: Store Desk guarda una copia del archivo tal como estaba y te dice dónde.
- **No aparecen los botones para editar o aplicar**: puede que el modo consulta esté activado. Pulsa **Activar edición** en la barra de la app.
- **Algo falla y no está en esta lista**: abre **Acerca de › Informar de un error** para contarlo en GitHub. Para dudas e ideas está **Acerca de › Comunidad**.

# Tus datos {#data}

- Store Desk se conecta directamente a App Store Connect, Google Play, Microsoft Partner Center y AdMob. No hay ningún servidor intermedio.
- Las claves van al llavero del dispositivo (o, en Windows, cifradas para tu usuario). Solo salen de él si activas **Sincronizar claves con iCloud**: entonces van a tu Llavero de iCloud, que gestiona Apple, y nunca a Mainel Studio.
- Las apps, los ajustes, los borradores y el historial están en un archivo local. En el Mac: `~/Library/Application Support/com.mainelstudio.store-desk/store_desk.json`.
- Las imágenes que añades a la biblioteca se copian a la carpeta de Store Desk.
- Store Desk no incluye ningún modelo de IA. Un agente conectado por MCP solo recibe lo que pide.
