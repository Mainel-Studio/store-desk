---
type: plan
title: Plan — Servidor MCP que se enciende desde Ajustes
slug: mcp-en-ajustes
branch: feature/mcp-en-ajustes
status: approved-autopilot
timestamp: 2026-12-10T18:30:00Z
---

# Plan — Servidor MCP que se enciende desde Ajustes

Spec: [mcp-en-ajustes](../specs/mcp-en-ajustes.md). Modo: autopilot.

## Arquitectura

1. **Sesión MCP compartida (store_desk_tools).** La sesión actual (`_McpSession`: protocolo, herramientas,
   resultados) pasa a ser pública (`McpSession`) sin cambiar su comportamiento. El MCP aparte (stdio) la sigue
   usando igual. Así el servidor de la app responde lo mismo por construcción (CA8).
2. **Transporte HTTP (store_desk_tools, `mcp_http.dart`).** Servidor «Streamable HTTP» del protocolo MCP, solo
   JSON (sin SSE):
   - escucha solo en `127.0.0.1`, puerto fijo `37650`;
   - `POST /mcp` con un mensaje JSON-RPC; `initialize` crea una sesión y devuelve `Mcp-Session-Id`; las
     siguientes peticiones lo llevan; sesión desconocida → 404; `DELETE /mcp` la cierra; `GET` → 405;
     notificaciones → 202;
   - exige `Authorization: Bearer <clave>` (comparación de tiempo constante) → si no, 401 sin datos;
   - rechaza `Origin` que no sea local y `Host` que no sea local (protección contra *DNS rebinding*, que el
     protocolo exige) → 403;
   - cuerpo máximo 1 MiB → 413;
   - `stop()` cierra el servidor y las conexiones.
   Fuente: <https://modelcontextprotocol.io/specification/2025-11-25/basic/transports> (Streamable HTTP,
   aviso de seguridad sobre Origin y bind a localhost).
3. **App.** La app depende de `store_desk_tools` (ruta local; solo depende de `args` y del núcleo).
   - `LocalData.mcpServerEnabled` (no es secreto; por defecto `false`).
   - Clave en el llavero (cuenta `mcp.key`), 32 bytes aleatorios en base64url; se crea al encender la primera vez
     y con «Nueva clave».
   - `mcpServerProvider`: estado `off | listening | failed(motivo) | demo`; arranca y para el servidor según el
     interruptor, el modo demo y la plataforma (macOS y Windows). Consultas: `DeskQueries.withSecrets` con el catálogo,
     el histórico de AdMob y el almacén de credenciales de la propia app (macOS y Windows, decisión 3).
   - Tarjeta `McpCard` en Ajustes (patrón de las tarjetas de cuentas): interruptor, dirección, clave (oculta, ver,
     copiar), «Nueva clave» con confirmación, instrucciones para copiar (Claude Code; JSON con url y cabeceras;
     Claude Desktop vía `mcp-remote`).
   - Barra lateral: `accountStatusRows` añade «MCP» si el interruptor está encendido: verde si `listening`, rojo
     si `failed`; ausente si está apagado (y en la demo).

## Tareas

| # | Tarea | Criterio | Riesgo | Comprobación |
|---|-------|----------|--------|--------------|
| T1 | `McpSession` pública, stdio igual | CA8 | 1 | `dart test` de tools en verde |
| T2 | Servidor HTTP con clave, local, sesiones | CA2–CA5, CA8, CA10 | 2 | tests nuevos de `mcp_http` |
| T3 | Preferencia, clave en el llavero y proveedor | CA2, CA4–CA7, CA9, CA10 | 2 | tests de proveedor |
| T4 | Tarjeta de Ajustes | CA1, CA5, CA11, CA12 | 1 | tests de widget |
| T5 | Barra lateral | CA1, CA2, CA4, CA7 | 1 | `account_status_test` |
| T6 | Prueba real con Claude Code | CA2, CA8 | — | salida en la verificación |

## Riesgos

- Puerto ocupado: se ve en la tarjeta y en rojo (CA7); no se cambia de puerto solo.
- Seguridad (tier 2): servidor de red y clave. Panel de tres revisores y sí de Manel para fusionar.
- Sandbox: `network.server` ya está; no se toca ningún entitlement.
