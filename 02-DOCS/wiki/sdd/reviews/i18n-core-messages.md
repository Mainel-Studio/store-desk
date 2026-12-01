---
type: review
slug: i18n-core-messages
branch: claude/eager-kepler-f75ee9
date: 2026-12-01
---

# Review — Mensajes del núcleo en el idioma de la app

6 hallazgos: 0 bloqueantes, 4 should-fix (corregidos), 1 nit (intencional), 1 pregunta (irrelevante).

- **Tier**: 2 (`rsc risk`: `store-writes` por `asc_client`/`play_client`/`pricing_service`, `secrets` por `keychain`).
- **Panel**: tres refutadores en paralelo y con contexto limpio (correctness, security, tests) sobre c18da80 = d1f5676 + spec. Cuatro entradas: encargo, [spec](../specs/i18n-core-messages.md), commit, comandos.
- **Ronda**: 1 de 3. `rsc review ledger panel` registrado sobre 2f1fcaa.
- **Recuento**: 6 reportados → 6 únicos → 4 a `finding-verifier` → 3 CONFIRMED, 1 CONFIRMED en forma más estrecha.
- **Veredicto**: APPROVE WITH NITS. La integración en main sigue esperando la aprobación humana (tier 2).

## Hallazgos

| Id | Sev. | Lente | Hallazgo | Verificación | Resultado |
| --- | --- | --- | --- | --- | --- |
| L1 | should-fix | security | `desk_queries.dart:398` metía el `CoreText` en el JSON de la vista previa: `jsonEncode` fallaba en la CLI y el MCP si se omitía un territorio (CA-5). | CONFIRMED (traza) + test rojo/verde propio | **fixed** bc81987: `reason.es` + test `un territorio omitido sale en el JSON…` |
| L2 | should-fix | tests | Ningún test pintaba el panel ni el diálogo de descuentos en inglés: 4 mutantes vivos. | CONFIRMED (4 mutantes ejecutados) | **fixed** 2f1fcaa: grupo `English` en `discounts_ui_test.dart`; los 4 mutantes ahora fallan |
| L3 | should-fix | tests | El filtro «sin español» era una lista corta de palabras: «Region no configurada en este producto» pasaba. | CONFIRMED (traza) | **fixed** 2f1fcaa: vocabulario del ARB español menos una lista fija de palabras compartidas; el mutante ahora falla |
| L4 | should-fix | tests | CA-1 comparaba con `CoreText.es`, el propio texto nuevo; solo ~19 de 64 códigos tenían su español fijado. | CONFIRMED en forma estrecha (el mutante citado sí lo pillaba un test de dominio) | **fixed** 2f1fcaa: `_cliSpanish` fija el texto de los 64 códigos, contrastado fragmento a fragmento con el núcleo en 3b700e3 |
| L5 | nit | correctness | Con un `CoreStateError` dentro de otro mensaje, la app en español omite el «Bad state:» que imprime la CLI. | — | **intentional**: la CLI no cambia; en la app el prefijo es ruido técnico |
| L6 | question | correctness | La igualdad de `CoreText` compara las listas de argumentos por identidad. | — | **irrelevant**: ningún llamador compara textos con listas |

## Pasadas limpias (dónde se miró)

- Texto español byte a byte frente a 3b700e3 para todos los códigos; índices y tipos de argumentos entre núcleo, `coreText` y los sitios de construcción.
- Errores de tienda: no se tragan ni se traducen; `QueryIssue.toJson` sin cambios; peticiones a las tiendas idénticas (los tests Simular = Aplicar pasan).
- Secretos: ningún error nuevo llega a la UI, el historial, los logs ni el JSON del MCP.
- Nada traduce con `context` en `initState`.

## Evidencia final (2f1fcaa)

`flutter test` 511 pasan · `dart analyze --fatal-infos` limpio en la app, el núcleo y las herramientas · `dart test` en `store_desk_tools` pasa.
