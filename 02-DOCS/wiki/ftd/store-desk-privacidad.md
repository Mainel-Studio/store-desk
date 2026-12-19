---
branch: main
status: in-progress
---
# Política de privacidad de Store Desk

## Alcance y verificación

Borrador para una página pública de la aplicación de escritorio. El código de la app y de Store Desk Core confirma el almacenamiento local, la autenticación y las conexiones directas con las tiendas. La dirección de contacto procede de las políticas existentes de Mainel Studio. Antes de publicar, confirmar el nombre legal del responsable, la fecha de vigencia y las condiciones reales de conservación, base jurídica y transferencias aplicables a las consultas por correo.

## Borrador de la política

### Política de privacidad de Store Desk

Store Desk es una aplicación de escritorio de Mainel Studio para gestionar el catálogo, los precios y los descuentos de apps en App Store Connect y Google Play. Puedes abrir Store Desk sin crear una cuenta de Mainel Studio.

#### Datos que guarda la aplicación

Store Desk guarda en tu dispositivo las apps que vinculas, sus identificadores, la configuración, los iconos en caché, una copia de los informes de ventas e instalaciones ya descargados de las tiendas y el historial de las operaciones realizadas desde la aplicación. La copia de informes evita descargarlos otra vez; puedes borrarla en **Ajustes → Cuentas**, se borra sola al cambiar de cuenta, y en iPhone y iPad no se incluye en la copia de seguridad de iCloud. La app utiliza estos datos para recuperar tu espacio de trabajo y mostrar los cambios que has realizado. Los archivos que exportes se guardan en la ubicación que elijas.

Si conectas una tienda, introduces las credenciales de App Store Connect o importas una clave de cuenta de servicio de Google. En Windows, Store Desk protege las credenciales con el cifrado de Windows vinculado a tu cuenta de usuario. En macOS, iPhone y iPad, las guarda en el llavero protegido del dispositivo, que solo Store Desk puede leer. Si activas **Sincronizar claves con iCloud** en **Ajustes → Cuentas** (desactivada por defecto), las credenciales se guardan en tu Llavero de iCloud, cifrado y gestionado por Apple, para que tus otros dispositivos con el mismo Apple ID las usen; Mainel Studio no tiene acceso a ellas. La clave del servidor MCP nunca se sincroniza. Store Desk utiliza las claves privadas en tu dispositivo para firmar solicitudes o generar tokens de autenticación. Store Desk no envía tus claves privadas a Mainel Studio ni las incluye en las solicitudes a las tiendas.

#### Conexiones con otros servicios

Para autenticarte, consultar tu catálogo y tus informes, cargar recursos de tus apps o aplicar cambios que confirmes, Store Desk se conecta directamente a los servicios de Apple o Google que correspondan. Estas solicitudes pueden incluir tokens de autenticación, identificadores de apps o productos y los datos necesarios para la operación, como precios o descuentos. Apple y Google tratan las solicitudes conforme a sus propias políticas. Microsoft gestiona la descarga y actualización de la aplicación cuando la obtienes desde Microsoft Store.

- [Privacidad de Apple](https://www.apple.com/legal/privacy/)
- [Privacidad de Google](https://policies.google.com/privacy)
- [Privacidad de Microsoft](https://privacy.microsoft.com/privacystatement)

Store Desk no incorpora publicidad ni herramientas de analítica de uso. Tus credenciales y los datos de tu espacio de trabajo no se sincronizan con servidores de Mainel Studio.

#### Conservación y control

Las credenciales se conservan hasta que las quitas en **Ajustes → Cuentas** o las eliminas del almacenamiento seguro del sistema. Si están sincronizadas con iCloud, quitarlas o desactivar la sincronización las borra del Llavero de iCloud y de tus otros dispositivos. Puedes revocar sus permisos o eliminar las claves desde la consola de Apple o Google. El resto de los datos locales se conserva hasta que lo eliminas del almacenamiento de la aplicación. Los archivos exportados se gestionan por separado en la ubicación que hayas elegido. Eliminar datos locales no revierte los cambios que ya confirmaste en una tienda.

#### Consultas y derechos

Si escribes a Mainel Studio, recibiremos tu dirección de correo y la información que decidas incluir. Usamos esos datos para responder a la consulta y dar seguimiento a la solicitud. No envíes claves privadas, tokens ni credenciales por correo.

Puedes contactar con Mainel Studio en [mainelstudio@outlook.com](mailto:mainelstudio@outlook.com) para plantear preguntas de privacidad o ejercer los derechos que te correspondan sobre los datos que Mainel Studio trate, incluidos el acceso, la rectificación y la supresión cuando procedan. También puedes presentar una reclamación ante la autoridad de protección de datos competente.

## Siguiente paso

Integrar el borrador en el sitio siguiendo el patrón de políticas de producto y validar la ruta en local. La publicación y el uso de la URL en Partner Center quedan pendientes de revisión.
