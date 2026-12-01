---
type: plan
title: Plan técnico — Simulación local desde GUI, CLI y MCP
description: Paquetes, contratos, secuencia de implementación y pruebas de paridad.
tags: [sdd, plan]
timestamp: 2026-11-30
topic: sdd
slug: simulacion-precios-gui-cli-mcp
status: approved
---

# Plan técnico — Simulación local desde GUI, CLI y MCP

La [especificación](../specs/simulacion-precios-gui-cli-mcp.md) está aprobada. El plan fue aprobado el 2026-11-30. Aplica la [constitución](../constitution.md).

## 0. Global Constraints

- Dart `>=3.4.0 <4.0.0`. Flutter para la GUI de macOS, `flutter_riverpod` 2.x, `package:http` y `dart_jsonwebtoken`. Versionar los archivos de resolución de dependencias de los ejecutables.
- Capas `features → domain → data | core`. `data/` no importa `features/` ni `domain/`. Situar los modelos que usan dominio y datos en una capa compartida.
- Store Desk funciona en local. Sin backend propio, telemetría o modelo de IA. MCP usa `stdio` sin puerto. Las consultas y la autenticación de tienda son las únicas operaciones remotas de la entrega.
- Cero escrituras remotas o entradas de historial de aplicación al simular. CLI y MCP leen el catálogo. Un producto y una tienda por simulación. La GUI administra credenciales y vínculos y conserva el flujo de Aplicar.
- Credenciales solo en el Llavero de macOS, servicio `com.mainelstudio.storedesk`. Excluir secretos del catálogo, historial, resultados, logs, argumentos visibles y fixtures.
- `GPL-3.0-only`. Pruebas sin red ni claves reales. Formato limpio, análisis sin errores ni avisos y suite Flutter en verde. Añadir los controles equivalentes para los paquetes Dart.

## 1. Context & constraints

- La GUI calcula con `computeRows`, carga datos con `loadPricing` y usa `planChanges` para mostrar las peticiones previstas. `applyChanges` reutiliza el plan. Las pruebas actuales de cálculo, simulación y aplicación fijan la referencia.
- `StoreProduct.key` incluye tienda, tipo, identificador y, cuando corresponde, opción de compra o plan base de Google. El SKU visible por sí solo es insuficiente.
- `LocalStore` mezcla el formato del catálogo con `path_provider`. El nombre del servicio del Llavero difiere del identificador del bundle `com.mainelstudio.store-desk`. Verificar la ruta efectiva de la app instalada y su respaldo histórico antes de fijar la resolución en Dart puro.
- Esta fase cubre catálogo y simulación. Las escrituras desde CLI o MCP, operaciones masivas y nuevas funciones de publicación quedan fuera del alcance acordado.

## 2. Architecture

```text
GUI Flutter (raíz actual) ────┐
CLI (bin/store_desk.dart) ────┼──> casos de uso y modelos compartidos ──> clientes de tiendas
MCP (bin/store_desk_mcp.dart) ─┘                 │
                                 catálogo local y Llavero
```

Crear `packages/store_desk_core` y `packages/store_desk_tools`. La GUI y el paquete de herramientas dependen del núcleo mediante dependencias locales por ruta. Mantener el proyecto Flutter en la raíz. Dos ejecutables en un paquete Dart permiten compartir el arranque y las proyecciones JSON sin duplicar dependencias de protocolo. Mantener el mínimo del SDK actual durante la extracción. [Dependencias Dart por ruta](https://dart.dev/tools/pub/dependencies#path-packages)

- **Núcleo interno**. Aloja modelos, cálculo, planificación, lectores e integración de tiendas en Dart puro. Mover solo lo necesario para cortar las dependencias de Flutter. Usar reexportaciones transitorias si reducen cambios de importación en consumidores actuales. Mantener la coordinación de Aplicar en la GUI y reutilizar `planChanges`.
- **Adaptadores internos**. Riverpod administra estado y ciclo de vida en la GUI. CLI resuelve opciones y emite texto o JSON. MCP expone esquemas y resultados. El arranque de herramientas construye un servicio de consulta sin dependencias de UI.
- **Dependencias de ejecución**. Archivo de catálogo, Llavero y APIs de Apple y Google. El acceso de simulación se inyecta mediante contratos que exponen lectura, sin método `send`.
- **Decisión central**. Compartir la preparación y el cálculo de la simulación dentro de Dart. Los adaptadores llaman a ese código en su propio proceso, con la GUI abierta o cerrada.

## 3. Interfaces & contracts

Firmas propuestas para el núcleo. Los resultados incluyen un código estable y diagnósticos seguros por tienda cuando corresponda.

```text
CatalogReader.read() -> Future<LocalData>
PricingReader.listProducts(LinkedApp app, Store store) -> Future<StoreProducts>
PricingReader.loadPricing(LinkedApp app, StoreProduct product) -> Future<ProductPricingData>

DeskQueries.listApps() -> Future<QueryResult<List<AppSummary>>>
DeskQueries.listProducts(String appId) -> Future<QueryResult<List<ProductSummary>>>
DeskQueries.preview(PreviewInput input) -> Future<QueryResult<PricePreview>>

preparePricePreview(ResolvedPreview input) -> PricePreview
```

- `StoreProducts` conserva productos y diagnósticos incluso si una de las consultas de tipos de producto de esa tienda falla. `DeskQueries` resuelve pertenencia por coincidencia exacta de la clave en el catálogo de la tienda solicitada. Si la consulta falla y el producto no se pudo comprobar, devolver el fallo de acceso. Si la consulta termina y el producto no pertenece a la app, devolver error de entrada.
- `PreviewInput` contiene `appId`, `productKey`, `baseUsd?`, `settings?` y `territories?`. `settings` admite sustituciones de intensidad, factores mínimo y máximo, terminación y límite ampliado de Google. Los valores omitidos conservan la configuración guardada. La base se resuelve con la precedencia actual: valor explícito, base guardada, precio US y 0,99 USD. Validar valores finitos, base positiva y factores ordenados conforme a los rangos de la GUI.
- `ResolvedPreview` contiene app, producto, datos de precios, catálogo y parámetros efectivos. `preparePricePreview` usa `computeRows`, las comprobaciones de disponibilidad y `planChanges`. La GUI entrega los datos ya cargados y los valores del formulario. El cálculo compartido aplica la selección de territorios. Omitirla equivale a los territorios con cambios. La lista vacía es un plan válido de cero cambios. Un territorio explícito ajeno a la tabla del producto produce un error de entrada. El filtro visual de búsqueda no cambia el plan.
- `PricePreview` contiene producto, tienda, parámetros efectivos, filas seleccionadas con territorio ISO2, precio actual y propuesto, avisos, número de peticiones y plan previsto. Los importes llevan moneda. El plan preserva orden, método, URL de tienda, cuerpo, filas omitidas y precios programados que se conservan. La proyección máquina no incluye cabeceras, tokens o respuestas brutas de error.
- `QueryResult<T>` usa `status` con `ok`, `partial` o `error`, `data` y `issues[]` con `code`, `store?`, `message`. Una tienda sin vínculo se omite. `partial` conserva datos de una consulta completada y advierte de otra fallida. `error` cubre entrada inválida, catálogo ilegible y operaciones sin resultado utilizable. Los mensajes se construyen con contexto permitido y códigos estables. Quedan fuera las excepciones sin procesar.
- CLI. `apps list` lista apps. `products list --app <id>` consulta productos. `prices preview --app <id> --product <key>` simula el producto. El listado de productos requiere la app. La simulación requiere app y producto. `--base-usd`, `--intensity`, `--min-factor`, `--max-factor`, `--ending`, `--google-extended-limit` y `--territories` traducen opciones a `PreviewInput`. `--territories` recibe códigos ISO2 separados por comas y acepta una cadena vacía. El límite ampliado admite `true` y `false`. `--json` devuelve un objeto en stdout incluso ante fallos de los comandos reconocidos. Salidas 0 éxito, 1 fallo operativo, 2 uso inválido, 3 resultado parcial.
- MCP. Anuncia `tools`, implementa inicialización, descubrimiento e invocación. `list_apps` no recibe argumentos. `list_products` requiere `appId`. `preview_prices` usa `PreviewInput`. Los resultados estructurados de CLI y MCP se proyectan desde el mismo DTO. Un resultado parcial conserva sus datos. Un fallo de la operación se comunica como error de herramienta. Los mensajes inválidos se tratan en la capa de protocolo. Reservar stderr para diagnósticos saneados. Validar la implementación con un cliente de prueba independiente. [Herramientas MCP](https://modelcontextprotocol.io/specification/2025-11-25/server/tools) · [Transporte stdio](https://modelcontextprotocol.io/specification/2025-11-25/basic/transports)

## 4. Data model & flow

1. La GUI guarda el catálogo con el formato actual. El lector Dart usa la ruta canónica absoluta del usuario, con el respaldo histórico solo cuando falta el archivo principal. CLI y MCP leen de nuevo en cada operación que necesita el catálogo.
2. CLI o MCP valida entradas y localiza la app. Resuelve el producto en la tienda pertinente y pide los precios y demás datos que requiere el cálculo. El listado de productos trata ambas tiendas como consultas independientes.
3. El núcleo prepara la vista previa con un solo estado local por llamada. La GUI usa su estado cargado y los valores del formulario para que Simular describa la misma operación que Aplicar.
4. Cada adaptador presenta el resultado. Las peticiones previstas se representan como datos. La escritura local sigue siendo responsabilidad de la GUI. En el diálogo actual, la selección vacía mantiene el botón deshabilitado. El contrato compartido admite cero cambios cuando se evalúa el plan vacío desde CLI, MCP o una prueba del núcleo. Conservar el guardado por renombrado y el respaldo existente. El lector distingue archivo ausente de archivo ilegible y nunca crea ni repara el archivo.

No se requiere migración de esquema. Confirmar con datos de prueba qué rutas corresponden a la instalación actual y anterior. Si la ruta principal existe pero es inválida, devolver error sin sustituirla por una copia antigua.

## 5. Testing strategy

| Criterio de la spec | Prueba | Evidencia |
|---|---|---|
| 1. Datos compartidos | Escribir un catálogo temporal a través del almacén de GUI y lanzar herramientas desde otro directorio. Repetir tras actualizarlo con MCP en ejecución. | Mismos identificadores y prueba de catálogo anterior, catálogo vacío y JSON dañado. |
| 2. Paridad | Compartir fixtures entre widget, CLI y MCP. Cubrir IAP y suscripción de Apple, Google de pago único moderno y legado y suscripción con plan base. | Comparación de filas, avisos, peticiones y orden. Incluir cambios del formulario, territorios excluidos y la prueba Simular = Aplicar. |
| 3. Fallo parcial | Inyectar fallo en una tienda y en un tipo de producto tras una lectura correcta. | Resultados disponibles, diagnóstico por tienda y vista previa de un producto de la tienda operativa. |
| 4. Solo lectura | Capturar HTTP y examinar estado antes y después. Probar cero cambios, entradas inválidas y fallo remoto. | Cero llamadas a endpoints de escritura, mismos datos y credenciales, errores diferenciados. Permitir solo la autenticación requerida y consultas. |
| 5. Procesos locales | Arrancar la CLI con la GUI cerrada y el servidor con un cliente stdio. Probar inicialización, listado, llamadas, entrada inválida y cierre por EOF. | JSON analizable, códigos de salida comprobados y stdout de MCP reservado al protocolo. Comprobar que no abre socket de escucha. |
| 6. Licencia y privacidad | Revisar licencia raíz, documentación, dependencias, contenido versionado y artefactos de prueba. Inyectar secretos ficticios en errores. | Texto GPLv3, identificador `GPL-3.0-only`, inventario de dependencias y salidas sin secretos. |

La prueba de arranque, ayuda y protocolo básico lanza los puntos de entrada de producción. Para la paridad con tiendas simuladas, lanzadores de prueba invocan los mismos adaptadores en procesos separados e inyectan catálogos y respuestas locales. No se expone un modo de prueba en los binarios de producción. La evidencia de macOS usa una cuenta o perfil de prueba y entradas ficticias del Llavero del sistema. Verificar permisos en los tres procesos y retirar las entradas de prueba al terminar. Distribución pública aparte, tras revisar código, dependencias, fixtures e historial que se vaya a publicar. [Identificador de licencia SPDX](https://spdx.org/licenses/GPL-3.0-only.html)

## 6. Sequencing & dependencies

Medir primero la paridad de la GUI y la ruta real. Extraer el núcleo y cerrar el contrato de consultas antes de conectar las tres interfaces. GUI, CLI y MCP pueden implementarse de forma independiente una vez fijadas las firmas. La verificación cruzada requiere las tres.

## 7. Risks & open decisions

| Riesgo | Mitigación y condición de cierre |
|---|---|
| Llavero y ubicación del catálogo varían según el proceso o la instalación | Prueba en macOS con datos ficticios y procesos independientes. Resolver con la ruta observada. Si el acceso requiere cambiar credenciales o permisos existentes, llevar la decisión al usuario antes del cambio. |
| Divergencia entre selección visible, configuración guardada y plan de Aplicar | Compartir la preparación del plan. Pasar al núcleo los valores efectivos del formulario. Mantener las pruebas de paridad y los casos por tipo de producto. |
| SDK o dependencia MCP obliga a subir el mínimo de Dart o complica la distribución | Elegir en T005 una versión que pase la prueba de protocolo, respete Dart 3.4 y supere la revisión de licencias. Si ninguna encaja, proponer una implementación acotada del protocolo o un cambio de requisito antes de desarrollar esa parte. |
| Divulgación por excepciones, ejemplos o fixtures | Proyectar errores seguros, probar con secretos centinela y revisar el árbol y el historial que se pretenda publicar. |
| La constitución aún describe uso interno | Registrar la aprobación de la licencia y las interfaces en decisiones. Ratificar la actualización formal del objetivo antes de publicar el repositorio. |

La distribución inicial propuesta es desde código fuente con instrucciones para ejecutar la GUI y compilar los dos binarios locales. La publicación externa y los binarios firmados quedan para su propia decisión de entrega.

## Tasks

Los niveles son previsiones. Ejecutar la clasificación de riesgo del repositorio sobre el cambio real de cada tarea. Los cambios en secretos y permisos siguen los controles de revisión correspondientes.

| ID | Tarea y límite | Depende de | Riesgo previsto | Comprobación de cierre |
|---|---|---|---|---|
| T001 | Fijar referencia de GUI y verificar ruta actual, respaldo y acceso al Llavero. | — | Medio, tier 2 si se cambia acceso a secretos | Pruebas actuales registradas y evidencia de ruta y Llavero con datos ficticios. |
| T002 | Extraer núcleo Dart, modelos comunes y lector estricto. Conservar adaptadores de GUI. | T001 | Medio | Núcleo resuelve dependencias sin Flutter. Catálogos actuales y anteriores pasan y la suite de GUI sigue en verde. |
| T003 | Unificar catálogo, consulta y preparación de la vista previa. | T002 | Medio | Fixtures de productos y cálculo cubren éxito, fallo parcial, pertenencia inválida y cero cambios. Captura HTTP sin escrituras. |
| T004 | Integrar GUI con consultas y cálculo compartidos. | T003 | Medio | Widget y pruebas Simular = Aplicar pasan con selección y valores de formulario. |
| T005 | Implementar arranque de herramientas, CLI y adaptador MCP. Cerrar elección de dependencia. | T003 | Medio | CLI prueba texto, JSON y salidas 0–3. MCP descubre e invoca las tres herramientas desde un cliente de prueba. |
| T006 | Añadir licencia, documentación y evidencia integral de paridad, privacidad y ejecución local. | T004, T005 | Medio | Los seis criterios de la especificación tienen evidencia y los controles de Dart y Flutter pasan. |

### Interfaces por tarea

| Tarea | Consume | Produce |
|---|---|---|
| T001 | GUI actual, `LocalStore.load()`, `Keychain.read(String)` | Referencia ejecutable y rutas observadas para T002 y T006. |
| T002 | Evidencia T001 y modelos existentes | `CatalogReader.read()`, `PricingReader.listProducts(LinkedApp, Store)` y `PricingReader.loadPricing(LinkedApp, StoreProduct)` de §3. |
| T003 | Contratos de T002, `computeRows` y `planChanges` | `DeskQueries.listApps()`, `listProducts(String)`, `preview(PreviewInput)` y `preparePricePreview(ResolvedPreview)` de §3. |
| T004 | Consultas de T003 y `preparePricePreview(ResolvedPreview)` | Catálogo y diálogo de Simular conectados al núcleo. |
| T005 | `DeskQueries`, DTO y proyección de §3 | Ejecutables CLI y MCP con los comandos y herramientas de §3. |
| T006 | GUI y ejecutables de T004 y T005 | Evidencia de §5, licencia y documentación reproducible. |

## Review Workload Forecast

Prever una revisión por tarea con cambios de comportamiento. Revisar con los controles reforzados de ASDD cualquier cambio que la clasificación real marque como tier 2. Conservar el trabajo en la rama principal según la configuración actual. Un worktree de Git, que aísla la implementación en otra carpeta, es una opción de entrega a acordar antes de construir.
