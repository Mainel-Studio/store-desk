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
- 2026-12-10 App real (macOS, commit 42b28b2), con el interruptor ya encendido de antes: al reabrir vuelve a
  atender sola (CA6). `lsof`: solo `127.0.0.1:37650`, proceso Store Desk. `curl` sin clave → 401; con
  `Host: evil.example` → 403. Falta: Claude Code conectado con la orden copiada de Ajustes (lo hace Manel; la
  clave no pasa por el agente).
- 2026-12-10 Conexión real con la clave de Manel contra la app de macOS (cliente HTTP propio, con el mismo
  diálogo que un agente): `initialize` 200 con sesión; `notifications/initialized` 202; `tools/list` con las 6
  herramientas; `list_apps` ok con las 8 apps del catálogo real; `ads_revenue` (1–9 dic) ok con 4 apps con
  anuncios (lee el histórico de dentro de la app, sin el permiso de macOS que necesita la CLI); `DELETE` 200.
  Sin probar: el bloque de Claude Desktop con `mcp-remote` (necesita descargar el paquete de npm).
- 2026-12-10 Mezcla del PR #21 en esta rama (sin conflictos; 1570 + 45 tests en verde). Panel ronda 2 sobre
  42b28b2..HEAD: correctness sin hallazgos; tests: dos huecos (el MCP de la app con el histórico y las
  credenciales que se le dan) cubiertos en `test/domain/desk_queries_with_secrets_test.dart`, que mata los dos
  mutantes. Aceptado: las fábricas `macOS()` de la CLI no tienen test propio (dependen de HOME); lo prueba la CLI
  real, que llegó a la carpeta del contenedor (`mac_app_data_denied`, FTD admob-historico-cli).
