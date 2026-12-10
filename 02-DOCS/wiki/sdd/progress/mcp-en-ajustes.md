# Progreso — mcp-en-ajustes

## Decision queue

- [review-after] Q1 — Referencia de «Qué resultado obtiene» escrita por el agente (tarjeta, barra lateral), spec § What result they get, T4/T5
- [review-after] Q2 — Windows dentro (decisión 3 de Manel); la CLI y el MCP aparte en Windows, diferidos, spec § Points to clarify, T3
- [review-after] Q3 — Puerto fijo 37650 y una sola clave renovable en el llavero, plan § Arquitectura 2-3, T2/T3
- [review-after] Q4 — En modo demo el servidor no atiende, spec § Behaviour, T3

## Registro
- 2026-12-10 T1–T5 hechas (commits eee21cd, ec08fae). `rsc risk`: tier 2.
- 2026-12-10 Panel (correctness, security, tests), ronda 1: sin bloqueos. Arreglado: clave nueva solo si no
  existe (`Keychain.readOrThrow`), arranques en fila (sin «puerto ocupado» al apagar y encender rápido), y tests
  de escucha solo local, barra lateral real, plataforma, carrera, misma longitud de clave, dos cabeceras de
  autorización, initialize inválido y `tools/list` igual al MCP aparte. Aceptado sin cambio: la orden de Claude
  Code lleva la clave en la línea (es lo que documenta Claude Code); `mcp.key` también en la lista de iOS (los
  tres listados deben coincidir); cuerpo sin tiempo límite (solo con la clave).
- 2026-12-10 Decisión 3 de Manel: también Windows. El servidor usa los datos y credenciales de la app.
