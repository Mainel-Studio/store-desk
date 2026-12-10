# Progreso — admob-ciclo2

Autopiloto (Manel, 2026-12-10: boceto aprobado, «llévalo tú»). Rama `feature/admob-ciclo2` (no `main`, sin worktree).

## Decision queue

- [review-after] D1 — Cliente OAuth de escritorio (id y secreto) entra por definiciones de compilación (`ADMOB_OAUTH_CLIENT_ID`, `ADMOB_OAUTH_CLIENT_SECRET`), no versionado; lo crea Manel en Google Cloud. Base: constitución §5. Spec §Points to clarify.
- [review-after] D2 — Cuenta AdMob = la primera de la API de cuentas (una sola). Base: ciclo 1. Spec §Points to clarify.
- [review-after] D3 — Desenlazar borra solo la credencial y conserva el histórico. Spec §Points to clarify.
- [review-after] D4 — Las listas de los llaveros nativos (macOS y iOS) admiten la cuenta `admob.credentials`: cambio de una cuenta más en la lista blanca, sin cambiar la política de acceso. Tier 2 (credenciales): fusión solo con aprobación humana.
- [review-after] D5 — Puerto de retorno del enlace: loopback 127.0.0.1 con puerto libre, PKCE S256, alcance `admob.readonly`, espera máxima 5 min.

## Registro
- 2026-12-10 T1 `AdMobOAuth` — verde (`test/data/admob_oauth_test.dart`, 7 tests). Commit 0dbdf27.
- 2026-12-10 T2 lista blanca del llavero (macOS, iOS, `CredentialWriter`) — verde (`test/data/credential_writer_test.dart`, 9). Rojo visto (4 → 5 cuentas). Commit 8c105a4. Swift no compilado en este ciclo (sin xcodebuild).
- 2026-12-10 T3/T4 tarjeta AdMob en Ajustes (enlazar, actualizar, desenlazar; importar en iOS) — verde (`test/features/admob_card_test.dart`, 3). Rojo visto. Commit fe43a16.
- 2026-12-10 Fallo heredado: con la tarjeta montada, 45 pruebas fallaban por temporizadores pendientes (lectura real del llavero en tests). Arreglado moviendo la credencial a `Credentials` (ver decisions.md). Suite completa: 1423 verdes.
- 2026-12-10 T6 banner de portafolio (B) y lista de asociación (C) — verde (`test/features/admob_association_test.dart`, 2). Rojo visto (símbolos inexistentes). Commit pendiente.
- 2026-12-10 T5 tres tarjetas de anuncios en el overview de app (A) — NO HECHO. Motivo: el overview tiene estado de periodo y cambio frente al periodo anterior complejos y goldens; no se abordó en este ciclo. Queda abierto para el siguiente turno; CA2 sin cubrir.
- 2026-12-10 CA7 (sin cuenta, sin filas): cubierto en el portafolio (banner oculto sin cuenta). Sin tests de overview de app todavía.
- 2026-12-10 `rsc risk --base cca9c67`: tier 2 (clases default, docs, secrets, store-writes); 3 revisores; aprobación humana obligatoria; la guía exige spec enlazada por `branch:` (presente en `specs/admob-ciclo2.md`).
