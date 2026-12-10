# Progreso — admob-ciclo2

Autopiloto (Manel, 2026-12-10: boceto aprobado, «llévalo tú»). Rama `feature/admob-ciclo2` (no `main`, sin worktree).

## Decision queue

- [review-after] D1 — Cliente OAuth de escritorio (id y secreto) entra por definiciones de compilación (`ADMOB_OAUTH_CLIENT_ID`, `ADMOB_OAUTH_CLIENT_SECRET`), no versionado; lo crea Manel en Google Cloud. Base: constitución §5. Spec §Points to clarify.
- [review-after] D2 — Cuenta AdMob = la primera de la API de cuentas (una sola). Base: ciclo 1. Spec §Points to clarify.
- [review-after] D3 — Desenlazar borra solo la credencial y conserva el histórico. Spec §Points to clarify.
- [review-after] D4 — Las listas de los llaveros nativos (macOS y iOS) admiten la cuenta `admob.credentials`: cambio de una cuenta más en la lista blanca, sin cambiar la política de acceso. Tier 2 (credenciales): fusión solo con aprobación humana.
- [review-after] D5 — Puerto de retorno del enlace: loopback 127.0.0.1 con puerto libre, PKCE S256, alcance `admob.readonly`, espera máxima 5 min.

## Registro
