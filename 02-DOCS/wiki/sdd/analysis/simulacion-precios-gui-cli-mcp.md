---
type: analysis
title: Análisis — Simulación local desde GUI, CLI y MCP
description: Trazabilidad y revisión de consistencia del plan técnico.
tags: [sdd, analysis]
timestamp: 2026-11-30
topic: sdd
slug: simulacion-precios-gui-cli-mcp
---

# Análisis del plan

Revisión documental de la [especificación aprobada](../specs/simulacion-precios-gui-cli-mcp.md), el [plan con tareas](../plans/simulacion-precios-gui-cli-mcp.md) y la [constitución](../constitution.md).

| Criterio aprobado | Plan | Tareas que lo prueban |
|---|---|---|
| 1. Una app vinculada aparece en los tres procesos | §§2, 4, 5 | T001, T002, T005, T006 |
| 2. Paridad de precios, avisos y plan con los mismos datos | §§2, 3, 5 | T001, T003, T004, T005, T006 |
| 3. Resultado parcial visible por tienda | §§3, 5 | T003, T004, T005, T006 |
| 4. Simulación sin escrituras y errores diferenciados | §§0, 3, 5 | T003, T004, T005, T006 |
| 5. CLI autónoma y MCP local mediante stdio | §§2, 3, 5 | T005, T006 |
| 6. GPL-3.0-only, documentación y privacidad | §§0, 5, 7 | T005, T006 |

- **Constitución.** El plan mantiene macOS, el mínimo de Dart, la pila Flutter existente y el Llavero, y extiende los controles de calidad a los paquetes Dart. La constitución aún describe uso interno. El objetivo público aprobado se registra en decisiones y su ratificación formal queda ligada a la publicación.
- **Cobertura.** Los seis criterios tienen tareas y evidencia. La puesta en marcha real del Llavero y el catálogo es una comprobación de T001. La revisión documental no certifica esa compatibilidad.
- **Alcance.** Cada tarea tiene un criterio de origen. Las escrituras de tienda siguen en el flujo existente de la GUI. El trabajo de publicación externa queda fuera de estas tareas.
- **Contradicciones.** La prueba de cero cambios distingue el contrato de simulación de la selección vacía en pantalla. La simulación consulta una tienda, mientras el listado puede devolver la otra junto a un aviso parcial.
- **Duplicación.** El núcleo concentra cálculo, selección y planificación. La presentación máquina se comparte entre CLI y MCP. La GUI conserva su propia presentación y entrega sus parámetros efectivos al núcleo.
- **Ambigüedad.** La ruta instalada y el acceso al Llavero requieren evidencia de T001. La versión y dependencia MCP se cierran en T005 con prueba interoperable y revisión de SDK y licencia. Los contratos y dependencias de las tareas se documentan en el plan.

El plan queda listo para revisión. Esta fase verifica la consistencia de los documentos. Las pruebas de ejecución corresponden a las tareas.
