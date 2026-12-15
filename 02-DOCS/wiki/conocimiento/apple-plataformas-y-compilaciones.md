# Apps de Apple con varias plataformas (iOS, macOS…) y varias compilaciones

Estado a 2026-12-15 (main `fc7f679`). Describe cómo funciona hoy; los huecos
están documentados y **no se van a arreglar por ahora** (decisión de Manel,
2026-12-15: «mientras lo tengamos documentado es suficiente»).

## Idea base

Una app enlazada (`LinkedApp`) tiene **un solo Apple ID** y un solo paquete de
Google Play. La plataforma de Apple (`IOS`, `MAC_OS`, `TV_OS`, `VISION_OS`)
solo se distingue donde App Store Connect la separa.

- App universal (iOS + macOS en el mismo registro de App Store Connect): una
  sola app en Store Desk.
- Mac publicado como registro aparte (otro Apple ID): otra app en Store Desk.
  No se pueden juntar dos Apple ID en una misma app.

## Por área

| Área | Cómo trata las plataformas |
|------|----------------------------|
| Precios | Precio de la app, compras y suscripciones son de la app entera: valen igual para todas las plataformas. |
| Textos | Nombre, subtítulo y URL de privacidad (`appInfo`) son comunes. Descripción, palabras clave, texto promocional, novedades y URL de soporte (`appStoreVersion`) van por plataforma; con más de una sale un selector. Los borradores llevan la plataforma en `DraftKey`. |
| Versiones | Una tarjeta por plataforma. Al preparar se elige plataforma y una compilación ya subida: `listBuilds` filtra por número de versión y plataforma (válidas, sin caducar, la más reciente primero). Store Desk no sube compilaciones de Apple (solo `.aab` a Google Play). |
| Capturas | Selector de plataforma propio; los grupos de dispositivo dependen de ella (iPhone/iPad en iOS, Mac en macOS). |
| Métricas | Descargas e ingresos suman todas las plataformas (tipos de producto `1`, `1F`, `1T`, `F1`). No se separan por dispositivo. La valoración sale de iTunes Lookup. |

Las plataformas que ve la app salen de las versiones que ya existen en App
Store Connect (`readListing`); con varias y sin elección se usa iOS.

## Huecos conocidos

1. **Un solo borrador de versión de Apple por app.** `ReleaseDraft` tiene una
   `applePlatform` y `releaseDrafts` va por id de app: preparar iOS y después
   macOS pisa el mismo borrador.
2. **No se puede crear la primera versión de una plataforma nueva.** Si la app
   aún no tiene ninguna versión de macOS, Store Desk no la ofrece.
3. **Métricas sin desglose por plataforma.** El informe de ventas de Apple trae
   la columna de dispositivo, pero no se usa.
4. **Valoración probablemente solo de iOS** en apps universales (iTunes Lookup
   sin `entity`). Sin comprobar.
5. **No se pueden juntar dos Apple ID** (iOS y Mac como registros separados)
   en una sola app.

## Mejoras propuestas (no hechas)

- Un borrador de versión por plataforma, para preparar iOS y macOS a la vez.
- Poder elegir una plataforma sin versiones al preparar (crear la primera).
- Desglose de descargas e ingresos por dispositivo en el Resumen.
- Varios Apple ID en una misma app.
