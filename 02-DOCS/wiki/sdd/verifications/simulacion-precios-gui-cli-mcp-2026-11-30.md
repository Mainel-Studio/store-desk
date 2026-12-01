---
type: verification
title: Verificación — Simulación local desde GUI, CLI y MCP
description: Evidencia de paridad, privacidad, compatibilidad local y compilación en macOS.
tags: [sdd, verification]
timestamp: 2026-11-30
topic: sdd
slug: simulacion-precios-gui-cli-mcp
---

# Verificación local

[Especificación](../specs/simulacion-precios-gui-cli-mcp.md) · [Plan](../plans/simulacion-precios-gui-cli-mcp.md)

| Criterio | Evidencia |
|---|---|
| Catálogo compartido | Se observaron ambos archivos con esquema 1 en Application Support. Los binarios compilados leyeron un catálogo ficticio con el respaldo histórico y después con el archivo actual, desde otro directorio y con un servidor MCP que siguió abierto. El lector diferencia catálogo ausente de JSON dañado. |
| Paridad | Las pruebas de procesos comparan CLI y MCP para IAP y suscripción de Apple, pago único moderno y legado de Google, y plan base de Google. La prueba de widget compara la petición que copia la GUI con la vista previa compartida en un pago único de Google. Mantiene el precio base exacto. Las pruebas de Simular y Aplicar cubren los cinco tipos de producto. |
| Fallo parcial | Una respuesta 403 de Apple conserva los productos de Google. La simulación de uno de esos productos consulta solo Google. Las pruebas de procesos comprueban datos parciales y códigos de salida. |
| Solo lectura | Las pruebas de simulación registran métodos y rutas HTTP. Admiten autenticación y conversión de precios de Google, que usa POST. Excluyen escrituras de precios. Un error inyectado con un secreto ficticio no aparece ni en el diagnóstico de la GUI ni en la respuesta de máquina. |
| Ejecución local | Se compilaron la GUI y ambos binarios en macOS. La CLI funciona con la GUI cerrada. Un cliente de prueba inicializó MCP y descubrió las tres herramientas. Se comprobó con `lsof` que el proceso no tenía un socket TCP en escucha. Una entrada ficticia del Llavero se leyó mediante el adaptador compartido desde un ejecutable Dart y se eliminó al finalizar. |
| Licencia y documentación | `LICENSE` contiene el texto de la versión 3 y el README identifica `GPL-3.0-only`. La implementación del transporte MCP usa la biblioteca estándar de Dart. Las dependencias resueltas quedan fijadas en los archivos de bloqueo de los ejecutables. |

La revisión independiente detectó tres problemas corregidos durante la integración. La GUI ahora sanea los fallos de lectura, conserva la precisión del precio base y exige que Apple devuelva el territorio base antes de preparar un calendario de IAP. Se añadieron pruebas de regresión.

La validación de precios se hizo con datos y respuestas de prueba. El repositorio y los binarios se mantienen locales. La licencia de componentes adicionales y el contenido del historial se deben revisar al preparar la publicación del repositorio.
