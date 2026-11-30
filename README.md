# Store Desk

Herramienta local de macOS para gestionar y simular precios regionales de compras y suscripciones en App Store Connect y Google Play.

## Requisitos

- macOS 12 o posterior. Para compilar la GUI, instala Xcode y Flutter 3.47 o posterior con Dart 3.13 o posterior.
- Para compilar solo la CLI y MCP, usa Dart 3.4 o posterior de la serie 3.x. La configuración de apps y credenciales se hace desde la GUI.

## Interfaz gráfica

Desde la raíz del proyecto, instala las dependencias y arranca la GUI incluida.

```bash
flutter pub get
flutter run -d macos
```

Vincula una app en el catálogo y configura las credenciales en **Cuentas**. En la ficha de la app, elige un producto y pulsa **Simular** para revisar los precios propuestos y las peticiones previstas.

## CLI y MCP

Compila los dos ejecutables Dart locales. Los binarios quedan en la carpeta `build` de la raíz.

```bash
mkdir -p build
(
  cd packages/store_desk_tools
  dart pub get
  dart compile exe bin/store_desk.dart -o ../../build/store-desk
  dart compile exe bin/store_desk_mcp.dart -o ../../build/store-desk-mcp
)
```

Usa los identificadores devueltos por cada paso. Aquí `app-local` y `apple:iap:123` son ejemplos.

```bash
./build/store-desk apps list --json
./build/store-desk products list --app app-local --json
./build/store-desk prices preview --app app-local --product apple:iap:123 --base-usd 4.99 --territories US,ES --json
```

`--help` enumera las opciones y `--json` activa la salida estructurada. Los códigos de salida son `0` para éxito, `1` para fallo operativo, `2` para entrada inválida y `3` para resultado parcial.

En un cliente MCP compatible con `stdio`, registra Store Desk como servidor local. Usa la ruta absoluta al binario y deja la lista de argumentos vacía. Ejemplo para clientes con configuración `mcpServers`.

```json
{
  "mcpServers": {
    "store-desk": {
      "command": "/ruta/al/proyecto/build/store-desk-mcp",
      "args": []
    }
  }
}
```

El servidor expone `list_apps`, `list_products` y `preview_prices`. La CLI y MCP usan el mismo catálogo y el Llavero del mismo usuario de macOS, incluso con la GUI cerrada. Las consultas de productos y precios contactan con la tienda correspondiente. Simular no aplica cambios. El servidor MCP no abre un puerto y Store Desk no integra ningún modelo de IA. Los resultados se entregan al cliente MCP configurado por el usuario.

## Claves

**App Store Connect**
1. App Store Connect › Usuarios y acceso › Integraciones › App Store Connect API.
2. Crea una clave de equipo con permisos para las apps y operaciones que quieras usar y descarga el `AuthKey_XXXX.p8` (solo se descarga una vez).
3. En la app: Cuentas › Issuer ID, Key ID y el archivo .p8 › Probar y guardar.

**Google Play**
1. Google Cloud Console: crea (o usa) un proyecto, activa la Google Play Android Developer API y crea una cuenta de servicio. Descarga su clave JSON.
2. Play Console › Usuarios y permisos › Invitar usuario: el email de la cuenta de servicio, con permiso para ver datos de la app y gestionar productos y precios en las apps que quieras.
3. En la app: Cuentas › Elegir JSON y guardar.

Las claves se guardan directamente en el Llavero de inicio de sesión de macOS (servicio `com.mainelstudio.storedesk`). La CLI y MCP leen esas entradas con el mismo usuario. macOS puede pedir autorización para acceder a una entrada existente. El catálogo, los ajustes y el historial se guardan en `~/Library/Application Support/com.mainelstudio.store-desk/store_desk.json`.

Store Desk se comunica directamente con las tiendas para autenticar y consultar datos. La GUI también puede aplicar los cambios confirmados. Si conectas un cliente MCP, ese cliente recibe los resultados que solicite. No compartas exportaciones ni catálogos que contengan información que prefieras mantener privada.

## Cómo funciona

1. Desde el catálogo, importa o vincula las fichas de App Store Connect y los paquetes de Google Play.
2. Elige un producto. La app lee los precios actuales de la tienda y calcula los propuestos:
   - precio base en US$ × factor de poder adquisitivo × tipo de cambio de la propia tienda;
   - **Apple**: se elige el punto de precio real más cercano de ese territorio;
   - **Google**: redondeo a terminaciones naturales y respeto del mínimo oficial de cada moneda.
3. Revisa la tabla, desmarca lo que no quieras y pulsa **Aplicar**. Se muestra la lista de cambios antes de enviar y un registro durante el envío. Todo queda en **Historial**.

### Cómo escribe en cada tienda

| | App Store | Google Play |
|---|---|---|
| Compras (IAP) | Sustituye el calendario de precios con todos los territorios: los no seleccionados conservan su precio actual | PATCH del producto (API de productos únicos; si la cuenta usa la API antigua, `inappproducts`) |
| Suscripciones | Un cambio por territorio. Opción en Ajustes para mantener el precio a los suscriptores actuales | PATCH del plan base. Afecta a nuevos suscriptores; la migración de los actuales se hace en Play Console |

Google solo cambia las regiones que el producto ya tiene configuradas.

## Ajustes

- **Tipos de cambio de las tiendas** (activado por defecto): Apple usa las equivalencias de sus puntos de precio (incluyen impuestos locales) y Google su conversión oficial desde US$. Desactivado, se usan los tipos de cambio de respaldo editables.
- **Índice de nivel de precios** por país (EE. UU. = 1): valores aproximados, edítalos con datos actualizados del Banco Mundial.
- **Versión de regiones de Google** (`regionsVersion.version`): por defecto `2022/02`. Si Google rechaza un cambio pidiendo otra versión, cámbiala aquí.

## Estructura y pruebas

- `lib/src/features/` contiene las pantallas de Flutter.
- `packages/store_desk_core/` contiene el catálogo, el cálculo de precios y los clientes de tienda en Dart puro.
- `packages/store_desk_tools/` contiene los adaptadores de CLI y MCP.

Las pruebas usan catálogos, credenciales y respuestas de tienda sintéticos. Necesitan `openssl` en el PATH para generar claves efímeras. Desde la raíz, ejecuta las dos suites.

```bash
flutter pub get
flutter test
(cd packages/store_desk_tools && dart pub get && dart test)
```

## Licencia

El código propio de Store Desk está bajo [GPL-3.0-only](LICENSE). Los componentes de terceros conservan sus licencias y avisos. Consulta [las atribuciones](THIRD_PARTY_NOTICES.md).

## Prueba con cuidado

- La CLI y MCP solo consultan y simulan. Antes de aplicar en la GUI, revisa el producto, los territorios y el plan.
- Apple: subir el precio de una suscripción a los suscriptores actuales requiere su consentimiento. La opción por defecto los mantiene en su precio.
