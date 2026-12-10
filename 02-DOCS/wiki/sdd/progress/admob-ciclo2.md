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
- 2026-12-10 T6 banner de portafolio (B) y lista de asociación (C) — verde (`test/features/admob_association_test.dart`, 2). Rojo visto (símbolos inexistentes). Commit e6ab558.
- 2026-12-10 T5 tres tarjetas de anuncios en el overview de app (A, CA2) — verde (`test/features/overview_ads_test.dart`, 3). Rojo visto. Ventana: los 30 días que acaban en el último día con datos de las tiendas, y los 30 anteriores; Ventas = suma de las tiendas con cifra, Ventas anteriores deducidas del cambio de cada tienda. Solo US$; otras monedas de AdMob no se convierten (igual que las ventas, sin desglose en pantalla). Goldens sin cambios.
- 2026-12-10 CA7 (sin cuenta, sin filas): cubierto en el Resumen de app (test sin cuenta, sin «Anuncios» ni «Ventas + anuncios») y en el portafolio (banner oculto sin cuenta).
- 2026-12-10 `rsc risk --base cca9c67`: tier 2 (clases default, docs, secrets, store-writes); 3 revisores; aprobación humana obligatoria; la guía exige spec enlazada por `branch:` (presente en `specs/admob-ciclo2.md`).
- 2026-12-10 `rsc risk --base cca9c67` (tras 07146dc): tier 2 sin cambios; 3 revisores; aprobación humana obligatoria antes de fusionar. `rsc spec gate` de `specs/admob-ciclo2.md`: PASS.
- 2026-12-10 Suite completa tras A: `flutter test` 1428 verdes; `flutter analyze` sin incidencias. Goldens de Resumen sin cambios (no se regeneró ninguno).
- Pendiente de Manel: aprobación de la tier 2 antes de fusionar; captura del Resumen con anuncios para la verificación; revisar «estimado» como nota frente a insignia del boceto; compilar Swift en Xcode.
- 2026-12-10 Revisión 1 (cerrada): pruebas añadidas para CA12 (importación en iOS, error de lectura), credenciales desde el llavero (`CredentialWriter.readOverride`), tarjeta (enlace cancelado/caducado, sin cliente, sincronización tras enlazar y su fallo, botón desactivado mientras espera), OAuth (timeout 5 min, prompt/response_type/access_type, cuerpo del token, noAccount, error HTTP de cuentas, página de retorno con el error, retorno real en 127.0.0.1), cambio de Anuncios y de la suma (incluidas ventas que bajan), ubicación (banner en el portafolio, tarjeta en Cuentas, singular/plural, oculto sin cuenta), asociación guardada en el histórico y «Sin asociar».
- Código: `b6fa1c5` (página de retorno con error, enlace desactivado mientras espera, importación con captura total de errores, histórico inyectable `admobLocalHistoryProvider`). Pruebas: `f25466b`.
- Suite completa tras f25466b: `flutter test` 1455 verdes (EXIT 0). `flutter analyze`: sin incidencias.
- `rsc risk --base cca9c67`: tier 2 (default, docs, secrets, store-writes), 3 revisores, aprobación humana. `rsc spec gate` de la spec: PASS.
- Mutantes: cada prueba nueva se ejecutó contra un cambio que la rompe (copia en scratchpad, no en el repo); resultados en la entrada siguiente.
- 2026-12-10 Mutantes (una mutación por prueba, copia en scratchpad, cada una hace fallar su prueba): M1 sin captura general al importar en iOS; M2 credenciales sin `admob`; M3 botón de enlazar sin desactivar; M4 sin sincronizar tras enlazar; M5 timeout de 2 min; M6 sin `prompt=consent`; M7 Anuncios sin cambio; M8 banner fuera del portafolio; M9 asociación no guardada. Todas detectadas. La página de retorno con error se comprobó en rojo antes de implementarla.
