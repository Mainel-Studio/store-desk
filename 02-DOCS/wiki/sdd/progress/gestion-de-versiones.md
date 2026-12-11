---
type: progress
title: Progreso — Gestión de versiones
topic: sdd
slug: gestion-de-versiones
---

# Progreso — Gestión de versiones

> Spec: [gestion-de-versiones](../specs/gestion-de-versiones.md) · Plan fase 1:
> [gestion-de-versiones](../plans/gestion-de-versiones.md)

## Estado

- 2026-12-10 — spec aprobada por Manel (orden de fases propuesto, sin subir binarios).
- 2026-12-10 — fase 1 (ver versiones) implementada: T1–T6 hechas.
  [Verificación](../verifications/gestion-de-versiones-fase-1-2026-12-10.md).
- 2026-12-10 — fase 1 probada por Manel en su Mac («Lo veo bien»); PR 13 fusionado.
- 2026-12-10 — fase 2 (preparar, sin enviar a revisión ni publicar; Manel: «Sí, solo preparar»)
  implementada: T7–T11 hechas. Falta la prueba con cuentas reales en el Mac de Manel.
  [Verificación](../verifications/gestion-de-versiones-fase-2-2026-12-10.md).
- 2026-12-10 — fase 2 fusionada (PR 22). Manel elige la fase 5 (capturas) y aprueba el plan «solo
  imágenes».
- 2026-12-10 — fase 5 (capturas, solo imágenes) implementada: T12–T18 hechas. Falta la prueba con
  cuentas reales en el Mac de Manel.
  [Verificación](../verifications/gestion-de-versiones-fase-5-2026-12-10.md).
- 2026-12-10 — PR 24 fusionado a petición de Manel («Mergea los cambios cuando pase el CI»), sin la
  prueba con cuentas reales.
- 2026-12-10 — fase 5b (imágenes promocionales, solo imágenes; Manel: «Aprobar, solo imágenes»)
  implementada: T19–T23 hechas. Falta la prueba con cuentas reales.
  [Verificación](../verifications/gestion-de-versiones-fase-5b-2026-12-10.md).
- 2026-12-10 — PR 25 fusionado por Manel. Manel ve 503 al enviar fichas con muchas imágenes.
- 2026-12-10 — fase 5c (lotes por idioma y dispositivo, reintentos, avance real con tiempos; para todos
  los envíos) implementada: T24–T27 hechas. Falta la prueba con cuentas reales.
  [Verificación](../verifications/gestion-de-versiones-fase-5c-2026-12-10.md).
- 2026-12-10 — PR 27 fusionado (GitHub daba 500 en el botón; merge hecho a mano a petición de Manel).
- 2026-12-10 — Google: los commits quedan sin enviar a revisión (`changesNotSentForReview=true`);
  el envío a revisión es siempre manual desde Play Console. Plan §18.

## Decision queue

| # | Tipo | Decisión tomada | Qué confirmar |
|---|------|-----------------|---------------|
| 1 | review-after | Los lanzamientos de Google se agrupan con App Store por el número del último paréntesis de su nombre («43 (2.3.0)» → 2.3.0), que es el nombre por defecto de Play Console. | Que tus lanzamientos usan ese nombre; si no, saldrán en su propia fila. |
| 2 | review-after | Se muestran todas las pistas de Google (producción, pruebas abiertas, cerradas, internas y propias), no solo producción. | Que te sirve ver también las de pruebas. |
| 3 | review-after | La lista de Google para la CLI y el MCP se guarda en una caché nueva (`googleTracksCache`), separada de la de textos. | Nada, salvo que prefieras no guardarla. |
| 4 | review-after | Fase 2: si App Store ya tiene una versión en preparación con otro número, no se prepara nada y se explica (solo cabe una por plataforma). No se cambia su número desde Store Desk. | Que prefieres cambiarlo tú en App Store Connect. |
| 5 | review-after | Fase 2: un borrador anterior en producción de Google se sustituye por el nuevo, y la simulación y la confirmación lo dicen. | Que no quieres conservar borradores viejos. |
| 6 | review-after | Fase 2: las novedades de App Store se guardan en el borrador de «Textos» (se ven también allí); las de Google, en el borrador de versión. | Nada. |
| 7 | review-after | Fase 2: con el tipo «Programada», la fecha se guarda a las 9:00 hora local del día elegido. | Si prefieres elegir también la hora. |
| 8 | review-after | Fase 5: «Capturas» es un panel propio en Versiones, no una sección de «Preparar versión» (las de Google son de toda la ficha). | Que te va bien abrirlo desde su botón. |
| 9 | review-after | Fase 5: en App Store se trabaja con la versión editable de la plataforma elegida; si no hay, se ven las capturas de la publicada pero no se pueden cambiar. | Nada. |
| 10 | review-after | Fase 5: en Google, para cambiar el orden o una imagen se borran todas las del tipo y se suben otra vez, dentro de una sola edición (la API no tiene orden). | Nada. |
| 11 | review-after | Fase 5: la CLI y el MCP no leen las capturas de Google (haría falta abrir una edición); enseñan las de App Store en vivo y la biblioteca y el borrador guardados. | Si quieres que lean Google aunque abra y borre una edición. |
| 12 | review-after | Fase 5: si App Store tarda más de unos 2 minutos en procesar una imagen, esa ranura no se toca y se pide volver a aplicar (la imagen ya subida se reutiliza). | Nada. |
| 13 | review-after | Fase 5b: cabecera y búsqueda se colocan en la versión en preparación; no se envían a revisión por separado aunque App Store Connect lo permita. | Nada (lo pediste así para todo). |
| 14 | review-after | Fase 5b: una misma imagen usada como captura y como cabecera se sube dos veces (Apple fija la categoría del asset al subirlo). | Nada. |
| 15 | review-after | Fase 5c: en Google cada idioma y tipo va en su propia edición y commit; si un lote falla, los anteriores ya quedan publicados en la ficha (antes era todo o nada). | Que prefieres lotes a una sola edición enorme que da 503. |
| 16 | review-after | Fase 5c: un POST (crear) se repite con 429 y 503, pero no con 500/502/504 ni sin respuesta, para no duplicar nada. | Nada. |
| 17 | review-after | Si una app de Google no admite `changesNotSentForReview` (Google la envía a revisión sola), Store Desk no aplica nada en vez de enviarla. | Que prefieres que no se aplique a que se envíe sola. |
- 2026-12-11 — Google vuelve a enviar a revisión al aplicar (sin `changesNotSentForReview`, que Google rechaza): sustituye la entrada del 2026-12-10. Plan §19, spec google-enviar-a-revision.
