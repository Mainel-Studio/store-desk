---
type: progress
title: Progreso — Textos de ficha
topic: sdd
slug: textos-de-ficha
---

# Progreso — Textos de ficha

> Spec: [textos-de-ficha](../specs/textos-de-ficha.md) · modo: autopiloto (Manel, 2026-12-02)

## Estado

- 2026-12-02 — spec escrita, revisada con ojos frescos y aclarada (status: clarified).

## Decision queue

| # | Tipo | Decisión tomada | Qué confirmar |
|---|------|-----------------|---------------|
| 1 | review-after | Aplicar en Google nunca cancela un envío en revisión (CA-17). | Que prefieres el rechazo con aviso a cancelar y reenviar. |
| 2 | review-after | Nombre y subtítulo de App Store se bloquean sin información editable (CA-18). | Que es lo esperado. |
| 3 | review-after | Número de versión propuesto: el publicado con el último componente +1, editable. | Formato de tus versiones. |
| 4 | review-after | Historial de textos con antes/después completos. | Tamaño del archivo local aceptable. |
| 5 | review-after | Aviso en la confirmación de Google sobre ediciones abiertas por otras herramientas. | Si usas la misma cuenta de servicio en CI. |
| 6 | review-after | Primera captura de «Textos» como referencia visual. | Aprobarla cuando exista. |
| 7 | review-after | T004: el ledger avisa de posible hueco de evidencia en CA-1 y CA-14 (objeciones distintas en las rondas 1 y 2, convergidas en la 3). Se demuestra con la lista explícita de entradas hostiles (R2-H1, 9 casos) y los mutantes comprobados. | Si quieres que CA-14 diga en la spec qué entradas hostiles se prueban. |
| 8 | review-after | T006/T007: los marcadores solo se sustituyen en la URL y en campos `id`; el texto de la ficha nunca se interpreta. | Que un `{edición}` escrito en una descripción se publique tal cual. |
| 9 | review-after | T008: con «Preparar versión» y sin info editable, nombre, subtítulo e idiomas nuevos van a la info nueva (`{info nueva}`); nunca a la publicada. | Que es lo esperado. |
| 10 | review-after | T008: si todos los textos de App Store chocan, el plan puede quedarse solo con «crear versión». Se recomienda que la confirmación (T012) lo avise. | Si prefieres que en ese caso tampoco se cree la versión. |
| 11 | review-after | T008: el ledger avisa de posible hueco de evidencia en CA-9 (objeciones distintas en rondas 1 y 2; ronda 3 sin hallazgos de código). Se demuestra con los tests de `reconcile` por lado, sin lectura fresca y conflictos parciales, y 13 mutantes comprobados. Queda para T009: comprobar el id de destino y la editabilidad en la relectura (SEC-T008-R3-Q1). | Si quieres que CA-9 nombre los casos (idioma borrado, lado borrado, envío a revisión entre lectura y Aplicar). |
| 12 | review-after | T009: si falla la relectura de App Store tras crear la versión, los pasos sin marcador se siguen enviando sin comprobar de nuevo el destino; los que llevan marcador se omiten y el resultado dice `rereadFailed` (SEC-T009-Q1, L77). | Si prefieres que una relectura fallida pare todo lo de App Store. |
| 13 | review-after | T009: si el commit de Google falla sin estado HTTP o con 5xx, el resultado es «desconocido»: no se borra la edición y se marca `commitOutcomeUnknown`; un 4xx borra la edición (`decisions.md`). | Si quieres tratar algún 5xx como rechazo seguro. |
| 14 | review-after | T010: guardar la caché de Google solo atrapa `Exception`; el `StateError` con el que `LocalDataFile.save` rehúsa guardar se trataría como error de programa. Hoy no se puede dar (los datos locales no se recargan tras arrancar) (L102). | Si al añadir una recarga ese rechazo debe ser un `Exception`. |
| 15 | review-after | T012: los códigos de idioma de App Store para «Añadir idioma» (ar-SA, de-DE, zh-Hans…) no se pudieron comprobar en una fuente oficial: la página de Apple solo da nombres y la del API daba 404 (2026-12-03). Faltan, por nombre: bengalí, guyaratí, canarés, malayalam, maratí, oriya, panyabí, tamil, telugu, urdu y esloveno. Si un código está mal, App Store rechaza ese idioma con su mensaje. La lista de Google sí se comprobó contra la ayuda de Play Console. | Si quieres que se añadan los idiomas que faltan y con qué códigos. |
| 16 | review-after | T013: si el borrador tiene para un mismo campo de App Store una entrada de la plataforma de la versión y otra sin plataforma, `texts list` enseña la de la plataforma y Simular/Aplicar envían la última que se guardó. Hoy la app solo guarda entradas sin plataforma cuando la lectura no tiene plataforma, así que el caso es difícil de dar (L136). | Si el plan debe preferir siempre la entrada de la plataforma. |

## Implementación

> Fallbacks: no existe `02-DOCS/wiki/sdd/config.yaml` ni `.rsc/skill-registry.json`; se usan los
> comandos de la constitución (`dart format --set-exit-if-changed lib test`, `flutter analyze`,
> `flutter test`), como en `descuentos-temporales`. Modelos (pedido de Manel, 2026-11-29):
> implementadores `developer` en Sonnet; revisión en Opus. `main` abierto (principio 11).

## T001 — 2026-12-02
- status: complete
- done-check: `REVIEW.md` lista `listing_service.dart`; `rsc risk …/domain/listing_service.dart` → tier 2 (antes tier 1)
- files: REVIEW.md, .rsc/sello-config.json
- risk: tier 0 (docs) — sin revisión
- controls: tests no ejecutados (sin código) · build no ejecutado (sin código) · traceability ✅ (CA-5, CA-14)

## T002 — 2026-12-02
- status: complete
- red: reconstruido por el implementador (escribió el código antes que el test y luego lo probó contra un stub sin lógica: `+15 -10` en aserciones). Las correcciones de la revisión sí fueron test-first: `palabra repetida entre términos distintos` y `App Store usa la plataforma de la versión pendiente` en rojo por aserción.
- green: `flutter test test/core` → `+133: All tests passed!`
- files: packages/store_desk_core/lib/src/core/listing_text.dart, packages/store_desk_core/lib/store_desk_core.dart, test/core/listing_text_test.dart
- risk: tier 1 — 1 revisor (Opus)
- review: 5 reportados → 5 únicos → 1 a verificador (reproducido en rojo) → 2 arreglados (F1 should-fix, F2 question), 3 nits cerrados (L6 irrelevant, L7 intentional, L8 irrelevant). Ronda 1 de 3.
- controls: tests ✅ build/analyze ✅ format ✅ security n/a (sin E/S ni secretos) · traceability ✅ (CA-3, CA-4, CA-6, CA-8, CA-18)

## T003 — 2026-12-02
- status: complete
- red: `flutter test test/core/local_data_listing_test.dart` → `+3 -4` (ida y vuelta, quitar, splitListingDraft, separar), contra stubs que compilan. Arreglo de la revisión: `unir dos apps…` en rojo (`['a1','g1']` en vez de `['a1']`) antes de implementar.
- green: `flutter test` → `+601` (más el test de precedencia al unir); `flutter analyze` sin avisos; formato limpio.
- triangulation: el test «la app que queda gana» mata el mutante que invierte la precedencia (comprobado).
- files: packages/store_desk_core/lib/src/core/{listing_text,local_data,models}.dart, lib/src/providers.dart, lib/src/features/apps/app_detail.dart, test/core/local_data_listing_test.dart
- risk: tier 1 — 1 revisor (Opus), 2 rondas
- review: r1 2 reportados → L9 should-fix (unir apps dejaba borrador y caché huérfanos) arreglado; L10 nit (un JSON corrupto vacía los datos al guardar) fuera de alcance, ya existía antes → tarea aparte. r2: pass, 1 hueco de test (L11) arreglado.
- controls: tests ✅ build/analyze ✅ format ✅ security n/a (sin red ni secretos) · traceability ✅ (CA-2, CA-13, CA-19, suposición «los borradores son de la app»)

## T004 y T005 — 2026-12-02
- status: complete
- red: T004 `+0 -13` y T005 `+0 -5` en aserciones contra stubs vacíos. Ronda 1: A1, A2b, A3, A6, A7, G1b en rojo antes del arreglo; A2a, A4, A5, G1a, G2, G3 eran guardas (ya pasaban) y se comprobó que matan sus mutantes (M3, M7, M1, M13, M17, M16). Ronda 2: R2-H1 en rojo con 4 de 8 entradas hostiles; R2-H2/H3 matan `liveInfo = publishedInfo` y `platforms.length > 1`. Ronda 3: la entrada `http://…:443` mata el mutante sin comprobación de esquema.
- green: `flutter test` → `+660` (incluye el arreglo de carga local fusionado en `main`, 10977e7); `flutter analyze` sin avisos; formato limpio.
- files: packages/store_desk_core/lib/src/data/apple/asc_client.dart, packages/store_desk_core/lib/src/data/google/play_client.dart, test/data/asc_listing_read_test.dart, test/data/play_listing_read_test.dart, test/fixtures/listing/*
- risk: tier 2 (store-writes) — panel de tres refuters (Opus) en cada ronda
- review: r1 12 reportados → 11 únicos (2+2 should-fix reproducidos) → arreglados; r2 4 (host check por texto, confirmado por seguridad y corrección; 2 mutantes) → arreglados con `_ascUri` (URL analizada: https, host exacto, sin usuario, puerto 443), también en `send`; r3 seguridad+corrección pass (25 entradas hostiles), tests 1 should-fix (esquema sin test) → arreglado como trivial. L25 (plataforma explícita sin versiones) intentional: hace falta para preparar la primera versión de una app nueva.
- controls: tests ✅ build/analyze ✅ format ✅ security ✅ (panel; token solo a App Store Connect) · traceability ✅ (CA-1, CA-6, CA-14, CA-18)
- aprobación humana: según la decisión de Manel del 2026-12-02 (basta el resumen tras el panel).

## T006-prep (marcadores) — 2026-12-02
- status: complete
- red: `test/core/listing_placeholders_test.dart`: 4 tests fallaron contra funciones stub (aserción, no import)
- green: mismos tests en verde; triangulación con id real, `{a` y valor ausente (StateError)
- files: packages/store_desk_core/lib/src/core/listing_text.dart, test/core/listing_placeholders_test.dart
- risk: tier 1 — un revisor (Opus)
- review: 3 reportados → 3 únicos (nits) → 3 arreglados test-first en ronda 1 (L29 marcador codificado en URL, L30 idioma inválido en `newVersionLocId`, L31 tipos de mapas anidados)
- controls: tests ✅ analyze ✅ format ✅ security n/a (sin E/S) ✅ traceability ✅ (plan §0 Marcadores; CA-5, CA-15)

## T006 + T007 — 2026-12-02
- status: complete
- red: T006 `test/data/asc_listing_requests_test.dart` y T007 `test/data/play_listing_requests_test.dart` fallaron por compilación (constructores ausentes), no por aserción. Desviación del rojo pedido (stub + aserción), registrada; los rojos de los arreglos de ronda 1 y 2 sí fallaron por aserción
- green: 12 tests (T006) y 10 (T007); tras rondas, 44 en los tres archivos de la tarea
- files: packages/store_desk_core/lib/src/data/apple/asc_client.dart, packages/store_desk_core/lib/src/data/google/play_client.dart, packages/store_desk_core/lib/src/core/listing_text.dart, test/data/asc_listing_requests_test.dart, test/data/play_listing_requests_test.dart, test/core/listing_placeholders_test.dart
- risk: tier 2 (data/apple, data/google) — tres refuters (Opus)
- review ronda 1: 9 hallazgos (L32–L40). Causa común: el marcador se sustituía como texto. Arreglo: en la URL el valor va como segmento codificado (`encodeListingSegment`, rechaza '', '.', '..'); en el cuerpo solo campos `id` con el marcador entero; el texto de la ficha nunca se toca. Decisión en `decisions.md`
- review ronda 2: seguridad y corrección sin hallazgos nuevos; tests 6 huecos (L41–L46: L35 no podía fallar, ramas de listas sin fijar, `key == 'id'` sin fijar en detección, coincidencia entera, `pkg` en `_editUrl`, doc). Arreglo solo de tests + doc; los 7 mutantes que sobrevivían ahora mueren (script `mut2.py`), así que no se abrió ronda 3
- proceso: en ronda 2 el refuter de tests mutó el árbol compartido mientras el de corrección leía. Antes del commit se comprobó que el árbol = diff revisado. Siguiente panel: el de tests trabaja en una copia aislada
- controls: tests ✅ (704) analyze ✅ format ✅ security ✅ (panel) traceability ✅ (CA-5, CA-7, CA-11, CA-14, CA-15, CA-16, CA-17)
- nota para T009: ningún `send` rechaza marcadores sin resolver; `applyListingChanges` debe llamar `writeRequestHasPlaceholder` tras resolver y antes de cada `send`

## T008 — 2026-12-02
- status: complete
- red: stubs de `planListingChanges`/`reconcile` → 12 de 16 fallaron por aserción; rojos de rondas 1 y 2 por aserción (9 + 6); ronda 3 solo tests, verificados con mutantes
- files: packages/store_desk_core/lib/src/domain/listing_service.dart (nuevo), lib/src/domain/listing_service.dart (re-export), packages/store_desk_core/lib/src/core/listing_text.dart (marcadores `{info nueva}`), test/domain/listing_plan_test.dart (47 tests), test/core/listing_placeholders_test.dart
- risk: tier 2 (`listing_service.dart`) — tres refuters (Opus), refuter de tests en copia aislada
- ronda 1: 15 hallazgos (L47–L61; L51 repetido). Bloqueante C1: base '' contra campo ausente siempre era conflicto. C2: con versión pendiente y sin info editable se escribía en la info publicada → marcadores `{info nueva}` (decisión en `decisions.md`). C3: `reconcile` sin lectura fresca dejaba pasar todo. C4: idioma a medias nunca se completaba. 10 huecos de tests
- ronda 2: 6 hallazgos (L62–L67). R2-C-1: el arreglo de C1 dejaba pasar un PATCH a una localización borrada → existencia por lado. Editabilidad en vez de «existe». Nombre/descripción obligatorios al crear el lado que falta. Sin lectura fresca tampoco pasa un `createVersion` solo
- ronda 3: seguridad y corrección sin hallazgos que arreglar; tests 3 huecos (L68–L70) cerrados con tests; 5 mutantes supervivientes ahora mueren (`mut4.py`). Preguntas L71, L72 aparcadas para T009
- controls: tests ✅ analyze ✅ format ✅ security ✅ (panel) traceability ✅ (CA-3, CA-5, CA-8, CA-9, CA-15, CA-16, CA-18)
- supuestos del constructor (revisados en el panel): motivos de omisión en tokens ingleses estables (la UI los traduce en T011/T012); celdas de otra plataforma se omiten (`platformMismatch`); conflicto parcial quita solo ese campo de la petición
- para T009 (applyListingChanges): (a) tras resolver marcadores y antes de cada `send`, `writeRequestHasPlaceholder` debe ser falso; (b) `{info nueva}` / `{info nueva/xx}` solo se sustituyen con la info EDITABLE releída tras crear la versión, nunca con la publicada; si no hay info editable nueva o `createVersion` falla, esos pasos se omiten; (c) en la relectura, comprobar que el id de destino del paso sigue siendo el de la info/versión editable (SEC-T008-R3-Q1); (d) si falla la relectura de una tienda, el resultado lo dice aunque el plan solo tuviera «crear versión» (R3-C-Q1)

## T009 — 2026-12-02
- status: complete
- red: stubs de `applyListingChanges` → rojos por aserción; rojos de rondas 1 y 2 por aserción (C1, T5, C2, Q2 ×2, Q3 ×2; R2C-1, R2C-Q1 ×4); los tests que solo fijan se comprobaron con mutantes
- files: packages/store_desk_core/lib/src/domain/listing_service.dart (`applyListingChanges`), test/domain/listing_apply_test.dart (49 tests)
- risk: tier 2 — tres refuters (Opus), refuter de tests en copia aislada en las tres rondas
- ronda 1: 13 hallazgos (L73–L85). Paso recortado informado con el campo no enviado (C1); motivo de omisión por texto (C2); error de transporte tras el commit dado como «nada cambió» (Q2); idioma a medias si falla `createInfoLoc` (Q3); DELETE con marcador (T5); 8 huecos de tests. L77 (relectura fallida) aparcado → cola #12
- ronda 2: seguridad sin hallazgos; corrección R2C-1 (la omisión Q3 tapaba un conflicto) y R2C-Q1 (5xx en el commit también es desconocido, decisión en `decisions.md`); R2C-N1 aceptado (lado seguro); tests 4 huecos (L95–L98)
- ronda 3: seguridad sin hallazgos; corrección solo la redacción de la fila de `decisions.md` (corregida); tests 2 huecos (L105, L106) cerrados con tests; los 3 mutantes supervivientes (umbral 499, tope 504, guardia del commit en 5xx) ahora mueren
- controls: tests ✅ (801) analyze ✅ format ✅ security ✅ (panel) traceability ✅ (CA-5, CA-7, CA-9, CA-10, CA-11, CA-16, CA-18; notas (a)–(d) de T008)

## T010 — 2026-12-02
- status: complete
- red: 9 tests nuevos fallaron por aserción contra stubs; arreglos de ronda 1 y 2 con rojo por aserción (F1 guardado fallido, R2-02 memoria≠disco, R2-03 Error tragado); los tests que solo fijan se comprobaron con mutantes
- files: packages/store_desk_core/lib/src/domain/listing_queries.dart (nuevo: `ListingSnapshots`, `loadListingSnapshots`, `withGoogleListingCache`), lib/src/providers.dart (`listingSnapshotsProvider`), packages/store_desk_core/lib/store_desk_core.dart, test/domain/listing_queries_test.dart (15 tests)
- risk: tier 1 — un revisor (Opus) por ronda; hecho en un worktree aislado y traído a main con cherry-pick (`71a2a92`, `2a1a0bb`, `5e7d296`)
- ronda 1: F1 si fallaba guardar la caché de Google se perdían las dos lecturas → `cacheError`; F2 el test de lectura en paralelo no podía fallar; F3 sin test de dos apps ni de app desconocida
- ronda 2: el test de paralelo seguía pasando con Google primero → las dos lecturas con compuerta; memoria ≠ disco tras un guardado fallido → `mutateOrRevert`; `catch` sin tipo → `on Exception`
- ronda 3: sin hallazgos que arreglar; L102 → cola #14; L103 (aserciones redundantes) descartado
- controls: tests ✅ (816 con T009) analyze ✅ format ✅ security n/a ✅ traceability ✅ (CA-1, CA-19)
- para T011: el provider no recibe plataforma de Apple; con varias plataformas, la clave de la familia tendrá que ser (appId, plataforma)

## T011 — 2026-12-03
- status: complete
- red: stub de `ListingPage` → 12 de 13 tests de página fallaron por aserción (el de «una sola plataforma» pasaba en vacío). Desviación: el constructor se cortó por el límite de uso y escribió la página antes que su test; se declaró. Arreglos de ronda 1: rojos por aserción (T011-01, -06, -07); los demás tests de fijación, comprobados con mutantes
- files: lib/src/features/listing/listing_page.dart (nuevo), lib/src/features/apps/app_detail.dart (`AppOption.texts`), lib/src/providers.dart (`appleListingProvider((appId, plataforma))` y `googleListingProvider(appId)` sustituyen a `listingSnapshotsProvider`), packages/store_desk_core/lib/src/core/listing_text.dart (`withEdit(..., {current})`), lib/l10n/*, test/features/listing_page_test.dart, test/domain/listing_queries_test.dart, test/core/listing_text_test.dart, test/features/apps_flow_test.dart (carril 2→3), 7 goldens (solo el elemento «Textos» nuevo del carril; comprobado a ojo en pricing-light)
- risk: tier 1 — un revisor (Opus) por ronda
- ronda 1: 10 hallazgos (L107–L116). Volver a escribir la base tras un cambio en la consola borraba el borrador (CA-2) → la entrada solo se quita si el valor coincide con el valor actual de la tienda; «Borrador» = distinto de la tienda; cabecera de versión de App Store (spec l.109); cambiar de plataforma releía Google (abre una edición) → proveedores separados; 5 huecos de tests. L115 (aviso de edición de Google) intencionado: plan §7 riesgo 1
- ronda 2: sin bloqueos; 3 notas aparcadas para T012 (L117–L119)
- controls: tests ✅ (847) analyze ✅ format ✅ security n/a ✅ traceability ✅ (CA-1, CA-2, CA-4, CA-6, CA-18)
- para T012: (e) antes de planificar, quitar del borrador las entradas cuyo valor ya coincide con la tienda (si no, salen como cambio o conflicto falso, y «Descartar idioma» se ofrece sin marca visible); (f) fijar con un test que la etiqueta «Editable» de la cabecera sigue a la versión y no a la información de app; (g) con «Preparar versión» pendiente, la cabecera debe reflejarlo

## T012 — 2026-12-03
- status: complete
- red: `listingSendersProvider` y stubs de `nextVersionString` / `pruneUnchanged` / `listingReasonText` → 33 de 37 tests fallaron por aserción (4 guardas pasaban en vacío). Rojos de los arreglos por aserción; los tests que solo fijan, con mutantes
- files: lib/src/features/listing/listing_flow.dart (nuevo), listing_page.dart, lib/src/features/history/history_page.dart (entradas `texts`), lib/src/providers.dart (`listingSendersProvider`), packages/store_desk_core/lib/src/core/listing_locales.dart (nuevo), lib/l10n/*, test/features/listing_apply_flow_test.dart (64 tests), decisions.md (fila T012)
- risk: tier 1 — un revisor (Opus) por ronda; listas de idiomas comprobadas aparte contra la documentación oficial
- ronda 1: 8 hallazgos (L120–L127). `planCovers` aceptaba un paso con otro destino en el cuerpo (CA-5) → el cuerpo debe ser igual salvo atributos recortados; el historial daba a un paso de App Store el error de otro; aviso «solo se creará la versión» sin textos; resultado desconocido de Google como fallo en el historial → «Resultado desconocido»; fila de decisions.md contradictoria; 3 huecos de tests. Lista de Google corregida (Play Console Help, 2026-12-03); la de App Store sin códigos oficiales → cola #15
- ronda 2: sin hallazgos que arreglar; 2 notas cerradas (L128 guardas de `planCovers` fijadas una a una con mutantes; L129 resumen del historial con «resultado desconocido»)
- controls: tests ✅ (913) analyze ✅ format ✅ security n/a (sin red en tests) ✅ traceability ✅ (CA-5, CA-7, CA-8, CA-9, CA-10, CA-11, CA-15, CA-16; notas (e)–(g) de T011)

## T013 — 2026-12-03
- status: complete
- red: stubs de `listTexts` / `previewTexts` y de los comandos `texts list|preview` y las herramientas `list_texts` / `preview_texts` → los tests de proceso fallaron por aserción; los arreglos de las rondas, con rojo propio o con mutante (el de L135 quitando la guarda `platform != null`: el test nuevo falla)
- files: packages/store_desk_core/lib/src/domain/desk_queries.dart, listing_preview.dart (nuevo), store_desk_core.dart, packages/store_desk_tools/lib/src/cli.dart, mcp.dart, test/process_test.dart, texts_fixture.dart, fixture_entry.dart, lib/src/features/listing/listing_flow.dart (usa `previewListingPlan`), test/domain/listing_preview_test.dart (nuevo)
- risk: tier 1 — un revisor (Opus) por ronda
- desviación: el primer commit (904c3f0) se hizo antes de arreglar el bloqueante de la ronda 1 (L130: la vista previa de la CLI no era la lista de Simular). El arreglo va en el commit siguiente. No debió hacerse en ese orden
- ronda 1: 5 hallazgos (L130–L134). L130 bloqueante → nueva función de core `previewListingPlan` (recorta lo que no cambia → plan → reconcilia con la lectura → omite obligatorios que faltan) que usan la GUI (`computeListingPlan`) y la CLI/MCP: misma lista por construcción (CA-12). L131 plataforma que la app no tiene → `invalid_input`. L132 conflictos ejercitados en el test. L133 `list` enseña el borrador de la plataforma del plan. L134 ayuda de `texts preview`
- ronda 2: 4 notas (L135–L138). L135 solo un `ArgumentError` de nombre `platform` y con `--platform` es entrada inválida; cualquier otro error de lectura es `store_unavailable`. L137 `list` añade `readPlatform` (plataforma leída) junto a `platform` (la del plan). L138 la ayuda mira el comando, no cualquier argumento. L136 aparcada → cola #16
- decisión: `listTexts` muestra el borrador de la plataforma sobre la que actuaría el plan (la de la versión pendiente si la hay), no el primero que encuentre (`decisions.md`)
- controls: tests ✅ (917 app + 27 herramientas) analyze ✅ format ✅ security ✅ (los mensajes de la tienda no filtran el secreto: test con `sentinel-sensitive-secret`; la CLI/MCP no abre cliente de Google) traceability ✅ (CA-12, CA-19)
