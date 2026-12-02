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
