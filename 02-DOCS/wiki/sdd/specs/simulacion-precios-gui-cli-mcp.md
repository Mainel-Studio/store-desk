---
type: spec
title: Simulación de precios desde GUI, CLI y MCP
description: Contrato y criterios de aceptación de la simulación local compartida.
tags: [sdd, spec]
timestamp: 2026-11-30
topic: sdd
slug: simulacion-precios-gui-cli-mcp
status: planned
---

# Simulación de precios desde GUI, CLI y MCP

Especificación y tres supuestos aprobados el 2026-11-30. Véase el [plan técnico](../plans/simulacion-precios-gui-cli-mcp.md). Hereda las reglas vigentes de la [constitución](../constitution.md), la [simulación de precios existente](fase-3-simular-y-verificar-apis.md) y el [catálogo centrado en las apps](apps-como-centro.md). El alcance público y las nuevas interfaces amplían el objetivo inicial de uso interno.

## Problema y por qué

Hoy una persona necesita abrir la interfaz gráfica para consultar el catálogo y simular precios regionales. Exponer el mismo flujo en un terminal y a través del protocolo MCP permite incorporarlo a herramientas locales con las mismas reglas de cálculo.

## Coste de no construirlo

Cada consulta o simulación sigue siendo manual desde la GUI. Los scripts externos tendrían que reproducir la selección del producto y el cálculo o depender de copiar la salida de la GUI.

## La alternativa más barata

El diálogo actual permite copiar una simulación para revisarla fuera de la app. Sigue siendo útil para una consulta puntual. El acceso automatizado requiere localizar el producto y obtener una respuesta estructurada en cada ejecución.

## Objetivos

- Consultar las apps vinculadas, consultar sus productos y simular precios desde la GUI, la CLI y MCP.
- Reutilizar el cálculo de paridad de poder adquisitivo (PPP), las reglas regionales y la planificación de precios de Store Desk.
- Ejecutar Store Desk íntegramente en el equipo del usuario. Preparar el código y la documentación para su distribución pública bajo `GPL-3.0-only`.

## Usuarios y contexto

Desarrolladores que gestionan apps en App Store Connect o Google Play y disponen de una cuenta local de macOS. Configuran credenciales y vinculan apps desde la GUI. Pueden ejecutar la CLI de forma autónoma o configurar voluntariamente un cliente MCP de su elección.

## Qué podrá hacer el usuario

| Operación | GUI | CLI | MCP |
|---|---|---|---|
| Listar apps vinculadas en el equipo | Catálogo de apps | `apps list` | `list_apps` |
| Listar productos de una app vinculada | Selector de productos | `products list` | `list_products` |
| Simular precios de un producto concreto | Acción Simular | `prices preview` | `preview_prices` |

La lista de apps ofrece un identificador local estable. La lista de productos identifica cada producto por su clave y su tienda. CLI y MCP requieren identificadores explícitos para elegir la app y el producto. La simulación toma la configuración local de la app, la información de precios de la tienda y los parámetros que admite el flujo actual, incluida la selección de territorios cuando corresponda.

## Qué resultado obtiene

La vista previa identifica app, producto y tienda. Devuelve los territorios seleccionados, los precios actuales cuando estén disponibles, los precios propuestos con moneda y los avisos del cálculo. También indica el número de escrituras previstas y conserva el detalle del plan que ya muestra el diálogo. Una simulación válida de cero cambios devuelve un resultado vacío explícito.

La CLI ofrece una salida legible y una salida JSON. MCP entrega un resultado estructurado. La comparación entre las tres interfaces usa los valores de negocio, incluidos importes, monedas, territorios, avisos y plan previsto. El diálogo actual de Simular y las pruebas `simulate_dialog_test.dart` y `simulate_equals_apply_test.dart` son la referencia de comportamiento. Las muestras de CLI y MCP se validarán contra esa referencia usando las mismas respuestas de prueba.

## Qué debe respetar

- Las tres interfaces comparten el catálogo local existente, las reglas de negocio y las credenciales del Llavero. Las apps creadas con versiones anteriores siguen disponibles. La resolución del almacén es independiente del directorio desde el que se lance el proceso.
- La simulación permite consultas directas a Apple o Google y las solicitudes de autenticación necesarias. Tiene cero escrituras en las tiendas y cero entradas de historial de aplicación. CLI y MCP abren el catálogo en modo lectura. La GUI conserva su comportamiento de selección y su flujo actual de Aplicar.
- Store Desk no incorpora cuentas de servicio propias, backend alojado, telemetría ni modelos de IA. Las operaciones que requieren información remota dependen de la tienda correspondiente. El cliente MCP que elija el usuario queda fuera del proceso de Store Desk.
- MCP se ejecuta como subproceso local mediante `stdio`. Su salida estándar contiene solo mensajes de protocolo. No abre un puerto. [Transporte MCP](https://modelcontextprotocol.io/specification/2025-11-25/basic/transports)
- Las respuestas y los diagnósticos excluyen claves, tokens y contenido del Llavero. La entrega incluye el texto de GPLv3, la identificación `GPL-3.0-only` y documentación de ejecución local de las tres interfaces. Las dependencias que se incorporen a la distribución se revisan antes de publicarla.

## Comportamiento

- Un catálogo válido vacío devuelve una lista vacía. Un almacén ilegible o dañado devuelve un error explícito en CLI y MCP. Ambos pueden leer cambios guardados desde la GUI en una consulta posterior, incluso si el servidor MCP ya estaba iniciado.
- Si falla la consulta a una tienda, los productos disponibles aparecen junto con el error de la tienda afectada. Una tienda sin vínculo no se cuenta como fallo. Una simulación usa el producto de una sola tienda, por lo que un fallo en esa tienda impide producir su plan y un fallo de la otra tienda no lo impide.
- Un identificador inexistente, un producto de otra app o parámetros inválidos producen un error de entrada. La falta de credenciales o de acceso a la tienda produce un error asociado a esa tienda. El JSON y MCP distinguen éxito, resultado parcial y fallo. La CLI devuelve un código de salida documentado para cada resultado.
- La CLI y MCP exponen las tres operaciones de consulta y simulación. Si el usuario decide aplicar un plan, continúa por el flujo de confirmación existente en la GUI.

## Criterios de aceptación

1. Tras vincular una app desde la GUI, CLI y MCP devuelven su mismo identificador desde un proceso local independiente y lanzado desde otro directorio.
2. Con las mismas entradas y respuestas de prueba, las tres interfaces producen el mismo resultado semántico. La matriz incluye productos de ambas tiendas y los tipos que admite la simulación de la GUI.
3. Si una tienda falla al listar productos, las tres interfaces conservan los resultados de la otra y muestran el error de la primera. Un producto válido de la tienda disponible sigue siendo simulable.
4. Las tres interfaces distinguen un plan válido de cero cambios, una selección inválida y un fallo de tienda. Ninguna simulación altera precios, historial de aplicación ni credenciales.
5. Un cliente MCP puede iniciar el proceso local, descubrir las tres herramientas e invocarlas. El proceso funciona sin puerto abierto y la salida estándar es válida para el protocolo. La CLI se ejecuta con la GUI cerrada y su salida JSON es analizable.
6. El repositorio contiene el texto de licencia, el identificador acordado y las instrucciones para ejecutar las interfaces y las pruebas con datos ficticios. Las respuestas de error comprobadas no incluyen secretos.

## Cómo lo demuestra

- Ejecutar pruebas con el mismo catálogo temporal, credenciales ficticias y respuestas simuladas de Apple y Google. Verificar la GUI por sus puntos de entrada habituales y lanzar la CLI y MCP como procesos. Registrar los comandos, sus resultados y las muestras estructuradas de paridad.
- Capturar las solicitudes HTTP de los tres flujos y comprobar que corresponden a consultas y autenticación. Comparar los datos locales antes y después. Introducir fallos de tienda, de credenciales y de almacenamiento, y comprobar que el resultado conserva lo disponible sin filtrar secretos.
- Comprobar en macOS que los tres procesos resuelven el mismo almacén y pueden leer las credenciales con el mismo usuario. Usar un perfil de prueba y guardar un acta sin valores del Llavero. La validación automatizada se ejecuta sin red ni claves reales.

## Fuera de alcance

- Escrituras remotas desde CLI o MCP. Gestión de descuentos, metadatos, capturas y publicación de versiones como nuevas operaciones compartidas.
- Gestión de credenciales o edición del catálogo desde CLI o MCP. Simulación masiva de varios productos en una sola operación.
- MCP remoto, integraciones específicas por proveedor de IA, sincronización en la nube y soporte de otros sistemas operativos.

## Puntos a clarificar

- **suposición tomada** — macOS es la primera plataforma para las tres interfaces. Base en la constitución y el uso actual del Llavero. Ampliar la plataforma cambia la integración de credenciales y la distribución.
- **suposición tomada** — cada simulación selecciona un producto de una tienda. Base en el diálogo existente. La comparación o simulación en lote requiere su propio contrato.
- **suposición tomada** — la GUI configura las credenciales y vincula las apps. CLI y MCP reutilizan esa configuración en lectura.
- **decisión diferida** — estructura de paquetes Dart, biblioteca MCP, esquema de argumentos, códigos de salida concretos y empaquetado. El plan técnico fijará estas decisiones contra este contrato.

## Clarifications

- 2026-11-30 — Aprobados macOS como primera plataforma, un producto de una tienda por simulación y la gestión de credenciales y vínculos desde la GUI.

- 2026-11-30 — La ejecución y el almacenamiento son locales. Cada persona elige su cliente MCP. La licencia acordada es `GPL-3.0-only`.
